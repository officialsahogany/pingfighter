param(
    [string]$GodotExe = "",
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
)

$ErrorActionPreference = "Stop"

. (Join-Path $PSScriptRoot "assert_no_interactive_godot_game.ps1")
$validationPriorityContext = $null
try {
    $validationPriorityContext = Assert-NoInteractiveGodotGame `
        -ProjectPath $ProjectPath `
        -OperationName "Feedback14 upgrade-card UI Vulkan visual QA" `
        -AllowDuringPlay

    . (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
    . (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $qaPath = "res://tools/feedback14_upgrade_card_ui_visual_qa.gd"
    $logDir = Join-Path $ProjectPath ".godot\codex_logs"
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $logPath = Join-Path $logDir ("feedback14_upgrade_card_ui_visual_qa_{0}_{1}.log" -f `
        $PID, `
        [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff")
    )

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
    $seriousErrors = @($output | Where-Object {
        Test-GodotSeriousErrorLine -Line $_.ToString()
    })
    $captureCount = ([regex]::Matches(
        $outputText,
        "feedback14_upgrade_card_ui_capture:"
    )).Count
    $requiredMarkers = @(
        "feedback14_upgrade_card_ui_visual_qa: captures=10",
        "feedback14_upgrade_card_ui_visual_qa: production_drawer=true production_input=true",
        "feedback14_upgrade_card_ui_visual_qa: upgrade_states=off/show_all/hover/press/ignition/wreath/upgraded/max",
        "feedback14_upgrade_card_ui_visual_qa: node_cards=taiji_idle/fallen_hover_press canonical=2/2",
        "feedback14_upgrade_card_ui_visual_qa: focused_real_icon_prewarm=common_swiftness,megingjord,common_bulk_up,dash_acceleration",
        "feedback14_upgrade_card_ui_visual_qa: static_hud_captures=8 high_refresh_captures=2",
        "feedback14_upgrade_card_ui_visual_qa: renderer=mobile device=",
        "feedback14_upgrade_card_ui_visual_qa: output_dir=",
        "feedback14_upgrade_card_ui_visual_qa: ok"
    )
    $missingMarkers = @($requiredMarkers | Where-Object {
        -not $outputText.Contains($_)
    })
    $captureDir = Join-Path $ProjectPath ".godot\codex_captures\feedback14_upgrade_card_ui"
    $expectedCaptureNames = @(
        "01_default_off_static.png",
        "02_show_all_three_static.png",
        "03_confirm_hover_static.png",
        "04_confirm_press_high_refresh.png",
        "05_success_current_ignition_static.png",
        "06_success_current_wreath_high_refresh.png",
        "07_success_upgraded_burst_static.png",
        "08_max_rank_centered_end_static.png",
        "09_taiji_canonical_pair_idle_static.png",
        "10_fallen_monk_canonical_pair_hover_press_static.png"
    )
    $missingCaptures = @($expectedCaptureNames | Where-Object {
        -not (Test-Path -LiteralPath (Join-Path $captureDir $_))
    })
    if (
        $exitCode -ne 0 `
        -or $seriousErrors.Count -gt 0 `
        -or $captureCount -ne 10 `
        -or $missingMarkers.Count -gt 0 `
        -or $missingCaptures.Count -gt 0
    ) {
        Write-Host "Feedback14 visual QA log preserved for triage: $logPath"
        if ($exitCode -ne 0) { throw "$qaPath failed with exit code $exitCode" }
        if ($seriousErrors.Count -gt 0) {
            throw "$qaPath emitted a Godot error despite exit code 0"
        }
        if ($captureCount -ne 10) {
            throw "$qaPath emitted $captureCount capture markers; expected 10"
        }
        if ($missingCaptures.Count -gt 0) {
            throw "$qaPath did not create: $($missingCaptures -join ', ')"
        }
        throw "$qaPath did not emit all Feedback14 seal markers"
    }
    Remove-Item -LiteralPath $logPath -Force
    if (-not (Get-ChildItem -LiteralPath $logDir -Force)) {
        Remove-Item -LiteralPath $logDir -Force
    }
    Write-Host "Feedback14 upgrade-card UI Vulkan visual QA passed"
}
finally {
    Restore-GodotValidationPriority -Context $validationPriorityContext
}
