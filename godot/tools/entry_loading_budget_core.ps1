# Entry loading budget core (docs/entry_loading_budget.md).
# Dot-sourced by run_entry_loading_budget.ps1 and
# tests/verify_entry_loading_budget.ps1. Pure decision functions plus the
# Win32 counter helper; no Godot, no git. Keep this file ASCII: Windows
# PowerShell 5.1 reads BOM-less scripts in the ANSI code page.

# Budgeted metrics. read_mib is near-deterministic for a given tree, so it is
# judged on every run. CPU and wall time swing 80-90% with other sessions'
# load on this machine (busy frames while waiting, preemption), so they are
# judged only as medians of quiet legs; contended values are report-only.
$script:EntryLoadingBudgetMetrics = @('read_mib', 'quiet_cpu_seconds', 'quiet_wall_seconds')
$script:EntryLoadingVerdictRank = @{ 'GREEN' = 1; 'WARN' = 2; 'RED' = 3 }
$script:EntryLoadingInvariant = [Globalization.CultureInfo]::InvariantCulture

function Get-EntryLoadingMedian {
    param([AllowNull()][AllowEmptyCollection()][object[]]$Values)
    $numbers = [Collections.Generic.List[double]]::new()
    foreach ($value in @($Values)) {
        if ($null -eq $value) { continue }
        $number = [double]$value
        if ([double]::IsNaN($number) -or [double]::IsInfinity($number)) { continue }
        $numbers.Add($number)
    }
    if ($numbers.Count -eq 0) { return $null }
    $numbers.Sort()
    $middle = [int][Math]::Floor($numbers.Count / 2)
    if ($numbers.Count % 2 -eq 1) { return $numbers[$middle] }
    return ($numbers[$middle - 1] + $numbers[$middle]) / 2.0
}

function Get-EntryLoadingContentionClass {
    # Wall time is only judged on quiet legs. CPU seconds and read bytes are
    # the gating metrics because other sessions inflate wall time 2-10x on
    # this machine while barely moving the measured process's own costs.
    param(
        [AllowNull()][object]$OtherCpuCores,
        [AllowNull()][object]$OtherIoMibPerSec,
        [double]$MaxOtherCpuCores = 1.6,
        [double]$MaxOtherIoMibPerSec = 10.0
    )
    if ($null -eq $OtherCpuCores -or $null -eq $OtherIoMibPerSec -or
        [double]::IsNaN([double]$OtherCpuCores) -or [double]::IsInfinity([double]$OtherCpuCores) -or
        [double]$OtherCpuCores -lt 0) { return 'unknown' }
    if ([double]$OtherCpuCores -le $MaxOtherCpuCores -and [double]$OtherIoMibPerSec -le $MaxOtherIoMibPerSec) {
        return 'quiet'
    }
    return 'contended'
}

function Get-EntryLoadingWarnThreshold {
    # WARN once more than half of the reviewed headroom is used: the landing
    # that fills the budget gets the signal, not the next innocent landing
    # that tips it over. Without a recorded baseline, warn at 90% of budget.
    param([AllowNull()][object]$Budget, [AllowNull()][object]$Baseline)
    if ($null -eq $Budget) { return $null }
    if ($null -ne $Baseline -and [double]$Baseline -gt 0 -and [double]$Baseline -lt [double]$Budget) {
        return [double]$Baseline + 0.5 * ([double]$Budget - [double]$Baseline)
    }
    return 0.9 * [double]$Budget
}

function Get-EntryLoadingMetricVerdict {
    param(
        [AllowNull()][object]$Value,
        [AllowNull()][object]$Budget,
        [AllowNull()][object]$WarnThreshold
    )
    if ($null -eq $Value) { return 'NA' }
    if ($null -eq $Budget) { return 'UNBUDGETED' }
    if ([double]$Value -gt [double]$Budget) { return 'RED' }
    if ($null -ne $WarnThreshold -and [double]$Value -gt [double]$WarnThreshold) { return 'WARN' }
    return 'GREEN'
}

