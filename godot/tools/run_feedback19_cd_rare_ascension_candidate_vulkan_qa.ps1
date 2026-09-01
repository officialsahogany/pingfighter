param(
    [string]$GodotExe = "",
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path,
    [ValidateSet("None", "CoreRim", "AlphaCleanup")]
    [string]$NegativeFixture = "None"
)

$ErrorActionPreference = "Stop"

. (Join-Path $PSScriptRoot "assert_no_interactive_godot_game.ps1")
$validationPriorityContext = $null
try {
    $validationPriorityContext = Assert-NoInteractiveGodotGame `
        -ProjectPath $ProjectPath `
        -OperationName "Feedback19 CD rare-ascension candidate Vulkan visual QA" `
        -AllowDuringPlay

    . (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
    . (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $qaPath = "res://tools/feedback19_cd_rare_ascension_candidate_visual_qa.gd"
    $logDir = Join-Path $ProjectPath ".godot\codex_logs"
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $logPath = Join-Path $logDir ("feedback19_cd_rare_ascension_candidate_visual_qa_{0}_{1}.log" -f $PID, [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff"))

    $previousErrorActionPreference = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        $godotArgs = @(
            "--path", $ProjectPath,
            "--windowed",
            "--rendering-method", "mobile",
            "--rendering-driver", "vulkan",
            "--log-file", $logPath,
            "-s", $qaPath
        )
        if ($NegativeFixture -ne "None") {
            $fixtureKey = switch ($NegativeFixture) {
                "CoreRim" { "core_rim" }
                "AlphaCleanup" { "alpha_cleanup" }
            }
            $godotArgs += @(
                "--",
                "--negative-fixture=$fixtureKey"
            )
        }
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
    if ($NegativeFixture -ne "None") {
        $expectedFailure = switch ($NegativeFixture) {
            "CoreRim" { "core_stabilize outer rim differs" }
            "AlphaCleanup" { "returning_light_step retained bottom alpha" }
        }
        if (
            $exitCode -eq 0 `
            -or -not $outputText.Contains("negative_fixture=$fixtureKey") `
            -or -not $outputText.Contains($expectedFailure)
        ) {
            throw "Negative fixture $NegativeFixture did not produce the expected RED"
        }
        Remove-Item -LiteralPath $logPath -Force
        if (-not (Get-ChildItem -LiteralPath $logDir -Force)) {
            Remove-Item -LiteralPath $logDir -Force
        }
        Write-Host "Feedback19 CD $NegativeFixture negative fixture produced expected RED."
        return
    }
    if (
        $exitCode -ne 0 `
        -or $seriousErrors.Count -gt 0 `
        -or -not $outputText.Contains("feedback19_cd_rare_ascension_candidate_visual_qa: rim_lock=ok core=8/8 limit=8/8") `
        -or -not $outputText.Contains("feedback19_cd_rare_ascension_candidate_visual_qa: alpha_cleanup=ok limit_break returning_light_step") `
        -or -not $outputText.Contains("feedback19_cd_rare_ascension_candidate_visual_qa: internal_motion=ok sheets=6 frames=8") `
        -or -not $outputText.Contains("feedback19_cd_rare_ascension_candidate_visual_qa: candidate_frame_advancement=ok") `
        -or -not $outputText.Contains("feedback19_cd_rare_ascension_candidate_visual_qa: runtime_1x=ok icon_px=64 vulkan=ok") `
        -or -not $outputText.Contains("feedback19_cd_rare_ascension_candidate_visual_qa: static_lod=ok frame=0 icon_px=32") `
        -or -not $outputText.Contains("feedback19_cd_rare_ascension_candidate_visual_qa: runtime_wiring=absent approval=pending") `
        -or -not $outputText.Contains("feedback19_cd_rare_ascension_candidate_visual_qa: ok")
    ) {
        Write-Host "Feedback19 CD candidate visual QA log preserved for triage: $logPath"
        if ($exitCode -ne 0) {
            throw "$qaPath failed with exit code $exitCode"
        }
        if ($seriousErrors.Count -gt 0) {
            throw "$qaPath emitted a Godot error despite exit code 0"
        }
        throw "$qaPath did not emit its Vulkan candidate-capture terminal markers"
    }
    Remove-Item -LiteralPath $logPath -Force
    if (-not (Get-ChildItem -LiteralPath $logDir -Force)) {
        Remove-Item -LiteralPath $logDir -Force
    }
    Write-Host "Feedback19 CD rare-ascension candidate Vulkan visual QA passed."
}
finally {
    Restore-GodotValidationPriority -Context $validationPriorityContext
}
