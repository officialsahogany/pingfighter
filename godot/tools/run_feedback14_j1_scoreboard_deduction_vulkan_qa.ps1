param(
    [string]$GodotExe = "",
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
)

$ErrorActionPreference = "Stop"

. (Join-Path $PSScriptRoot "assert_no_interactive_godot_game.ps1")
$validationPriorityContext = $null
$previousCaptureRunId = $env:FEEDBACK14_J1_CAPTURE_RUN_ID
try {
    $validationPriorityContext = Assert-NoInteractiveGodotGame `
        -ProjectPath $ProjectPath `
        -OperationName "Feedback14 J1 scoreboard-deduction Vulkan visual QA" `
        -AllowDuringPlay

    . (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
    . (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $qaPath = "res://tools/feedback14_j1_scoreboard_deduction_visual_qa.gd"
    $runId = "{0}_{1}" -f $PID, [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff")
    $env:FEEDBACK14_J1_CAPTURE_RUN_ID = $runId
    $captureDir = Join-Path $ProjectPath ".godot\codex_captures\feedback14_j1_scoreboard_deduction\$runId"
    $logDir = Join-Path $ProjectPath ".godot\codex_logs"
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $logPath = Join-Path $logDir ("feedback14_j1_scoreboard_deduction_visual_qa_{0}.log" -f $runId)

    $previousErrorActionPreference = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        $output = & $godot `
            --path $ProjectPath `
            --windowed `
            --rendering-method mobile `
            --rendering-driver vulkan `
            --log-file $logPath `
            -s $qaPath 2>&1
        $exitCode = $LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = $previousErrorActionPreference
    }

    $output | ForEach-Object { Write-Host $_ }
    $outputText = ($output | Out-String)
    $seriousErrors = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    $captureFiles = @()
    if (Test-Path -LiteralPath $captureDir -PathType Container) {
        $captureFiles = @(Get-ChildItem -LiteralPath $captureDir -Filter "*.png" -File)
    }
    $hasPassSummary = $outputText.Contains("feedback14_j1_scoreboard_deduction_visual_qa: PASS=")
    $hasOk = $outputText.Contains("feedback14_j1_scoreboard_deduction_visual_qa: ok")
    if (
        $exitCode -ne 0 `
        -or $seriousErrors.Count -gt 0 `
        -or -not $hasPassSummary `
        -or -not $hasOk `
        -or $captureFiles.Count -lt 21
    ) {
        Write-Host "Feedback14 J1 visual QA log preserved for triage: $logPath"
        Write-Host "Feedback14 J1 capture directory preserved for triage: $captureDir"
        if ($exitCode -ne 0) { throw "$qaPath failed with exit code $exitCode" }
        if ($seriousErrors.Count -gt 0) { throw "$qaPath emitted a Godot error despite exit code 0" }
        if (-not $hasPassSummary) { throw "$qaPath did not emit its PASS summary" }
        if (-not $hasOk) { throw "$qaPath did not emit its terminal ok marker" }
        throw "$qaPath produced $($captureFiles.Count) PNGs; expected at least 21"
    }
    Remove-Item -LiteralPath $logPath -Force
    if (-not (Get-ChildItem -LiteralPath $logDir -Force)) {
        Remove-Item -LiteralPath $logDir -Force
    }
    Write-Host "Feedback14 J1 scoreboard-deduction Vulkan visual QA passed"
    Write-Host "Feedback14 J1 captures: $captureDir"
}
finally {
    if ($null -eq $previousCaptureRunId) {
        Remove-Item Env:FEEDBACK14_J1_CAPTURE_RUN_ID -ErrorAction SilentlyContinue
    }
    else {
        $env:FEEDBACK14_J1_CAPTURE_RUN_ID = $previousCaptureRunId
    }
    Restore-GodotValidationPriority -Context $validationPriorityContext
}
