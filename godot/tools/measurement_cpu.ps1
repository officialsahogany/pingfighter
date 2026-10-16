# CPU time is measured in CPU seconds / elapsed second, not machine percent.
# Single Windows processor group only. Native numeric API; no localized counters.
function Initialize-MeasurementCpu {
    if ('MeasurementCpuNative' -as [type]) { return }
    Add-Type -TypeDefinition @'
using System;
using System.Diagnostics;
using System.Runtime.InteropServices;
public static class MeasurementCpuNative {
    [StructLayout(LayoutKind.Sequential)]
    public struct Times { public long Idle, Kernel, User, Dpc, Interrupt; public uint InterruptCount; }
    [DllImport("ntdll.dll")]
    static extern int NtQuerySystemInformation(int kind, [Out] Times[] rows, int bytes, out int returned);
    [DllImport("kernel32.dll")]
    static extern uint GetActiveProcessorCount(ushort group);
    [DllImport("kernel32.dll")]
    static extern ushort GetActiveProcessorGroupCount();
    public static int Count() {
        if (GetActiveProcessorGroupCount() != 1) throw new NotSupportedException("CPU measurement requires one processor group");
        return checked((int)GetActiveProcessorCount(0));
    }
    public static long[] Busy() {
        int count = Count(), returned;
        var rows = new Times[count];
        int size = Marshal.SizeOf(typeof(Times));
        int status = NtQuerySystemInformation(8, rows, count * size, out returned);
        if (status != 0 || returned != count * size) throw new InvalidOperationException("Processor time query failed: " + status);
        var result = new long[count];
        for (int i = 0; i < count; ++i) result[i] = rows[i].Kernel + rows[i].User - rows[i].Idle;
        return result;
    }
    public static ulong Mask(int pid) {
        using (var p = Process.GetProcessById(pid)) return unchecked((ulong)p.ProcessorAffinity.ToInt64());
    }
    public static void SetOwnedMask(int pid, ulong mask) {
        using (var p = Process.GetProcessById(pid)) p.ProcessorAffinity = new IntPtr(unchecked((long)mask));
    }
}
'@
}

function Resolve-MeasureCpuMask {
    param([string]$MeasureCpuSet = 'inherit', [uint64]$ParentMask, [int]$LogicalProcessors, [bool]$Playing = $false)
    if ($LogicalProcessors -lt 1 -or $LogicalProcessors -gt 64) { throw 'Unsupported processor count' }
    $mask = $ParentMask
    if ($MeasureCpuSet -ne 'inherit') {
        if ($MeasureCpuSet -notmatch '^0x[0-9a-fA-F]+$') { throw 'MeasureCpuSet must be inherit or a hexadecimal mask (0x...)' }
        $mask = [Convert]::ToUInt64($MeasureCpuSet.Substring(2), 16)
    }
    if ($mask -eq 0 -or ($LogicalProcessors -lt 64 -and ($mask -shr $LogicalProcessors) -ne 0)) { throw 'CPU mask is empty or outside the active processor group' }
    # Inherit preserves the routine AllowDuringPlay runner contract. Protection
    # applies only when this invocation explicitly requests an affinity change.
    if ($MeasureCpuSet -ne 'inherit' -and $Playing -and ($mask -band 65535) -ne 0) { throw 'User is playing: measurement mask includes protected logical CPUs 0..15' }
    return $mask
}

function Test-MeasurementPlayRow {
    param($Row, [string]$Priority='')
    if ([string]$Row.Name -match '^(Godot.*|pingfighter|Lingpia.*|DiskHearts.*)\.exe$' -and
        ([string]$Row.CommandLine) -notmatch '(?i)(?:^|\s)"?(--headless|--editor|-e)"?(?:\s|$)') { return $true }
    return ([string]$Row.ExecutablePath -like 'F:\sk2kor*' -and $Priority -eq 'AboveNormal')
}

function Get-MeasurementPlayProcesses {
    # All interactive Godot runs across worktrees, including exported pingfighter.
    foreach ($p in @(Get-CimInstance Win32_Process -ErrorAction Stop)) {
        if (Test-MeasurementPlayRow $p) { $p; continue }
        if ([string]$p.ExecutablePath -like 'F:\sk2kor*') {
            try { if (Test-MeasurementPlayRow $p ([string](Get-Process -Id $p.ProcessId -ErrorAction Stop).PriorityClass)) { $p } }
            catch { if (Get-Process -Id $p.ProcessId -ErrorAction SilentlyContinue) { throw } }
        }
    }
}

