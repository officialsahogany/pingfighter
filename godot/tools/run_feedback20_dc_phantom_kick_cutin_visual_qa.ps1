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
        -OperationName "Feedback20 DC Phantom Kick cut-in Vulkan visual QA" `
        -AllowDuringPlay

    . (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
    . (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $qaPath = "res://tests/feedback20_dc_phantom_kick_cutin_visual_qa.gd"
    $logDir = Join-Path $ProjectPath ".godot\codex_logs"
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $logPath = Join-Path $logDir (
        "feedback20_dc_phantom_kick_cutin_visual_qa_{0}_{1}.log" -f `
            $PID,
            [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff")
    )
    $captureDir = Join-Path $ProjectPath ".tmp"
    $lastActiveCapture = Join-Path $captureDir "feedback20_dc_phantom_kick_last_active.png"
    $releasedCapture = Join-Path $captureDir "feedback20_dc_phantom_kick_released.png"
    foreach ($capturePath in @($lastActiveCapture, $releasedCapture)) {
        if (Test-Path -LiteralPath $capturePath -PathType Leaf) {
            Remove-Item -LiteralPath $capturePath -Force
        }
    }

    $previousErrorActionPreference = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        $output = & $godot `
            --path $ProjectPath `
            --windowed `
            --resolution 1280x720 `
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
    $okMarker = "feedback20_dc_phantom_kick_cutin_visual_qa: ok"
    if (
        $exitCode -ne 0 `
        -or $seriousErrors.Count -gt 0 `
        -or -not $outputText.Contains($okMarker) `
        -or -not (Test-Path -LiteralPath $lastActiveCapture -PathType Leaf) `
        -or -not (Test-Path -LiteralPath $releasedCapture -PathType Leaf)
    ) {
        Write-Host "Feedback20 DC cut-in visual QA log preserved for triage: $logPath"
        if ($exitCode -ne 0) { throw "$qaPath failed with exit code $exitCode" }
        if ($seriousErrors.Count -gt 0) { throw "$qaPath emitted a Godot error despite exit code 0" }
        throw "$qaPath did not emit its terminal marker or both captures"
    }
    Remove-Item -LiteralPath $logPath -Force
    Write-Host "Feedback20 DC Phantom Kick cut-in Vulkan visual QA passed."
    Write-Host $lastActiveCapture
    Write-Host $releasedCapture
}
finally {
    Restore-GodotValidationPriority -Context $validationPriorityContext
}
