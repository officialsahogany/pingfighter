param(
    [string]$GodotExe = "",
    [switch]$DialogueOnly,
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
)

$ErrorActionPreference = "Stop"

. (Join-Path $PSScriptRoot "assert_no_interactive_godot_game.ps1")
$validationPriorityContext = $null
try {
    $validationPriorityContext = Assert-NoInteractiveGodotGame `
        -ProjectPath $ProjectPath `
        -OperationName "Feedback13 question-node Vulkan visual QA" `
        -AllowDuringPlay

    . (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
    . (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $qaPath = "res://tools/tower_feedback13_question_node_visual_qa.gd"
    $logDir = Join-Path $ProjectPath ".godot\codex_logs"
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $logPath = Join-Path $logDir ("tower_feedback13_question_node_visual_qa_{0}_{1}.log" -f $PID, [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff"))

    $previousErrorActionPreference = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        $focusedArguments = @()
        if ($DialogueOnly) { $focusedArguments = @('--', '--dialogue-only') }
        $output = & $godot `
            --path $ProjectPath `
            --windowed `
            --rendering-method mobile `
            --rendering-driver vulkan `
            --log-file $logPath `
            -s $qaPath @focusedArguments 2>&1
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
    $okMarker = "tower_feedback13_question_node_visual_qa: ok"
    $captureMarker = "tower_feedback13_question_node_visual_qa: captures=10"
    $routeMarker = [regex]::Match(
        $outputText,
        "(?m)^tower_feedback13_question_node_visual_qa: states=6 static_hud_lod=6 high_refresh_lod=4 production_controller_calls=([1-9][0-9]*) production_drawer=10 question_bitmap_captures=2 taiji_bitmap_scene_captures=6 fallback_captures=2\r?$"
    )
    if ($DialogueOnly) {
        $captureMarker = 'npc_dialogue_v2_taiji_visual: captures=5 production_drawer=5 typing=2 revealed=2 fallback=1'
        $routeMarker = [regex]::Match($outputText, [regex]::Escape($captureMarker))
    }
    if (
        $exitCode -ne 0 `
        -or $seriousErrors.Count -gt 0 `
        -or -not $outputText.Contains($okMarker) `
        -or -not $outputText.Contains($captureMarker) `
        -or -not $routeMarker.Success
    ) {
        Write-Host "Feedback13 question-node visual QA log preserved for triage: $logPath"
        if ($exitCode -ne 0) {
            throw "$qaPath failed with exit code $exitCode"
        }
        if ($seriousErrors.Count -gt 0) {
            throw "$qaPath emitted a Godot error despite exit code 0"
        }
        throw "$qaPath did not emit its production-drawer capture markers"
    }
    Remove-Item -LiteralPath $logPath -Force
    if (-not (Get-ChildItem -LiteralPath $logDir -Force)) {
        Remove-Item -LiteralPath $logDir -Force
    }
    if ($DialogueOnly) { Write-Host 'NPC dialogue v2 Taiji Vulkan visual QA passed.' }
    else { Write-Host "Feedback13 question-node Vulkan visual QA passed." }
}
finally {
    Restore-GodotValidationPriority -Context $validationPriorityContext
}
