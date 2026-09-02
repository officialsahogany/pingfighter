param(
    [string]$GodotExe = "",
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path,
    [ValidateSet("A1", "A2", "All")]
    [string]$Mode = "All",
    [string]$OutputDir = "",
    [switch]$UnsafeIdleRequests
)

$ErrorActionPreference = "Stop"

. (Join-Path $PSScriptRoot "assert_no_interactive_godot_game.ps1")
. (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
. (Join-Path $PSScriptRoot "godot_output_classifier.ps1")

$validationPriorityContext = $null
try {
    $validationPriorityContext = Assert-NoInteractiveGodotGame `
        -ProjectPath $ProjectPath `
        -OperationName "Character-select stutter A Vulkan QA" `
        -AllowDuringPlay
    $godotPath = Resolve-GodotConsolePath -GodotExe $GodotExe
    if ([string]::IsNullOrWhiteSpace($OutputDir)) {
        $OutputDir = Join-Path $ProjectPath ".godot\codex_artifacts\stutter_a"
    }
    New-Item -ItemType Directory -Force -Path $OutputDir | Out-Null
    $logDir = Join-Path $ProjectPath ".godot\codex_logs"
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $modes = if ($Mode -eq "All") { @("A1", "A2") } else { @($Mode) }
    foreach ($currentMode in $modes) {
        $modeSlug = $currentMode.ToLowerInvariant()
        $runSlug = if ($UnsafeIdleRequests -and $currentMode -eq "A1") { "${modeSlug}_unsafe" } else { $modeSlug }
        $timestamp = [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff")
        $logPath = Join-Path $logDir (
            "character_select_stutter_a_{0}_{1}_{2}.log" -f $runSlug, $PID, $timestamp
        )
        $artifactPath = Join-Path $OutputDir (
            "character_select_stutter_a_{0}_{1}_{2}.txt" -f $runSlug, $PID, $timestamp
        )
        $previousErrorActionPreference = $ErrorActionPreference
        $ErrorActionPreference = "Continue"
        $userArgs = @("--stutter-a-mode=$modeSlug")
        if ($UnsafeIdleRequests -and $currentMode -eq "A1") {
            $userArgs += "--stutter-a-unsafe-idle-requests"
        }
        try {
            $output = @(& $godotPath `
                --path $ProjectPath `
                --windowed `
                --resolution 1400x1050 `
                --rendering-method mobile `
                --rendering-driver vulkan `
                --log-file $logPath `
                -s res://tests/character_select_stutter_a_vulkan_qa.gd `
                -- @userArgs 2>&1)
            $exitCode = $LASTEXITCODE
        }
        finally {
            $ErrorActionPreference = $previousErrorActionPreference
        }
        $output | ForEach-Object { Write-Host $_ }
        $output | Set-Content -LiteralPath $artifactPath -Encoding UTF8
        $outputText = $output | Out-String
        $seriousErrors = @($output | Where-Object {
            Test-GodotSeriousErrorLine -Line $_.ToString()
        })
        if (
            $exitCode -ne 0 `
            -or $seriousErrors.Count -gt 0 `
            -or -not $outputText.Contains("character_select_stutter_a_vulkan_qa: $currentMode") `
            -or -not $outputText.Contains("character_select_stutter_a_vulkan_qa: ok")
        ) {
            Write-Host "Character-select stutter A engine log preserved: $logPath"
            Write-Host "Character-select stutter A metrics preserved: $artifactPath"
            if ($exitCode -ne 0) {
                throw "Character-select stutter A $currentMode QA failed with exit code $exitCode"
            }
            if ($seriousErrors.Count -gt 0) {
                throw "Character-select stutter A $currentMode QA emitted a Godot error"
            }
            throw "Character-select stutter A $currentMode QA did not emit its required markers"
        }
        Remove-Item -LiteralPath $logPath -Force
        Write-Host "Character-select stutter A $currentMode Vulkan QA passed."
        Write-Host "Metrics: $artifactPath"
    }
    if (-not (Get-ChildItem -LiteralPath $logDir -Force)) {
        Remove-Item -LiteralPath $logDir -Force
    }
}
finally {
    Restore-GodotValidationPriority -Context $validationPriorityContext
}
