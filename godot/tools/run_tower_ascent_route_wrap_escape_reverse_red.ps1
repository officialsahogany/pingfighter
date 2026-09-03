param(
    [string]$GodotExe = "",
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
)

$ErrorActionPreference = "Stop"
$fixtureEnvironmentName = "ROUTE_WRAP_ESCAPE_MUTATION"
$previousFixtureValue = [Environment]::GetEnvironmentVariable(
    $fixtureEnvironmentName,
    "Process"
)
try {
    foreach ($mutation in @("no_wrap", "zero_hit_radius")) {
        [Environment]::SetEnvironmentVariable(
            $fixtureEnvironmentName,
            $mutation,
            "Process"
        )
        $runner = Join-Path $PSScriptRoot "run_smoke_tests.ps1"
        $arguments = @(
            "-NoProfile",
            "-ExecutionPolicy", "Bypass",
            "-File", $runner,
            "-ProjectPath", $ProjectPath,
            "-Tests", "res://tests/tower_ascent_route_wrap_escape_smoke.gd",
            "-PerTestTimeoutSec", "300"
        )
        if (-not [string]::IsNullOrWhiteSpace($GodotExe)) {
            $arguments += @("-GodotExe", $GodotExe)
        }

        $previousErrorActionPreference = $ErrorActionPreference
        $ErrorActionPreference = "Continue"
        try {
            $output = & powershell @arguments 2>&1
            $exitCode = $LASTEXITCODE
        }
        finally {
            $ErrorActionPreference = $previousErrorActionPreference
        }
        $output | ForEach-Object { Write-Host $_ }
        $outputText = ($output | Out-String)
        if ($exitCode -eq 0) {
            throw "Route-wrap escape mutation unexpectedly stayed GREEN: $mutation"
        }
        if (
            $outputText -notmatch "route_wrap_escape: .*miss=[1-9][0-9]*.*mutation=$mutation" `
            -or -not $outputText.Contains("Smoke summary: PASS=0 FAIL=1 TOTAL=1")
        ) {
            throw "Route-wrap escape mutation did not RED through target-hit invariant: $mutation"
        }
        Write-Host "route_wrap_escape_reverse_red: expected_RED mutation=$mutation"
    }
    Write-Host "route_wrap_escape_reverse_red: ok"
}
finally {
    [Environment]::SetEnvironmentVariable(
        $fixtureEnvironmentName,
        $previousFixtureValue,
        "Process"
    )
}

# 두 변이 레그는 의도적으로 RED 라 자식 스모크의 $LASTEXITCODE 가 1로 남는다.
# 여기까지 왔다는 것은 두 레그가 모두 기대대로 RED 였다는 뜻이므로(아니면 위에서
# throw) 성공 종료코드를 명시한다. 이게 없으면 성공한 실행도 1로 보고된다.
exit 0
