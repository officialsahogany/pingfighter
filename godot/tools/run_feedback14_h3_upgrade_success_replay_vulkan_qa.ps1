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
        -OperationName "Feedback14 H3 upgrade-success replay Vulkan visual QA" `
        -AllowDuringPlay

    . (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
    . (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    if ([string]::IsNullOrWhiteSpace($OutputDir)) {
        $OutputDir = Join-Path `
            $ProjectPath `
            ".godot\codex_artifacts\feedback14_h3_upgrade_success_replay"
    }
    New-Item -ItemType Directory -Force -Path $OutputDir | Out-Null
    $logDir = Join-Path $ProjectPath ".godot\codex_logs"
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $logPath = Join-Path $logDir (
        "feedback14_h3_upgrade_success_replay_visual_qa_{0}_{1}.log" -f `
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
            -s "res://tools/feedback14_h3_upgrade_success_replay_visual_qa.gd" `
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
    $ignitionPath = Join-Path `
        $OutputDir `
        "feedback14_h3_second_activation_ignition_1400x1050.png"
    $burstPath = Join-Path `
        $OutputDir `
        "feedback14_h3_second_activation_burst_1400x1050.png"
    $statusPath = Join-Path `
        $OutputDir `
        "feedback14_h3_second_activation_status.json"
    $expectedArtifacts = @($ignitionPath, $burstPath, $statusPath)
    $missingArtifacts = @($expectedArtifacts | Where-Object {
        -not (Test-Path -LiteralPath $_)
    })
    $status = $null
    $statusParseError = $null
    if (Test-Path -LiteralPath $statusPath) {
        try {
            $status = Get-Content -LiteralPath $statusPath -Raw | ConvertFrom-Json
        }
        catch {
            $statusParseError = $_.Exception.Message
        }
    }
    $statusValid = (
        $null -ne $status `
        -and [int]$status.captured_activation -eq 2 `
        -and [int]$status.state_serial_reused -eq 1 `
        -and [int]$status.first_activation_burst.activation_tween_start_count -eq 1 `
        -and [int]$status.first_activation_burst.burst_restart_count -eq 1 `
        -and [int]$status.second_activation_ignition.activation_tween_start_count -eq 2 `
        -and [int]$status.second_activation_burst.burst_restart_count -eq 2 `
        -and [int]$status.production_route.battle_scene_draw_count -ge 5 `
        -and [int]$status.production_route.battle_scene_input_event_count -ge 9 `
        -and -not [string]::IsNullOrWhiteSpace(
            [string]$status.production_route.success_fx_parent_name
        )
    )
    $captureCount = ([regex]::Matches(
        $outputText,
        "feedback14_h3_upgrade_success_replay_capture:"
    )).Count
    $sequenceMarker = (
        "feedback14_h3_upgrade_success_replay_visual_qa: " +
        "activation_sequence=first:1/1 second:2/2 serial=1"
    )
    $productionMarker = (
        "feedback14_h3_upgrade_success_replay_visual_qa: " +
        "production_drawer=true production_input=true"
    )
    $artifactMarker = (
        "feedback14_h3_upgrade_success_replay_visual_qa: " +
        "captures=2 status_json=1 replay=second_activation"
    )
    $okMarker = "feedback14_h3_upgrade_success_replay_visual_qa: ok"
    if (
        $exitCode -ne 0 `
        -or $seriousErrors.Count -gt 0 `
        -or $missingArtifacts.Count -gt 0 `
        -or $null -ne $statusParseError `
        -or -not $statusValid `
        -or $captureCount -ne 2 `
        -or -not $outputText.Contains($sequenceMarker) `
        -or -not $outputText.Contains($productionMarker) `
        -or -not $outputText.Contains($artifactMarker) `
        -or -not $outputText.Contains($okMarker)
    ) {
        Write-Host "Feedback14 H3 replay visual QA log preserved for triage: $logPath"
        if ($exitCode -ne 0) {
            throw "Feedback14 H3 replay visual QA failed with exit code $exitCode"
        }
        if ($seriousErrors.Count -gt 0) {
            throw "Feedback14 H3 replay visual QA emitted a Godot error despite exit code 0"
        }
        if ($missingArtifacts.Count -gt 0) {
            throw "Feedback14 H3 replay visual QA did not produce all expected artifacts"
        }
        if ($null -ne $statusParseError) {
            throw "Feedback14 H3 replay status JSON was invalid: $statusParseError"
        }
        if (-not $statusValid) {
            throw "Feedback14 H3 replay status JSON did not prove activation 2 counters"
        }
        throw "Feedback14 H3 replay visual QA did not emit all production markers"
    }
    Remove-Item -LiteralPath $logPath -Force
    if (-not (Get-ChildItem -LiteralPath $logDir -Force)) {
        Remove-Item -LiteralPath $logDir -Force
    }
    Write-Host "Feedback14 H3 upgrade-success replay Vulkan visual QA passed."
    Write-Host "Ignition capture: $ignitionPath"
    Write-Host "Burst capture: $burstPath"
    Write-Host "Replay status: $statusPath"
}
finally {
    Restore-GodotValidationPriority -Context $validationPriorityContext
}
