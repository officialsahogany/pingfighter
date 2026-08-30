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
        -OperationName "Feedback13 B7 Yangui direction Vulkan visual QA" `
        -AllowDuringPlay

    . (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
    . (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    if ([string]::IsNullOrWhiteSpace($OutputDir)) {
        $OutputDir = Join-Path $ProjectPath ".godot\codex_artifacts\feedback13_b7_yangui_direction"
    }
    New-Item -ItemType Directory -Force -Path $OutputDir | Out-Null
    $logDir = Join-Path $ProjectPath ".godot\codex_logs"
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $logPath = Join-Path $logDir ("feedback13_b7_yangui_direction_visual_qa_{0}_{1}.log" -f $PID, [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff"))

    $previousErrorActionPreference = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        $output = & $godot `
            --path $ProjectPath `
            --windowed `
            --rendering-method mobile `
            --rendering-driver vulkan `
            --log-file $logPath `
            -s "res://tools/feedback13_b7_yangui_direction_visual_qa.gd" `
            -- "--output-dir=$OutputDir" 2>&1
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
    $expectedCaptures = @(
        (Join-Path $OutputDir "feedback13_b7_yangui_direction_static_hud_lod_2020x1246.png"),
        (Join-Path $OutputDir "feedback13_b7_yangui_direction_high_refresh_lod_2020x1246.png")
    )
    $missingCaptures = @($expectedCaptures | Where-Object { -not (Test-Path -LiteralPath $_) })
    if (
        $exitCode -ne 0 `
        -or $seriousErrors.Count -gt 0 `
        -or $missingCaptures.Count -gt 0 `
        -or -not $outputText.Contains("feedback13_b7_yangui_direction_visual_qa: production_entry=MythicItemRuntime.update->draw_field_effects") `
        -or -not $outputText.Contains("terminal=MythicItemFieldEffectRenderer->YanguiHoechunFieldRenderer") `
        -or -not $outputText.Contains("static_hud_lod=forced high_refresh_lod=forced") `
        -or -not $outputText.Contains("feedback13_b7_yangui_direction_visual_qa: captures=2") `
        -or -not $outputText.Contains("feedback13_b7_yangui_direction_visual_qa: ok")
    ) {
        Write-Host "Feedback13 B7 visual QA log preserved for triage: $logPath"
        if ($exitCode -ne 0) {
            throw "Feedback13 B7 visual QA failed with exit code $exitCode"
        }
        if ($seriousErrors.Count -gt 0) {
            throw "Feedback13 B7 visual QA emitted a Godot error despite exit code 0"
        }
        if ($missingCaptures.Count -gt 0) {
            throw "Feedback13 B7 visual QA did not produce both expected captures"
        }
        throw "Feedback13 B7 visual QA did not emit its production/LOD terminal markers"
    }
    Remove-Item -LiteralPath $logPath -Force
    if (-not (Get-ChildItem -LiteralPath $logDir -Force)) {
        Remove-Item -LiteralPath $logDir -Force
    }
    Write-Host "Feedback13 B7 Yangui direction Vulkan visual QA passed."
}
finally {
    Restore-GodotValidationPriority -Context $validationPriorityContext
}
