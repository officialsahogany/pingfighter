param([string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
$originalPriority = [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass
$priorityContext = $null
try {
    [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass = 'BelowNormal'
    $priorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'FB25 B reverse copies' -AllowDuringPlay
    $token = '{0}_{1}' -f $PID, [datetime]::UtcNow.ToString('yyyyMMddHHmmssfff')
    $relativeRoot = '.godot/fb25_b_reverse_' + $token
    $output = Join-Path $ProjectPath $relativeRoot
    New-Item -ItemType Directory -Force -Path $output | Out-Null
    $tuningPath = Join-Path $ProjectPath 'scripts/tower_ascent/tower_ascent_tuning.gd'
    $projectionPath = Join-Path $ProjectPath 'scripts/hud/ember_run_hud_projection.gd'
    $smokePath = Join-Path $ProjectPath 'tests/fb25_b_floor_ember_charge_smoke.gd'
    $before = @($tuningPath, $projectionPath, $smokePath | ForEach-Object { (Get-FileHash -LiteralPath $_ -Algorithm SHA256).Hash })
    $tuning = [IO.File]::ReadAllText($tuningPath)
    $formula = 'return clampi(EMBER_FLOOR_GRANT_BASE + fights, EMBER_FLOOR_GRANT_MIN, EMBER_FLOOR_GRANT_MAX)'
    if (-not $tuning.Contains($formula)) { throw 'Formula counterproof anchor changed' }
    $tuning = $tuning.Replace($formula, 'return 2 # intentional RED: previous fixed amount')
    $projection = [IO.File]::ReadAllText($projectionPath)
    $release = 'display_hold.player_current_override = -1'
    if (-not $projection.Contains($release)) { throw 'Release counterproof anchor changed' }
    $projection = $projection.Replace($release, 'pass # intentional RED: leave the display hold armed')
    $smoke = [IO.File]::ReadAllText($smokePath)
    $utf8 = [Text.UTF8Encoding]::new($false)
    [IO.File]::WriteAllText((Join-Path $output 'tuning.gd'), $tuning, $utf8)
    [IO.File]::WriteAllText((Join-Path $output 'projection.gd'), $projection, $utf8)
    $formulaSmoke = $smoke.Replace('res://scripts/tower_ascent/tower_ascent_tuning.gd', ('res://' + $relativeRoot + '/tuning.gd'))
    $fixtureAnchor = 'var fixture := Fixture.new()'
    if (-not $smoke.Contains($fixtureAnchor)) { throw 'Fixture counterproof anchor changed' }
    $holdSmoke = $smoke.Replace($fixtureAnchor, ($fixtureAnchor + "`n`t" + 'fixture.base.registry.entries["ember_run_hud_projection"] = load("res://' + $relativeRoot + '/projection.gd").new()'))
    [IO.File]::WriteAllText((Join-Path $output 'formula_smoke.gd'), $formulaSmoke, $utf8)
    [IO.File]::WriteAllText((Join-Path $output 'hold_smoke.gd'), $holdSmoke, $utf8)
    foreach ($leg in @('formula', 'hold')) {
        $logPath = Join-Path $output ($leg + '.log')
        $exitCode = 0
        try { & (Join-Path $PSScriptRoot 'run_smoke_tests.ps1') -ProjectPath $ProjectPath -Tests ('res://' + $relativeRoot + '/' + $leg + '_smoke.gd') *> $logPath }
        catch { $exitCode = 1 }
        $content = [IO.File]::ReadAllText($logPath)
        $expected = if ($leg -eq 'formula') { 'amount 2 -> 3' } else { 'phase exit clears display override without a HUD query' }
        if ($exitCode -ne 1 -or -not $content.Contains($expected) -or -not $content.Contains('fb25_b_floor_ember_charge_smoke: FAILED')) {
            throw "Counterproof did not reach the expected assertion: $leg ($logPath)"
        }
        Write-Host "FB25_B_REVERSE leg=$leg WRAPPER_EXIT=$exitCode INTENTIONAL_RED=$expected LOG=$logPath"
    }
    $after = @($tuningPath, $projectionPath, $smokePath | ForEach-Object { (Get-FileHash -LiteralPath $_ -Algorithm SHA256).Hash })
    if (Compare-Object $before $after) { throw 'Production sources changed during reverse copies' }
    Write-Host 'FB25 B reverse copies passed: 2 intentional REDs; production hashes unchanged.'
} finally {
    Restore-GodotValidationPriority -Context $priorityContext
    [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass = $originalPriority
}
