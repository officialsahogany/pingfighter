param(
    [string]$GodotExe = "",
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path,
    [string]$OutputDir = ""
)

$ErrorActionPreference = "Stop"

. (Join-Path $PSScriptRoot "assert_no_interactive_godot_game.ps1")
$validationPriorityContext = $null
try {
    $validationPriorityContext = Assert-NoInteractiveGodotGame `
        -ProjectPath $ProjectPath `
        -OperationName "Feedback16 T5 active-item duration gauge Vulkan visual QA" `
        -AllowDuringPlay

    . (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
    . (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $qaPath = "res://tools/feedback16_t5_active_item_duration_gauge_visual_qa.gd"
    $logDir = Join-Path $ProjectPath ".godot\codex_logs"
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $logPath = Join-Path $logDir (
        "feedback16_t5_active_item_duration_gauge_visual_qa_{0}_{1}.log" -f `
            $PID,
            [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff")
    )
    if ([string]::IsNullOrWhiteSpace($OutputDir)) {
        $OutputDir = Join-Path $ProjectPath ".godot\codex_artifacts\feedback16_t5_active_item_duration_gauge"
    }
    $captureNames = @(
        "feedback16_t5_procedural_fallback_before_2020x1246.png",
        "feedback16_t5_accepted_25_2020x1246.png",
        "feedback16_t5_accepted_75_2020x1246.png",
        "feedback16_t5_accepted_two_stack_static_lod_2020x1246.png"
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
            -- `
            "--output-dir=$OutputDir" 2>&1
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
    $requiredMarkers = @(
        "feedback16_t5_active_item_duration_gauge_visual_qa: production_owner=active_item_effect_renderer->active_item_timer_gauge_renderer",
        "feedback16_t5_active_item_duration_gauge_visual_qa: static_lod=1",
        "feedback16_t5_active_item_duration_gauge_visual_qa: captures=4",
        "feedback16_t5_active_item_duration_gauge_visual_qa: ok"
    )
    $missingMarkers = @($requiredMarkers | Where-Object {
        -not $outputText.Contains($_)
    })
    if (
        $exitCode -ne 0 `
        -or $seriousErrors.Count -gt 0 `
        -or $missingCaptures.Count -gt 0 `
        -or $missingMarkers.Count -gt 0
    ) {
        Write-Host "Feedback16 T5 visual QA log preserved for triage: $logPath"
        if ($exitCode -ne 0) { throw "$qaPath failed with exit code $exitCode" }
        if ($seriousErrors.Count -gt 0) { throw "$qaPath emitted a Godot error despite exit code 0" }
        if ($missingCaptures.Count -gt 0) {
            throw "$qaPath did not produce captures: $($missingCaptures -join ', ')"
        }
        throw "$qaPath did not emit terminal markers: $($missingMarkers -join ', ')"
    }

    Remove-Item -LiteralPath $logPath -Force
    if (-not (Get-ChildItem -LiteralPath $logDir -Force)) {
        Remove-Item -LiteralPath $logDir -Force
    }
    Write-Host "Feedback16 T5 active-item duration gauge Vulkan visual QA passed: $OutputDir"
}
finally {
    Restore-GodotValidationPriority -Context $validationPriorityContext
}
