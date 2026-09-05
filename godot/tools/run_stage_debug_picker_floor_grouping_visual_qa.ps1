param(
    [string]$GodotExe = "",
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path,
    [string]$OutputDir = ""
)

$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "assert_no_interactive_godot_game.ps1")
$validationPriorityContext = $null
try {
    $validationPriorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName "F5 floor grouping Vulkan QA" -AllowDuringPlay
    . (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
    . (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $runToken = "{0}_{1}" -f $PID, [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff")
    $logDir = Join-Path $ProjectPath ".godot/codex_logs"
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $logPath = Join-Path $logDir ("stage_debug_picker_floor_grouping_{0}.log" -f $runToken)
    if ([string]::IsNullOrWhiteSpace($OutputDir)) {
        $OutputDir = Join-Path $ProjectPath (".godot/codex_captures/stage_debug_picker_{0}" -f $runToken)
    }
    $previousErrorActionPreference = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        $output = & $godot --path $ProjectPath --windowed --resolution 760x750 --rendering-method mobile --rendering-driver vulkan --log-file $logPath --script res://tools/stage_debug_picker_floor_grouping_visual_qa.gd -- "--output-dir=$OutputDir" 2>&1
        $exitCode = $LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = $previousErrorActionPreference
    }
    $output | ForEach-Object { Write-Host $_ }
    $outputText = $output | Out-String
    $errors = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    if ($exitCode -ne 0 -or $errors.Count -gt 0 -or -not $outputText.Contains("stage_debug_picker_floor_grouping_visual_qa: ok") -or -not $outputText.Contains("captures=3 production_f5=3 overlay_draw=3") -or $outputText -notmatch "Vulkan") {
        throw "F5 Vulkan QA failed: exit=$exitCode errors=$($errors.Count) log=$logPath"
    }
    foreach ($locale in @("ko", "en", "ja")) {
        if (-not (Test-Path -LiteralPath (Join-Path $OutputDir "f5_full_$locale.png"))) {
            throw "Missing F5 capture: $locale"
        }
    }
    Write-Host "F5 floor grouping Vulkan QA passed. Captures: $OutputDir"
}
finally {
    Restore-GodotValidationPriority -Context $validationPriorityContext
}
