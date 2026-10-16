# Dot-sourced by run_live_play_report.ps1. Read-only process observation; no Godot.
. (Join-Path $PSScriptRoot 'measurement_cpu.ps1')
function Get-LiveCpuPoint {
    $point = [LivePlayCpuClock]::Point()
    $point.logical_processors = [MeasurementCpuNative]::Count()
    return $point
}

function Get-LiveCpuInterval($Before, $After, [switch]$NoTop) {
    $elapsed = ($After.tick - $Before.tick) / [double][Diagnostics.Stopwatch]::Frequency
    $capacity = ($After.system[1] + $After.system[2] - $Before.system[1] - $Before.system[2]) / 1e7
    if ($capacity -le 0 -or $elapsed -le 0) { throw 'CPU clock did not advance' }
    $idle = ($After.system[0] - $Before.system[0]) / 1e7
    $total = [Math]::Max(0.0, [Math]::Min(100.0, 100 * (1 - $idle / $capacity)))
    $rows = @()
    $newProcesses = 0
    $external = 0.0
    $externalSeconds = 0.0
    $accounted = 0.0
    $observed = 0
    foreach ($key in $After.processes.Keys) {
        if (-not $Before.processes.ContainsKey($key)) { $newProcesses++; continue }
        $now = $After.processes[$key]
        $delta = $now.seconds - $Before.processes[$key].seconds
        if ($delta -lt 0) { continue }
        $cpu = [Math]::Min(100.0, 100 * $delta / $capacity)
        $godot = [bool]($now.name -match '^(Godot($|[_.-])|pingfighter$)')
        $accounted += $cpu
        if (-not $godot) { $external += $cpu; $externalSeconds += $delta }
        $observed++
        if (-not $NoTop) { $rows += [pscustomobject]@{ pid = $now.pid; name = $now.name; cpu_pct = $cpu; godot = $godot } }
    }
    $clockOk = [Math]::Abs(($After.wall - $Before.wall) - $elapsed) -lt 0.25
    return [ordered]@{ schema = 1; start_wall = $Before.wall; wall = $After.wall;
        elapsed_seconds = $elapsed; total_cpu_pct = $total;
        external_cpu_pct = $(if ($clockOk) { [Math]::Min(100.0, $external) } else { $null });
        external_cpu_cores = $(if ($clockOk) { $externalSeconds / $elapsed } else { $null });
        logical_processors = $(if ($After.ContainsKey('logical_processors')) { $After.logical_processors } else { $null });
        top_processes = @($rows | Sort-Object @{Expression='cpu_pct';Descending=$true}, pid | Select-Object -First 5);
        observed_processes = $observed; unreadable_processes = $After.unreadable;
        new_processes = $newProcesses; exited_processes = @($Before.processes.Keys | Where-Object { -not $After.processes.ContainsKey($_) }).Count;
        unattributed_cpu_pct = [Math]::Max(0.0, $total - $accounted); clock_valid = $clockOk }
}

function Convert-LiveDeviceSample($Sample) {
    # PhysicalDisk(_Total) includes all processes and kernel I/O. Process I/O
    # also includes non-disk traffic and cannot substitute for this axis.
    $result = @{ wall = ([datetimeoffset]$Sample.Timestamp).ToUnixTimeMilliseconds() / 1000.0 }
    foreach ($spec in @(@('gpu_engine_pct', '*\gpu engine(*)\utilization percentage'),
                        @('disk_read_bytes_sec', '*\physicaldisk(_total)\disk read bytes/sec'),
                        @('disk_write_bytes_sec', '*\physicaldisk(_total)\disk write bytes/sec'))) {
        $values = @($Sample.CounterSamples | Where-Object { $_.Path -like $spec[1] })
        $valid = @($values | Where-Object { $_.Status -eq 0 -and -not [double]::IsNaN($_.CookedValue) -and
            -not [double]::IsInfinity($_.CookedValue) -and $_.CookedValue -ge 0 })
        $result[$spec[0]] = if ($values.Count -gt 0 -and $valid.Count -eq $values.Count) {
            [double](($valid | Measure-Object -Property CookedValue -Sum).Sum)
        } else { $null }
    }
    # Engine sums may exceed 100%; do not clamp independent engines.
    return $result
}

