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
        -OperationName "Feedback19 CD Muhon-waiver Vulkan visual QA" `
        -AllowDuringPlay

    . (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
    . (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    if ([string]::IsNullOrWhiteSpace($OutputDir)) {
        $OutputDir = Join-Path `
            $ProjectPath `
            ".godot\codex_artifacts\feedback19_cd"
    }
    New-Item -ItemType Directory -Force -Path $OutputDir | Out-Null
    $logDir = Join-Path $ProjectPath ".godot\codex_logs"
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $logPath = Join-Path $logDir (
        "feedback19_cd_muhon_waiver_visual_qa_{0}_{1}.log" -f `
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
            -s "res://tools/feedback19_cd_muhon_waiver_visual_qa.gd" `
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
        "feedback19_cd_upgrade_muhon_waiver_1400x1050.png"
    $requiredMarkers = @(
        "feedback19_cd_muhon_waiver_visual_qa: production_input=true production_drawer=true charged_muhon=0 policy_receipt=true localized_by_state=true",
        "feedback19_cd_muhon_waiver_visual_qa: static_lod=visible receipt_draw_count=1 accent_pixels>=80",
        "feedback19_cd_muhon_waiver_capture:",
        "feedback19_cd_muhon_waiver_visual_qa: ok"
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
        Write-Host "Feedback19 CD visual QA log preserved for triage: $logPath"
        if ($exitCode -ne 0) {
            throw "Feedback19 CD visual QA failed with exit code $exitCode"
        }
        if ($seriousErrors.Count -gt 0) {
            throw "Feedback19 CD visual QA emitted a Godot error despite exit code 0"
        }
        if (-not (Test-Path -LiteralPath $capturePath)) {
            throw "Feedback19 CD visual QA did not produce its Vulkan capture"
        }
        throw "Feedback19 CD visual QA did not emit all production markers"
    }
    Remove-Item -LiteralPath $logPath -Force
    if (-not (Get-ChildItem -LiteralPath $logDir -Force)) {
        Remove-Item -LiteralPath $logDir -Force
    }
    Write-Host "Feedback19 CD Muhon-waiver Vulkan visual QA passed."
    Write-Host "Capture: $capturePath"
}
finally {
    Restore-GodotValidationPriority -Context $validationPriorityContext
}
