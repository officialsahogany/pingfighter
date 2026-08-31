param(
    [string]$GodotExe = "",
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path,
    [ValidatePattern('^[A-Za-z0-9._-]+$')]
    [string]$CaptureVariant = "after_candidate"
)

$ErrorActionPreference = "Stop"

. (Join-Path $PSScriptRoot "assert_no_interactive_godot_game.ps1")
$validationPriorityContext = $null
try {
    $validationPriorityContext = Assert-NoInteractiveGodotGame `
        -ProjectPath $ProjectPath `
        -OperationName "Feedback15 card and fusion UI Vulkan visual QA" `
        -AllowDuringPlay

    . (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
    . (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $qaPath = "res://tools/feedback15_card_fusion_ui_visual_qa.gd"
    $logDir = Join-Path $ProjectPath ".godot\codex_logs"
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $logPath = Join-Path $logDir (
        "feedback15_card_fusion_ui_visual_qa_{0}_{1}.log" -f `
            $PID,
            [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff")
    )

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
            -- "--capture-variant=$CaptureVariant" 2>&1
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
    $captureCount = ([regex]::Matches(
        $outputText,
        "feedback15_card_fusion_ui_capture:"
    )).Count
    $requiredMarkers = @(
        "feedback15_card_fusion_ui_visual_qa: captures=10",
        "feedback15_card_fusion_ui_visual_qa: sections=k1:2 k23:5 k4:1 k5k6:1 k6:1",
        "feedback15_card_fusion_ui_visual_qa: production_routes=reward_victory_input+drawer taiji_modal_state+fullscreen_drawer fusion_runtime_input+outer_overlay",
        "feedback15_card_fusion_ui_visual_qa: static_hud_captures=10 fps=48",
        "feedback15_card_fusion_ui_visual_qa: k6_tooltips=5 reveal=enlightenment internal_keys=preserved",
        "feedback17_aa_visual_seal: aa1_cards=4 aa2_center_error_le=2 polarity=removed aa3_corner_delta=0 internal_brightness=positive aa4_stack_gaps_ge=8",
        "feedback15_card_fusion_ui_visual_qa: renderer=mobile device=",
        "feedback15_card_fusion_ui_visual_qa: output_dir=",
        "feedback15_card_fusion_ui_visual_qa: ok"
    )
    $missingMarkers = @($requiredMarkers | Where-Object {
        -not $outputText.Contains($_)
    })
    $captureDir = Join-Path $ProjectPath (
        ".godot\codex_captures\feedback15_card_fusion_ui\{0}" -f $CaptureVariant
    )
    $expectedCaptureNames = @(
        "01_k1_reward_pick_idle_static.png",
        "02_k1_reward_pick_flight_actual_ledger_static.png",
        "03_k23_taiji_idle_labels_static.png",
        "04_k2_taiji_source_card_hover_static.png",
        "05_k2_taiji_target_card_press_static.png",
        "06_k2_taiji_yes_button_hover_static.png",
        "07_k2_taiji_no_button_press_static.png",
        "08_k4_fusion_materials_hover_selected_static.png",
        "09_k5_k6_fusion_confirm_clean_grade_labels_static.png",
        "10_k6_result_tooltips_contact_sheet_static.png"
    )
    $missingCaptures = @($expectedCaptureNames | Where-Object {
        -not (Test-Path -LiteralPath (Join-Path $captureDir $_))
    })
    $actualCaptureCount = @(
        Get-ChildItem -LiteralPath $captureDir -Filter "*.png" -File -ErrorAction SilentlyContinue
    ).Count

    if (
        $exitCode -ne 0 `
        -or $seriousErrors.Count -gt 0 `
        -or $captureCount -ne 10 `
        -or $missingMarkers.Count -gt 0 `
        -or $missingCaptures.Count -gt 0 `
        -or $actualCaptureCount -ne 10
    ) {
        Write-Host "Feedback15 visual QA log preserved for triage: $logPath"
        if ($exitCode -ne 0) {
            throw "$qaPath failed with exit code $exitCode"
        }
        if ($seriousErrors.Count -gt 0) {
            throw "$qaPath emitted a Godot error despite exit code 0"
        }
        if ($captureCount -ne 10) {
            throw "$qaPath emitted $captureCount capture markers; expected 10"
        }
        if ($missingCaptures.Count -gt 0) {
            throw "$qaPath did not create: $($missingCaptures -join ', ')"
        }
        if ($actualCaptureCount -ne 10) {
            throw "$captureDir contains $actualCaptureCount PNG files; expected exactly 10"
        }
        throw "$qaPath did not emit all Feedback15 production-route seal markers"
    }

    Remove-Item -LiteralPath $logPath -Force
    if (-not (Get-ChildItem -LiteralPath $logDir -Force)) {
        Remove-Item -LiteralPath $logDir -Force
    }
    Write-Host "Feedback15 card and fusion UI Vulkan visual QA passed."
}
finally {
    Restore-GodotValidationPriority -Context $validationPriorityContext
}
