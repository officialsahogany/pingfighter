# Dot-sourced by run_live_play_report.ps1. Read-only process observation; no Godot.
function Get-LiveCpuPoint {
    $processes = @{}
    $unreadable = 0
    foreach ($process in [Diagnostics.Process]::GetProcesses()) {
        try {
            if ($process.Id -eq 0) { continue } # Idle is not CPU work.
            $key = '{0}:{1}' -f $process.Id, $process.StartTime.ToUniversalTime().Ticks
            $processes[$key] = @{ pid = $process.Id; name = $process.ProcessName;
                seconds = $process.TotalProcessorTime.TotalSeconds }
        }
        catch { $unreadable++ } # Protected or already-exited processes.
        finally { $process.Dispose() }
    }
    $system = [LivePlayCpuClock]::Read()
    return @{ wall = [datetimeoffset]::UtcNow.ToUnixTimeMilliseconds() / 1000.0;
        tick = [Diagnostics.Stopwatch]::GetTimestamp(); system = $system;
        processes = $processes; unreadable = $unreadable }
}

function Get-LiveCpuInterval($Before, $After) {
    $elapsed = ($After.tick - $Before.tick) / [double][Diagnostics.Stopwatch]::Frequency
    $capacity = ($After.system[1] + $After.system[2] - $Before.system[1] - $Before.system[2]) / 1e7
    if ($capacity -le 0 -or $elapsed -le 0) { throw 'CPU clock did not advance' }
    $idle = ($After.system[0] - $Before.system[0]) / 1e7
    $total = [Math]::Max(0.0, [Math]::Min(100.0, 100 * (1 - $idle / $capacity)))
    $rows = @()
    $newProcesses = 0
    foreach ($key in $After.processes.Keys) {
        if (-not $Before.processes.ContainsKey($key)) { $newProcesses++; continue }
        $now = $After.processes[$key]
        $delta = $now.seconds - $Before.processes[$key].seconds
        if ($delta -lt 0) { continue }
        $rows += [pscustomobject]@{ pid = $now.pid; name = $now.name;
            cpu_pct = [Math]::Min(100.0, 100 * $delta / $capacity);
            godot = [bool]($now.name -match '^(Godot($|[_.-])|pingfighter$)') }
    }
    $external = 0.0
    $accounted = 0.0
    foreach ($row in $rows) {
        $accounted += $row.cpu_pct
        if (-not $row.godot) { $external += $row.cpu_pct }
    }
    $clockOk = [Math]::Abs(($After.wall - $Before.wall) - $elapsed) -lt 0.25
    return [ordered]@{ schema = 1; start_wall = $Before.wall; wall = $After.wall;
        elapsed_seconds = $elapsed; total_cpu_pct = $total;
        external_cpu_pct = $(if ($clockOk) { [Math]::Min(100.0, $external) } else { $null });
        top_processes = @($rows | Sort-Object @{Expression='cpu_pct';Descending=$true}, pid | Select-Object -First 5);
        observed_processes = $rows.Count; unreadable_processes = $After.unreadable;
        new_processes = $newProcesses; exited_processes = @($Before.processes.Keys | Where-Object { -not $After.processes.ContainsKey($_) }).Count;
        unattributed_cpu_pct = [Math]::Max(0.0, $total - $accounted); clock_valid = $clockOk }
}

function Watch-LiveContention {
    param([string]$Path, [string]$StopFile, [double]$Seconds = 0)
    if (-not ('LivePlayCpuClock' -as [type])) {
        Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class LivePlayCpuClock {
    [DllImport("kernel32.dll", SetLastError=true)]
    static extern bool GetSystemTimes(out long idle, out long kernel, out long user);
    public static long[] Read() {
        long idle, kernel, user;
        if (!GetSystemTimes(out idle, out kernel, out user))
            throw new System.ComponentModel.Win32Exception(Marshal.GetLastWin32Error());
        return new long[] { idle, kernel, user };
    }
}
'@
    }
    if ([Environment]::ProcessorCount -gt 64) { throw 'Watch requires a single Windows processor group (<=64 logical CPUs)' }
    $watchProcess = [Diagnostics.Process]::GetCurrentProcess()
    $callerPriority = $watchProcess.PriorityClass
    $writer = $null
    try {
        $watchProcess.PriorityClass = [Diagnostics.ProcessPriorityClass]::BelowNormal
        if ($watchProcess.PriorityClass -ne [Diagnostics.ProcessPriorityClass]::BelowNormal) { throw 'Cannot verify Watch BelowNormal priority' }
        $writer = [IO.StreamWriter]::new($Path, $false, [Text.UTF8Encoding]::new($false))
        $writer.AutoFlush = $true
        $before = Get-LiveCpuPoint
        $timer = [Diagnostics.Stopwatch]::StartNew()
        $next = 2.0
        while (-not (Test-Path -LiteralPath $StopFile)) {
            if ($Seconds -gt 0 -and $next -gt $Seconds) { break }
            while ($timer.Elapsed.TotalSeconds -lt $next -and -not (Test-Path -LiteralPath $StopFile)) {
                Start-Sleep -Milliseconds 100
            }
            if (Test-Path -LiteralPath $StopFile) { break }
            $after = Get-LiveCpuPoint
            $row = Get-LiveCpuInterval $before $after
            $row.observer_priority = $watchProcess.PriorityClass.ToString()
            $writer.WriteLine(($row | ConvertTo-Json -Depth 5 -Compress))
            $before = $after
            $next += 2.0
        }
    }
    finally {
        if ($writer) { $writer.Dispose() }
        $watchProcess.PriorityClass = $callerPriority
        $watchProcess.Dispose()
    }
}
