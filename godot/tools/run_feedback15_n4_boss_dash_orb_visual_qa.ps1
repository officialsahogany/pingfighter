param(
    [string]$GodotExe = "",
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path,
    [string]$OutputDir = ""
)

$ErrorActionPreference = "Stop"

. (Join-Path $PSScriptRoot "assert_no_interactive_godot_game.ps1")
$validationPriorityContext = $null
try {
    $validationPriorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName "Feedback15 N4 boss dash orb Vulkan visual QA" -AllowDuringPlay

    . (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
    . (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $qaPath = "res://tools/feedback15_n4_boss_dash_orb_visual_qa.gd"
    $logDir = Join-Path $ProjectPath ".godot\codex_logs"
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $logPath = Join-Path $logDir ("feedback15_n4_boss_dash_orb_visual_qa_{0}_{1}.log" -f $PID, [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff"))
    if ([string]::IsNullOrWhiteSpace($OutputDir)) {
        $OutputDir = Join-Path $ProjectPath ".godot\codex_artifacts\feedback15_n4_boss_dash_orb"
    }
    $fullCapture = Join-Path $OutputDir "feedback15_n4_boss_dash_orb_round_2020x1246.png"
    $closeupCapture = Join-Path $OutputDir "feedback15_n4_boss_dash_orb_round_closeup_180x180.png"
    $godotArgs = @(
        "--path", $ProjectPath,
        "--windowed",
        "--resolution", "2020x1246",
        "--rendering-method", "mobile",
        "--rendering-driver", "vulkan",
        "--log-file", $logPath,
        "-s", $qaPath,
        "--", "--output-dir=$OutputDir"
    )

    $previousErrorActionPreference = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        $output = & $godot @godotArgs 2>&1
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
        $exitCode -ne 0 -or
        $seriousErrors.Count -gt 0 -or
        -not $outputText.Contains("feedback15_n4_boss_dash_orb_visual_qa: ok") -or
        -not (Test-Path -LiteralPath $fullCapture -PathType Leaf) -or
        -not (Test-Path -LiteralPath $closeupCapture -PathType Leaf)
    ) {
        Write-Host "Feedback15 N4 visual QA log preserved for triage: $logPath"
        if ($exitCode -ne 0) { throw "$qaPath failed with exit code $exitCode" }
        if ($seriousErrors.Count -gt 0) { throw "$qaPath emitted a Godot error despite exit code 0" }
        throw "$qaPath did not emit its terminal marker or both captures"
    }
    Remove-Item -LiteralPath $logPath -Force
    if (-not (Get-ChildItem -LiteralPath $logDir -Force)) {
        Remove-Item -LiteralPath $logDir -Force
    }
    Write-Host "Feedback15 N4 boss dash orb Vulkan visual QA passed: $fullCapture"
}
finally {
    Restore-GodotValidationPriority -Context $validationPriorityContext
}
