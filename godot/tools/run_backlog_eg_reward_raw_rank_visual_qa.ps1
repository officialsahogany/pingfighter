param(
    [string]$GodotExe = "",
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
)

$ErrorActionPreference = "Stop"

. (Join-Path $PSScriptRoot "assert_no_interactive_godot_game.ps1")
$validationPriorityContext = $null
$previousVisualMode = [Environment]::GetEnvironmentVariable(
    "BACKLOG_EG_REWARD_RAW_RANK_VISUAL_QA",
    "Process"
)
try {
    $validationPriorityContext = Assert-NoInteractiveGodotGame `
        -ProjectPath $ProjectPath `
        -OperationName "Backlog EG reward raw-rank Vulkan visual QA" `
        -AllowDuringPlay

    . (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
    . (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $qaPath = "res://tests/feedback18_bd1_reward_upgrade_raw_projection_smoke.gd"
    $logDir = Join-Path $ProjectPath ".godot\codex_logs"
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $logPath = Join-Path $logDir ("backlog_eg_reward_raw_rank_visual_qa_{0}_{1}.log" -f $PID, [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff"))
    [Environment]::SetEnvironmentVariable(
        "BACKLOG_EG_REWARD_RAW_RANK_VISUAL_QA",
        "1",
        "Process"
    )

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
    $marker = "backlog_eg_reward_raw_rank_visual_qa: badge_raw=1 effective=3 production_draw=1 vulkan=1"
    if (
        $exitCode -ne 0 `
        -or $seriousErrors.Count -gt 0 `
        -or -not $outputText.Contains($marker) `
        -or -not $outputText.Contains("feedback18_bd1_reward_upgrade_raw_projection_smoke: ok")
    ) {
        Write-Host "Backlog EG reward raw-rank visual QA log preserved for triage: $logPath"
        if ($exitCode -ne 0) {
            throw "$qaPath failed with exit code $exitCode"
        }
        if ($seriousErrors.Count -gt 0) {
            throw "$qaPath emitted a Godot error despite exit code 0"
        }
        throw "$qaPath did not emit the raw-rank Vulkan capture marker"
    }
    Remove-Item -LiteralPath $logPath -Force
    if (-not (Get-ChildItem -LiteralPath $logDir -Force)) {
        Remove-Item -LiteralPath $logDir -Force
    }
    Write-Host "Backlog EG reward raw-rank Vulkan visual QA passed."
}
finally {
    [Environment]::SetEnvironmentVariable(
        "BACKLOG_EG_REWARD_RAW_RANK_VISUAL_QA",
        $previousVisualMode,
        "Process"
    )
    Restore-GodotValidationPriority -Context $validationPriorityContext
}
