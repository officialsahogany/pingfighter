param(
    [ValidateSet('Smoke', 'Warning', 'Load')][string]$Gate = 'Smoke',
    [string[]]$Tests = @(
        'res://tests/short_hitstop_smoke.gd',
        'res://tests/viper_shadow_step_lockon_smoke.gd',
        'res://tests/viper_shadow_step_port_smoke.gd',
        'res://tests/gameplay_loop_audio_cleanup_smoke.gd',
        'res://tests/battle_scene_frame_controller_modal_loop_audio_smoke.gd',
        'res://tests/stutter_b_boot_warmup_smoke.gd',
        'res://tests/online_match_mvp_smoke.gd',
        'res://tests/online_session_loopback_smoke.gd',
        'res://tests/runtime_perk_skill_cooldown_pause_smoke.gd',
        'res://tests/character_info_skill_cooldown_pause_smoke.gd'
    ),
    [string[]]$Paths = @()
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'short_hitstop_validation_priority.ps1')
$projectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$caller = [Diagnostics.Process]::GetCurrentProcess()
$savedPriority = $caller.PriorityClass
$priorityContext = $null
$monitorContext = $null
$logDir = Join-Path $projectPath '.tmp/sw_d'
$stamp = '{0}_{1}' -f $PID, [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff')
try {
    if ($Gate -eq 'Warning' -and $Paths.Count -eq 0) { throw 'SW-D warning scan requires exact -Paths' }
    $priorityContext = Assert-NoInteractiveGodotGame -ProjectPath $projectPath -OperationName "SW-D $Gate" -AllowDuringPlay
    $caller.PriorityClass = 'BelowNormal'
    if ($caller.PriorityClass -ne 'BelowNormal') { throw 'SW-D caller priority verification failed' }
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $monitorContext = Start-ShortHitstopPriorityMonitor -ProjectPath $projectPath
    switch ($Gate) {
        'Smoke' { & (Join-Path $PSScriptRoot 'run_smoke_tests.ps1') -Tests $Tests }
        'Warning' { & (Join-Path $PSScriptRoot 'run_warning_scan.ps1') -Paths $Paths }
        'Load' { & (Join-Path $PSScriptRoot 'run_headless_load_check.ps1') }
    }
} finally {
    try { Stop-ShortHitstopPriorityMonitor -Context $monitorContext -EvidencePath (Join-Path $logDir "priority_${Gate}_$stamp.json") }
    finally {
        Restore-GodotValidationPriority -Context $priorityContext
        $caller.PriorityClass = $savedPriority
        if ($caller.PriorityClass -ne $savedPriority) { throw 'SW-D caller priority restoration failed' }
        Write-Output "SWD_CALLER_PRIORITY_RESTORED=$($caller.PriorityClass)"
    }
}
