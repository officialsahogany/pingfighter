param([string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
$context = $null
$saved = $env:FB25_C_REVERSE_RUNTIME
try {
    $context = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'FB25 C skip gate reverse copy' -AllowDuringPlay
    $token = '{0}_{1}' -f $PID, [datetime]::UtcNow.ToString('yyyyMMddHHmmssfff')
    $relative = '.godot/fb25_c_reverse_' + $token
    $output = Join-Path $ProjectPath $relative
    New-Item -ItemType Directory -Force -Path $output | Out-Null
    $source = Join-Path $ProjectPath 'scripts/items/mythic_item_pandora_legacy_runtime.gd'
    $before = (Get-FileHash -LiteralPath $source).Hash
    $text = [IO.File]::ReadAllText($source)
    $pattern = '(?m)^\tif not state\.is_selectable\(\):\r?\n\t\tvar skipped: bool = state\.skip_intro\(\)\r?\n\t\t_queue_owner_redraw\(owner\)\r?\n\t\treturn skipped\r?\n'
    if ([regex]::Matches($text, $pattern).Count -ne 1) { throw 'Skip gate counterproof anchor changed' }
    $copy = [regex]::Replace($text, $pattern, '')
    [IO.File]::WriteAllText((Join-Path $output 'runtime.gd'), $copy, [Text.UTF8Encoding]::new($false))
    $env:FB25_C_REVERSE_RUNTIME = 'res://' + $relative + '/runtime.gd'
    $log = Join-Path $output 'reverse.log'
    $wrapperExit = 0
    try { & (Join-Path $PSScriptRoot 'run_smoke_tests.ps1') -ProjectPath $ProjectPath -Tests res://tests/fb25_c_forbidden_casket_smoke.gd *> $log }
    catch { $wrapperExit = 1 }
    $result = [IO.File]::ReadAllText($log)
    if ($wrapperExit -ne 1 -or -not $result.Contains('SKIP_GATE: t=0.5 confirm') -or -not $result.Contains('fb25_c_forbidden_casket_smoke: FAILED')) { throw "Reverse did not reach expected assertion: $log" }
    if ((Get-FileHash -LiteralPath $source).Hash -ne $before) { throw 'Production source changed during reverse test' }
    Write-Host "FB25_C_REVERSE WRAPPER_EXIT=$wrapperExit EXPECTED_RED=SKIP_GATE PRODUCTION_HASH_UNCHANGED=true LOG=$log"
    Write-Host 'FB25 C reverse copy passed.'
} finally {
    $env:FB25_C_REVERSE_RUNTIME = $saved
    Restore-GodotValidationPriority -Context $context
}
