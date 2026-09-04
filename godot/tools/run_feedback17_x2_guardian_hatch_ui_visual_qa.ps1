param(
    [string]$GodotExe = "",
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
)

$ErrorActionPreference = "Stop"
$OutputDir = "D:\tmp\bosspong_guardian_roster_qa"
$previousAppData = $env:APPDATA
$qaAppDataRoot = Join-Path $ProjectPath (".godot\codex_userdata\feedback17_x2_guardian_hatch_{0}_{1}" -f `
    $PID,
    [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff")
)

. (Join-Path $PSScriptRoot "assert_no_interactive_godot_game.ps1")
$validationPriorityContext = $null
try {
    $validationPriorityContext = Assert-NoInteractiveGodotGame `
        -ProjectPath $ProjectPath `
        -OperationName "Feedback17 X2 Guardian hatch UI Vulkan visual QA" `
        -AllowDuringPlay

    . (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
    . (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    New-Item -ItemType Directory -Force -Path $qaAppDataRoot | Out-Null
    $env:APPDATA = $qaAppDataRoot
    $qaPath = "res://tools/lingpet_replace_absorb_choice_capture.gd"
    $logDir = Join-Path $ProjectPath ".godot\codex_logs"
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $logPath = Join-Path $logDir ("feedback17_x2_guardian_hatch_ui_visual_qa_{0}_{1}.log" -f `
        $PID,
        [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff")
    )

    $previousErrorActionPreference = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        $output = & $godot `
            --path $ProjectPath `
            --windowed `
            --resolution 760x750 `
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
    $captureNames = @(
        "guardian_replace_absorb_choice.png",
        "guardian_replace_absorb_choice_tooltip.png",
        "guardian_replace_absorb_choice_hover.png",
        "guardian_replace_absorb_choice_pressed.png",
        "guardian_replace_compare.png",
        "guardian_replace_confirm.png"
    )
    $missingCaptures = @($captureNames | Where-Object {
        -not (Test-Path -LiteralPath (Join-Path $OutputDir $_) -PathType Leaf)
    })
    $hoverSeal = $outputText -match "art_hover_corner_delta=0 interior_delta=[1-9][0-9]*"
    $completeFrameSeal = $outputText.Contains("static_choice_chrome_delta=0")
    if (
        $exitCode -ne 0 `
        -or $seriousErrors.Count -gt 0 `
        -or $missingCaptures.Count -gt 0 `
        -or -not $hoverSeal `
        -or -not $completeFrameSeal `
        -or -not $outputText.Contains("art_route=approved_hatch_chrome_with_procedural_fallback") `
        -or -not $outputText.Contains("renderer=mobile") `
        -or -not $outputText.Contains("lingpet_replace_absorb_choice_capture: ok")
    ) {
        Write-Host "Feedback17 X2 visual QA log preserved for triage: $logPath"
        if ($exitCode -ne 0) { throw "$qaPath failed with exit code $exitCode" }
        if ($seriousErrors.Count -gt 0) { throw "$qaPath emitted a Godot error despite exit code 0" }
        if ($missingCaptures.Count -gt 0) { throw "missing captures: $($missingCaptures -join ', ')" }
        throw "$qaPath did not emit the required UI-007/UI-008 terminal markers"
    }
    Remove-Item -LiteralPath $logPath -Force
    if (-not (Get-ChildItem -LiteralPath $logDir -Force)) {
        Remove-Item -LiteralPath $logDir -Force
    }
    Write-Host "Feedback17 X2 Guardian hatch UI Vulkan visual QA passed: $OutputDir"
}
finally {
    $env:APPDATA = $previousAppData
    Restore-GodotValidationPriority -Context $validationPriorityContext
}
