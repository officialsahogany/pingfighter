param([string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path)
# FB25 E1 reverse legs: copies of the flight host with (1) the arrival gate removed
# and (2) the model-boundary teardown removed must turn the E1 smoke RED. Production
# sources are hashed before/after; only ignored copies under .godot are written.
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
$originalPriority = [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass
$priorityContext = $null
try {
    [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass = 'BelowNormal'
    $priorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'FB25 E1 reverse copies' -AllowDuringPlay
    $token = '{0}_{1}' -f $PID, [datetime]::UtcNow.ToString('yyyyMMddHHmmssfff')
    $relativeRoot = '.godot/fb25_e1_reverse_' + $token
    $output = Join-Path $ProjectPath $relativeRoot
    New-Item -ItemType Directory -Force -Path $output | Out-Null
    $hostPath = Join-Path $ProjectPath 'scripts/tower_ascent/tower_floor_ember_charge_fx_host.gd'
    $smokePath = Join-Path $ProjectPath 'tests/fb25_e1_floor_ember_charge_fx_smoke.gd'
    $before = @($hostPath, $smokePath | ForEach-Object { (Get-FileHash -LiteralPath $_ -Algorithm SHA256).Hash })
    $hostSource = [IO.File]::ReadAllText($hostPath)
    $smoke = [IO.File]::ReadAllText($smokePath)
    $utf8 = [Text.UTF8Encoding]::new($false)
    $arrivalAnchor = 'flame.visible = not skipped and not landed and elapsed >= depart'
    if (-not $hostSource.Contains($arrivalAnchor)) { throw 'Arrival counterproof anchor changed' }
    $arrivalHost = $hostSource.Replace($arrivalAnchor, 'flame.visible = not skipped and elapsed >= depart # intentional RED: arrival never retires the flight')
    $boundaryAnchor = "`tif next_count <= 0 or (not active and not playing):`n`t`tif playing:`n`t`t`ttear_down()`n`t`treturn"
    if (-not $hostSource.Contains($boundaryAnchor)) { throw 'Boundary counterproof anchor changed' }
    $boundaryHost = $hostSource.Replace($boundaryAnchor, "`tif next_count <= 0 or (not active and not playing):`n`t`treturn # intentional RED: model boundary leaves the flight live")
    $smokeAnchor = 'const HostScript := preload("res://scripts/tower_ascent/tower_floor_ember_charge_fx_host.gd")'
    if (-not $smoke.Contains($smokeAnchor)) { throw 'Smoke counterproof anchor changed' }
    [IO.File]::WriteAllText((Join-Path $output 'arrival_host.gd'), $arrivalHost, $utf8)
    [IO.File]::WriteAllText((Join-Path $output 'boundary_host.gd'), $boundaryHost, $utf8)
    foreach ($leg in @('arrival', 'boundary')) {
        $legSmoke = $smoke.Replace($smokeAnchor, ('const HostScript := preload("res://' + $relativeRoot + '/' + $leg + '_host.gd")'))
        [IO.File]::WriteAllText((Join-Path $output ($leg + '_smoke.gd')), $legSmoke, $utf8)
        $logPath = Join-Path $output ($leg + '.log')
        $exitCode = 0
        try { & (Join-Path $PSScriptRoot 'run_smoke_tests.ps1') -ProjectPath $ProjectPath -Tests ('res://' + $relativeRoot + '/' + $leg + '_smoke.gd') *> $logPath }
        catch { $exitCode = 1 }
        $content = [IO.File]::ReadAllText($logPath)
        $expected = if ($leg -eq 'arrival') { 'flights at t=' } else { 'map boundary clear leaves 0 active children' }
        if ($exitCode -ne 1 -or -not $content.Contains($expected) -or -not $content.Contains('fb25_e1_floor_ember_charge_fx_smoke: FAILED')) {
            throw "Counterproof did not reach the expected assertion: $leg ($logPath)"
        }
        Write-Host "FB25_E1_REVERSE leg=$leg WRAPPER_EXIT=$exitCode INTENTIONAL_RED=$expected LOG=$logPath"
    }
    $after = @($hostPath, $smokePath | ForEach-Object { (Get-FileHash -LiteralPath $_ -Algorithm SHA256).Hash })
    if (Compare-Object $before $after) { throw 'Production sources changed during reverse copies' }
    Write-Host 'FB25 E1 reverse copies passed: 2 intentional REDs; production hashes unchanged.'
} finally {
    Restore-GodotValidationPriority -Context $priorityContext
    [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass = $originalPriority
}