function Read-EntryLoadingBudget {
    param([Parameter(Mandatory = $true)][string]$Path)
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { throw "Entry loading budget file not found: $Path" }
    $data = [IO.File]::ReadAllText($Path) | ConvertFrom-Json
    if ($data.schema -ne 1) { throw "Unsupported entry loading budget schema in $Path" }
    foreach ($name in $script:EntryLoadingBudgetMetrics) {
        foreach ($section in @('budgets', 'baseline', 'noise_margin')) {
            if (-not ($data.$section.PSObject.Properties.Name -contains $name)) { throw "$section.$name is missing in $Path" }
        }
        foreach ($section in @('budgets', 'baseline')) {
            $value = $data.$section.$name
            if ($null -ne $value -and [double]$value -le 0) { throw "$section.$name must be positive or null in $Path" }
        }
        $margin = $data.noise_margin.$name
        if ($null -eq $margin -or [double]$margin -le 0 -or [double]$margin -ge 1) { throw "noise_margin.$name must be between 0 and 1 in $Path" }
        if ($null -ne $data.budgets.$name -and $null -ne $data.baseline.$name -and [double]$data.baseline.$name -gt [double]$data.budgets.$name) {
            throw "baseline.$name exceeds budgets.$name in $Path"
        }
    }
    return $data
}

function Get-EntryLoadingSuggestedBudget {
    param([AllowNull()][object]$Value, [double]$Margin, [string]$Metric)
    if ($null -eq $Value) { return $null }
    $raw = [double]$Value * (1.0 + $Margin)
    if ($Metric -eq 'read_mib') { return [Math]::Ceiling($raw) }
    return [Math]::Ceiling($raw * 10.0) / 10.0
}

