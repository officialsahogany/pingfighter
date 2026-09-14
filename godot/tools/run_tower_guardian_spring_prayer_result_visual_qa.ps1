param(
    [string]$GodotExe = "",
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
)
$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "assert_no_interactive_godot_game.ps1")
$validationPriorityContext = $null
$callerPriority = [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass
try {
    $validationPriorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName "Spring prayer result Vulkan QA" -AllowDuringPlay
    [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass = 'BelowNormal'
    if ([System.Diagnostics.Process]::GetCurrentProcess().PriorityClass -ne 'BelowNormal') {
        throw 'Spring prayer result Vulkan QA requires BelowNormal priority'
    }
    Write-Host 'Spring prayer result Vulkan QA: verified BelowNormal priority'
    . (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
    . (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $logDir = Join-Path $ProjectPath ".godot\codex_logs"
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $logPath = Join-Path $logDir ("spring_prayer_result_qa_{0}_{1}.log" -f $PID, [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff"))
    $previousErrorActionPreference = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        $output = & $godot --path $ProjectPath --windowed --resolution 2020x1246 --rendering-method mobile --rendering-driver vulkan --log-file $logPath -s res://tools/tower_guardian_spring_prayer_result_visual_qa.gd 2>&1
        $exitCode = $LASTEXITCODE
    } finally { $ErrorActionPreference = $previousErrorActionPreference }
    $output | ForEach-Object { Write-Host $_ }
    $errors = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    if ($exitCode -ne 0 -or $errors.Count -gt 0 -or -not (($output | Out-String).Contains("tower_guardian_spring_prayer_result_visual_qa: ok"))) {
        throw "Spring prayer result Vulkan QA failed: exit=$exitCode errors=$($errors.Count) log=$logPath"
    }
    Write-Host "Spring prayer result Vulkan QA passed: 12 captures, 6 portraits, dialogue exclusion and retirement. Log: $logPath"
} finally {
    Restore-GodotValidationPriority -Context $validationPriorityContext
    [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass = $callerPriority
}
