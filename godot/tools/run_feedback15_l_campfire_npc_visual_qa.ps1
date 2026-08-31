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
        -OperationName "Feedback15 L campfire NPC Vulkan visual QA" `
        -AllowDuringPlay

    . (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
    . (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $qaPath = "res://tools/feedback15_l_campfire_npc_visual_qa.gd"
    $logDir = Join-Path $ProjectPath ".godot\codex_logs"
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $logPath = Join-Path $logDir ("feedback15_l_campfire_npc_visual_qa_{0}_{1}.log" -f $PID, [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff"))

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
    if (
        $exitCode -ne 0 `
        -or $seriousErrors.Count -gt 0 `
        -or -not $outputText.Contains("feedback15_l_campfire_npc_visual_qa: production_flow=1 production_renderer=1") `
        -or -not $outputText.Contains("feedback15_l_campfire_npc_visual_qa: frames=8 size=760x750") `
        -or -not $outputText.Contains("campfire_art=bitmap background=bitmap stages=dormant_gather_loop") `
        -or -not $outputText.Contains("dormant_gather_changed_pixels=") `
        -or -not $outputText.Contains("gather_loop_changed_pixels=") `
        -or -not $outputText.Contains("background_anchor_max_delta=") `
        -or -not $outputText.Contains("monologue_roi_changed_pixels=") `
        -or -not $outputText.Contains("monologue_outside_changed_pixels=") `
        -or -not $outputText.Contains("menu_target_changed_pixels=") `
        -or -not $outputText.Contains("menu_outside_changed_pixels=") `
        -or -not $outputText.Contains("menu_press_changed_pixels=") `
        -or -not $outputText.Contains("feedback15_l_campfire_npc_visual_qa: captures=campfire_dormant.png,campfire_ignition_gather.png,campfire_loop.png,monologue_partial.png,monologue_revealed.png,menu_idle.png,menu_hover.png,menu_pressed.png") `
        -or -not $outputText.Contains("feedback15_l_campfire_npc_visual_qa: ok")
    ) {
        Write-Host "Feedback15 L campfire NPC visual QA log preserved for triage: $logPath"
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
    Write-Host "Feedback15 L campfire NPC Vulkan visual QA passed."
}
finally {
    Restore-GodotValidationPriority -Context $validationPriorityContext
}
