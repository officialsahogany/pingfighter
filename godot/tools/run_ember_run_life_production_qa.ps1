param(
    [string]$GodotExe = '',
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
$godot = Resolve-GodotConsolePath -GodotExe $GodotExe
$previousEmber = $env:TOWER_ASCENT_EMBER_RULES
try {
    $env:TOWER_ASCENT_EMBER_RULES = '1'
    # The shared wrapper declares AllowDuringPlay, verifies BelowNormal,
    # isolates user data/logs, checks the lane, and restores caller priority.
    & (Join-Path $PSScriptRoot 'run_stutter_f_probe.ps1') -GodotExe $godot -ProjectPath $ProjectPath -Probe ember_rules -ProbeArguments @('--mode=steady','--stage=1','--seconds=1','--native-window-size') -TimeoutSeconds 600
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    Write-Output 'EMBER_PRODUCTION_QA_OK exit=0'
} finally {
    $env:TOWER_ASCENT_EMBER_RULES = $previousEmber
}
