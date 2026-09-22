param(
    [string]$GodotExe = "",
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path,
    [string]$OutputDir = ""
)

$ErrorActionPreference = "Stop"

. (Join-Path $PSScriptRoot "assert_no_interactive_godot_game.ps1")
$validationPriorityContext = $null
$previousOutputDir = [Environment]::GetEnvironmentVariable("COMMANDO_SUPPLY_SKYSHIP_QA_DIR", "Process")
try {
    $validationPriorityContext = Assert-NoInteractiveGodotGame `
        -ProjectPath $ProjectPath `
        -OperationName "Commando supply skyship Vulkan visual QA" `
        -AllowDuringPlay

    . (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
    . (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $qaPath = "res://tools/commando_supply_skyship_visual_qa.gd"
    $logDir = Join-Path $ProjectPath ".godot\codex_logs"
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $logPath = Join-Path $logDir ("commando_supply_skyship_visual_qa_{0}_{1}.log" -f $PID, [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff"))
    if ($OutputDir -ne "") {
        [Environment]::SetEnvironmentVariable("COMMANDO_SUPPLY_SKYSHIP_QA_DIR", $OutputDir, "Process")
    }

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
    if (
        $exitCode -ne 0 `
        -or $seriousErrors.Count -gt 0 `
        -or -not $outputText.Contains("commando_supply_skyship_visual_qa: ok") `
        -or -not $outputText.Contains("vulkan=1")
    ) {
        throw "Commando supply skyship Vulkan visual QA failed (exit $exitCode)"
    }
    Write-Host "Commando supply skyship Vulkan visual QA passed."
}
finally {
    [Environment]::SetEnvironmentVariable("COMMANDO_SUPPLY_SKYSHIP_QA_DIR", $previousOutputDir, "Process")
    Restore-GodotValidationPriority -Context $validationPriorityContext
}
