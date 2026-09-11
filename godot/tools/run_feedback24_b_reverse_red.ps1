param([string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path)
$ErrorActionPreference = 'Stop'
$previousReverse = $env:FEEDBACK24_B_REVERSE
$cases = @(
    @{Id='B1'; Test='feedback24_b_bugfix_smoke'; Marker='B1 same-frame HUD payload is +1'},
    @{Id='B2'; Test='feedback20_dg_campfire_ignition_gather_point_smoke'; Marker='42 percent of flame height'},
    @{Id='B3'; Test='feedback24_b_bugfix_smoke'; Marker='B3 WAV looping disabled'},
    @{Id='B4'; Test='feedback12_r5_soul_slot_state_contract_smoke'; Marker='B4 summoned guardian must publish duration fill'},
    @{Id='B5'; Test='feedback24_b_bugfix_smoke'; Marker='B5 active reward suppresses production retained mini draw count'}
)
try {
    foreach ($case in $cases) {
        $env:FEEDBACK24_B_REVERSE = $case.Id
        $logRoot = Join-Path $ProjectPath '.godot/codex_logs'
        New-Item -ItemType Directory -Force -Path $logRoot | Out-Null
        $log = Join-Path $logRoot ('fb24_reverse_{0}_{1}_{2}.log' -f $case.Id, $PID, [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff'))
        $priorError = $ErrorActionPreference
        $ErrorActionPreference = 'Continue'
        try {
            & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'run_smoke_tests.ps1') -ProjectPath $ProjectPath -Tests ('res://tests/{0}.gd' -f $case.Test) -PerTestTimeoutSec 90 *> $log
            $childExit = $LASTEXITCODE
        }
        finally { $ErrorActionPreference = $priorError }
        $body = Get-Content -LiteralPath $log -Raw
        if ($childExit -eq 0 -or -not $body.Contains($case.Marker) -or -not $body.Contains('Smoke summary: PASS=0 FAIL=1 TOTAL=1') -or $body.Contains('SCRIPT ERROR:')) {
            Write-Host $body
            throw ('{0} did not produce the intended contract RED; child exit={1}' -f $case.Id, $childExit)
        }
        Write-Host ('feedback24_reverse: {0} expected_RED child_exit={1} marker={2} log={3}' -f $case.Id, $childExit, $case.Marker, $log)
    }
    Write-Host 'feedback24_b_reverse_red: PASS=5 FAIL=0 expected_RED=5'
}
finally { $env:FEEDBACK24_B_REVERSE = $previousReverse }
# The last child smoke is an intended RED (exit 1); do not let it leak as this wrapper's exit code.
exit 0
