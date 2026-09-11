param(
    [string]$GodotExe = '',
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path,
    [switch]$PerkStatusPanel
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
$priorityContext = $null
try {
    $priorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'Feedback24 B Vulkan QA' -AllowDuringPlay
    . (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
    . (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
    $engine = Resolve-GodotConsolePath -GodotExe $GodotExe
    $scriptPath = if ($PerkStatusPanel) { 'res://tests/perk_status_panel_render_capture_smoke.gd' } else { 'res://tools/feedback24_b_visual_qa.gd' }
    $terminal = if ($PerkStatusPanel) { 'perk_status_panel_render_capture_smoke: ok' } else { 'feedback24_b_visual_qa: ok' }
    $logDir = Join-Path $ProjectPath '.godot/codex_logs'
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $logPath = Join-Path $logDir ('feedback24_b_visual_{0}_{1}.log' -f $PID, [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff'))
    Assert-MeasurementLaneFree -OperationName 'Feedback24 B Vulkan launch'
    $previousErrorActionPreference = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $output = & $engine --path $ProjectPath --windowed --resolution 2020x1246 --rendering-method mobile --rendering-driver vulkan --log-file $logPath -s $scriptPath 2>&1
        $engineExit = $LASTEXITCODE
    }
    finally { $ErrorActionPreference = $previousErrorActionPreference }
    $output | ForEach-Object { Write-Host $_ }
    $outputText = $output | Out-String
    Write-Host "GODOT_EXIT=$engineExit"
    if ($engineExit -ne 0 -or $outputText -match 'SCRIPT ERROR:|ERROR:' -or -not $outputText.Contains($terminal)) {
        throw 'Feedback24 B Vulkan QA failed'
    }
    Write-Host 'feedback24_b_visual_wrapper: ok'
}
finally { Restore-GodotValidationPriority -Context $priorityContext }
