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
        -OperationName "Feedback13 V5 Poungui modular skill FX Vulkan visual QA" `
        -AllowDuringPlay

    . (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
    . (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $qaPath = "res://tools/feedback13_v5_poungui_modular_skill_fx_visual_qa.gd"
    $logDir = Join-Path $ProjectPath ".godot\codex_logs"
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $logPath = Join-Path $logDir ("feedback13_v5_poungui_modular_skill_fx_visual_qa_{0}_{1}.log" -f $PID, [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff"))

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
    $markers = @(
        "feedback13_v5_poungui_modular_skill_fx_visual_qa: captures=12",
        "feedback13_v5_poungui_modular_skill_fx_visual_qa: production_drawer=true production_controller=true",
        "feedback13_v5_poungui_modular_skill_fx_visual_qa: judgment_mutation=false",
        "feedback13_v5_poungui_modular_skill_fx_visual_qa: texture_piece_source=procedural_baked_v2",
        "feedback14_h1_poungui_visual_qa: healthy_legacy_calls=0 pre_fix_overlap_calls=6",
        "feedback14_h1_poungui_visual_qa: pre_fix_overlap_modular_host_visible=true",
        "feedback13_v5_poungui_modular_skill_fx_visual_qa: static_hud_captures=6 high_refresh_captures=6",
        "feedback13_v5_poungui_modular_skill_fx_visual_qa: ok"
    )
    $missingMarker = $markers | Where-Object { -not $outputText.Contains($_) } | Select-Object -First 1
    if ($exitCode -ne 0 -or $seriousErrors.Count -gt 0 -or $null -ne $missingMarker) {
        Write-Host "Feedback13 V5 visual QA log preserved for triage: $logPath"
        if ($exitCode -ne 0) { throw "$qaPath failed with exit code $exitCode" }
        if ($seriousErrors.Count -gt 0) { throw "$qaPath emitted a Godot error despite exit code 0" }
        throw "$qaPath did not emit all V5 seal markers"
    }
    Remove-Item -LiteralPath $logPath -Force
    if (-not (Get-ChildItem -LiteralPath $logDir -Force)) {
        Remove-Item -LiteralPath $logDir -Force
    }
    Write-Host "Feedback13 V5 Poungui modular skill FX Vulkan visual QA passed"
}
finally {
    Restore-GodotValidationPriority -Context $validationPriorityContext
}