function Watch-LiveContention {
    param([string]$Path, [string]$StopFile, [double]$Seconds = 0, [int]$MeasureProcessId = 0)
    Initialize-MeasurementCpu
    if (-not ('LivePlayCpuClock' -as [type])) {
        Add-Type -TypeDefinition @'
using System;
using System.Collections;
using System.Diagnostics;
using System.Runtime.InteropServices;
public static class LivePlayCpuClock {
    [DllImport("kernel32.dll", SetLastError=true)]
    static extern bool GetSystemTimes(out long idle, out long kernel, out long user);
    [DllImport("kernel32.dll")]
    static extern IntPtr OpenProcess(uint access, bool inherit, int pid);
    [DllImport("kernel32.dll")]
    static extern bool GetProcessTimes(IntPtr process, out long created, out long exited, out long kernel, out long user);
    [DllImport("kernel32.dll")]
    static extern bool CloseHandle(IntPtr handle);
    public static long[] Read() {
        long idle, kernel, user;
        if (!GetSystemTimes(out idle, out kernel, out user))
            throw new System.ComponentModel.Win32Exception(Marshal.GetLastWin32Error());
        return new long[] { idle, kernel, user };
    }
    public static Hashtable Point() {
        var processes = new Hashtable(); int unreadable = 0;
        foreach (var process in Process.GetProcesses()) {
            IntPtr handle = IntPtr.Zero;
            try {
                if (process.Id == 0) continue;
                handle = OpenProcess(0x1000, false, process.Id);
                long created, exited, kernel, user;
                if (handle == IntPtr.Zero || !GetProcessTimes(handle, out created, out exited, out kernel, out user)) {
                    unreadable++; continue;
                }
                processes[process.Id + ":" + created] = new Hashtable {
                    {"pid", process.Id}, {"name", process.ProcessName}, {"seconds", (kernel + user) / 1e7}
                };
            } catch { unreadable++; }
            finally { if (handle != IntPtr.Zero) CloseHandle(handle); process.Dispose(); }
        }
        var system = Read();
        return new Hashtable { {"wall", DateTimeOffset.UtcNow.ToUnixTimeMilliseconds() / 1000.0},
            {"tick", Stopwatch.GetTimestamp()}, {"system", system}, {"processes", processes}, {"unreadable", unreadable} };
    }
}
'@
    }
    if ([Environment]::ProcessorCount -gt 64) { throw 'Watch requires a single Windows processor group (<=64 logical CPUs)' }
    $watchProcess = [Diagnostics.Process]::GetCurrentProcess()
    $callerPriority = $watchProcess.PriorityClass
    $writer = $null
    $deviceWorker = $null
    try {
        $watchProcess.PriorityClass = [Diagnostics.ProcessPriorityClass]::BelowNormal
        if ($watchProcess.PriorityClass -ne [Diagnostics.ProcessPriorityClass]::BelowNormal) { throw 'Cannot verify Watch BelowNormal priority' }
        $writer = [IO.StreamWriter]::new($Path, $false, [Text.UTF8Encoding]::new($false))
        $writer.AutoFlush = $true
        # Get-Counter can block for seconds. Isolate it from the 200ms CPU clock.
        $deviceQueue = [Collections.Concurrent.ConcurrentQueue[object]]::new()
        $deviceWorker = [powershell]::Create()
        [void]$deviceWorker.AddScript({
            param($queue, $helper)
            . $helper
            $previousWall = $null
            Get-Counter -Counter '\GPU Engine(*)\Utilization Percentage',
                '\PhysicalDisk(_Total)\Disk Read Bytes/sec', '\PhysicalDisk(_Total)\Disk Write Bytes/sec' `
                -Continuous -SampleInterval 1 -ErrorAction SilentlyContinue | ForEach-Object {
                    $point = Convert-LiveDeviceSample $_
                    if ($null -ne $previousWall -and $point.wall -gt $previousWall) {
                        $point.start_wall = $previousWall
                        $queue.Enqueue($point)
                    }
                    $previousWall = $point.wall
                }
        }).AddArgument($deviceQueue).AddArgument($PSCommandPath)
        $deviceTask = $deviceWorker.BeginInvoke()
        $before = Get-LiveCpuPoint
        $setBefore = if ($MeasureProcessId) { Get-MeasurementCpuPoint -ProcessId $MeasureProcessId } else { $null }
        $subBefore = $before
        $subSamples = [Collections.Generic.List[object]]::new()
        $timer = [Diagnostics.Stopwatch]::StartNew()
        $nextSub = 0.2
        $next = 2.0
        while (-not (Test-Path -LiteralPath $StopFile)) {
            if ($Seconds -gt 0 -and $next -gt $Seconds) { break }
            while ($timer.Elapsed.TotalSeconds -lt $nextSub -and -not (Test-Path -LiteralPath $StopFile)) {
                Start-Sleep -Milliseconds 10
            }
            if (Test-Path -LiteralPath $StopFile) { break }
            $after = Get-LiveCpuPoint
            $sub = Get-LiveCpuInterval $subBefore $after -NoTop
            $subSamples.Add(@{ start_wall=$sub.start_wall; wall=$sub.wall; elapsed_seconds=$sub.elapsed_seconds;
                external_cpu_pct=$sub.external_cpu_pct; external_cpu_cores=$sub.external_cpu_cores; logical_processors=$sub.logical_processors })
            $subBefore = $after
            $nextSub += 0.2
            if ($timer.Elapsed.TotalSeconds -lt $next) { continue }
            $row = Get-LiveCpuInterval $before $after
            $row.schema = 3
            $row.cpu_set = $null
            if ($MeasureProcessId) {
                try {
                    $setAfter = Get-MeasurementCpuPoint -ProcessId $MeasureProcessId
                    $row.cpu_set = Get-MeasurementCpuSplit -Before $setBefore -After $setAfter
                    $setBefore = $setAfter
                } catch { $row.cpu_set = @{status='unobserved'; reason=$_.Exception.Message} }
            }
            $row.cpu_subsample_target_ms = 200
            $row.cpu_subsamples = @($subSamples.ToArray())
            $good = @($subSamples | Where-Object { $null -ne $_.external_cpu_pct -and $_.elapsed_seconds -le 0.4 })
            $row.external_cpu_peak_pct = if ($good.Count -eq $subSamples.Count) {
                ($good | ForEach-Object { $_.external_cpu_pct } | Measure-Object -Maximum).Maximum
            } else { $null }
            $row.external_cpu_peak_cores = if ($good.Count -eq $subSamples.Count) {
                ($good | ForEach-Object { $_.external_cpu_cores } | Measure-Object -Maximum).Maximum
            } else { $null }
            $row.cpu_subsample_max_ms = 1000 * ($subSamples | ForEach-Object { $_.elapsed_seconds } | Measure-Object -Maximum).Maximum
            $devices = [Collections.Generic.List[object]]::new()
            $devicePoint = $null
            while ($deviceQueue.TryDequeue([ref]$devicePoint)) { $devices.Add($devicePoint) }
            $row.device_samples = @($devices.ToArray())
            # Device queries arrive asynchronously. Preserve their own interval;
            # the analyzer aligns the nested samples to each battle window.
            $row.device_summary_start_wall = if ($devices.Count) { $devices[0].start_wall } else { $null }
            $row.device_summary_wall = if ($devices.Count) { $devices[$devices.Count - 1].wall } else { $null }
            foreach ($axis in @('disk_read_bytes_sec', 'disk_write_bytes_sec', 'gpu_engine_pct')) {
                $observedDevice = @($devices | Where-Object { $null -ne $_[$axis] })
                $row[$axis] = if ($observedDevice.Count -gt 0 -and $observedDevice.Count -eq $devices.Count) {
                    $weighted = ($observedDevice | ForEach-Object { $_[$axis] * ($_.wall - $_.start_wall) } | Measure-Object -Sum).Sum
                    $weighted / ($row.device_summary_wall - $row.device_summary_start_wall)
                } else { $null }
            }
            $row.disk_bytes_sec = if ($null -ne $row.disk_read_bytes_sec -and $null -ne $row.disk_write_bytes_sec) {
                $row.disk_read_bytes_sec + $row.disk_write_bytes_sec
            } else { $null }
            $row.observer_priority = $watchProcess.PriorityClass.ToString()
            $writer.WriteLine(($row | ConvertTo-Json -Depth 7 -Compress))
            $before = $after
            $subSamples.Clear()
            $next += 2.0
        }
    }
    finally {
        if ($writer) { $writer.Dispose() }
        if ($deviceWorker) { $deviceWorker.Stop(); $deviceWorker.Dispose() }
        $watchProcess.PriorityClass = $callerPriority
        $watchProcess.Dispose()
    }
}