function Get-EntryLoadingSummary {
    param(
        [AllowEmptyCollection()][object[]]$Legs,
        [Parameter(Mandatory = $true)][object]$Budget,
        [int]$RequiredLegs = 2
    )
    $okLegs = @($Legs | Where-Object { $null -ne $_ -and [bool]$_.ok })
    $quietLegs = @($okLegs | Where-Object { $_.contention -eq 'quiet' })
    $values = [ordered]@{
        read_mib = Get-EntryLoadingMedian @($okLegs | ForEach-Object { $_.read_mib })
        quiet_cpu_seconds = $null
        quiet_wall_seconds = $null
        cpu_seconds = Get-EntryLoadingMedian @($okLegs | ForEach-Object { $_.cpu_seconds })
        main_cpu_seconds = Get-EntryLoadingMedian @($okLegs | ForEach-Object { $_.main_cpu_seconds })
        worker_cpu_seconds = Get-EntryLoadingMedian @($okLegs | ForEach-Object { $_.worker_cpu_seconds })
        wall_seconds = Get-EntryLoadingMedian @($okLegs | ForEach-Object { $_.wall_seconds })
        step_work_seconds = Get-EntryLoadingMedian @($okLegs | ForEach-Object { $_.step_work_seconds })
    }
    if ($quietLegs.Count -ge 2) {
        $values.quiet_cpu_seconds = Get-EntryLoadingMedian @($quietLegs | ForEach-Object { $_.cpu_seconds })
        $values.quiet_wall_seconds = Get-EntryLoadingMedian @($quietLegs | ForEach-Object { $_.wall_seconds })
    }
    $verdicts = [ordered]@{}
    $suggested = [ordered]@{}
    $warnThresholds = [ordered]@{}
    $improved = [Collections.Generic.List[string]]::new()
    $worst = 0
    $anyBudgeted = $false
    foreach ($name in $script:EntryLoadingBudgetMetrics) {
        $limit = $Budget.budgets.$name
        $baseline = $Budget.baseline.$name
        $margin = [double]$Budget.noise_margin.$name
        $warnThresholds[$name] = Get-EntryLoadingWarnThreshold -Budget $limit -Baseline $baseline
        $verdict = Get-EntryLoadingMetricVerdict -Value $values[$name] -Budget $limit -WarnThreshold $warnThresholds[$name]
        $verdicts[$name] = $verdict
        if ($null -ne $limit) { $anyBudgeted = $true }
        if ($script:EntryLoadingVerdictRank.ContainsKey($verdict)) {
            $worst = [Math]::Max($worst, $script:EntryLoadingVerdictRank[$verdict])
        }
        $suggested[$name] = Get-EntryLoadingSuggestedBudget -Value $values[$name] -Margin $margin -Metric $name
        # Ratchet hint: an improvement beyond the noise margin should lower the
        # reviewed baseline and budget so later work cannot silently refill it.
        if ($null -ne $values[$name] -and $null -ne $baseline -and [double]$values[$name] -lt [double]$baseline * (1.0 - $margin)) {
            $improved.Add($name)
        }
    }
    # A budgeted metric that cannot be evaluated (no quiet legs for wall time)
    # is neutral; only "budgets exist but nothing was evaluable" is incomplete.
    $overall = 'UNBUDGETED'
    if ($okLegs.Count -lt $RequiredLegs) { $overall = 'INCOMPLETE' }
    elseif ($worst -eq 3) { $overall = 'RED' }
    elseif ($worst -eq 2) { $overall = 'WARN' }
    elseif ($worst -eq 1) { $overall = 'GREEN' }
    elseif ($anyBudgeted) {
        $evaluable = @($verdicts.Values | Where-Object { $_ -ne 'NA' -and $_ -ne 'UNBUDGETED' })
        if ($evaluable.Count -eq 0 -and @($verdicts.Values | Where-Object { $_ -eq 'UNBUDGETED' }).Count -eq 0) { $overall = 'INCOMPLETE' }
    }
    return [pscustomobject]@{
        verdict = $overall
        legs_total = @($Legs).Count
        legs_ok = $okLegs.Count
        legs_quiet = $quietLegs.Count
        values = $values
        verdicts = $verdicts
        budgets = [ordered]@{
            read_mib = $Budget.budgets.read_mib
            quiet_cpu_seconds = $Budget.budgets.quiet_cpu_seconds
            quiet_wall_seconds = $Budget.budgets.quiet_wall_seconds
        }
        warn_thresholds = $warnThresholds
        suggested_budgets = $suggested
        improved = @($improved)
    }
}

function Get-EntryLoadingHistoryKey {
    param([Parameter(Mandatory = $true)][object]$Record)
    $fixture = $Record.fixture
    # The tower map seed fixes the floor-1 opening boss, and read_mib follows the
    # boss (different sheets), so pinned and rolled runs never compare.
    return ('{0}|{1}|{2}|{3}|{4}|{5}|{6}|{7}|{8}|{9}|{10}' -f $Record.source, $fixture.character, $fixture.stage,
        $fixture.renderer, $fixture.dwell_seconds, (@($Record.observer_flags) -join '+'), $fixture.tower_map_seed,
        $Record.contention_definition, $fixture.measure_cpu_set, $fixture.logical_processors, $fixture.applied_affinity)
}

function Get-EntryLoadingPreviousRecord {
    param([string]$HistoryPath, [Parameter(Mandatory = $true)][object]$Record)
    if ([string]::IsNullOrWhiteSpace($HistoryPath) -or -not (Test-Path -LiteralPath $HistoryPath -PathType Leaf)) { return $null }
    $key = Get-EntryLoadingHistoryKey -Record $Record
    $previous = $null
    foreach ($line in [IO.File]::ReadAllLines($HistoryPath)) {
        if ([string]::IsNullOrWhiteSpace($line)) { continue }
        try { $candidate = $line | ConvertFrom-Json } catch { continue }
        if ($candidate.schema -ne 1 -or $candidate.verdict -eq 'INCOMPLETE') { continue }
        if ((Get-EntryLoadingHistoryKey -Record $candidate) -eq $key) { $previous = $candidate }
    }
    return $previous
}

