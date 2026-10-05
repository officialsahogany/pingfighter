param([switch]$Vulkan, [switch]$Baseline, [string]$OutputRoot = '', [string]$BaselineCommit = '3ab357fa0381653ae6e141ab38579626b6cf843c')
$ErrorActionPreference = 'Stop'
$projectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$caller = [Diagnostics.Process]::GetCurrentProcess()
$priority = $caller.PriorityClass
$context = $null
$oldOutput = $env:STAGE_TRANSITION_PROBE_OUTPUT
$oldBaseline = $env:STAGE_TRANSITION_PROBE_BASELINE
$oldAppData = $env:APPDATA
try {
    $caller.PriorityClass = 'BelowNormal'
    if ($caller.PriorityClass -ne 'BelowNormal') { throw 'BelowNormal verification failed' }
    $context = Assert-NoInteractiveGodotGame -ProjectPath $projectPath -OperationName 'Stage transition prewarm probe' -AllowDuringPlay
    if ($Baseline) {
        # Read-only Git export: preserve the candidate and compare the original
        # owners against the same imported assets, without reverting live files.
        $baselinePaths = @(
            'stages/stage3/stage3_center_seal_rig', 'stages/stage3/stage3_playfield_renderer',
            'stages/stage3/stage3_actor_renderer', 'stages/stage3/stage3_oktoseonja_sprite_renderer',
            'stages/stage3/stage3_menhera_boss_actor_renderer', 'stages/stage3/stage3_variant_boss_renderer',
            'stages/stage3/stage3_alice_mirror_presentation', 'stages/stage3/stage3_alice_mirror_fx_host',
            'stages/stage1/stage1_commando_firearm_renderer', 'stages/stage1/stage1_player_actor_renderer',
            'tower_ascent/tower_monkey_skill_hud_renderer', 'tower_ascent/tower_monkey_combat_state',
            'stages/stage2/stage2_pillar_scene_drawer', 'stages/stage2/stage2_monkey_banana_event',
            'core/battle_boot_resource_prewarm_controller'
        ) | ForEach-Object { 'scripts/' + $_ + '.gd' }
        foreach ($relative in $baselinePaths) {
            $source = (& git -C $projectPath show "${BaselineCommit}:godot/$relative") -join "`n"
            if ($LASTEXITCODE -ne 0) { throw "Cannot export baseline $relative" }
            foreach ($dependency in $baselinePaths) {
                $source = $source.Replace('res://' + $dependency, 'res://.godot/stage_transition_baseline/' + $dependency)
            }
            $destination = Join-Path $projectPath ('.godot/stage_transition_baseline/' + $relative)
            New-Item -ItemType Directory -Force -Path (Split-Path $destination) | Out-Null
            [IO.File]::WriteAllText($destination, $source, [Text.UTF8Encoding]::new($false))
        }
    }
    if (-not $OutputRoot) { $OutputRoot = Join-Path $projectPath ('.godot/stage_transition_evidence/probe_{0}_{1}' -f $PID, [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff')) }
    New-Item -ItemType Directory -Force -Path $OutputRoot | Out-Null
    $env:APPDATA = Join-Path $OutputRoot 'userdata'
    New-Item -ItemType Directory -Force -Path $env:APPDATA | Out-Null
    $env:STAGE_TRANSITION_PROBE_OUTPUT = Join-Path $OutputRoot 'measurements.json'
    $env:STAGE_TRANSITION_PROBE_BASELINE = if ($Baseline) { '1' } else { '0' }
    $godot = Resolve-GodotConsolePath
    $arguments = @('--path', $projectPath, '--log-file', (Join-Path $OutputRoot 'godot.log'), '--script', 'res://tools/stage_transition_prewarm_probe.gd')
    if ($Vulkan) { $arguments += @('--windowed', '--resolution', '1920x1080', '--rendering-method', 'mobile', '--rendering-driver', 'vulkan') }
    else { $arguments += '--headless' }
    $ErrorActionPreference = 'Continue'
    try { $output = & $godot @arguments 2>&1; $code = $LASTEXITCODE }
    finally { $ErrorActionPreference = 'Stop' }
    $output | ForEach-Object { Write-Host $_ }
    $output | Set-Content -LiteralPath (Join-Path $OutputRoot 'wrapper.log') -Encoding UTF8
    if ($code -ne 0 -or @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() }).Count -or -not ($output -match '^stage_transition_prewarm_probe: ok')) {
        throw "Prewarm probe failed: exit=$code evidence=$OutputRoot"
    }
    Write-Host "Stage transition prewarm probe passed: $OutputRoot"
}
finally {
    $env:STAGE_TRANSITION_PROBE_OUTPUT = $oldOutput
    $env:STAGE_TRANSITION_PROBE_BASELINE = $oldBaseline
    $env:APPDATA = $oldAppData
    Restore-GodotValidationPriority -Context $context
    $caller.PriorityClass = $priority
}
