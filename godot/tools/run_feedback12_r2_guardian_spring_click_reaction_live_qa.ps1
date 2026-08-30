param(
    [string]$GodotExe = "",
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path,
    [string]$OutputDir = ""
)

$ErrorActionPreference = "Stop"
$previousAppData = $env:APPDATA
$qaAppDataRoot = Join-Path $ProjectPath (".godot\codex_userdata\feedback12_r2_guardian_spring_{0}_{1}" -f `
    $PID,
    [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff")
)

. (Join-Path $PSScriptRoot "assert_no_interactive_godot_game.ps1")
$validationPriorityContext = $null
try {
    $validationPriorityContext = Assert-NoInteractiveGodotGame `
        -ProjectPath $ProjectPath `
        -OperationName "Feedback12 R2 Guardian Spring click-reaction live Vulkan QA" `
        -AllowDuringPlay

    . (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
    . (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    New-Item -ItemType Directory -Force -Path $qaAppDataRoot | Out-Null
    $env:APPDATA = $qaAppDataRoot
    $qaPath = "res://tools/feedback12_r2_guardian_spring_click_reaction_live_qa.tscn"
    $logDir = Join-Path $ProjectPath ".godot\codex_logs"
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $logPath = Join-Path $logDir ("feedback12_r2_guardian_spring_click_reaction_live_qa_{0}_{1}.log" -f `
        $PID,
        [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff")
    )
    if ([string]::IsNullOrWhiteSpace($OutputDir)) {
        $OutputDir = Join-Path $ProjectPath ".godot\codex_artifacts\feedback12_r2_guardian_spring_click_reaction_live"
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
            $qaPath `
            -- `
            "--output-dir=$OutputDir" 2>&1
        $exitCode = $LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = $previousErrorActionPreference
    }

    $output | ForEach-Object { Write-Host $_ }
    $outputText = ($output | Out-String)
    $knownTextureRidError = "ERROR: 1 RID allocations of type 'N10RendererRD14TextureStorage7TextureE' were leaked at exit."
    $knownTextureRidWarning = 'WARNING: 2 RIDs of type "Texture" were leaked.'
    $knownObjectDbWarning = 'WARNING: ObjectDB instances leaked at exit (run with --verbose for details).'
    $knownResourceGraphError = "ERROR: 430 resources still in use at exit (run with --verbose for details)."
    $expectedTeardownDiagnostics = @(
        $knownTextureRidError,
        $knownTextureRidWarning,
        $knownObjectDbWarning,
        $knownResourceGraphError
    )
    $leakDiagnosticLines = @($output | Where-Object {
        $line = $_.ToString()
        (Test-GodotLeakDiagnosticLine -Line $line) `
            -or $line -match 'RIDs of type .* were leaked' `
            -or $line -match 'resources still in use at exit'
    } | ForEach-Object { $_.ToString().Trim() })
    $teardownBaselineObserved = (
        $leakDiagnosticLines.Count -eq $expectedTeardownDiagnostics.Count
    )
    if ($teardownBaselineObserved) {
        foreach ($expectedDiagnostic in $expectedTeardownDiagnostics) {
            if (@($leakDiagnosticLines | Where-Object {
                $_ -ceq $expectedDiagnostic
            }).Count -ne 1) {
                $teardownBaselineObserved = $false
                break
            }
        }
    }
    $seriousErrors = @($output | Where-Object {
        $line = $_.ToString()
        $trimmed = $line.Trim()
        (Test-GodotSeriousErrorLine -Line $line) `
            -and $trimmed -ne $knownTextureRidError `
            -and $trimmed -ne $knownResourceGraphError
    })
    $qaFailures = @($output | Where-Object {
        $_.ToString().Contains("[Feedback12R2GuardianSpringClickReactionLiveQA] FAILURE:")
    })
    $capturePath = Join-Path $OutputDir "feedback12_r2_guardian_spring_click_reaction_live_2020x1246.png"
    $requiredMarkers = @(
        "feedback12_r2_guardian_spring_click_reaction_live_qa: evidence_class=instrumented_main_scene_production_path",
        "feedback12_r2_guardian_spring_click_reaction_live_qa: production_path=MainScene>battle_scene_shell>battle_scene_input_controller>lingpet_runtime+tower_flow",
        "feedback12_r2_guardian_spring_click_reaction_live_qa: input_dispatch=Input.parse_input_event+instrumented_MainScene._unhandled_input>battle_scene_input_controller",
        "feedback12_r2_guardian_spring_click_reaction_live_qa: visual_path=battle_scene_drawer.retained_noncombat_background+lingpet_runtime.draw",
        "feedback12_r2_guardian_spring_click_reaction_live_qa: spring_retained_background=1",
        "feedback12_r2_guardian_spring_click_reaction_live_qa: start_click_ball=0 serve=0",
        "feedback12_r2_guardian_spring_click_reaction_live_qa: reaction_clicks=1 esc=1 ball=0 serve=0",
        "feedback12_r2_guardian_spring_click_reaction_live_qa: post_release_first_click_ball=1 serve=1",
        "feedback12_r2_guardian_spring_click_reaction_live_qa: captures=1",
        "feedback12_r2_guardian_spring_click_reaction_live_qa: fixture_boundary=seed_and_arrival_contract_debug_injected",
        "feedback12_r2_guardian_spring_click_reaction_live_qa: graceful_quit_requested=1",
        "feedback12_r2_guardian_spring_click_reaction_live_qa: ok"
    )
    $missingMarkers = @($requiredMarkers | Where-Object { -not $outputText.Contains($_) })
    $pixelMarkerPresent = $outputText -match "feedback12_r2_guardian_spring_click_reaction_live_qa: reaction_pixel_delta=[1-9][0-9]*"
    if (
        $exitCode -ne 0 `
        -or $seriousErrors.Count -gt 0 `
        -or ($leakDiagnosticLines.Count -gt 0 -and -not $teardownBaselineObserved) `
        -or $qaFailures.Count -gt 0 `
        -or $missingMarkers.Count -gt 0 `
        -or -not $pixelMarkerPresent `
        -or -not (Test-Path -LiteralPath $capturePath -PathType Leaf)
    ) {
        Write-Host "Feedback12 R2 live QA log preserved for triage: $logPath"
        if ($exitCode -ne 0) { throw "$qaPath failed with exit code $exitCode" }
        if ($seriousErrors.Count -gt 0) { throw "$qaPath emitted a Godot error despite exit code 0" }
        if ($leakDiagnosticLines.Count -gt 0 -and -not $teardownBaselineObserved) {
            throw "$qaPath emitted a drifted or incomplete MainScene teardown signature"
        }
        if ($qaFailures.Count -gt 0) { throw "$qaPath emitted an explicit QA failure" }
        if ($missingMarkers.Count -gt 0) { throw "$qaPath missed markers: $($missingMarkers -join ', ')" }
        if (-not $pixelMarkerPresent) { throw "$qaPath emitted no positive reaction pixel-delta marker" }
        throw "$qaPath did not materialize its single capture: $capturePath"
    }
    if ($teardownBaselineObserved) {
        Write-Host ("Feedback12 R2 fixture teardown baseline exact-sealed: " + `
            "1 Texture RID / 2 Texture RIDs / ObjectDB / 430 resources; log=$logPath")
    }
    else {
        Remove-Item -LiteralPath $logPath -Force
        if (-not (Get-ChildItem -LiteralPath $logDir -Force)) {
            Remove-Item -LiteralPath $logDir -Force
        }
    }
    Write-Host "Feedback12 R2 instrumented MainScene live Vulkan QA passed: capture=$capturePath"
}
finally {
    $env:APPDATA = $previousAppData
    Restore-GodotValidationPriority -Context $validationPriorityContext
}
