param(
    [string]$GodotExe = "",
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path,
    [string]$OutputDir = "",
    [string]$BaselineDir = ""
)

$ErrorActionPreference = "Stop"

. (Join-Path $PSScriptRoot "assert_no_interactive_godot_game.ps1")
$validationPriorityContext = $null
try {
    $validationPriorityContext = Assert-NoInteractiveGodotGame `
        -ProjectPath $ProjectPath `
        -OperationName "Feedback16 T3 owned Mugong activation Vulkan visual QA" `
        -AllowDuringPlay

    . (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
    . (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $qaPath = "res://tools/feedback16_t3_perk_hud_activation_visual_qa.gd"
    $logDir = Join-Path $ProjectPath ".godot\codex_logs"
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $logPath = Join-Path $logDir (
        "feedback16_t3_perk_hud_activation_visual_qa_{0}_{1}.log" -f `
            $PID,
            [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff")
    )
    if ([string]::IsNullOrWhiteSpace($OutputDir)) {
        $OutputDir = Join-Path $ProjectPath ".godot\codex_artifacts\feedback16_t3_perk_hud_activation"
    }
    $captureNames = @(
        "feedback16_t3_idle_2020x1246.png",
        "feedback16_t3_activation_2020x1246.png",
        "feedback16_t3_static_lod_activation_2020x1246.png",
        "feedback20_de_activation_acquisition_2020x1246.png",
        "feedback20_de_activation_mythic_2020x1246.png",
        "feedback20_de_three_family_peak_strip.png",
        "feedback22_ca_tier_de1_reference_2020x1246.png",
        "feedback22_ca_tier_soft_2020x1246.png",
        "feedback22_ca_tier_medium_2020x1246.png",
        "feedback22_ca_tier_strong_2020x1246.png",
        "feedback22_ca_tier_comparison_strip.png"
    )
    $expectedCaptureCount = 11
    if (-not [string]::IsNullOrWhiteSpace($BaselineDir)) {
        $captureNames += "feedback20_de_before_after_peak_comparison.png"
        $expectedCaptureCount = 12
    }

    $previousErrorActionPreference = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        $output = & $godot `
            --path $ProjectPath `
            --windowed `
            --resolution 2020x1246 `
            --rendering-method mobile `
            --rendering-driver vulkan `
            --log-file $logPath `
            -s $qaPath `
            -- `
            "--output-dir=$OutputDir" `
            "--baseline-dir=$BaselineDir" 2>&1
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
    $missingCaptures = @($captureNames | Where-Object {
        -not (Test-Path -LiteralPath (Join-Path $OutputDir $_) -PathType Leaf)
    })
    if (
        $exitCode -ne 0 `
        -or $seriousErrors.Count -gt 0 `
        -or -not $outputText.Contains("feedback16_t3_perk_hud_activation_visual_qa: captures=$expectedCaptureCount") `
        -or -not $outputText.Contains("feedback16_t3_perk_hud_activation_visual_qa: ok") `
        -or $missingCaptures.Count -gt 0
    ) {
        Write-Host "Feedback16 T3 visual QA log preserved for triage: $logPath"
        if ($exitCode -ne 0) { throw "$qaPath failed with exit code $exitCode" }
        if ($seriousErrors.Count -gt 0) { throw "$qaPath emitted a Godot error despite exit code 0" }
        if ($missingCaptures.Count -gt 0) {
            throw "$qaPath did not produce captures: $($missingCaptures -join ', ')"
        }
        throw "$qaPath did not emit its terminal markers"
    }
    Remove-Item -LiteralPath $logPath -Force
    if (-not (Get-ChildItem -LiteralPath $logDir -Force)) {
        Remove-Item -LiteralPath $logDir -Force
    }
    Write-Host "Feedback16 T3 owned Mugong activation Vulkan visual QA passed: $OutputDir"
}
finally {
    Restore-GodotValidationPriority -Context $validationPriorityContext
}
