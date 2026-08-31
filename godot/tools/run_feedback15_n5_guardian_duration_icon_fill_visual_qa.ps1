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
        -OperationName "Feedback15 N5 guardian duration icon fill Vulkan visual QA" `
        -AllowDuringPlay

    . (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
    . (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $qaPath = "res://tools/feedback15_n5_guardian_duration_icon_fill_visual_qa.gd"
    $logDir = Join-Path $ProjectPath ".godot\codex_logs"
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $logPath = Join-Path $logDir ("feedback15_n5_guardian_duration_icon_fill_visual_qa_{0}_{1}.log" -f $PID, [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff"))
    if ([string]::IsNullOrWhiteSpace($OutputDir)) {
        $OutputDir = Join-Path $ProjectPath ".godot\codex_artifacts\feedback15_n5_guardian_duration_icon_fill"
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
    $zeroCapture = Join-Path $OutputDir "feedback15_n5_guardian_fill_00_2020x1246.png"
    $fifteenCapture = Join-Path $OutputDir "feedback15_n5_guardian_fill_15_2020x1246.png"
    $readyCapture = Join-Path $OutputDir "feedback15_n5_guardian_fill_30_ready_2020x1246.png"
    if (
        $exitCode -ne 0 `
        -or $seriousErrors.Count -gt 0 `
        -or -not $outputText.Contains("feedback15_n5_guardian_duration_icon_fill_visual_qa: captures=3") `
        -or -not $outputText.Contains("feedback15_n5_guardian_duration_icon_fill_visual_qa: production_path=stage1_pillar_scene_drawer") `
        -or -not $outputText.Contains("feedback15_n5_guardian_duration_icon_fill_visual_qa: high_refresh_static_lod=1") `
        -or -not $outputText.Contains("feedback15_n5_guardian_duration_icon_fill_visual_qa: ok") `
        -or -not (Test-Path -LiteralPath $zeroCapture -PathType Leaf) `
        -or -not (Test-Path -LiteralPath $fifteenCapture -PathType Leaf) `
        -or -not (Test-Path -LiteralPath $readyCapture -PathType Leaf)
    ) {
        Write-Host "Feedback15 N5 visual QA log preserved for triage: $logPath"
        if ($exitCode -ne 0) { throw "$qaPath failed with exit code $exitCode" }
        if ($seriousErrors.Count -gt 0) { throw "$qaPath emitted a Godot error despite exit code 0" }
        throw "$qaPath did not emit its terminal markers or captures"
    }
    Remove-Item -LiteralPath $logPath -Force
    if (-not (Get-ChildItem -LiteralPath $logDir -Force)) {
        Remove-Item -LiteralPath $logDir -Force
    }
    Write-Host "Feedback15 N5 guardian duration icon fill Vulkan visual QA passed: $OutputDir"
}
finally {
    Restore-GodotValidationPriority -Context $validationPriorityContext
}
