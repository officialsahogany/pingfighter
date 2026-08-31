param(
    [string]$GodotExe = "",
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path,
    [string]$OutputDir = ""
)

$ErrorActionPreference = "Stop"
$previousAppData = $env:APPDATA
$qaStamp = "{0}_{1}" -f $PID, [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff")
$qaAppDataRoot = Join-Path $ProjectPath ".godot\codex_userdata\feedback13_question_node_live_$qaStamp"

. (Join-Path $PSScriptRoot "assert_no_interactive_godot_game.ps1")
$validationPriorityContext = $null
try {
    $validationPriorityContext = Assert-NoInteractiveGodotGame `
        -ProjectPath $ProjectPath `
        -OperationName "Feedback13 question-node MainScene live Vulkan QA" `
        -AllowDuringPlay

    # This dedicated live capture always runs at validation priority, even when
    # no second game currently exercises the shared guard's concurrent-play leg.
    if (-not [bool]$validationPriorityContext.Demoted) {
        $originalPriority = [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass
        [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass = "BelowNormal"
        $validationPriorityContext = [pscustomobject]@{
            Demoted = $true
            OriginalPriorityClass = $originalPriority
        }
    }
    $effectivePriority = [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass
    if ($effectivePriority -ne "BelowNormal" -and $effectivePriority -ne "Idle") {
        throw "Feedback13 question-node live QA priority verification failed: $effectivePriority"
    }
    Write-Host "Feedback13 question-node live QA priority verified: $effectivePriority"

    . (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
    . (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    New-Item -ItemType Directory -Force -Path $qaAppDataRoot | Out-Null
    $env:APPDATA = $qaAppDataRoot

    if ([string]::IsNullOrWhiteSpace($OutputDir)) {
        $OutputDir = Join-Path $ProjectPath ".godot\codex_artifacts\feedback13_question_node_live"
    }
    New-Item -ItemType Directory -Force -Path $OutputDir | Out-Null
    $captureNames = @(
        "dialogue_typing_live_2020x1246.png",
        "dialogue_revealed_live_2020x1246.png",
        "exchange_decision_live_2020x1246.png",
        "selection_result_revealed_live_2020x1246.png"
    )
    $controlName = "node_modal_arrival_black_control_live_2020x1246.png"
    foreach ($captureName in @($captureNames) + @($controlName)) {
        $capturePath = Join-Path $OutputDir $captureName
        if (Test-Path -LiteralPath $capturePath -PathType Leaf) {
            Remove-Item -LiteralPath $capturePath -Force
        }
    }

    $qaPath = "res://tools/tower_feedback13_question_node_live_qa.gd"
    $logDir = Join-Path $ProjectPath ".godot\codex_logs"
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $logPath = Join-Path $logDir "tower_feedback13_question_node_live_qa_$qaStamp.log"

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
    $qaFailures = @($output | Where-Object {
        $_.ToString().Contains("[Feedback13QuestionNodeLiveQA] FAILURE:")
    })
    $requiredMarkers = @(
        "tower_feedback13_question_node_live_qa: evidence_class=visible_main_scene_cached_production_flow",
        "tower_feedback13_question_node_live_qa: production_path=MainScene._draw>battle_scene_frame_controller>battle_scene_drawer>tower_ascent_flow_owner",
        "tower_feedback13_question_node_live_qa: phase_route=ROUTE_AIM phase_arrival=NODE_MODAL modal=taiji_elder phase_final=result",
        "tower_feedback13_question_node_live_qa: fixture_boundary=map_seed_and_runtime_build_only",
        "tower_feedback13_question_node_live_qa: captures=4",
        "tower_feedback13_question_node_live_qa: ok"
    )
    $missingMarkers = @($requiredMarkers | Where-Object { -not $outputText.Contains($_) })
    $inputMarkerPresent = $outputText -match (
        "tower_feedback13_question_node_live_qa: input_dispatch=" +
        "Input.parse_input_event\+MainScene\._unhandled_input>battle_scene_input_controller " +
        "edges=[1-9][0-9]* pairs=[1-9][0-9]*"
    )
    $fadeMarkerPresent = $outputText -match (
        "tower_feedback13_question_node_live_qa: black_control_alpha=1\.0000 " +
        "stable_alpha=0\.00[0-9][0-9] settle_steps=17"
    )
    $blackMarkerPresent = $outputText -match (
        "tower_feedback13_question_node_live_qa: black_control_pixels " +
        "non_dark=[0-9]+ gold=[0-9]+ light_text=[0-9]+"
    )
    $stateMarkersPresent = $true
    foreach ($stateName in @("dialogue_typing", "dialogue_revealed", "exchange_decision", "dialogue_result_revealed")) {
        if ($outputText -notmatch "tower_feedback13_question_node_live_qa: capture state=$stateName ") {
            $stateMarkersPresent = $false
        }
    }
    $missingCaptures = @($captureNames | Where-Object {
        -not (Test-Path -LiteralPath (Join-Path $OutputDir $_) -PathType Leaf)
    })
    $controlPath = Join-Path $OutputDir $controlName
    $controlPresent = (
        (Test-Path -LiteralPath $controlPath -PathType Leaf) `
        -and $outputText.Contains(
            "tower_feedback13_question_node_live_qa: control state=node_modal_arrival_black file="
        )
    )

    if (
        $exitCode -ne 0 `
        -or $seriousErrors.Count -gt 0 `
        -or $qaFailures.Count -gt 0 `
        -or $missingMarkers.Count -gt 0 `
        -or -not $inputMarkerPresent `
        -or -not $fadeMarkerPresent `
        -or -not $blackMarkerPresent `
        -or -not $stateMarkersPresent `
        -or $missingCaptures.Count -gt 0 `
        -or -not $controlPresent
    ) {
        Write-Host "Feedback13 question-node live QA log preserved for triage: $logPath"
        if ($exitCode -ne 0) { throw "$qaPath failed with exit code $exitCode" }
        if ($seriousErrors.Count -gt 0) { throw "$qaPath emitted a Godot error despite exit code 0" }
        if ($qaFailures.Count -gt 0) { throw "$qaPath emitted an explicit QA failure" }
        if ($missingMarkers.Count -gt 0) { throw "$qaPath missed markers: $($missingMarkers -join ', ')" }
        if (-not $inputMarkerPresent) { throw "$qaPath emitted no strict single-route input marker" }
        if (-not $fadeMarkerPresent) { throw "$qaPath emitted no opaque-to-settled fade marker" }
        if (-not $blackMarkerPresent) { throw "$qaPath emitted no black-control pixel marker" }
        if (-not $stateMarkersPresent) { throw "$qaPath missed one or more state pixel markers" }
        if (-not $controlPresent) { throw "$qaPath did not materialize its opaque-arrival control" }
        throw "$qaPath did not materialize captures: $($missingCaptures -join ', ')"
    }

    Write-Host (
        "Tower Feedback13 question-node MainScene live Vulkan QA passed: " +
        "captures=4 controls=1 output=$OutputDir log=$logPath"
    )
}
finally {
    $env:APPDATA = $previousAppData
    Restore-GodotValidationPriority -Context $validationPriorityContext
}