function Get-EntryLoadingDeltaPercent {
    param([AllowNull()][object]$Current, [AllowNull()][object]$Previous)
    if ($null -eq $Current -or $null -eq $Previous -or [double]$Previous -le 0) { return $null }
    return 100.0 * ([double]$Current - [double]$Previous) / [double]$Previous
}

function Format-EntryLoadingNumber {
    param([AllowNull()][object]$Value, [string]$Format = '0.0', [string]$Suffix = '')
    if ($null -eq $Value) { return 'na' }
    return ([double]$Value).ToString($Format, $script:EntryLoadingInvariant) + $Suffix
}

function Format-EntryLoadingVerdictLine {
    param(
        [Parameter(Mandatory = $true)][object]$Summary,
        [Parameter(Mandatory = $true)][object]$Record,
        [AllowNull()][object]$Previous,
        [string]$OutputPath = ''
    )
    $v = $Summary.values
    $parts = [Collections.Generic.List[string]]::new()
    $parts.Add('ENTRY_LOADING_BUDGET verdict=' + $Summary.verdict)
    foreach ($spec in @(@('read_mib', 'read', '0', 'MiB'), @('quiet_cpu_seconds', 'quiet_cpu', '0.0', 's'), @('quiet_wall_seconds', 'quiet_wall', '0.0', 's'))) {
        $name = $spec[0]
        $text = Format-EntryLoadingNumber -Value $v[$name] -Format $spec[2] -Suffix $spec[3]
        $limit = $Summary.budgets[$name]
        if ($null -ne $limit -and $null -ne $v[$name]) {
            $text += '/' + (Format-EntryLoadingNumber -Value $limit -Format $spec[2] -Suffix $spec[3])
            $text += '(' + (Format-EntryLoadingNumber -Value (100.0 * [double]$v[$name] / [double]$limit) -Format '0') + '%)'
        }
        if ($Summary.verdicts[$name] -in @('WARN', 'RED')) { $text += '[' + $Summary.verdicts[$name] + ']' }
        $parts.Add($spec[1] + '=' + $text)
    }
    # Report-only values (all valid legs, contended or not).
    $parts.Add(('cpu={0}(main={1},workers={2})' -f (Format-EntryLoadingNumber -Value $v.cpu_seconds -Suffix 's'),
        (Format-EntryLoadingNumber -Value $v.main_cpu_seconds -Suffix 's'), (Format-EntryLoadingNumber -Value $v.worker_cpu_seconds -Suffix 's')))
    $parts.Add('wall=' + (Format-EntryLoadingNumber -Value $v.wall_seconds -Suffix 's'))
    $parts.Add('step_work=' + (Format-EntryLoadingNumber -Value $v.step_work_seconds -Suffix 's'))
    $parts.Add(('legs={0}/{1}' -f $Summary.legs_ok, $Summary.legs_total))
    $parts.Add('quiet=' + $Summary.legs_quiet)
    if ($null -ne $Previous) {
        $readDelta = Get-EntryLoadingDeltaPercent -Current $v.read_mib -Previous $Previous.values.read_mib
        $cpuDelta = Get-EntryLoadingDeltaPercent -Current $v.quiet_cpu_seconds -Previous $Previous.values.quiet_cpu_seconds
        $label = [string]$Previous.head
        if ([string]::IsNullOrWhiteSpace($label)) { $label = [string]$Previous.utc }
        $label = $label.Substring(0, [Math]::Min(16, $label.Length))
        $parts.Add(('vs={0} read{1}% quiet_cpu{2}%' -f $label,
            (Format-EntryLoadingNumber -Value $readDelta -Format '+0.0;-0.0;+0.0'),
            (Format-EntryLoadingNumber -Value $cpuDelta -Format '+0.0;-0.0;+0.0')))
    }
    if ($Summary.verdict -eq 'UNBUDGETED') {
        $parts.Add(('suggest=read<={0},quiet_cpu<={1},quiet_wall<={2}' -f
            (Format-EntryLoadingNumber -Value $Summary.suggested_budgets.read_mib -Format '0' -Suffix 'MiB'),
            (Format-EntryLoadingNumber -Value $Summary.suggested_budgets.quiet_cpu_seconds -Suffix 's'),
            (Format-EntryLoadingNumber -Value $Summary.suggested_budgets.quiet_wall_seconds -Suffix 's')))
    }
    if (@($Summary.improved).Count -gt 0) { $parts.Add('improved=' + (@($Summary.improved) -join '+')) }
    $parts.Add('character=' + $Record.fixture.character)
    $parts.Add('renderer=' + $Record.fixture.renderer)
    if (-not [string]::IsNullOrWhiteSpace([string]$Record.fixture.tower_map_seed)) {
        $parts.Add('seed=' + $Record.fixture.tower_map_seed + '(' + $Record.fixture.opening_variant + ')')
    }
    if (@($Record.observer_flags).Count -gt 0) { $parts.Add('observer=' + (@($Record.observer_flags) -join '+')) }
    if (-not [string]::IsNullOrWhiteSpace([string]$Record.head)) { $parts.Add('head=' + $Record.head) }
    if (-not [string]::IsNullOrWhiteSpace($OutputPath)) { $parts.Add('output=' + $OutputPath) }
    return ($parts -join ' ')
}

