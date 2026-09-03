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
        -OperationName "Tower training relayout Vulkan visual QA" `
        -AllowDuringPlay

    . (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
    . (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $qaPath = "res://tools/tower_training_relayout_visual_qa.gd"
    $logDir = Join-Path $ProjectPath ".godot\codex_logs"
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $logPath = Join-Path $logDir ("tower_training_relayout_visual_qa_{0}_{1}.log" -f $PID, [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff"))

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
    if (
        $exitCode -ne 0 `
        -or $seriousErrors.Count -gt 0 `
        -or -not $outputText.Contains("tower_training_relayout_visual_qa: captures=10") `
        -or -not $outputText.Contains("tower_training_relayout_visual_qa: four_clicks=ok") `
        -or -not $outputText.Contains("tower_training_relayout_visual_qa: stats_same_frame=ok") `
        -or -not $outputText.Contains("tower_training_relayout_visual_qa: storage_node_scope=ok") `
        -or -not $outputText.Contains("tower_training_relayout_visual_qa: comparison=ok") `
        -or -not $outputText.Contains("feedback18_bc_visual_seal: card_windows=measured stats_inner=measured linked_hover=text_gauge_no_box nameplate_inner=measured long_name=contained vulkan=1") `
        -or -not $outputText.Contains("feedback17_ab1_visual_seal: bundle=4 background=1 cards=4 stage=1 stats=1 grt057=no_flat_backing ui007=unified_nine_patch live_text=1 vulkan=1") `
        -or -not $outputText.Contains("feedback20_da_visual_seal: card_body=one_effect_row cumulative=hover_tooltip owned_fill=pulse full_fill_pixels=0 vulkan=1") `
        -or -not $outputText.Contains("tower_training_relayout_visual_qa: ok")
    ) {
        Write-Host "Tower training relayout visual QA log preserved for triage: $logPath"
        if ($exitCode -ne 0) {
            throw "$qaPath failed with exit code $exitCode"
        }
        if ($seriousErrors.Count -gt 0) {
            throw "$qaPath emitted a Godot error despite exit code 0"
        }
        throw "$qaPath did not emit its capture terminal markers"
    }
    Remove-Item -LiteralPath $logPath -Force
    if (-not (Get-ChildItem -LiteralPath $logDir -Force)) {
        Remove-Item -LiteralPath $logDir -Force
    }
    Write-Host "Tower training relayout Vulkan visual QA passed."
}
finally {
    Restore-GodotValidationPriority -Context $validationPriorityContext
}
