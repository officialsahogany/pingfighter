param([string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path)
# FB25 E2 reverse leg: a copy of the open-FX host that advances its own clock instead of
# reading C's selection timer must turn the skip (timer jump) assertion RED. Production
# sources are hashed before/after; only ignored copies under .godot are written.
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
$originalPriority = [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass
$priorityContext = $null
try {
    [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass = 'BelowNormal'
    $priorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'FB25 E2 reverse copy' -AllowDuringPlay
    $token = '{0}_{1}' -f $PID, [datetime]::UtcNow.ToString('yyyyMMddHHmmssfff')
    $relativeRoot = '.godot/fb25_e2_reverse_' + $token
    $output = Join-Path $ProjectPath $relativeRoot
    New-Item -ItemType Directory -Force -Path $output | Out-Null
    $hostPath = Join-Path $ProjectPath 'scripts/effects/pandora_casket_open_fx_host.gd'
    $smokePath = Join-Path $ProjectPath 'tests/fb25_e2_casket_open_fx_smoke.gd'
    $before = @($hostPath, $smokePath | ForEach-Object { (Get-FileHash -LiteralPath $_ -Algorithm SHA256).Hash })
    $hostSource = [IO.File]::ReadAllText($hostPath)
    $smoke = [IO.File]::ReadAllText($smokePath)
    $utf8 = [Text.UTF8Encoding]::new($false)
    $clockAnchor = "`tvar t: float = float(state.timer_frames) / 60.0`n"
    if (-not $hostSource.Contains($clockAnchor)) { throw 'Clock counterproof anchor changed' }
    $ownClock = "`tvar t: float = (_own_clock + 1.0 / 60.0) if playing else float(state.timer_frames) / 60.0 # intentional RED: own clock ignores C timer jumps`n`t_own_clock = t`n"
    $varAnchor = "var _warm_ready := false`n"
    if (-not $hostSource.Contains($varAnchor)) { throw 'Variable counterproof anchor changed' }
    $clockHost = $hostSource.Replace($clockAnchor, $ownClock).Replace($varAnchor, ($varAnchor + "var _own_clock := 0.0`n"))
    $smokeAnchor = 'const HostScript := preload("res://scripts/effects/pandora_casket_open_fx_host.gd")'
    if (-not $smoke.Contains($smokeAnchor)) { throw 'Smoke counterproof anchor changed' }
    [IO.File]::WriteAllText((Join-Path $output 'clock_host.gd'), $clockHost, $utf8)
    $legSmoke = $smoke.Replace($smokeAnchor, ('const HostScript := preload("res://' + $relativeRoot + '/clock_host.gd")'))
    [IO.File]::WriteAllText((Join-Path $output 'clock_smoke.gd'), $legSmoke, $utf8)
    $logPath = Join-Path $output 'clock.log'
    $exitCode = 0
    try { & (Join-Path $PSScriptRoot 'run_smoke_tests.ps1') -ProjectPath $ProjectPath -Tests ('res://' + $relativeRoot + '/clock_smoke.gd') *> $logPath }
    catch { $exitCode = 1 }
    $content = [IO.File]::ReadAllText($logPath)
    $expected = 'skip jump: no residual transient'
    if ($exitCode -ne 1 -or -not $content.Contains($expected) -or -not $content.Contains('fb25_e2_casket_open_fx_smoke: FAILED')) {
        throw "Counterproof did not reach the expected assertion ($logPath)"
    }
    Write-Host "FB25_E2_REVERSE leg=clock WRAPPER_EXIT=$exitCode INTENTIONAL_RED=$expected LOG=$logPath"
    $after = @($hostPath, $smokePath | ForEach-Object { (Get-FileHash -LiteralPath $_ -Algorithm SHA256).Hash })
    if (Compare-Object $before $after) { throw 'Production sources changed during reverse copy' }
    Write-Host 'FB25 E2 reverse copy passed: 1 intentional RED; production hashes unchanged.'
} finally {
    Restore-GodotValidationPriority -Context $priorityContext
    [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass = $originalPriority
}
