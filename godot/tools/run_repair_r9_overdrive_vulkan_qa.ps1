param(
    [string]$GodotExe = "",
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path,
    [switch]$Capture,
    [switch]$VerboseEngine,
    [switch]$RequireZeroObjectLeaks
)
$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "assert_no_interactive_godot_game.ps1")
. (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
. (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
$validationPriorityContext = $null
$originalPriority = [Diagnostics.Process]::GetCurrentProcess().PriorityClass
try {
    $validationPriorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName "R9 Overdrive Vulkan QA" -AllowDuringPlay
    [Diagnostics.Process]::GetCurrentProcess().PriorityClass = 'BelowNormal'
    if ([Diagnostics.Process]::GetCurrentProcess().PriorityClass -ne 'BelowNormal') { throw "R9 QA priority verification failed" }
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $qaName = if ($Capture) { "repair_r9_overdrive_visual_qa" } else { "smasher_overdrive_cutin_smoke" }
    $qaPath = if ($Capture) { "res://tools/$qaName.gd" } else { "res://tests/$qaName.gd" }
    $logDir = Join-Path $ProjectPath ".tmp/r9"
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $logPath = Join-Path $logDir ("{0}_{1}_{2}.log" -f $qaName, $PID, [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff"))
    $previousErrorActionPreference = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        $engineOptions = @()
        if ($VerboseEngine) { $engineOptions += '--verbose' }
        $output = & $godot @engineOptions --path $ProjectPath --windowed --resolution 760x750 --rendering-method mobile --rendering-driver vulkan --log-file $logPath --script $qaPath 2>&1
        $exitCode = $LASTEXITCODE
    } finally { $ErrorActionPreference = $previousErrorActionPreference }
    $output | ForEach-Object { Write-Host $_ }
    $errors = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    $leaks = @($output | Where-Object { Test-GodotLeakDiagnosticLine -Line $_.ToString() })
    Write-Host "R9 Vulkan diagnostics: engine_exit=$exitCode serious_errors=$($errors.Count) leak_diagnostics=$($leaks.Count)"
    if ($exitCode -ne 0 -or $errors.Count -gt 0 -or ($RequireZeroObjectLeaks -and $leaks.Count -gt 0) -or -not ($output | Out-String).Contains("${qaName}: ok")) {
        throw "R9 Vulkan QA failed: exit=$exitCode serious_errors=$($errors.Count); log=$logPath"
    }
    Write-Host "R9 Overdrive Vulkan QA passed: $qaName; log=$logPath"
} finally {
    Restore-GodotValidationPriority -Context $validationPriorityContext
    [Diagnostics.Process]::GetCurrentProcess().PriorityClass = $originalPriority
}