function Get-EntryLoadingTopSubsteps {
    # Boot warmup classification attributes each step call's elapsed time to
    # exactly one detail label, so labels never double count.
    param([AllowNull()][object]$Substeps, [int]$Count = 12)
    $rows = [Collections.Generic.List[object]]::new()
    if ($null -eq $Substeps) { return @() }
    foreach ($property in $Substeps.PSObject.Properties) {
        $rows.Add([pscustomobject]@{
            label = $property.Name
            work_ms = [Math]::Round([double]$property.Value.work_usec / 1000.0, 1)
            frames = [int]$property.Value.frames
            calls = [int]$property.Value.calls
        })
    }
    return @($rows | Sort-Object -Property work_ms -Descending | Select-Object -First $Count)
}

function Get-EntryLoadingGroupedSubsteps {
    # Group detail labels by their first two segments (step + sub-step), e.g.
    # 17_stage_runtime_resources.04_perk_overlay, for the per-run contributor table.
    param([AllowNull()][object]$Substeps, [int]$Count = 10)
    $groups = @{}
    if ($null -eq $Substeps) { return @() }
    foreach ($property in $Substeps.PSObject.Properties) {
        $segments = ([string]$property.Name).Split('.')
        $key = if ($segments.Count -ge 2) { $segments[0] + '.' + $segments[1] } else { $segments[0] }
        if (-not $groups.ContainsKey($key)) { $groups[$key] = 0.0 }
        $groups[$key] += [double]$property.Value.work_usec / 1000.0
    }
    return @($groups.GetEnumerator() | Sort-Object -Property Value -Descending | Select-Object -First $Count |
        ForEach-Object { [pscustomobject]@{ group = $_.Key; work_ms = [Math]::Round($_.Value, 1) } })
}

