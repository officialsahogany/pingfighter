param(
    [string]$GodotExe = "",
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
)

# Windowed Vulkan capture of the Stage 2 boss actor sheets (idle / walk L+R /
# attack impact / quake impact / speed-defense form) through the production
# battle scene. Captures land in <repo>/.tmp/codex_stage2_cheongringwi/captures
# (the capture script's fixed OUTPUT_DIR; the folder name is a compatibility
# identifier, the runtime owner sheet set is whatever battle_boss_sprite_paths
# currently pins).

$ErrorActionPreference = "Stop"

. (Join-Path $PSScriptRoot "assert_no_interactive_godot_game.ps1")
$validationPriorityContext = $null
try {
    $validationPriorityContext = Assert-NoInteractiveGodotGame `
        -ProjectPath $ProjectPath `
        -OperationName "Stage 2 boss actor Vulkan visual QA" `
        -AllowDuringPlay

    . (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
    . (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $logDir = Join-Path $ProjectPath ".godot\codex_logs"
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $logPath = Join-Path $logDir ("stage2_boss_actor_visual_qa_{0}_{1}.log" -f $PID, [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff"))

    $previousErrorActionPreference = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        $output = & $godot `
            --path $ProjectPath `
            --windowed `
            --rendering-method mobile `
            --rendering-driver vulkan `
            --log-file $logPath `
            -s "res://tools/stage2_cheongringwi_visual_qa_capture.gd" 2>&1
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
    $captureDir = Join-Path $ProjectPath "..\.tmp\codex_stage2_cheongringwi\captures"
    $expectedCaptures = @(
        "stage2_cheongringwi_idle_windowed.png",
        "stage2_cheongringwi_walk_left_windowed.png",
        "stage2_cheongringwi_walk_right_windowed.png",
        "stage2_cheongringwi_attack_impact_windowed.png",
        "stage2_cheongringwi_quake_impact_windowed.png",
        "stage2_cheongringwi_scale_ward_windowed.png"
    )
    $missing = @($expectedCaptures | Where-Object { -not (Test-Path -LiteralPath (Join-Path $captureDir $_)) })
    if (
        $exitCode -ne 0 `
        -or $seriousErrors.Count -gt 0 `
        -or $missing.Count -gt 0 `
        -or -not $outputText.Contains("stage2_cheongringwi_visual_qa_capture: ok")
    ) {
        Write-Host "Stage 2 boss actor visual QA log preserved for triage: $logPath"
        if ($exitCode -ne 0) {
            throw "Stage 2 boss actor visual QA failed with exit code $exitCode"
        }
        if ($seriousErrors.Count -gt 0) {
            throw "Stage 2 boss actor visual QA emitted a Godot error despite exit code 0"
        }
        if ($missing.Count -gt 0) {
            throw ("Stage 2 boss actor visual QA did not produce: {0}" -f ($missing -join ", "))
        }
        throw "Stage 2 boss actor visual QA did not emit its terminal marker"
    }
    Remove-Item -LiteralPath $logPath -Force
    if (-not (Get-ChildItem -LiteralPath $logDir -Force)) {
        Remove-Item -LiteralPath $logDir -Force
    }
    Write-Host "Stage 2 boss actor Vulkan visual QA passed: $captureDir"
}
finally {
    Restore-GodotValidationPriority -Context $validationPriorityContext
}