function Set-MeasurementOwnedAffinity {
    param([Diagnostics.Process]$Process, [int]$ExpectedParentId, [uint64]$Mask, [string]$MeasureCpuSet)
    # Only our direct child, or its engine child, may be changed. Supplying an
    # unrelated process's real parent ID must not manufacture ownership.
    if ($ExpectedParentId -ne $PID) {
        $parentIdentity = Get-CimInstance Win32_Process -Filter ('ProcessId=' + $ExpectedParentId) -ErrorAction Stop
        if (-not $parentIdentity -or $parentIdentity.ParentProcessId -ne $PID) { throw 'Measurement parent is not our owned launcher' }
    }
    $identity = Get-CimInstance Win32_Process -Filter ('ProcessId=' + $Process.Id) -ErrorAction Stop
    if (-not $identity -or $identity.ParentProcessId -ne $ExpectedParentId -or
        [Math]::Abs(($Process.StartTime.ToUniversalTime() - $identity.CreationDate.ToUniversalTime()).TotalMilliseconds) -gt 1) { throw 'Cannot verify owned measurement child identity' }
    $actual = [MeasurementCpuNative]::Mask($Process.Id)
    if ($MeasureCpuSet -ne 'inherit') {
        [void](Resolve-MeasureCpuMask -MeasureCpuSet $MeasureCpuSet -ParentMask $Mask -LogicalProcessors ([MeasurementCpuNative]::Count()) -Playing (@(Get-MeasurementPlayProcesses | Where-Object { $_.ProcessId -ne $Process.Id -and $_.ProcessId -ne $ExpectedParentId -and $_.ParentProcessId -ne $Process.Id }).Count -gt 0))
        [MeasurementCpuNative]::SetOwnedMask($Process.Id, $Mask)
        $actual = [MeasurementCpuNative]::Mask($Process.Id)
    }
    if ($actual -ne $Mask) { throw 'Applied measurement affinity differs from requested/inherited mask' }
    return ('0x{0:X}' -f $actual)
}

function Test-MeasurementEngineMask {
    # Per-second runner check on the held engine object. The engine can exit
    # between the loop's HasExited test and this read (a console wrapper
    # outlives its engine), so an exited engine ends the check instead of
    # failing the leg. The runner keeps an engine handle open, so the PID
    # cannot be reused meanwhile. Refresh: .NET caches ProcessorAffinity.
    param([Diagnostics.Process]$Process, [uint64]$Mask)
    if ($Process.HasExited) { return $false }
    try {
        $Process.Refresh()
        $raw = $Process.ProcessorAffinity.ToInt64()
    }
    catch [InvalidOperationException] {
        if ($Process.HasExited) { return $false }
        throw
    }
    if ([BitConverter]::ToUInt64([BitConverter]::GetBytes($raw), 0) -ne $Mask) { throw 'Measurement engine affinity changed during run' }
    return $true
}

function Get-MeasurementCpuPoint {
    param([int]$ProcessId)
    Initialize-MeasurementCpu
    $p = Get-Process -Id $ProcessId -ErrorAction Stop
    $identity = Get-CimInstance Win32_Process -Filter ('ProcessId=' + $ProcessId) -ErrorAction Stop
    $busy = [MeasurementCpuNative]::Busy()
    [pscustomobject]@{
        tick = [Diagnostics.Stopwatch]::GetTimestamp(); busy = $busy
        wall = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds() / 1000.0
        logical_processors = $busy.Length; process_id = $ProcessId
        process_started_ticks = $p.StartTime.ToUniversalTime().Ticks
        cpu_seconds = $p.TotalProcessorTime.TotalSeconds
        mask = [MeasurementCpuNative]::Mask($ProcessId)
        parent_id = [int]$identity.ParentProcessId
        parent_mask = [MeasurementCpuNative]::Mask([int]$identity.ParentProcessId)
    }
}

function Get-MeasurementCpuSplit {
    param($Before, $After)
    $result = [ordered]@{status='unobserved'; other_cpu_inside_cores=$null; other_cpu_outside_cores=$null;
        start_wall=$Before.wall; wall=$After.wall; window_seconds=$null;
        logical_processors=$After.logical_processors; target_affinity=('0x{0:X}' -f $After.mask);
        parent_affinity=('0x{0:X}' -f $After.parent_mask); parent_id=$After.parent_id; method='processor_busy_minus_target_cpu'}
    if ($Before.mask -ne $After.mask -or $Before.process_id -ne $After.process_id -or
        $Before.process_started_ticks -ne $After.process_started_ticks -or $Before.logical_processors -ne $After.logical_processors) { return [pscustomobject]$result }
    $elapsed = ($After.tick - $Before.tick) / [double][Diagnostics.Stopwatch]::Frequency
    $cpu = $After.cpu_seconds - $Before.cpu_seconds
    $result.window_seconds = $elapsed
    if ($elapsed -le 0 -or $cpu -lt 0) { return [pscustomobject]$result }
    $inside = 0.0; $outside = 0.0
    for ($i = 0; $i -lt $After.logical_processors; $i++) {
        $delta = ($After.busy[$i] - $Before.busy[$i]) / 1e7
        if ($delta -lt 0) { return [pscustomobject]$result }
        if (([uint64]$After.mask -band ([uint64]1 -shl $i)) -ne 0) { $inside += $delta } else { $outside += $delta }
    }
    # Kernel/DPC/interrupt work is included. Small sample boundary skew is clamped.
    $result.other_cpu_inside_cores = [Math]::Max(0, $inside - $cpu) / $elapsed
    $result.other_cpu_outside_cores = $outside / $elapsed
    $result.status = 'observed'
    return [pscustomobject]$result
}
