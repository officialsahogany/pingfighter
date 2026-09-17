param([string]$GodotExe = '')
$ErrorActionPreference = 'Stop'
$mukhyeonProject = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$priorityContext = $null
$caller = [System.Diagnostics.Process]::GetCurrentProcess()
$originalPriority = $caller.PriorityClass
try {
    $editors = @(Get-CimInstance Win32_Process -Filter "Name LIKE 'Godot%'" | Where-Object { $_.CommandLine -match '(?:^|\s)(?:--editor|-e)(?:\s|$)' })
    if ($editors.Count -gt 0) { throw 'Editor open: wait for owner-driven reimport; this wrapper will not compete for its cache.' }
    $priorityContext = Assert-NoInteractiveGodotGame -ProjectPath $mukhyeonProject -OperationName 'Mukhyeon versioned bitmap import' -AllowDuringPlay
    $caller.PriorityClass = 'BelowNormal'
    if ($caller.PriorityClass -ne 'BelowNormal') { throw 'Import requires verified BelowNormal priority.' }
    $logs = Join-Path $mukhyeonProject '.godot/codex_logs'
    New-Item -ItemType Directory -Path $logs -Force | Out-Null
    $log = Join-Path $logs ('mukhyeon_import_{0}_{1}.log' -f $PID,[DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff'))
    $priorError = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try { $output = & (Resolve-GodotConsolePath -GodotExe $GodotExe) --headless --path $mukhyeonProject --log-file $log --import 2>&1; $code = $LASTEXITCODE }
    finally { $ErrorActionPreference = $priorError }
    $serious = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    $serious | ForEach-Object { Write-Host $_ }
    if ($code -ne 0 -or $serious.Count -gt 0) { throw "Mukhyeon import failed: exit=$code errors=$($serious.Count) log=$log" }
    $assetRoot = Join-Path $mukhyeonProject 'assets/sprites/stage5/mukhyeon'
    foreach ($asset in Get-ChildItem -LiteralPath $assetRoot -Filter '*.png') {
        $record = Get-Content -LiteralPath ($asset.FullName + '.import') -Raw -Encoding UTF8
        if ($record -notmatch 'compress/mode=2') { throw "VRAM import policy missing: $($asset.Name)" }
        $match = [regex]::Match($record, 'path\.(?:bptc|s3tc)="res://([^"]+)"')
        if (-not $match.Success -or -not (Test-Path -LiteralPath (Join-Path $mukhyeonProject $match.Groups[1].Value))) { throw "Imported desktop texture missing: $($asset.Name)" }
    }
    Write-Host "mukhyeon_asset_import: ok exit=$code priority=$($caller.PriorityClass) log=$log"
}
finally {
    Restore-GodotValidationPriority -Context $priorityContext
    if ($caller.PriorityClass -ne $originalPriority) { $caller.PriorityClass = $originalPriority }
}
