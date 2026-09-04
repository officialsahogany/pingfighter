param(
    [string]$GodotExe = "",
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
)

$ErrorActionPreference = "Stop"
$previousAppData = $env:APPDATA
$previousCaptureDir = $env:FEEDBACK22_EC5_CAPTURE_DIR
$runToken = "{0}_{1}" -f $PID, [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff")
$qaAppDataRoot = Join-Path $ProjectPath (".godot\codex_userdata\feedback22_ec5_guardian_hatch_{0}" -f $runToken)
$outputDir = "D:\tmp\bosspong_feedback22_ec5_guardian_hatch_qa_$runToken"

. (Join-Path $PSScriptRoot "assert_no_interactive_godot_game.ps1")
$validationPriorityContext = $null
try {
    $validationPriorityContext = Assert-NoInteractiveGodotGame `
        -ProjectPath $ProjectPath `
        -OperationName "Feedback22 EC5 Guardian hatch chrome Vulkan visual QA" `
        -AllowDuringPlay

    . (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
    . (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    New-Item -ItemType Directory -Force -Path $qaAppDataRoot | Out-Null
    New-Item -ItemType Directory -Force -Path $outputDir | Out-Null
    $env:APPDATA = $qaAppDataRoot
    $env:FEEDBACK22_EC5_CAPTURE_DIR = $outputDir
    $qaPath = "res://tools/feedback22_ec5_guardian_hatch_chrome_visual_qa.gd"
    $logDir = Join-Path $ProjectPath ".godot\codex_logs"
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $logPath = Join-Path $logDir ("feedback22_ec5_guardian_hatch_chrome_visual_qa_{0}.log" -f $runToken)

    $previousErrorActionPreference = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        $output = & $godot `
            --path $ProjectPath `
            --windowed `
            --resolution 760x750 `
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
    $seriousErrors = @($output | Where-Object {
        Test-GodotSeriousErrorLine -Line $_.ToString()
    })
    $captureNames = @(
        "guardian_hatch_chrome_normal_760x750.png",
        "guardian_hatch_chrome_long_760x750.png",
        "guardian_hatch_chrome_fallback_760x750.png",
        "guardian_hatch_chrome_row_luminance.tsv"
    )
    $missingCaptures = @($captureNames | Where-Object {
        -not (Test-Path -LiteralPath (Join-Path $outputDir $_) -PathType Leaf)
    })
    if (
        $exitCode -ne 0 `
        -or $seriousErrors.Count -gt 0 `
        -or $missingCaptures.Count -gt 0 `
        -or -not $outputText.Contains("normal=") `
        -or -not $outputText.Contains("long=") `
        -or -not $outputText.Contains("fallback=") `
        -or -not $outputText.Contains("route=approved_texture") `
        -or -not $outputText.Contains("route=procedural_fallback") `
        -or -not $outputText.Contains("maribo_glyph_metric=") `
        -or -not $outputText.Contains("[Feedback22EC5Luminance] profile=") `
        -or -not $outputText.Contains("renderer=mobile") `
        -or -not $outputText.Contains("feedback22_ec5_guardian_hatch_chrome_visual_qa: ok")
    ) {
        Write-Host "Feedback22 EC5 visual QA log preserved for triage: $logPath"
        if ($exitCode -ne 0) { throw "$qaPath failed with exit code $exitCode" }
        if ($seriousErrors.Count -gt 0) { throw "$qaPath emitted a Godot error despite exit code 0" }
        if ($missingCaptures.Count -gt 0) { throw "missing captures: $($missingCaptures -join ', ')" }
        throw "$qaPath did not emit the required production/fallback terminal markers"
    }
    Remove-Item -LiteralPath $logPath -Force
    if (-not (Get-ChildItem -LiteralPath $logDir -Force)) {
        Remove-Item -LiteralPath $logDir -Force
    }
    Write-Host "Feedback22 EC5 Guardian hatch chrome Vulkan visual QA passed: $outputDir"
}
finally {
    $env:APPDATA = $previousAppData
    $env:FEEDBACK22_EC5_CAPTURE_DIR = $previousCaptureDir
    Restore-GodotValidationPriority -Context $validationPriorityContext
}
