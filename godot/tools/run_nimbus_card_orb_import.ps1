# Materialize the two nimbus card orb textures (실플레이 9차, 2026-09-16) in an owned, hidden editor project.
# Never opens or imports into the live main editor's cache; copies only the two listed artifacts back.
param([string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
$assets = @(
    'assets/sprites/skills/smasher_nimbus_solar_bolt_skill_orb.png',
    'assets/sprites/skills/smasher_nimbus_thunder_orb_skill_orb.png'
)
$context = $null
$process = $null
$originalPriority = [Diagnostics.Process]::GetCurrentProcess().PriorityClass
try {
    [Diagnostics.Process]::GetCurrentProcess().PriorityClass = 'BelowNormal'
    $context = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'nimbus card orb editor import' -AllowDuringPlay
    $scratch = Join-Path $ProjectPath ('.godot/nimbus_card_orb/editor_' + $PID + '_' + [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff'))
    $entries = @()
    foreach ($asset in $assets) {
        $source = Join-Path $ProjectPath $asset
        $side = $source + '.import'
        if (-not (Test-Path -LiteralPath $source) -or -not (Test-Path -LiteralPath $side)) { throw "missing source or sidecar: $asset" }
        $content = [IO.File]::ReadAllText($side)
        $artifacts = @([regex]::Matches($content, '"res://(\.godot/imported/[^"\r\n]+)"') | ForEach-Object { $_.Groups[1].Value } | Select-Object -Unique)
        $target = Join-Path $scratch $asset
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $target) | Out-Null
        Copy-Item -LiteralPath $source -Destination $target
        Copy-Item -LiteralPath $side -Destination ($target + '.import')
        $entries += [pscustomobject]@{Source=$source; Target=$target; Artifacts=$artifacts; Hash=(Get-FileHash -LiteralPath $source).Hash}
    }
    [IO.File]::WriteAllText((Join-Path $scratch 'project.godot'), "config_version=5`n[application]`nconfig/name=`"nimbus card orb import`"`n[rendering]`nrenderer/rendering_method=`"mobile`"`n")
    $engine = (Resolve-GodotConsolePath) -replace '_console\.exe$', '.exe'
    $log = Join-Path $scratch 'editor.log'
    $process = Start-Process -FilePath $engine -ArgumentList @('--editor','--path',"`"$scratch`"",'--rendering-method','mobile','--rendering-driver','vulkan','--log-file',"`"$log`"",'--quit-after','600') -WindowStyle Hidden -PassThru
    $process.PriorityClass = 'BelowNormal'
    if ($process.PriorityClass -ne 'BelowNormal') { throw 'editor priority failed' }
    Write-Host "NIMBUS_ORB_EDITOR_PRIORITY pid=$($process.Id) class=$($process.PriorityClass) sources=$($entries.Count)"
    $deadline = [DateTime]::UtcNow.AddSeconds(120)
    while (-not $process.WaitForExit(1000)) { if ([DateTime]::UtcNow -gt $deadline) { throw 'owned editor timed out' } }
    if ($process.ExitCode -ne 0) { throw "editor exit=$($process.ExitCode)" }
    $count = 0
    foreach ($entry in $entries) {
        if ((Get-FileHash -LiteralPath $entry.Source).Hash -ne $entry.Hash -or (Get-FileHash -LiteralPath $entry.Target).Hash -ne $entry.Hash) { throw 'source drift' }
        foreach ($artifact in $entry.Artifacts) {
            $src = Join-Path $scratch $artifact
            $dst = Join-Path $ProjectPath $artifact
            if (-not (Test-Path -LiteralPath $src)) { throw "artifact missing: $artifact" }
            New-Item -ItemType Directory -Force -Path (Split-Path -Parent $dst) | Out-Null
            Copy-Item -LiteralPath $src -Destination $dst
            if ((Get-FileHash -LiteralPath $src).Hash -ne (Get-FileHash -LiteralPath $dst).Hash) { throw 'artifact hash mismatch' }
            $count++
        }
    }
    Write-Host "NIMBUS_ORB_EDITOR_IMPORT passed exit=0 sources=$($entries.Count) artifacts=$count log=$log"
}
finally {
    if ($null -ne $process) {
        if (-not $process.HasExited) { $null = $process.CloseMainWindow(); if (-not $process.WaitForExit(3000)) { $process.Kill() } }
        $process.Dispose()
    }
    Restore-GodotValidationPriority -Context $context
    [Diagnostics.Process]::GetCurrentProcess().PriorityClass = $originalPriority
}
