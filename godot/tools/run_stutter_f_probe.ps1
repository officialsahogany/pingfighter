param(
    [Parameter(Mandatory = $true)][string]$GodotExe,
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path,
    [ValidateSet("reward", "battle")][string]$Probe = "reward",
    [string[]]$ProbeArguments = @(),
    [switch]$RewardCacheReverse,
    [switch]$CompanionPrewarmReverse
)

$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "assert_no_interactive_godot_game.ps1")
. (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
. (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
$validationPriorityContext = $null
$caller = [Diagnostics.Process]::GetCurrentProcess()
$originalPriority = $caller.PriorityClass
$environmentNames = @("APPDATA", "STUTTER_F_PROBE_OUTPUT", "STUTTER_F3_REWARD_CACHE_REVERSE", "STUTTER_F4_LINGPET_TRANSITION_PREWARM_REVERSE", "PINGFIGHTER_BATTLE_PERF_LOG", "PINGFIGHTER_BATTLE_PERF_DETAIL", "PINGFIGHTER_BATTLE_PERF_SAMPLES", "PINGFIGHTER_BATTLE_PERF_RING", "PINGFIGHTER_BATTLE_PERF_INTERVAL_SEC")
$previousEnvironment = @{}
foreach ($name in $environmentNames) {
    $previousEnvironment[$name] = [Environment]::GetEnvironmentVariable($name, "Process")
}
$runToken = "stutter_f_probe_{0}_{1}_{2}" -f $Probe, $PID, [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff")
$runRoot = Join-Path $ProjectPath (".godot\codex_captures\" + $runToken)
try {
    $validationPriorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName "Stutter F isolated diagnostic probe" -AllowDuringPlay
    if ($caller.PriorityClass -notin @("BelowNormal", "Idle")) { $caller.PriorityClass = "BelowNormal" }
    if ($caller.PriorityClass -notin @("BelowNormal", "Idle")) { throw "BelowNormal validation priority required" }
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    New-Item -ItemType Directory -Path $runRoot -Force | Out-Null
    $userData = Join-Path $runRoot "userdata"
    New-Item -ItemType Directory -Path $userData -Force | Out-Null
    $companions = @(Get-CimInstance Win32_Process -Filter "Name LIKE 'Godot%'" | Where-Object { $_.CommandLine -notmatch '_console.exe' })
    Write-Output ("STUTTER_F_PROBE_START probe={0} priority={1} companion_processes={2} output={3}" -f $Probe, $caller.PriorityClass, $companions.Count, $runRoot)
    $env:APPDATA = $userData
    $env:STUTTER_F_PROBE_OUTPUT = $runRoot
    $env:STUTTER_F3_REWARD_CACHE_REVERSE = [string][int]$RewardCacheReverse.IsPresent
    $env:STUTTER_F4_LINGPET_TRANSITION_PREWARM_REVERSE = [string][int]$CompanionPrewarmReverse.IsPresent
    $env:PINGFIGHTER_BATTLE_PERF_LOG = "1"
    $env:PINGFIGHTER_BATTLE_PERF_DETAIL = "1"
    $env:PINGFIGHTER_BATTLE_PERF_SAMPLES = "1"
    $env:PINGFIGHTER_BATTLE_PERF_RING = "1"
    $env:PINGFIGHTER_BATTLE_PERF_INTERVAL_SEC = "2"
    $scriptPath = "res://tools/stutter_f_{0}_perf_probe.gd" -f $Probe
    $logPath = Join-Path $runRoot "godot.log"
    $arguments = @("--path", $ProjectPath, "--windowed", "--resolution", "760x750", "--rendering-method", "mobile", "--rendering-driver", "vulkan", "--log-file", $logPath, "-s", $scriptPath, "--") + $ProbeArguments
    $previousErrorAction = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try { $output = & $godot @arguments 2>&1; $exitCode = $LASTEXITCODE }
    finally { $ErrorActionPreference = $previousErrorAction }
    $output | Where-Object { $_.ToString() -match '^\[StutterF|^stutter_f_|^Godot Engine|^Vulkan|^SCRIPT ERROR:|^ERROR:' } | Select-Object -Unique | ForEach-Object { Write-Output $_ }
    $seriousErrors = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    $marker = "stutter_f_{0}_perf_probe: ok" -f $Probe
    if ($exitCode -ne 0 -or $seriousErrors.Count -gt 0 -or -not ($output | Out-String).Contains($marker)) {
        throw "Stutter F probe failed: exit=$exitCode serious=$($seriousErrors.Count) log=$logPath"
    }
    # A successful collection is not a performance gate. Concurrency, thresholds,
    # reverse effects and pixel comparisons are checked separately in the report.
    Write-Output ("STUTTER_F_PROBE_OK exit={0} companion_processes={1} acceptance=diagnostic_only output={2}" -f $exitCode, $companions.Count, $runRoot)
}
finally {
    foreach ($name in $environmentNames) {
        [Environment]::SetEnvironmentVariable($name, $previousEnvironment[$name], "Process")
    }
    Restore-GodotValidationPriority -Context $validationPriorityContext
    if ($caller.PriorityClass -ne $originalPriority) { $caller.PriorityClass = $originalPriority }
    if ($caller.PriorityClass -ne $originalPriority) { throw "Caller priority restoration failed" }
}
