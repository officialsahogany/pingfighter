param(
    [string]$GodotExe = "",
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path,
    [string[]]$Tests = @(),
    [ValidateRange(1, 86400)]
    [int]$PerTestTimeoutSec = 300
)

$ErrorActionPreference = "Stop"

. (Join-Path $PSScriptRoot "assert_no_interactive_godot_game.ps1")
$validationPriorityContext = $null
try {
$validationPriorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName "Godot smoke tests" -AllowDuringPlay

. (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
. (Join-Path $PSScriptRoot "godot_output_classifier.ps1")

function Get-SmokeTests {
    if ($Tests.Count -gt 0) {
        return $Tests
    }

    $testsDir = Join-Path $ProjectPath "tests"
    if (-not (Test-Path -LiteralPath $testsDir -PathType Container)) {
        throw "Godot tests directory not found: $testsDir"
    }

    return Get-ChildItem -LiteralPath $testsDir -Filter "*_smoke.gd" |
        Sort-Object Name |
        ForEach-Object { "res://tests/$($_.Name)" }
}

function Stop-SmokeProcessTree {
    param(
        [Parameter(Mandatory = $true)]
        [System.Diagnostics.Process]$Process
    )

    $previousErrorActionPreference = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        $Process.Refresh()
        if ($Process.HasExited) {
            return
        }
        $taskKill = Join-Path $env:SystemRoot "System32\taskkill.exe"
        & $taskKill /PID $Process.Id /T /F *> $null
        $Process.Refresh()
        if (-not $Process.HasExited) {
            Stop-Process -Id $Process.Id -Force -ErrorAction SilentlyContinue
        }
    }
    finally {
        $ErrorActionPreference = $previousErrorActionPreference
    }
}

function Invoke-GodotSmoke {
    param(
        [string]$GodotPath,
        [string]$SmokePath
    )

    Write-Host ""
    Write-Host "==> $SmokePath"
    $smokeLogDir = Join-Path $ProjectPath ".godot\codex_logs"
    New-Item -ItemType Directory -Force -Path $smokeLogDir | Out-Null
    $testSlug = ([System.IO.Path]::GetFileNameWithoutExtension($SmokePath)) -replace "[^A-Za-z0-9_.-]", "_"
    $runToken = "{0}_{1}_{2}" -f $testSlug, $PID, [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff")
    $smokeLogPath = Join-Path $smokeLogDir ("smoke_{0}.log" -f $runToken)
    $stdoutPath = Join-Path $smokeLogDir ("smoke_{0}.stdout.log" -f $runToken)
    $stderrPath = Join-Path $smokeLogDir ("smoke_{0}.stderr.log" -f $runToken)
    $helperStdoutPath = Join-Path $smokeLogDir ("smoke_{0}.helper.stdout.log" -f $runToken)
    $helperStderrPath = Join-Path $smokeLogDir ("smoke_{0}.helper.stderr.log" -f $runToken)
    $exitCodePath = Join-Path $smokeLogDir ("smoke_{0}.exit.txt" -f $runToken)
    $previousErrorActionPreference = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    $output = @()
    $exitCode = -1
    $timedOut = $false
    $process = $null
    $processStarted = $false
    try {
        $childRunner = Join-Path $PSScriptRoot "invoke_smoke_process.ps1"
        $powerShellExe = Join-Path $PSHOME "powershell.exe"
        # The child runner supplies Godot's --log-file from this unique path;
        # keeping process ownership there lets taskkill terminate its full tree.
        $arguments = @(
            "-NoProfile",
            "-ExecutionPolicy", "Bypass",
            "-File", "`"$childRunner`"",
            "-GodotPath", "`"$GodotPath`"",
            "-ProjectPath", "`"$ProjectPath`"",
            "-SmokeLogPath", "`"$smokeLogPath`"",
            "-SmokePath", "`"$SmokePath`"",
            "-StdoutPath", "`"$stdoutPath`"",
            "-StderrPath", "`"$stderrPath`"",
            "-ExitCodePath", "`"$exitCodePath`""
        )
        Assert-MeasurementLaneFree -OperationName "Godot smoke test launch"
        $process = Start-Process `
            -FilePath $powerShellExe `
            -ArgumentList $arguments `
            -NoNewWindow `
            -PassThru `
            -RedirectStandardOutput $helperStdoutPath `
            -RedirectStandardError $helperStderrPath `
            -ErrorAction Stop
        $processStarted = $true

        $timeoutMs = $PerTestTimeoutSec * 1000
        $timedOut = -not $process.WaitForExit($timeoutMs)
        if ($timedOut) {
            Stop-SmokeProcessTree -Process $process
        }
        $process.WaitForExit()
        if (-not $timedOut) {
            if (-not (Test-Path -LiteralPath $exitCodePath -PathType Leaf)) {
                throw "Smoke child did not report an exit code"
            }
            $exitCodeText = (Get-Content -LiteralPath $exitCodePath -Raw).Trim()
            if (-not [int]::TryParse($exitCodeText, [ref]$exitCode)) {
                throw "Smoke child reported an invalid exit code: $exitCodeText"
            }
        }

        if (Test-Path -LiteralPath $stdoutPath -PathType Leaf) {
            $output += @(Get-Content -LiteralPath $stdoutPath)
        }
        if (Test-Path -LiteralPath $stderrPath -PathType Leaf) {
            $output += @(Get-Content -LiteralPath $stderrPath)
        }
        if (Test-Path -LiteralPath $helperStdoutPath -PathType Leaf) {
            $output += @(Get-Content -LiteralPath $helperStdoutPath)
        }
        if (Test-Path -LiteralPath $helperStderrPath -PathType Leaf) {
            $output += @(Get-Content -LiteralPath $helperStderrPath)
        }
    }
    finally {
        $ErrorActionPreference = $previousErrorActionPreference
        if ($null -ne $process) {
            if ($processStarted) {
                Stop-SmokeProcessTree -Process $process
            }
            $process.Dispose()
        }
        foreach ($temporaryLogPath in @(
            $smokeLogPath,
            $stdoutPath,
            $stderrPath,
            $helperStdoutPath,
            $helperStderrPath,
            $exitCodePath
        )) {
            if (Test-Path -LiteralPath $temporaryLogPath -PathType Leaf) {
                Remove-Item -LiteralPath $temporaryLogPath -Force
            }
        }
        if ((Test-Path -LiteralPath $smokeLogDir -PathType Container) -and -not (Get-ChildItem -LiteralPath $smokeLogDir -Force)) {
            Remove-Item -LiteralPath $smokeLogDir -Force
        }
    }
    $output | ForEach-Object { Write-Host $_ }

    if ($timedOut) {
        throw "$SmokePath timed out after ${PerTestTimeoutSec}s"
    }

    $outputText = ($output | Out-String)
    $seriousErrorLines = @($output | Where-Object {
        $line = $_.ToString()
        Test-GodotSeriousErrorLine -Line $line
    })
    $testName = [System.IO.Path]::GetFileNameWithoutExtension($SmokePath)
    $hasOkMarker = $outputText -match [regex]::Escape("${testName}: ok")
    # Opt-in leak gate: a smoke containing the literal marker
    # "expect-zero-object-leaks" fails when Godot reports leaked ObjectDB
    # instances at exit (the warning is otherwise ignored, so leak
    # regressions would stay silently GREEN).
    $expectZeroLeaks = $false
    $smokeLocalPath = Join-Path $ProjectPath ($SmokePath -replace '^res://', '')
    if (Test-Path -LiteralPath $smokeLocalPath -PathType Leaf) {
        $expectZeroLeaks = (Get-Content -LiteralPath $smokeLocalPath -Raw) -match 'expect-zero-object-leaks'
    }

    if ($exitCode -ne 0) {
        throw "$SmokePath failed with exit code $exitCode"
    }
    if ($seriousErrorLines.Count -gt 0) {
        throw "$SmokePath emitted a Godot error despite exit code 0"
    }
    if (-not $hasOkMarker) {
        throw "$SmokePath did not print its ok marker"
    }
    if ($expectZeroLeaks -and ($outputText -match 'ObjectDB instances leaked')) {
        throw "$SmokePath leaked ObjectDB instances at exit (expect-zero-object-leaks gate)"
    }
}

$godotPath = Resolve-GodotConsolePath -GodotExe $GodotExe
$smokeTests = @(Get-SmokeTests)

Write-Host "Godot: $godotPath"
Write-Host "Project: $ProjectPath"
Write-Host "Smoke count: $($smokeTests.Count)"
Write-Host "Per-test timeout: ${PerTestTimeoutSec}s"

$passedCount = 0
$failures = [System.Collections.Generic.List[object]]::new()
foreach ($smokeTest in $smokeTests) {
    try {
        Invoke-GodotSmoke -GodotPath $godotPath -SmokePath $smokeTest
        $passedCount += 1
    }
    catch {
        $message = $_.Exception.Message
        $null = $failures.Add([pscustomobject]@{
            Path = $smokeTest
            Message = $message
        })
        Write-Host ""
        Write-Host "FAILED: $smokeTest"
        Write-Host "  $message"
    }
}

Write-Host ""
Write-Host ("Smoke summary: PASS={0} FAIL={1} TOTAL={2}" -f `
    $passedCount, $failures.Count, $smokeTests.Count)
if ($failures.Count -gt 0) {
    Write-Host "Failed smoke tests:"
    foreach ($failure in $failures) {
        Write-Host ("  - {0}: {1}" -f $failure.Path, $failure.Message)
    }
    throw ("Godot smoke suite failed: {0} of {1} tests failed" -f `
        $failures.Count, $smokeTests.Count)
}

Write-Host "All Godot smoke tests passed."
}
finally {
    Restore-GodotValidationPriority -Context $validationPriorityContext
}
