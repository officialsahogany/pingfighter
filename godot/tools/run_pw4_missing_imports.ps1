# Import only missing task-local artifacts in an owned, windowed editor project.
# Never opens or imports into the live main editor's cache.
$ErrorActionPreference = 'Stop'
$project = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
$context = $null
$process = $null
$originalPriority = [Diagnostics.Process]::GetCurrentProcess().PriorityClass
try {
    [Diagnostics.Process]::GetCurrentProcess().PriorityClass = 'BelowNormal'
    $context = Assert-NoInteractiveGodotGame -ProjectPath $project -OperationName 'PW-4 missing artifact editor' -AllowDuringPlay
    $scratch = Join-Path $project ('.godot/pw4/editor_' + $PID + '_' + [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff'))
    $missing = @()
    foreach ($side in Get-ChildItem -LiteralPath (Join-Path $project 'assets') -Recurse -Filter '*.import') {
        $content = [IO.File]::ReadAllText($side.FullName)
        $artifacts = @([regex]::Matches($content, '"res://(\.godot/imported/[^"\r\n]+)"') | ForEach-Object { $_.Groups[1].Value } | Select-Object -Unique)
        if (@($artifacts | Where-Object { -not (Test-Path -LiteralPath (Join-Path $project $_)) }).Count -eq 0) { continue }
        $source = $side.FullName.Substring(0, $side.FullName.Length - 7)
        if (-not (Test-Path -LiteralPath $source)) { continue }
        $relative = $source.Substring($project.Length + 1)
        $target = Join-Path $scratch $relative
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $target) | Out-Null
        Copy-Item -LiteralPath $source -Destination $target
        Copy-Item -LiteralPath $side.FullName -Destination ($target + '.import')
        $missing += [pscustomobject]@{Source=$source; Target=$target; Artifacts=$artifacts; Hash=(Get-FileHash -LiteralPath $source).Hash}
    }
    if ($missing.Count -eq 0) { Write-Host 'PW4_EDITOR_IMPORT no missing artifacts'; return }
    [IO.File]::WriteAllText((Join-Path $scratch 'project.godot'), "config_version=5`n[application]`nconfig/name=`"PW4 selective import`"`n[rendering]`nrenderer/rendering_method=`"mobile`"`n")
    $engine = (Resolve-GodotConsolePath) -replace '_console\.exe$', '.exe'
    $log = Join-Path $scratch 'editor.log'
    $process = Start-Process -FilePath $engine -ArgumentList @('--editor','--path',"`"$scratch`"",'--rendering-method','mobile','--rendering-driver','vulkan','--log-file',"`"$log`"",'--quit-after','900') -WindowStyle Hidden -PassThru
    $process.PriorityClass = 'BelowNormal'
    if ($process.PriorityClass -ne 'BelowNormal') { throw 'PW4 editor priority failed' }
    Write-Host "PW4_EDITOR_PRIORITY pid=$($process.Id) class=$($process.PriorityClass) sources=$($missing.Count)"
    $deadline = [DateTime]::UtcNow.AddSeconds(120)
    while (-not $process.WaitForExit(1000)) { if ([DateTime]::UtcNow -gt $deadline) { throw 'PW4 owned editor timed out' } }
    if ($process.ExitCode -ne 0) { throw "PW4 editor exit=$($process.ExitCode)" }
    $count = 0
    foreach ($entry in $missing) {
        if ((Get-FileHash -LiteralPath $entry.Source).Hash -ne $entry.Hash -or (Get-FileHash -LiteralPath $entry.Target).Hash -ne $entry.Hash) { throw 'PW4 editor source drift' }
        foreach ($artifact in $entry.Artifacts) {
            $src = Join-Path $scratch $artifact
            $dst = Join-Path $project $artifact
            if (-not (Test-Path -LiteralPath $src)) { throw "PW4 editor artifact missing: $artifact" }
            New-Item -ItemType Directory -Force -Path (Split-Path -Parent $dst) | Out-Null
            Copy-Item -LiteralPath $src -Destination $dst
            if ((Get-FileHash -LiteralPath $src).Hash -ne (Get-FileHash -LiteralPath $dst).Hash) { throw 'PW4 artifact hash mismatch' }
            $count++
        }
    }
    Write-Host "PW4_EDITOR_IMPORT passed exit=0 sources=$($missing.Count) artifacts=$count log=$log"
}
finally {
    if ($null -ne $process) {
        if (-not $process.HasExited) { $null = $process.CloseMainWindow(); if (-not $process.WaitForExit(3000)) { $process.Kill() } }
        $process.Dispose()
    }
    Restore-GodotValidationPriority -Context $context
    [Diagnostics.Process]::GetCurrentProcess().PriorityClass = $originalPriority
}
