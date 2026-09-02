param(
    [string]$GodotExe = "",
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
)

$ErrorActionPreference = "Stop"

. (Join-Path $PSScriptRoot "assert_no_interactive_godot_game.ps1")
$validationPriorityContext = $null
try {
    $validationPriorityContext = Assert-NoInteractiveGodotGame `
        -ProjectPath $ProjectPath `
        -OperationName "Pillar liquid fast-LOD polygon counterproof" `
        -AllowDuringPlay

    . (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $testPath = "res://tests/pillar_liquid_fast_lod_polygon_smoke.gd"
    $logDir = Join-Path $ProjectPath ".godot\codex_logs"
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $logPath = Join-Path $logDir ("pillar_liquid_polygon_counterproof_{0}_{1}.log" -f $PID, [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff"))

    $previousErrorActionPreference = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        $output = & $godot `
            --headless `
            --path $ProjectPath `
            --log-file $logPath `
            -s $testPath `
            -- `
            --force-unsafe-fast-lod-liquid 2>&1
        $exitCode = $LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = $previousErrorActionPreference
    }

    $output | ForEach-Object { Write-Host $_ }
    $outputText = ($output | Out-String)
    $hasExpectedFailure = (
        $outputText.Contains("forced unsafe geometry should make the triangulation sweep RED") `
        -and $outputText.Contains("fast-LOD polygon sweep must have zero triangulation failures") `
        -and $outputText -match "triangulation_failures=[1-9][0-9]*"
    )
    if ($exitCode -eq 0 -or -not $hasExpectedFailure) {
        Write-Host "Pillar liquid counterproof log preserved for triage: $logPath"
        throw "Disabling the arc-clearance guard did not drive the production sweep RED"
    }

    Remove-Item -LiteralPath $logPath -Force
    if (-not (Get-ChildItem -LiteralPath $logDir -Force)) {
        Remove-Item -LiteralPath $logDir -Force
    }
    Write-Host "Pillar liquid fast-LOD polygon counterproof: RED (expected)"
}
finally {
    Restore-GodotValidationPriority -Context $validationPriorityContext
}
