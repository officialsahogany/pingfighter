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
        -OperationName "Feedback13 V4 upgrade-success flame Vulkan visual QA" `
        -AllowDuringPlay

    . (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
    . (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $qaPath = "res://tools/feedback13_v4_upgrade_success_flame_visual_qa.gd"
    $logDir = Join-Path $ProjectPath ".godot\codex_logs"
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $logPath = Join-Path $logDir ("feedback13_v4_upgrade_success_flame_visual_qa_{0}_{1}.log" -f $PID, [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff"))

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
    $captureCount = ([regex]::Matches($outputText, "feedback13_v4_capture:")).Count
    $okMarker = "feedback13_v4_upgrade_success_flame_visual_qa: ok"
    $captureMarker = "feedback13_v4_upgrade_success_flame_visual_qa: captures=13"
    $productionMarker = "feedback13_v4_upgrade_success_flame_visual_qa: production_drawer=true production_input=true"
    $lodMarker = "feedback13_v4_upgrade_success_flame_visual_qa: static_hud_captures=7 high_refresh_captures=1"
    $atlasMarker = "feedback13_v4_upgrade_success_flame_visual_qa: bitmap_atlas=3x1 frames=3"
    $assetMarker = "feedback13_v4_upgrade_success_flame_visual_qa: approved_bitmap_promoted=true"
    $motionMarker = "feedback13_v4_upgrade_success_flame_visual_qa: motion_sheet=6x4 frames=24"
    $pixelMarker = "feedback13_v4_upgrade_success_flame_visual_qa: motion_pixels frame_step="
    $previewMarker = "feedback13_v4_upgrade_success_flame_visual_qa: map_preview_pixels open_vs_hidden="
    if (
        $exitCode -ne 0 `
        -or $seriousErrors.Count -gt 0 `
        -or $captureCount -ne 8 `
        -or -not $outputText.Contains($okMarker) `
        -or -not $outputText.Contains($captureMarker) `
        -or -not $outputText.Contains($productionMarker) `
        -or -not $outputText.Contains($lodMarker) `
        -or -not $outputText.Contains($atlasMarker) `
        -or -not $outputText.Contains($assetMarker) `
        -or -not $outputText.Contains($motionMarker) `
        -or -not $outputText.Contains($pixelMarker) `
        -or -not $outputText.Contains($previewMarker)
    ) {
        Write-Host "Feedback13 V4 visual QA log preserved for triage: $logPath"
        if ($exitCode -ne 0) { throw "$qaPath failed with exit code $exitCode" }
        if ($seriousErrors.Count -gt 0) { throw "$qaPath emitted a Godot error despite exit code 0" }
        throw "$qaPath did not emit all V4 seal markers"
    }
    Remove-Item -LiteralPath $logPath -Force
    if (-not (Get-ChildItem -LiteralPath $logDir -Force)) {
        Remove-Item -LiteralPath $logDir -Force
    }
    Write-Host "Feedback13 V4 upgrade-success flame Vulkan visual QA passed"
}
finally {
    Restore-GodotValidationPriority -Context $validationPriorityContext
}
