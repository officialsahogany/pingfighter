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
        -OperationName "Backlog EI-2 dash-orb state-atlas Vulkan visual QA" `
        -AllowDuringPlay

    . (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
    . (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $qaPath = "res://tools/backlog_ei2_dash_orb_state_atlas_visual_qa.gd"
    $logDir = Join-Path $ProjectPath ".godot\codex_logs"
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $logPath = Join-Path $logDir ("backlog_ei2_dash_orb_visual_qa_{0}_{1}.log" -f $PID, [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff"))
    if ([string]::IsNullOrWhiteSpace($OutputDir)) {
        $OutputDir = Join-Path $ProjectPath ".godot\codex_captures\backlog_ei2_dash_orb_1920x1080"
    }
    $captures = @(
        (Join-Path $OutputDir "dash_orb_state_atlas_6state_1920x1080.png"),
        (Join-Path $OutputDir "dash_orb_state_atlas_6state_110px_closeup.png"),
        (Join-Path $OutputDir "player_2_of_2_after.png"),
        (Join-Path $OutputDir "player_1_of_2_after.png"),
        (Join-Path $OutputDir "player_0_of_2_after.png"),
        (Join-Path $OutputDir "boss_1_of_1_after.png"),
        (Join-Path $OutputDir "boss_0_of_1_after.png"),
        (Join-Path $OutputDir "blocked_player_boss_after.png"),
        (Join-Path $OutputDir "before_81b6faad4_parent_vs_after_7state.png")
    )
    $previousErrorActionPreference = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        $output = & $godot `
            --path $ProjectPath `
            --windowed `
            --resolution 1920x1080 `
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
    $seriousErrors = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    $missingCaptures = @($captures | Where-Object { -not (Test-Path -LiteralPath $_ -PathType Leaf) })
    if (
        $exitCode -ne 0 `
        -or $seriousErrors.Count -gt 0 `
        -or -not $outputText.Contains("backlog_ei2_dash_orb_state_atlas_visual_qa: ok") `
        -or $missingCaptures.Count -gt 0
    ) {
        Write-Host "EI-2 dash-orb visual QA log preserved for triage: $logPath"
        if ($exitCode -ne 0) { throw "$qaPath failed with exit code $exitCode" }
        if ($seriousErrors.Count -gt 0) { throw "$qaPath emitted a Godot error despite exit code 0" }
        throw "$qaPath did not emit its terminal marker or all required captures"
    }
    Remove-Item -LiteralPath $logPath -Force
    if (-not (Get-ChildItem -LiteralPath $logDir -Force)) {
        Remove-Item -LiteralPath $logDir -Force
    }
    Write-Host "EI-2 dash-orb Vulkan visual QA passed: $OutputDir"
}
finally {
    Restore-GodotValidationPriority -Context $validationPriorityContext
}
