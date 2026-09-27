param(
    [string]$GodotExe = "",
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path,
    [string]$OutputDir = ""
)

# 벼리 Thor Shield pose QA capture: production player sprite renderer + shield
# overlay across raise / guard / swing / fold, with the ball hitbox marked.
# The window is parked off-screen and never takes focus.
$ErrorActionPreference = "Stop"

. (Join-Path $PSScriptRoot "assert_no_interactive_godot_game.ps1")
. (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
. (Join-Path $PSScriptRoot "godot_output_classifier.ps1")

$validationPriorityContext = $null
try {
    $validationPriorityContext = Assert-NoInteractiveGodotGame `
        -ProjectPath $ProjectPath `
        -OperationName "Blacksmith Thor Shield pose capture" `
        -AllowDuringPlay
    $godotPath = Resolve-GodotConsolePath -GodotExe $GodotExe
    if ([string]::IsNullOrWhiteSpace($OutputDir)) {
        $OutputDir = Join-Path $ProjectPath ".godot\codex_artifacts\blacksmith_thor_shield_pose"
    }
    New-Item -ItemType Directory -Force -Path $OutputDir | Out-Null
    $logDir = Join-Path $ProjectPath ".godot\codex_logs"
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $logPath = Join-Path $logDir (
        "blacksmith_thor_shield_pose_capture_{0}_{1}.log" -f $PID, [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff")
    )
    Assert-MeasurementLaneFree -OperationName "Blacksmith Thor Shield pose capture launch"
    $previousErrorActionPreference = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        $output = @(& $godotPath `
            --path $ProjectPath `
            --windowed `
            --resolution 1600x990 `
            --position -4000,100 `
            --rendering-driver vulkan `
            --log-file $logPath `
            -s res://tools/blacksmith_thor_shield_pose_capture.gd `
            -- "--capture-out=$OutputDir" 2>&1)
        $exitCode = $LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = $previousErrorActionPreference
    }
    $output | ForEach-Object { Write-Host $_ }
    $outputText = $output | Out-String
    $seriousErrors = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    if ($exitCode -ne 0 -or $seriousErrors.Count -gt 0 -or -not $outputText.Contains("blacksmith_thor_shield_pose_capture: ok")) {
        Write-Host "Blacksmith Thor Shield pose capture engine log preserved: $logPath"
        if ($exitCode -ne 0) {
            throw "Blacksmith Thor Shield pose capture failed with exit code $exitCode"
        }
        if ($seriousErrors.Count -gt 0) {
            throw "Blacksmith Thor Shield pose capture emitted a Godot error"
        }
        throw "Blacksmith Thor Shield pose capture did not emit its ok marker"
    }
    Remove-Item -LiteralPath $logPath -Force
    Write-Host "Blacksmith Thor Shield pose capture passed: $(Join-Path $OutputDir 'blacksmith_thor_shield_pose_capture.png')"
}
finally {
    Restore-GodotValidationPriority -Context $validationPriorityContext
}
