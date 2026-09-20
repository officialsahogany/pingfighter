param(
    [string]$GodotExe = "",
    [switch]$CaptureMotion,
    [string]$ReferenceRenderer = "",
    [string]$WindowPosition = "",
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
)

$ErrorActionPreference = "Stop"

. (Join-Path $PSScriptRoot "assert_no_interactive_godot_game.ps1")
$validationPriorityContext = $null
try {
    $validationPriorityContext = Assert-NoInteractiveGodotGame `
        -ProjectPath $ProjectPath `
        -OperationName "Scoreboard victory azalea petals Vulkan visual QA" `
        -AllowDuringPlay

    . (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
    . (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $qaPath = "res://tests/scoreboard_victory_azalea_petals_visual_qa.gd"
    $logDir = Join-Path $ProjectPath ".godot\codex_logs"
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $logPath = Join-Path $logDir ("scoreboard_victory_azalea_petals_visual_qa_{0}_{1}.log" -f $PID, [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff"))

    $qaArgs = @()
    if ($CaptureMotion) { $qaArgs += "--azalea-motion" }
    if ($ReferenceRenderer) { $qaArgs += "--azalea-reference=$ReferenceRenderer" }
    if ($qaArgs.Count -gt 0) { $qaArgs = @("--") + $qaArgs }
    $windowArgs = @()
    if ($WindowPosition) { $windowArgs = @("--position", $WindowPosition) }
    $previousErrorActionPreference = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        $output = & $godot `
            --path $ProjectPath `
            --windowed `
            --resolution 760x750 `
            --rendering-method mobile `
            --rendering-driver vulkan `
            --log-file $logPath `
            -s $qaPath @windowArgs @qaArgs 2>&1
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
        -or -not $outputText.Contains("scoreboard_victory_azalea_petals_visual_qa: captures=4") `
        -or -not $outputText.Contains("scoreboard_victory_azalea_petals_visual_qa: ok") `
        -or ($ReferenceRenderer -and -not $outputText.Contains("azalea_original_parity: captures=2"))
    ) {
        throw "Scoreboard victory azalea petals visual QA failed: exit=$exitCode serious=$($seriousErrors.Count) log=$logPath"
    }
    Write-Output "SCOREBOARD_VICTORY_AZALEA_PETALS_VISUAL_QA_OK exit=$exitCode serious=0 captures=4 log=$logPath"
}
finally {
    Restore-GodotValidationPriority -Context $validationPriorityContext
}