function Get-EntryLoadingReadSet {
    # Read-set report (-ReadSet runs Godot with --verbose). Keeps the
    # "Loading resource: <path>" lines between the probe's ENTRY_LOADING_WINDOW
    # confirm/warmup delimiters and sizes each file on disk. An imported
    # resource prints its source path (only its small .import is read) and then
    # the .godot/imported file that carries the data, so the source line is
    # charged the .import size and the imported line the real bytes.
    param(
        [AllowEmptyCollection()][string[]]$Lines,
        [Parameter(Mandatory = $true)][string]$ProjectPath
    )
    $start = -1
    $end = -1
    for ($index = 0; $index -lt $Lines.Count; $index++) {
        $line = [string]$Lines[$index]
        if ($start -lt 0 -and $line -match '^ENTRY_LOADING_WINDOW confirm\s*$') { $start = $index; continue }
        if ($start -ge 0 -and $line -match '^ENTRY_LOADING_WINDOW warmup\s*$') { $end = $index; break }
    }
    if ($start -lt 0 -or $end -lt 0) { return $null }
    $rows = [ordered]@{}
    for ($index = $start + 1; $index -lt $end; $index++) {
        $match = [regex]::Match([string]$Lines[$index], '^Loading resource: (.+?)\s*$')
        if (-not $match.Success) { continue }
        $path = $match.Groups[1].Value
        if ($rows.Contains($path)) { $rows[$path].loads++; continue }
        $file = if ($path.StartsWith('res://')) { Join-Path $ProjectPath ($path.Substring(6)) } else { $path }
        $charged = $file
        $kind = [IO.Path]::GetExtension($path).TrimStart('.').ToLowerInvariant()
        if (-not $path.StartsWith('res://.godot/imported/') -and (Test-Path -LiteralPath ($file + '.import') -PathType Leaf)) {
            $charged = $file + '.import'
            $kind = 'import'
        }
        $bytes = 0
        if (Test-Path -LiteralPath $charged -PathType Leaf) { $bytes = (Get-Item -LiteralPath $charged).Length }
        $label = $path
        $importedName = [regex]::Match($path, '^res://\.godot/imported/(.+?)-[0-9a-f]{32}')
        if ($importedName.Success) { $label = $importedName.Groups[1].Value }
        $rows[$path] = [pscustomobject]@{ path = $path; label = $label; kind = $kind; bytes = [long]$bytes; loads = 1 }
    }
    $sorted = @($rows.Values | Sort-Object -Property bytes -Descending)
    $byKind = [ordered]@{}
    foreach ($group in @($sorted | Group-Object -Property kind | Sort-Object -Property { ($_.Group | Measure-Object -Property bytes -Sum).Sum } -Descending)) {
        $byKind[$group.Name] = [long](($group.Group | Measure-Object -Property bytes -Sum).Sum)
    }
    return [pscustomobject]@{
        files = $sorted.Count
        total_bytes = [long](($sorted | Measure-Object -Property bytes -Sum).Sum)
        by_kind = $byKind
        rows = $sorted
    }
}

$script:EntryLoadingRunMarker = 'entry_loading_run.marker'

