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
        -OperationName "Feedback15 ascension-result Vulkan visual QA" `
        -AllowDuringPlay

    . (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
    . (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $qaPath = "res://tools/feedback15_ascension_result_visual_qa.gd"
    $logDir = Join-Path $ProjectPath ".godot\codex_logs"
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $runId = "{0}_{1}" -f $PID, [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff")
    $logPath = Join-Path $logDir ("feedback15_ascension_result_visual_qa_{0}.log" -f $runId)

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
    $leakDiagnostics = @($output | Where-Object {
        Test-GodotLeakDiagnosticLine -Line $_.ToString()
    })
    $captureCount = ([regex]::Matches(
        $outputText,
        "feedback15_ascension_result_capture:"
    )).Count
    $requiredMarkers = @(
        "feedback15_ascension_result_visual_qa: production_route=BattleSceneDrawer>RuntimePerkOverlayRenderer>PerkFusionOverlayRenderer",
        "outer_route=BattleScenePillarDrawPass>Stage1PillarSceneDrawer>Stage1PillarBackground",
        "feedback15_ascension_result_visual_qa: receipt_one=filled:1 empty:2 zero_text:0 legacy_summary:0",
        "feedback15_ascension_result_visual_qa: receipt_three=filled:3 empty:0 zero_text:0 legacy_summary:0",
        "feedback15_ascension_result_visual_qa: pixels=one_vs_three_changed:",
        "high_vs_static_changed:0",
        "feedback15_ascension_result_visual_qa: outer_background_variation_pixels=",
        "feedback15_ascension_result_visual_qa: fps=high:144 static:48 static_lod=fps_cap",
        "feedback15_ascension_result_visual_qa: prewarm=backdrop+real_catalog+real_icons+outer_stage1",
        "feedback15_ascension_result_visual_qa: runtime=windowed_vulkan_mobile",
        "feedback15_ascension_result_visual_qa: captures=3",
        "feedback15_ascension_result_visual_qa: output_dir=",
        "feedback15_ascension_result_visual_qa: ok"
    )
    $missingMarkers = @($requiredMarkers | Where-Object {
        -not $outputText.Contains($_)
    })
    $captureDir = Join-Path $ProjectPath ".godot\codex_captures\feedback15_ascension_result"
    $expectedCaptureNames = @(
        "01_one_acquired_reference_high_refresh.png",
        "02_three_acquired_high_refresh.png",
        "03_three_acquired_static_lod.png"
    )
    $missingCaptures = @($expectedCaptureNames | Where-Object {
        -not (Test-Path -LiteralPath (Join-Path $captureDir $_) -PathType Leaf)
    })
    if (
        $exitCode -ne 0 `
        -or $seriousErrors.Count -gt 0 `
        -or $leakDiagnostics.Count -gt 0 `
        -or $captureCount -ne 3 `
        -or $missingMarkers.Count -gt 0 `
        -or $missingCaptures.Count -gt 0
    ) {
        Write-Host "Feedback15 ascension-result visual QA log preserved for triage: $logPath"
        Write-Host "Feedback15 ascension-result captures preserved for triage: $captureDir"
        if ($exitCode -ne 0) { throw "$qaPath failed with exit code $exitCode" }
        if ($seriousErrors.Count -gt 0) {
            throw "$qaPath emitted a Godot error despite exit code 0"
        }
        if ($leakDiagnostics.Count -gt 0) {
            throw "$qaPath leaked Godot objects or rendering resources at exit"
        }
        if ($captureCount -ne 3) {
            throw "$qaPath emitted $captureCount capture markers; expected 3"
        }
        if ($missingCaptures.Count -gt 0) {
            throw "$qaPath did not create: $($missingCaptures -join ', ')"
        }
        throw "$qaPath did not emit all Feedback15 ascension-result seal markers"
    }

    Remove-Item -LiteralPath $logPath -Force
    if (-not (Get-ChildItem -LiteralPath $logDir -Force)) {
        Remove-Item -LiteralPath $logDir -Force
    }
    Write-Host "Feedback15 ascension-result Vulkan visual QA passed"
    Write-Host "Feedback15 ascension-result captures: $captureDir"
}
finally {
    Restore-GodotValidationPriority -Context $validationPriorityContext
}
