param(
    [string]$GodotExe = '',
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$priority = $null
$caller = [Diagnostics.Process]::GetCurrentProcess()
$originalPriority = $caller.PriorityClass
$previousOutput = [Environment]::GetEnvironmentVariable('STUTTER_H_HOST_PROBE_OUTPUT', 'Process')
$previousReverse = [Environment]::GetEnvironmentVariable('STUTTER_H_THREADED_CINEMATIC_BUILD_FIXTURE', 'Process')
try {
    $priority = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'Stutter H cinematic host Vulkan QA' -AllowDuringPlay
    $caller.PriorityClass = 'BelowNormal'
    if ($caller.PriorityClass -ne 'BelowNormal') { throw 'H host probe requires verified BelowNormal priority' }
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $runToken = 'stutter_h_host_{0}_{1}' -f $PID, [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff')
    $runRoot = Join-Path $ProjectPath ('.godot/codex_captures/' + $runToken)
    New-Item -ItemType Directory -Path $runRoot -Force | Out-Null
    $env:STUTTER_H_HOST_PROBE_OUTPUT = $runRoot
    [Environment]::SetEnvironmentVariable('STUTTER_H_THREADED_CINEMATIC_BUILD_FIXTURE', $null, 'Process')
    $logPath = Join-Path $runRoot 'godot.log'
    $previousError = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $output = & $godot --path $ProjectPath --windowed --resolution 760x750 --rendering-method mobile --rendering-driver vulkan --log-file $logPath -s res://tools/stutter_h_cinematic_host_probe.gd 2>&1
        $engineExit = $LASTEXITCODE
    } finally { $ErrorActionPreference = $previousError }
    $output | ForEach-Object { Write-Output $_ }
    $serious = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    if ($engineExit -ne 0 -or $serious.Count -gt 0 -or -not ($output | Out-String).Contains('stutter_h_cinematic_host_probe: ok')) {
        throw "H host probe failed: exit=$engineExit serious=$($serious.Count) output=$runRoot"
    }
    Write-Output "STUTTER_H_HOST_OK exit=0 acceptance=targeted_functional_only output=$runRoot"
} finally {
    [Environment]::SetEnvironmentVariable('STUTTER_H_HOST_PROBE_OUTPUT', $previousOutput, 'Process')
    [Environment]::SetEnvironmentVariable('STUTTER_H_THREADED_CINEMATIC_BUILD_FIXTURE', $previousReverse, 'Process')
    Restore-GodotValidationPriority -Context $priority
    if ($caller.PriorityClass -ne $originalPriority) { $caller.PriorityClass = $originalPriority }
    if ($caller.PriorityClass -ne $originalPriority) { throw 'H host probe caller priority restoration failed' }
}