function Remove-EntryLoadingOldRuns {
    # Keeps the newest $Keep run folders under $Root. Only folders this runner
    # created (they carry the run marker) are candidates; anything else under
    # the root is left alone. Returns the removed paths.
    param([Parameter(Mandatory = $true)][string]$Root, [int]$Keep = 8, [string]$Current = '')
    if ($Keep -le 0 -or -not (Test-Path -LiteralPath $Root -PathType Container)) { return @() }
    $currentFull = if ([string]::IsNullOrWhiteSpace($Current)) { '' } else { [IO.Path]::GetFullPath($Current).TrimEnd('\') }
    $runs = @(Get-ChildItem -LiteralPath $Root -Directory -ErrorAction SilentlyContinue | Where-Object {
            ($_.Attributes -band [IO.FileAttributes]::ReparsePoint) -eq 0 -and
            (Test-Path -LiteralPath (Join-Path $_.FullName $script:EntryLoadingRunMarker) -PathType Leaf)
        } | Sort-Object -Property LastWriteTimeUtc -Descending)
    $removed = [Collections.Generic.List[string]]::new()
    foreach ($run in @($runs | Select-Object -Skip $Keep)) {
        if ($run.FullName.TrimEnd('\') -eq $currentFull) { continue }
        try {
            [IO.Directory]::Delete($run.FullName, $true)
            $removed.Add($run.FullName)
        }
        catch { }
    }
    return @($removed)
}

function Initialize-EntryLoadingCounters {
    if ('EntryLoadingCounters' -as [type]) { return }
    Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Runtime.InteropServices;
public static class EntryLoadingCounters {
    [StructLayout(LayoutKind.Sequential)]
    struct IoCounters {
        public ulong ReadOperationCount; public ulong WriteOperationCount; public ulong OtherOperationCount;
        public ulong ReadTransferCount; public ulong WriteTransferCount; public ulong OtherTransferCount;
    }
    [DllImport("kernel32.dll", SetLastError = true)]
    static extern IntPtr OpenProcess(uint access, bool inherit, int pid);
    [DllImport("kernel32.dll")]
    static extern bool CloseHandle(IntPtr handle);
    [DllImport("kernel32.dll", SetLastError = true)]
    static extern bool GetProcessTimes(IntPtr process, out long created, out long exited, out long kernel, out long user);
    [DllImport("kernel32.dll", SetLastError = true)]
    static extern bool GetProcessIoCounters(IntPtr process, out IoCounters counters);
    [DllImport("kernel32.dll", SetLastError = true)]
    static extern bool GetSystemTimes(out long idle, out long kernel, out long user);
    const uint QueryLimitedInformation = 0x1000;

    public static IntPtr Open(int pid) { return OpenProcess(QueryLimitedInformation, false, pid); }
    public static void Close(IntPtr handle) { if (handle != IntPtr.Zero) CloseHandle(handle); }

    // [0] kernel 100ns, [1] user 100ns, [2] read bytes, [3] read ops, [4] write bytes,
    // [5] other bytes, [6] system idle 100ns, [7] system kernel 100ns (includes idle),
    // [8] system user 100ns, [9] Stopwatch ticks.
    public static long[] Snapshot(IntPtr handle) {
        long created, exited, kernel, user, idle, systemKernel, systemUser;
        IoCounters io;
        if (!GetProcessTimes(handle, out created, out exited, out kernel, out user))
            throw new System.ComponentModel.Win32Exception(Marshal.GetLastWin32Error());
        if (!GetProcessIoCounters(handle, out io))
            throw new System.ComponentModel.Win32Exception(Marshal.GetLastWin32Error());
        if (!GetSystemTimes(out idle, out systemKernel, out systemUser))
            throw new System.ComponentModel.Win32Exception(Marshal.GetLastWin32Error());
        return new long[] { kernel, user, (long)io.ReadTransferCount, (long)io.ReadOperationCount,
            (long)io.WriteTransferCount, (long)io.OtherTransferCount, idle, systemKernel, systemUser,
            Stopwatch.GetTimestamp() };
    }

    // Logical read+write bytes of every readable process except the excluded
    // ones, keyed by pid and creation time so pid reuse cannot alias.
    public static Dictionary<string, long> OtherIo(int[] excludedPids) {
        var excluded = new HashSet<int>(excludedPids);
        var result = new Dictionary<string, long>();
        foreach (var process in Process.GetProcesses()) {
            IntPtr handle = IntPtr.Zero;
            try {
                if (process.Id == 0 || excluded.Contains(process.Id)) continue;
                handle = OpenProcess(QueryLimitedInformation, false, process.Id);
                if (handle == IntPtr.Zero) continue;
                long created, exited, kernel, user;
                IoCounters io;
                if (!GetProcessTimes(handle, out created, out exited, out kernel, out user)) continue;
                if (!GetProcessIoCounters(handle, out io)) continue;
                result[process.Id + ":" + created] = (long)(io.ReadTransferCount + io.WriteTransferCount);
            } catch { }
            finally { if (handle != IntPtr.Zero) CloseHandle(handle); process.Dispose(); }
        }
        return result;
    }

    // The engine's main thread is the process's initial thread (earliest start).
    // Main-thread CPU carries per-frame loading-screen cost, which grows with
    // wall time under contention; worker CPU (decode, script compile) does not.
    public static int MainThreadId(int pid) {
        using (var process = Process.GetProcessById(pid)) {
            ProcessThread main = null;
            foreach (ProcessThread thread in process.Threads) {
                try { if (main == null || thread.StartTime < main.StartTime) main = thread; } catch { }
            }
            return main == null ? 0 : main.Id;
        }
    }

    public static long ThreadCpu100ns(int pid, int threadId) {
        using (var process = Process.GetProcessById(pid)) {
            foreach (ProcessThread thread in process.Threads) {
                if (thread.Id == threadId) return thread.TotalProcessorTime.Ticks;
            }
        }
        return -1;
    }

    // Processes that started inside the window count in full; exited ones are lost (underestimate).
    public static long OtherIoDelta(Dictionary<string, long> before, Dictionary<string, long> after) {
        long total = 0;
        foreach (var pair in after) {
            long previous;
            long delta = before.TryGetValue(pair.Key, out previous) ? pair.Value - previous : pair.Value;
            if (delta > 0) total += delta;
        }
        return total;
    }
}
'@
}

function Get-EntryLoadingWindowMetrics {
    # Converts two EntryLoadingCounters snapshots plus other-process I/O maps
    # into the leg's window metrics.
    param(
        [Parameter(Mandatory = $true)][long[]]$Before,
        [Parameter(Mandatory = $true)][long[]]$After,
        [AllowNull()][object]$OtherIoBytes,
        [long]$MainThreadBefore100ns = -1,
        [long]$MainThreadAfter100ns = -1,
        [int]$LogicalProcessors = [Environment]::ProcessorCount
    )
    $engineCpu100ns = ($After[0] + $After[1]) - ($Before[0] + $Before[1])
    $mainCpuSeconds = $null
    $workerCpuSeconds = $null
    if ($MainThreadBefore100ns -ge 0 -and $MainThreadAfter100ns -ge $MainThreadBefore100ns) {
        $mainCpuSeconds = ($MainThreadAfter100ns - $MainThreadBefore100ns) / 1e7
        $workerCpuSeconds = [Math]::Max(0.0, $engineCpu100ns / 1e7 - $mainCpuSeconds)
    }
    $systemTotal100ns = ($After[7] + $After[8]) - ($Before[7] + $Before[8])
    $systemIdle100ns = $After[6] - $Before[6]
    $seconds = ($After[9] - $Before[9]) / [double][Diagnostics.Stopwatch]::Frequency
    $otherCpuPct = $null
    $otherCpuCores = $null
    if ($systemTotal100ns -gt 0) {
        $otherBusy = ($systemTotal100ns - $systemIdle100ns) - $engineCpu100ns
        $otherCpuPct = [Math]::Max(0.0, [Math]::Min(100.0, 100.0 * $otherBusy / $systemTotal100ns))
        if ($seconds -gt 0) { $otherCpuCores = [Math]::Max(0.0, $otherBusy / 1e7 / $seconds) }
    }
    $otherIoMib = $null
    $otherIoMibPerSec = $null
    if ($null -ne $OtherIoBytes) {
        $otherIoMib = [double]$OtherIoBytes / 1MB
        if ($seconds -gt 0) { $otherIoMibPerSec = $otherIoMib / $seconds }
    }
    return [pscustomobject]@{
        window_seconds = $seconds
        cpu_seconds = $engineCpu100ns / 1e7
        main_cpu_seconds = $mainCpuSeconds
        worker_cpu_seconds = $workerCpuSeconds
        read_mib = ($After[2] - $Before[2]) / [double]1MB
        read_ops = $After[3] - $Before[3]
        write_mib = ($After[4] - $Before[4]) / [double]1MB
        other_cpu_pct = $otherCpuPct
        other_cpu_cores = $otherCpuCores
        logical_processors = $LogicalProcessors
        other_io_mib = $otherIoMib
        other_io_mib_per_sec = $otherIoMibPerSec
    }
}
