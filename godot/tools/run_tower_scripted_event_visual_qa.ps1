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
        -OperationName "Tower scripted-event Vulkan visual QA" `
        -AllowDuringPlay

    . (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
    . (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $qaPath = "res://tools/tower_scripted_event_visual_qa.gd"
    $logDir = Join-Path $ProjectPath ".godot\codex_logs"
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $runToken = "{0}_{1}" -f $PID, [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff")
    $logPath = Join-Path $logDir ("tower_scripted_event_visual_qa_{0}.log" -f $runToken)

    $previousErrorActionPreference = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        $output = & $godot `
            --path $ProjectPath `
            --windowed `
            --rendering-method mobile `
            --rendering-driver vulkan `
            --resolution 760x750 `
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
    $routeMarker = "tower_scripted_event_visual_qa: windowed=1 vulkan=1 size=760x750 production_modal_state=1 production_renderer=1 procedural_fallback=1 captures=12"
    $rectMarker = "tower_scripted_event_visual_qa: rects=portrait(42,118,220,354) nameplate(52,430,200,42) question(286,432,420,72) card(334,126,324,286) actions_y=526"
    $captureMarker = "tower_scripted_event_visual_qa: captures=first_host_priest_intro.png,first_host_priest_final_offer.png,dialogue_line_speaker.png,dialogue_line_monologue.png,dialogue_line_pose_switch.png,currency_spend.png,currency_gain.png"
    if (
        $exitCode -ne 0 `
        -or $seriousErrors.Count -gt 0 `
        -or -not $outputText.Contains($routeMarker) `
        -or -not $outputText.Contains($rectMarker) `
        -or -not $outputText.Contains($captureMarker) `
        -or -not $outputText.Contains("tower_scripted_event_visual_qa: intro portrait_non_dark=") `
        -or -not $outputText.Contains("tower_scripted_event_visual_qa: final portrait_non_dark=") `
        -or -not $outputText.Contains("tower_scripted_event_visual_qa: speaker_text_color_pixels=") `
        -or -not $outputText.Contains("tower_scripted_event_visual_qa: monologue_text_color_pixels=") `
        -or -not $outputText.Contains("tower_scripted_event_visual_qa: pose_changed_pixels=") `
        -or -not $outputText.Contains("tower_scripted_event_visual_qa: currency_spend_changed_pixels=") `
        -or -not $outputText.Contains("tower_scripted_event_visual_qa: currency_gain_changed_pixels=") `
        -or -not $outputText.Contains("tower_shadow_visual: named shadow_pixels=") `
        -or -not $outputText.Contains("tower_shadow_visual: unnamed_restored shadow_pixels=") `
        -or -not $outputText.Contains("tower_shadow_visual: nameplate_combinations=4 ") `
        -or -not $outputText.Contains("tower_shadow_visual: directive_removed=1 original_portrait_diff=0") `
        -or -not $outputText.Contains("tower_shadow_visual: captures=shadow_portrait_named.png,shadow_portrait_revealed.png,shadow_portrait_unnamed.png,normal_portrait_unnamed.png,shadow_directive_removed.png") `
        -or -not $outputText.Contains("tower_scripted_event_visual_qa: ok")
    ) {
        Write-Host "Tower scripted-event visual QA log preserved for triage: $logPath"
        if ($exitCode -ne 0) {
            throw "$qaPath failed with exit code $exitCode"
        }
        if ($seriousErrors.Count -gt 0) {
            throw "$qaPath emitted a Godot error despite exit code 0"
        }
        throw "$qaPath did not emit its terminal markers"
    }
    Remove-Item -LiteralPath $logPath -Force
    if (-not (Get-ChildItem -LiteralPath $logDir -Force)) {
        Remove-Item -LiteralPath $logDir -Force
    }
    Write-Host "Tower scripted-event Vulkan visual QA passed."
}
finally {
    Restore-GodotValidationPriority -Context $validationPriorityContext
}
