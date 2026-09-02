param(
    [string]$GodotExe = "",
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
)

$ErrorActionPreference = "Stop"
$fixtureEnvironmentName = "FEEDBACK20_DG_USE_OFFSET_RENDERER_COPY"
$previousFixtureValue = [Environment]::GetEnvironmentVariable(
    $fixtureEnvironmentName,
    "Process"
)
try {
    [Environment]::SetEnvironmentVariable(
        $fixtureEnvironmentName,
        "1",
        "Process"
    )
    $runner = Join-Path $PSScriptRoot "run_smoke_tests.ps1"
    $arguments = @(
        "-NoProfile",
        "-ExecutionPolicy", "Bypass",
        "-File", $runner,
        "-ProjectPath", $ProjectPath,
        "-Tests", "res://tests/feedback20_dg_campfire_ignition_gather_point_smoke.gd"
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
        throw "Feedback20 DG +24px offset renderer copy unexpectedly stayed GREEN"
    }
    if (
        -not $outputText.Contains("distance=24.000px") `
        -or -not $outputText.Contains("Smoke summary: PASS=0 FAIL=1 TOTAL=1")
    ) {
        throw "Feedback20 DG reverse RED did not fail through the <=2px production seal"
    }
    Write-Host "feedback20_dg_campfire_ignition_reverse_red: expected_RED offset=+24px observed_distance=24.000px"
    Write-Host "feedback20_dg_campfire_ignition_reverse_red: ok"
}
finally {
    [Environment]::SetEnvironmentVariable(
        $fixtureEnvironmentName,
        $previousFixtureValue,
        "Process"
    )
}
