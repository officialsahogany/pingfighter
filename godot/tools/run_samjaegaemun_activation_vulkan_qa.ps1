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
        -OperationName "Samjaegaemun activation Vulkan visual QA" `
        -AllowDuringPlay

    . (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
    . (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    if ([string]::IsNullOrWhiteSpace($OutputDir)) {
        $OutputDir = Join-Path `
            $ProjectPath `
            ".godot\codex_artifacts\samjaegaemun_activation"
    }
    New-Item -ItemType Directory -Force -Path $OutputDir | Out-Null
    $logDir = Join-Path $ProjectPath ".godot\codex_logs"
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $logPath = Join-Path $logDir (
        "samjaegaemun_activation_visual_qa_{0}_{1}.log" -f `
            $PID, `
            [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff")
    )

    $previousErrorActionPreference = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        $output = & $godot `
            --path $ProjectPath `
            --windowed `
            --resolution 1400x1050 `
            --rendering-method mobile `
            --rendering-driver vulkan `
            --log-file $logPath `
            -s "res://tools/samjaegaemun_activation_visual_qa.gd" `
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
    $capturePath = Join-Path `
        $OutputDir `
        "samjaegaemun_activation_reward_pick_1400x1050.png"
    $requiredMarkers = @(
        "samjaegaemun_activation_visual_qa: production_drawer=true reward_pick_active=true megin_plays=1",
        "samjaegaemun_activation_visual_qa: lit_pixels=",
        "samjaegaemun_activation_capture:",
        "samjaegaemun_activation_visual_qa: ok"
    )
    $missingMarkers = @($requiredMarkers | Where-Object {
        -not $outputText.Contains($_)
    })
    if (
        $exitCode -ne 0 `
        -or $seriousErrors.Count -gt 0 `
        -or -not (Test-Path -LiteralPath $capturePath) `
        -or $missingMarkers.Count -gt 0
    ) {
        Write-Host "Samjaegaemun activation visual QA log preserved for triage: $logPath"
        if ($exitCode -ne 0) {
            throw "Samjaegaemun activation visual QA failed with exit code $exitCode"
        }
        if ($seriousErrors.Count -gt 0) {
            throw "Samjaegaemun activation visual QA emitted a Godot error despite exit code 0"
        }
        if (-not (Test-Path -LiteralPath $capturePath)) {
            throw "Samjaegaemun activation visual QA did not produce its Vulkan capture"
        }
        throw "Samjaegaemun activation visual QA did not emit all production markers"
    }
    Remove-Item -LiteralPath $logPath -Force
    if (-not (Get-ChildItem -LiteralPath $logDir -Force)) {
        Remove-Item -LiteralPath $logDir -Force
    }
    Write-Host "Samjaegaemun activation Vulkan visual QA passed."
    Write-Host "Capture: $capturePath"
}
finally {
    Restore-GodotValidationPriority -Context $validationPriorityContext
}
