param(
    [string]$GodotExe = "",
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
)

$ErrorActionPreference = "Stop"

. (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")

$godotPath = Resolve-GodotConsolePath -GodotExe $GodotExe
$runnerPath = Join-Path $PSScriptRoot "run_smoke_tests.ps1"
$warningFixture = "res://tests/fixtures/runner_warning_backtrace_fixture.gd"
$benignTextFixture = "res://tests/fixtures/runner_benign_diagnostic_text_fixture.gd"
$errorFixture = "res://tests/fixtures/runner_error_backtrace_fixture.gd"
$scriptErrorFixture = "res://tests/fixtures/runner_script_error_line_fixture.gd"
$fatalFixture = "res://tests/fixtures/runner_fatal_line_fixture.gd"
$certificateSubstringFixture = "res://tests/fixtures/runner_certificate_substring_error_fixture.gd"
$exactCertificateFixture = "res://tests/fixtures/runner_exact_certificate_error_fixture.gd"
$timeoutFixture = "res://tests/fixtures/runner_timeout_fixture.gd"
$exitFailureFixture = "res://tests/fixtures/runner_exit_failure_fixture.gd"

function Assert-RejectedBySmokeRunner {
    param(
        [string]$Fixture,
        [string]$Label
    )

    $captured = [System.Collections.Generic.List[string]]::new()
    $failure = ""
    try {
        & $runnerPath -GodotExe $godotPath -ProjectPath $ProjectPath -Tests @($Fixture) 6>&1 |
            ForEach-Object { $captured.Add($_.ToString()) }
    }
    catch {
        $failure = $_.Exception.Message
    }

    $capturedText = $captured -join "`n"
    if ($failure -notmatch "Godot smoke suite failed: 1 of 1 tests failed" -or
        $capturedText -notmatch "emitted a Godot error despite exit code 0") {
        throw "Smoke runner failed to reject the $Label fixture"
    }
}

function Assert-SmokeRunnerContinuesAfterFailure {
    $captured = [System.Collections.Generic.List[string]]::new()
    $failure = ""
    try {
        & $runnerPath `
            -GodotExe $godotPath `
            -ProjectPath $ProjectPath `
            -Tests @($errorFixture, $benignTextFixture) 6>&1 |
            ForEach-Object { $captured.Add($_.ToString()) }
    }
    catch {
        $failure = $_.Exception.Message
    }

    $capturedText = $captured -join "`n"
    if ($capturedText -notmatch "runner_benign_diagnostic_text_fixture: ok") {
        throw "Smoke runner stopped after the first failing fixture"
    }
    if ($capturedText -notmatch "Smoke summary: PASS=1 FAIL=1 TOTAL=2") {
        throw "Smoke runner did not print the expected aggregate summary"
    }
    if ($failure -notmatch "Godot smoke suite failed: 1 of 2 tests failed") {
        throw "Smoke runner did not return the expected aggregate failure"
    }
}

function Assert-SmokeRunnerTimesOutHungFixture {
    $captured = [System.Collections.Generic.List[string]]::new()
    $failure = ""
    $stopwatch = [System.Diagnostics.Stopwatch]::StartNew()
    try {
        & $runnerPath `
            -GodotExe $godotPath `
            -ProjectPath $ProjectPath `
            -Tests @($timeoutFixture) `
            -PerTestTimeoutSec 5 6>&1 |
            ForEach-Object { $captured.Add($_.ToString()) }
    }
    catch {
        $failure = $_.Exception.Message
    }
    finally {
        $stopwatch.Stop()
    }

    $capturedText = $captured -join "`n"
    $expectedTimeout = "$timeoutFixture timed out after 5s"
    if ($capturedText -notmatch [regex]::Escape("==> $timeoutFixture") -or
        $capturedText -notmatch [regex]::Escape("FAILED: $timeoutFixture") -or
        $capturedText -notmatch [regex]::Escape($expectedTimeout) -or
        $capturedText -notmatch "Smoke summary: PASS=0 FAIL=1 TOTAL=1" -or
        $failure -notmatch "Godot smoke suite failed: 1 of 1 tests failed") {
        throw "Smoke runner failed to classify the hung fixture as a timeout"
    }
    if ($stopwatch.Elapsed.TotalSeconds -gt 30) {
        throw "Smoke runner timeout fixture exceeded the 30s verifier budget"
    }
}

function Assert-SmokeRunnerPreservesExitCode {
    $captured = [System.Collections.Generic.List[string]]::new()
    $failure = ""
    try {
        & $runnerPath `
            -GodotExe $godotPath `
            -ProjectPath $ProjectPath `
            -Tests @($exitFailureFixture) 6>&1 |
            ForEach-Object { $captured.Add($_.ToString()) }
    }
    catch {
        $failure = $_.Exception.Message
    }

    $capturedText = $captured -join "`n"
    if ($capturedText -notmatch [regex]::Escape("$exitFailureFixture failed with exit code 7") -or
        $failure -notmatch "Godot smoke suite failed: 1 of 1 tests failed") {
        throw "Smoke runner failed to preserve the Godot child exit code"
    }
}

# A warning includes a GDScript backtrace in Godot 4.6. That backtrace must not
# turn an otherwise successful smoke into a false failure.
& $runnerPath -GodotExe $godotPath -ProjectPath $ProjectPath -Tests @($warningFixture)

# Diagnostic words in ordinary test output are not engine severity markers.
& $runnerPath -GodotExe $godotPath -ProjectPath $ProjectPath -Tests @($benignTextFixture)

# Godot can emit this exact environment diagnostic on otherwise healthy runs.
# Only the exact line is accepted; certificate superstrings remain RED below.
& $runnerPath -GodotExe $godotPath -ProjectPath $ProjectPath -Tests @($exactCertificateFixture)

# Each real line-start severity must remain RED even when the fixture prints its
# ok marker and exits with code 0. These reverse legs prevent the classifier fix
# from becoming a blanket suppression or narrowing to ERROR: alone.
Assert-RejectedBySmokeRunner -Fixture $errorFixture -Label "error-backtrace"
Assert-RejectedBySmokeRunner -Fixture $scriptErrorFixture -Label "SCRIPT ERROR"
Assert-RejectedBySmokeRunner -Fixture $fatalFixture -Label "FATAL"
Assert-RejectedBySmokeRunner -Fixture $certificateSubstringFixture -Label "certificate-substring ERROR"
Assert-SmokeRunnerContinuesAfterFailure
Assert-SmokeRunnerTimesOutHungFixture
Assert-SmokeRunnerPreservesExitCode

Write-Host "smoke runner classifier: ok"
