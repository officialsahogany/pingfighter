<#
.SYNOPSIS
    Entry loading budget gate: character-select confirm -> boot warmup finished.

.DESCRIPTION
    Runs the production loading probe (res://tools/stutter_g_loading_probe.gd:
    real character select, real confirm, real battle boot warmup) for N legs.
    Each leg records, over the exact confirm..warmup window (probe marker
    handshake), the engine process's CPU seconds and bytes read plus the
    in-process wall time, other-process CPU/I/O, and per-step boot work.

    CPU seconds and read MiB are the gating metrics: on this shared machine
    other sessions inflate wall time 2-10x while barely moving the measured
    process's own costs. Wall time is judged only on quiet legs.

    The verdict compares leg medians with entry_loading_budget.json:
      GREEN, WARN (above warn_fraction of a budget), RED (over a budget),
      UNBUDGETED (no budget set yet; prints suggested budgets),
      INCOMPLETE (fewer than min(2, Legs) valid legs).
    Exit codes: 0 GREEN/WARN/UNBUDGETED, 1 RED, 3 INCOMPLETE.
    Contract and policy: docs/entry_loading_budget.md.

    Headless (default) measures the CPU/I-O side of loading without a window,
    so the unattended HEAD check lane can run it. -Vulkan measures the
    windowed renderer path (shader and GPU upload costs included).
#>
param(
    [string]$GodotExe = '',
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path,
    [ValidateSet('smasher', 'viper', 'soldier', 'blacksmith')][string]$Character = 'smasher',
    [ValidateRange(1, 9)][int]$Legs = 3,
    [ValidateRange(0, 120)][double]$DwellSeconds = 1,
    [switch]$Vulkan,
    [string]$OutputRoot = '',
    [string]$BudgetPath = '',
    [string]$HistoryPath = '',
    [ValidateSet('manual', 'head-lane')][string]$Source = 'manual',
    [string]$Head = '',
    [ValidateRange(60, 3600)][int]$LegTimeoutSec = 900,
    # Run folders are about 50 MB (3 legs); keep the newest N marked runs
    # next to this one. 0 keeps everything.
    [ValidateRange(0, 100)][int]$KeepRuns = 8,
    # Diagnostic: run Godot with --verbose and report which files the window
    # loaded and how large they are (read_set.tsv per leg). Verbose output
    # changes timing, so records carry the "verbose" observer flag.
    [switch]$ReadSet,
    # Floor-1 opening boss pin (2026-10-07). The tower map seed picks the
    # floor-1 boss and each boss loads different sheets (gaksi/dalji/podo legs
    # read about 830/865/910 MiB), so an unpinned run mixed bosses leg by leg.
    # 460283828 opens with Pododaejang, the heaviest entry. 0 restores the
    # production random roll and skips the opening check.
    [ValidateRange(0, 2147483647)][long]$TowerMapSeed = 460283828,
    # A pinned leg whose log names another opening boss is invalid. Empty skips
    # the boss check (the seed check stays).
    [string]$ExpectOpeningVariant = 'podo',
    [string]$MeasureCpuSet = 'inherit',
    # Additional experiment admission checks; never replaces the standard guard.
    [scriptblock]$MeasurementGuard
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
. (Join-Path $PSScriptRoot 'entry_loading_budget_core.ps1')
. (Join-Path $PSScriptRoot 'measurement_cpu.ps1')

$caller = [Diagnostics.Process]::GetCurrentProcess()
$originalPriority = $caller.PriorityClass
$priorityContext = $null
$ProjectPath = [IO.Path]::GetFullPath($ProjectPath).TrimEnd('\', '/')
$runToken = 'entry_loading_{0}_{1}' -f $PID, [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff')
$stateRoot = Join-Path $env:LOCALAPPDATA 'LingpiaEntryLoading'
if ([string]::IsNullOrWhiteSpace($OutputRoot)) { $OutputRoot = Join-Path (Join-Path $stateRoot 'runs') $runToken }
if ([string]::IsNullOrWhiteSpace($BudgetPath)) { $BudgetPath = Join-Path $PSScriptRoot 'entry_loading_budget.json' }
if ([string]::IsNullOrWhiteSpace($HistoryPath)) { $HistoryPath = Join-Path $stateRoot 'history.jsonl' }
$renderer = if ($Vulkan) { 'vulkan' } else { 'headless' }
$probeOk = 'stutter_g_loading_probe: ok'
$script:ActiveChild = $null
$script:ActiveEngineHandle = [IntPtr]::Zero

function Stop-EntryLoadingOwnedChild {
    param([object]$Child, [string]$LegRoot)
    if ($null -eq $Child -or $Child.HasExited) { return }
    $identity = Get-CimInstance Win32_Process -Filter ("ProcessId=" + $Child.Id)
    if ($null -eq $identity -or $identity.ParentProcessId -ne $PID -or
        -not ([string]$identity.CommandLine).Contains($LegRoot)) {
        throw 'Cannot verify entry loading child ownership; refusing process termination'
    }
    & (Join-Path $env:SystemRoot 'System32/taskkill.exe') /PID $Child.Id /T /F | Out-Null
    [void]$Child.WaitForExit(10000)
}

function Get-EntryLoadingEnginePid {
    # The console wrapper starts the real engine as its child; counters must
    # come from the engine process, not the wrapper.
    param([object]$Child, [bool]$IsConsoleWrapper, [int]$TimeoutMs = 15000)
    if (-not $IsConsoleWrapper) { return $Child.Id }
    $deadline = [DateTime]::UtcNow.AddMilliseconds($TimeoutMs)
    while ([DateTime]::UtcNow -lt $deadline -and -not $Child.HasExited) {
        $engine = @(Get-CimInstance Win32_Process -Filter ("ParentProcessId=" + $Child.Id) |
            Where-Object { $_.Name -like 'Godot*' } | Select-Object -First 1)
        if ($engine.Count -gt 0) { return [int]$engine[0].ProcessId }
        Start-Sleep -Milliseconds 50
    }
    return 0
}

function Get-OtherGodotProcesses {
    param([int[]]$Excluded)
    @(Get-CimInstance Win32_Process | Where-Object { $_.Name -like 'Godot*' -and $Excluded -notcontains [int]$_.ProcessId } |
        ForEach-Object {
            $path = Get-GodotCommandLineProjectPath -CommandLine ([string]$_.CommandLine)
            [pscustomobject]@{ pid = [int]$_.ProcessId; project = $path; editor = ([string]$_.CommandLine -match '(?i)(?:^|\s)(?:-e|--editor)(?:\s|$)') }
        })
}

function Invoke-EntryLoadingLeg {
    param([int]$Index, [string]$Godot, [object]$DiskIdle, [object]$DiskQueue)
    $legRoot = Join-Path $OutputRoot ('leg{0}' -f $Index)
    # The probe refuses to run unless APPDATA contains "stutter_g_" and the
    # user data dir lives under it (isolated saves, fresh profile per leg).
    $userData = Join-Path $legRoot 'stutter_g_userdata'
    New-Item -ItemType Directory -Force -Path $userData | Out-Null
    $leg = [ordered]@{
        index = $Index; ok = $false; reason = ''; engine_exit = $null
        wall_seconds = $null; cpu_seconds = $null; main_cpu_seconds = $null; worker_cpu_seconds = $null
        frames = $null; empty_work_frames = $null; read_mib = $null; read_ops = $null; write_mib = $null
        window_seconds = $null; step_work_seconds = $null; other_cpu_pct = $null; other_io_mib = $null
        other_io_mib_per_sec = $null; disk_idle_pct = $null; disk_queue = $null; contention = 'unknown'
        other_godot = @(); serious_errors = 0; error_samples = @(); top_substeps = @(); grouped_substeps = @(); output = $legRoot
        read_set_files = $null; read_set_mib = $null; read_set_by_kind = $null; read_set_top = @()
        map_seed = $null; opening_variant = $null
        other_cpu_cores = $null; logical_processors = $null; cpu_set = $null
        requested_cpu_set = $MeasureCpuSet; launcher_parent_affinity = $null; applied_affinity = $null
        playing_at_launch = $null; play_process_ids = @()
    }
    $psi = New-Object Diagnostics.ProcessStartInfo
    $psi.FileName = $Godot
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $logPath = Join-Path $legRoot 'godot.log'
    $nativeArgs = @('--path', $ProjectPath, '--log-file', $logPath, '--script', 'res://tools/stutter_g_loading_probe.gd')
    if ($Vulkan) {
        $nativeArgs = @('--windowed', '--resolution', '760x750', '--rendering-method', 'mobile', '--rendering-driver', 'vulkan') + $nativeArgs
    }
    else {
        $nativeArgs = @('--headless') + $nativeArgs
    }
    if ($ReadSet) { $nativeArgs = @('--verbose') + $nativeArgs }
    foreach ($arg in $nativeArgs) { if ($arg.Contains('"')) { throw 'Embedded native quote is not supported' } }
    $psi.Arguments = ($nativeArgs | ForEach-Object { '"' + $_ + '"' }) -join ' '
    # Presence-based fixtures must be REMOVED, not assigned "0".
    foreach ($key in @($psi.EnvironmentVariables.Keys)) {
        if ($key -match '^(STUTTER_|PINGFIGHTER_BATTLE_PERF_|PINGFIGHTER_LIVE_GATE|PINGFIGHTER_BOOT_WARMUP_)') {
            $psi.EnvironmentVariables.Remove($key)
        }
    }
    $psi.EnvironmentVariables['APPDATA'] = $userData
    $psi.EnvironmentVariables['STUTTER_G_PROBE_OUTPUT'] = $legRoot
    $psi.EnvironmentVariables['STUTTER_G_DWELL_SECONDS'] = $DwellSeconds.ToString([Globalization.CultureInfo]::InvariantCulture)
    $psi.EnvironmentVariables['STUTTER_G_CHARACTER'] = $Character
    $psi.EnvironmentVariables['STUTTER_G_STOP_AT_WARMUP'] = '1'
    $psi.EnvironmentVariables['STUTTER_G_MARKER_HANDSHAKE'] = '1'
    # Per-step attribution (classification only; BattlePerf logging stays off).
    $psi.EnvironmentVariables['STUTTER_G_LOADING_DIAGNOSTICS'] = '1'
    $psi.EnvironmentVariables['PINGFIGHTER_BOOT_WARMUP_CLASSIFY'] = '1'
    if ($TowerMapSeed -gt 0) { $psi.EnvironmentVariables['STUTTER_G_TOWER_MAP_SEED'] = [string]$TowerMapSeed }

    $child = New-Object Diagnostics.Process
    $child.StartInfo = $psi
    $handle = [IntPtr]::Zero
    $started = $false
    $before = $null; $after = $null; $ioBefore = $null; $ioAfter = $null
    $mainThreadId = 0; $mainBefore = [long]-1; $mainAfter = [long]-1
    $cpuBefore = $null; $cpuAfter = $null
    try {
        Assert-MeasurementLaneFree -OperationName 'Entry loading launch'
        if ($MeasurementGuard) { & $MeasurementGuard -EngineIds @() }
        $parentMask = [MeasurementCpuNative]::Mask($PID)
        $leg.launcher_parent_affinity = '0x{0:X}' -f $parentMask
        $playProcesses = @(Get-MeasurementPlayProcesses)
        $leg.playing_at_launch = $playProcesses.Count -gt 0
        $leg.play_process_ids = @($playProcesses | ForEach-Object { [int]$_.ProcessId })
        $mask = Resolve-MeasureCpuMask -MeasureCpuSet $MeasureCpuSet -ParentMask $parentMask -LogicalProcessors ([MeasurementCpuNative]::Count()) -Playing $leg.playing_at_launch
        [void]$child.Start()
        $started = $true
        $script:ActiveChild = $child
        $leg.applied_affinity = Set-MeasurementOwnedAffinity -Process $child -ExpectedParentId $PID -Mask $mask -MeasureCpuSet $MeasureCpuSet
        $stdout = $child.StandardOutput.ReadToEndAsync()
        $stderr = $child.StandardError.ReadToEndAsync()
        $isConsoleWrapper = [IO.Path]::GetFileNameWithoutExtension($Godot) -match '_console$'
        $enginePid = Get-EntryLoadingEnginePid -Child $child -IsConsoleWrapper $isConsoleWrapper
        if ($enginePid -le 0) { throw 'Could not identify the engine process' }
        $engineProcess = $child
        if ($enginePid -ne $child.Id) {
            $engine = Get-Process -Id $enginePid -ErrorAction Stop
            $engineProcess = $engine
            $leg.applied_affinity = Set-MeasurementOwnedAffinity -Process $engine -ExpectedParentId $child.Id -Mask $mask -MeasureCpuSet $MeasureCpuSet
        }
        $handle = [EntryLoadingCounters]::Open($enginePid)
        if ($handle -eq [IntPtr]::Zero) { throw "OpenProcess failed for engine PID $enginePid" }
        $script:ActiveEngineHandle = $handle
        $excluded = [int[]]@($PID, $child.Id, $enginePid)
        $leg.other_godot = @(Get-OtherGodotProcesses -Excluded $excluded)
        $confirmMarker = Join-Path $legRoot 'confirm.marker'
        $warmupMarker = Join-Path $legRoot 'warmup.marker'
        $deadline = [DateTime]::UtcNow.AddSeconds($LegTimeoutSec)
        $lastProgress = [DateTime]::UtcNow
        $lastGuard = [DateTime]::MinValue
        while (-not $child.HasExited) {
            if (([DateTime]::UtcNow - $lastGuard).TotalSeconds -ge 1) {
                Assert-MeasurementLaneFree -OperationName 'Entry loading running'
                if ($MeasurementGuard) { & $MeasurementGuard -EngineIds @($child.Id, $enginePid) }
                [void](Test-MeasurementEngineMask -Process $engineProcess -Mask $mask)
                $lastGuard = [DateTime]::UtcNow
            }
            if ($null -eq $before -and [IO.File]::Exists($confirmMarker)) {
                # The probe sleeps until the ack: no CPU or reads are lost or added.
                $ioBefore = [EntryLoadingCounters]::OtherIo($excluded)
                if ($null -ne $DiskIdle) { [void]$DiskIdle.NextValue(); [void]$DiskQueue.NextValue() }
                try {
                    $mainThreadId = [EntryLoadingCounters]::MainThreadId($enginePid)
                    if ($mainThreadId -ne 0) { $mainBefore = [EntryLoadingCounters]::ThreadCpu100ns($enginePid, $mainThreadId) }
                }
                catch { $mainThreadId = 0 }
                $cpuBefore = Get-MeasurementCpuPoint -ProcessId $enginePid
                $before = [EntryLoadingCounters]::Snapshot($handle)
                [IO.File]::WriteAllText((Join-Path $legRoot 'confirm.ack'), 'ack')
            }
            if ($null -ne $before -and $null -eq $after -and [IO.File]::Exists($warmupMarker)) {
                $after = [EntryLoadingCounters]::Snapshot($handle)
                $cpuAfter = Get-MeasurementCpuPoint -ProcessId $enginePid
                if ($mainThreadId -ne 0) {
                    try { $mainAfter = [EntryLoadingCounters]::ThreadCpu100ns($enginePid, $mainThreadId) } catch { $mainAfter = [long]-1 }
                }
                if ($null -ne $DiskIdle) {
                    $leg.disk_idle_pct = [Math]::Max(0.0, [Math]::Min(100.0, [double]$DiskIdle.NextValue()))
                    $leg.disk_queue = [double]$DiskQueue.NextValue()
                }
                $ioAfter = [EntryLoadingCounters]::OtherIo($excluded)
                [IO.File]::WriteAllText((Join-Path $legRoot 'warmup.ack'), 'ack')
            }
            if ([DateTime]::UtcNow -gt $deadline) {
                $leg.reason = "timeout_after_${LegTimeoutSec}s"
                Stop-EntryLoadingOwnedChild -Child $child -LegRoot $legRoot
                break
            }
            if (([DateTime]::UtcNow - $lastProgress).TotalSeconds -ge 30) {
                $phase = if ($null -eq $before) { 'menu' } elseif ($null -eq $after) { 'loading' } else { 'finishing' }
                # Write-Host: anything written to the output stream here would
                # become part of this function's return value.
                Write-Host ('ENTRY_LOADING_RUNNING leg={0} phase={1} pid={2}' -f $Index, $phase, $enginePid)
                $lastProgress = [DateTime]::UtcNow
            }
            Start-Sleep -Milliseconds 5
        }
        [void]$child.WaitForExit(30000)
        $leg.engine_exit = $child.ExitCode
        $text = $stdout.Result + "`n" + $stderr.Result
        [IO.File]::WriteAllText((Join-Path $legRoot 'wrapper_output.log'), $text)
        # Exit-time leak lines follow the measured boundary; count, do not reject.
        $outputLines = @($text -split "`r?`n")
        $serious = @($outputLines | Where-Object { (Test-GodotSeriousErrorLine -Line $_) -and
            -not ((Test-GodotLeakDiagnosticLine -Line $_) -or ($_ -match 'were never freed|resources still in use at exit|leaked at exit')) })
        $leg.serious_errors = $serious.Count
        $leg.error_samples = @($serious | Select-Object -First 3)
        # A GDScript error or a resource that failed to load means the leg did
        # not take the normal path (a skipped prewarm step looks faster than it
        # is), so it invalidates the leg. On the shared main tree this also
        # catches an editor/session reimport racing the measurement. Other
        # engine errors (e.g. the headless dummy-renderer texture race) are
        # recorded, never filtered (GRT-005).
        $scriptErrors = @($outputLines | Where-Object { $_ -match ('SCRIPT ERROR|Parse Error|Invalid call|Invalid access|Nonexistent function|' +
            'Invalid assignment|Failed to load script|Compilation failed|Failed loading resource|Unable to open file') })
        if ($ReadSet) {
            $readSetResult = Get-EntryLoadingReadSet -Lines $outputLines -ProjectPath $ProjectPath
            if ($null -ne $readSetResult) {
                $leg.read_set_files = $readSetResult.files
                $leg.read_set_mib = $readSetResult.total_bytes / [double]1MB
                $leg.read_set_by_kind = $readSetResult.by_kind
                $leg.read_set_top = @($readSetResult.rows | Select-Object -First 25)
                $tsv = @("bytes`tloads`tkind`tlabel`tpath") + @($readSetResult.rows | ForEach-Object {
                        "{0}`t{1}`t{2}`t{3}`t{4}" -f $_.bytes, $_.loads, $_.kind, $_.label, $_.path })
                [IO.File]::WriteAllLines((Join-Path $legRoot 'read_set.tsv'), [string[]]$tsv)
            }
        }
        $loadingPath = Join-Path $legRoot 'loading.json'
        $loading = $null
        if (Test-Path -LiteralPath $loadingPath -PathType Leaf) { $loading = [IO.File]::ReadAllText($loadingPath) | ConvertFrom-Json }
        if ($null -ne $loading) {
            if ($null -ne $loading.poll_selection_to_warmup_ms) { $leg.wall_seconds = [double]$loading.poll_selection_to_warmup_ms / 1000.0 }
            $leg.frames = $loading.frame_count
            $leg.empty_work_frames = $loading.boot_diagnostics.empty_work_frames
            $substeps = $loading.boot_diagnostics.substeps
            $leg.top_substeps = @(Get-EntryLoadingTopSubsteps -Substeps $substeps)
            $leg.grouped_substeps = @(Get-EntryLoadingGroupedSubsteps -Substeps $substeps)
            if ($null -ne $substeps) {
                $work = 0.0
                foreach ($property in $substeps.PSObject.Properties) { $work += [double]$property.Value.work_usec }
                $leg.step_work_seconds = $work / 1e6
            }
        }
        if ($null -ne $before -and $null -ne $after) {
            $otherIo = [EntryLoadingCounters]::OtherIoDelta($ioBefore, $ioAfter)
            $window = Get-EntryLoadingWindowMetrics -Before $before -After $after -OtherIoBytes $otherIo `
                -MainThreadBefore100ns $mainBefore -MainThreadAfter100ns $mainAfter -LogicalProcessors ([MeasurementCpuNative]::Count())
            foreach ($name in @('window_seconds', 'cpu_seconds', 'main_cpu_seconds', 'worker_cpu_seconds', 'read_mib', 'read_ops',
                    'write_mib', 'other_cpu_pct', 'other_cpu_cores', 'logical_processors', 'other_io_mib', 'other_io_mib_per_sec')) {
                $leg[$name] = $window.$name
            }
            $leg.contention = Get-EntryLoadingContentionClass -OtherCpuCores $leg.other_cpu_cores -OtherIoMibPerSec $leg.other_io_mib_per_sec
            $leg.cpu_set = Get-MeasurementCpuSplit -Before $cpuBefore -After $cpuAfter
        }
        $reasons = [Collections.Generic.List[string]]::new()
        if (-not [string]::IsNullOrEmpty($leg.reason)) { $reasons.Add($leg.reason) }
        if ($leg.engine_exit -ne 0) { $reasons.Add("engine_exit_$($leg.engine_exit)") }
        if ($text -notmatch [regex]::Escape($probeOk)) { $reasons.Add('probe_not_ok') }
        if ($null -eq $loading) { $reasons.Add('loading_json_missing') }
        elseif ([string]$loading.reason -ne 'boot_warmup_finished') { $reasons.Add('probe_reason_' + $loading.reason) }
        elseif (-not [bool]$loading.boot_diagnostics.marker_ack_confirm -or -not [bool]$loading.boot_diagnostics.marker_ack_warmup) {
            $reasons.Add('marker_handshake_timeout')
        }
        if ($null -eq $before -or $null -eq $after) { $reasons.Add('window_not_captured') }
        if ($scriptErrors.Count -gt 0) { $reasons.Add("load_or_script_errors_$($scriptErrors.Count)") }
        # The battle logs the floor-1 boss it built from the seed; a pinned leg
        # that measured another boss (pin lost, or the seed table changed) is invalid.
        $identity = [regex]::Match($text, 'floor1_identity map_seed=(\d+) opening_variant=([a-z_]+)')
        if ($identity.Success) {
            $leg.map_seed = [long]$identity.Groups[1].Value
            $leg.opening_variant = $identity.Groups[2].Value
        }
        if ($TowerMapSeed -gt 0) {
            if (-not $identity.Success) { $reasons.Add('opening_identity_missing') }
            elseif ($leg.map_seed -ne $TowerMapSeed) { $reasons.Add("tower_seed_not_pinned_$($leg.map_seed)") }
            elseif ($ExpectOpeningVariant -and $leg.opening_variant -ne $ExpectOpeningVariant) { $reasons.Add("opening_variant_$($leg.opening_variant)") }
        }
        $leg.ok = $reasons.Count -eq 0
        $leg.reason = $reasons -join ','
    }
    catch {
        # A leg-level failure (engine not found, counters unreadable) fails this
        # leg only; the run continues so history and the verdict still record it.
        $leg.ok = $false
        $leg.reason = 'leg_error:' + ($_.Exception.Message -replace '\s+', '_')
    }
    finally {
        if ($handle -ne [IntPtr]::Zero) { [EntryLoadingCounters]::Close($handle) }
        $script:ActiveEngineHandle = [IntPtr]::Zero
        if ($started -and -not $child.HasExited) { Stop-EntryLoadingOwnedChild -Child $child -LegRoot $legRoot }
        $script:ActiveChild = $null
    }
    $legObject = [pscustomobject]$leg
    $legObject | ConvertTo-Json -Depth 6 | Set-Content -Encoding UTF8 -LiteralPath (Join-Path $legRoot 'leg.json')
    return $legObject
}

$exitCode = 3
try {
    $priorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'Entry loading budget' -AllowDuringPlay
    $caller.PriorityClass = 'BelowNormal'
    if ($caller.PriorityClass -ne 'BelowNormal') { throw 'BelowNormal verification failed' }
    $budget = Read-EntryLoadingBudget -Path $BudgetPath
    Initialize-EntryLoadingCounters
    Initialize-MeasurementCpu
    New-Item -ItemType Directory -Force -Path $OutputRoot | Out-Null
    [IO.File]::WriteAllText((Join-Path $OutputRoot $script:EntryLoadingRunMarker), $runToken)
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $observerFlags = @(@('battle_perf_log.flag', 'battle_perf_detail.flag', 'battle_perf_samples.flag', 'battle_perf_frame_ring.flag', 'live_gate.flag') |
        Where-Object { Test-Path -LiteralPath (Join-Path $ProjectPath $_) } | ForEach-Object { $_ -replace '\.flag$', '' })
    if ($ReadSet) { $observerFlags += 'verbose' }
    $drive = ([IO.Path]::GetPathRoot($ProjectPath)).TrimEnd('\')
    $diskIdle = $null; $diskQueue = $null
    try {
        $diskIdle = New-Object Diagnostics.PerformanceCounter('LogicalDisk', '% Idle Time', $drive)
        $diskQueue = New-Object Diagnostics.PerformanceCounter('LogicalDisk', 'Avg. Disk Queue Length', $drive)
        [void]$diskIdle.NextValue(); [void]$diskQueue.NextValue()
    }
    catch { $diskIdle = $null; $diskQueue = $null }
    Write-Output ('ENTRY_LOADING_START legs={0} character={1} renderer={2} dwell={3} seed={6} opening={7} project={4} output={5}' -f $Legs, $Character, $renderer, $DwellSeconds, $ProjectPath, $OutputRoot,
        $(if ($TowerMapSeed -gt 0) { $TowerMapSeed } else { 'random' }), $(if ($TowerMapSeed -gt 0 -and $ExpectOpeningVariant) { $ExpectOpeningVariant } else { 'any' }))
    if ($observerFlags.Count -gt 0) {
        Write-Output ('ENTRY_LOADING_NOTE observer flags present in the project ({0}); results compare only with the same observer set' -f ($observerFlags -join '+'))
    }
    $legResults = [Collections.Generic.List[object]]::new()
    for ($index = 1; $index -le $Legs; $index++) {
        $legResult = Invoke-EntryLoadingLeg -Index $index -Godot $godot -DiskIdle $diskIdle -DiskQueue $diskQueue
        $legResults.Add($legResult)
        Write-Output ('ENTRY_LOADING_CPU cores={0} logical_processors={1} requested={2} applied={3} parent={4} split={5}' -f $legResult.other_cpu_cores, $legResult.logical_processors, $MeasureCpuSet, $legResult.applied_affinity, $legResult.launcher_parent_affinity, ($legResult.cpu_set | ConvertTo-Json -Compress))
        Write-Output ('ENTRY_LOADING_LEG {0}/{1} ok={2} cpu={3}(main={12},workers={13}) frames={14}(empty={15}) read={4} wall={5} step_work={6} other_cpu={7} other_io={8} disk_idle={9} contention={10} opening={16}{11}' -f
            $index, $Legs, $legResult.ok,
            (Format-EntryLoadingNumber -Value $legResult.cpu_seconds -Suffix 's'),
            (Format-EntryLoadingNumber -Value $legResult.read_mib -Format '0' -Suffix 'MiB'),
            (Format-EntryLoadingNumber -Value $legResult.wall_seconds -Suffix 's'),
            (Format-EntryLoadingNumber -Value $legResult.step_work_seconds -Suffix 's'),
            (Format-EntryLoadingNumber -Value $legResult.other_cpu_pct -Format '0' -Suffix '%'),
            (Format-EntryLoadingNumber -Value $legResult.other_io_mib_per_sec -Suffix 'MiB/s'),
            (Format-EntryLoadingNumber -Value $legResult.disk_idle_pct -Format '0' -Suffix '%'),
            $legResult.contention,
            ($(if ($legResult.serious_errors -gt 0) { ' engine_errors=' + $legResult.serious_errors } else { '' }) +
                $(if ($legResult.ok) { '' } else { ' reason=' + $legResult.reason })),
            (Format-EntryLoadingNumber -Value $legResult.main_cpu_seconds -Suffix 's'),
            (Format-EntryLoadingNumber -Value $legResult.worker_cpu_seconds -Suffix 's'),
            $(if ($null -eq $legResult.frames) { 'na' } else { $legResult.frames }),
            $(if ($null -eq $legResult.empty_work_frames) { 'na' } else { $legResult.empty_work_frames }),
            $(if ([string]::IsNullOrEmpty($legResult.opening_variant)) { 'na' } else { $legResult.opening_variant }))
    }
    $engineErrors = @($legResults | Where-Object { $_.serious_errors -gt 0 })
    if ($engineErrors.Count -gt 0) {
        Write-Output ('ENTRY_LOADING_NOTE engine errors in {0} leg(s), recorded not filtered; first: {1}' -f $engineErrors.Count,
            ([string]@($engineErrors[0].error_samples)[0]).Trim())
    }
    $summary = Get-EntryLoadingSummary -Legs $legResults.ToArray() -Budget $budget -RequiredLegs ([Math]::Min(2, $Legs))
    # Contributors come from the median-CPU valid leg.
    $okLegs = @($legResults | Where-Object { $_.ok } | Sort-Object -Property cpu_seconds)
    $representative = if ($okLegs.Count -gt 0) { $okLegs[[int][Math]::Floor(($okLegs.Count - 1) / 2)] } else { $null }
    $record = [ordered]@{
        schema = 1
        contention_definition = 'cpu_cores_v1'
        utc = [DateTime]::UtcNow.ToString('o')
        source = $Source
        head = $Head
        project = $ProjectPath
        fixture = [ordered]@{ character = $Character; stage = 1; league = 'champion'; dwell_seconds = $DwellSeconds; renderer = $renderer; user_data = 'fresh'
            tower_map_seed = $(if ($TowerMapSeed -gt 0) { $TowerMapSeed } else { $null })
            opening_variant = $(if ($TowerMapSeed -gt 0 -and $ExpectOpeningVariant) { $ExpectOpeningVariant } else { $null })
            measure_cpu_set = $MeasureCpuSet; applied_affinity = $legResults[0].applied_affinity; logical_processors = [MeasurementCpuNative]::Count() }
        observer_flags = $observerFlags
        verdict = $summary.verdict
        values = $summary.values
        verdicts = $summary.verdicts
        budgets = $summary.budgets
        suggested_budgets = $summary.suggested_budgets
        legs = @($legResults | ForEach-Object {
            [ordered]@{ index = $_.index; ok = $_.ok; reason = $_.reason; cpu_seconds = $_.cpu_seconds
                main_cpu_seconds = $_.main_cpu_seconds; worker_cpu_seconds = $_.worker_cpu_seconds
                frames = $_.frames; empty_work_frames = $_.empty_work_frames; read_mib = $_.read_mib
                wall_seconds = $_.wall_seconds; step_work_seconds = $_.step_work_seconds; engine_errors = $_.serious_errors
                other_cpu_pct = $_.other_cpu_pct
                other_cpu_cores = $_.other_cpu_cores; logical_processors = $_.logical_processors
                cpu_set = $_.cpu_set; requested_cpu_set = $_.requested_cpu_set
                applied_affinity = $_.applied_affinity; launcher_parent_affinity = $_.launcher_parent_affinity
                playing_at_launch = $_.playing_at_launch; play_process_ids = $_.play_process_ids
                other_io_mib_per_sec = $_.other_io_mib_per_sec; disk_idle_pct = $_.disk_idle_pct; contention = $_.contention
                map_seed = $_.map_seed; opening_variant = $_.opening_variant }
        })
        top_groups = $(if ($null -ne $representative) { @($representative.grouped_substeps) } else { @() })
        output = $OutputRoot
    }
    $recordObject = [pscustomobject]$record
    $previous = Get-EntryLoadingPreviousRecord -HistoryPath $HistoryPath -Record $recordObject
    if ($null -ne $representative) {
        foreach ($group in @($representative.grouped_substeps)) {
            Write-Output ('ENTRY_LOADING_TOP {0} {1}' -f (Format-EntryLoadingNumber -Value ($group.work_ms / 1000.0) -Format '0.00' -Suffix 's'), $group.group)
        }
    }
    $readSetLeg = @($legResults | Where-Object { $null -ne $_.read_set_mib } | Select-Object -First 1)
    if ($readSetLeg.Count -gt 0) {
        $leg0 = $readSetLeg[0]
        $coverage = if ($null -ne $leg0.read_mib -and $leg0.read_mib -gt 0) { 100.0 * $leg0.read_set_mib / $leg0.read_mib } else { $null }
        Write-Output ('ENTRY_LOADING_READ_SET leg={0} files={1} listed={2} measured_read={3} coverage={4}' -f $leg0.index, $leg0.read_set_files,
            (Format-EntryLoadingNumber -Value $leg0.read_set_mib -Format '0' -Suffix 'MiB'),
            (Format-EntryLoadingNumber -Value $leg0.read_mib -Format '0' -Suffix 'MiB'),
            (Format-EntryLoadingNumber -Value $coverage -Format '0' -Suffix '%'))
        Write-Output ('ENTRY_LOADING_READ_KIND ' + (@($leg0.read_set_by_kind.GetEnumerator() | ForEach-Object {
                    '{0}={1}' -f $_.Key, (Format-EntryLoadingNumber -Value ($_.Value / [double]1MB) -Format '0.0' -Suffix 'MiB') }) -join ' '))
        foreach ($row in @($leg0.read_set_top | Select-Object -First 20)) {
            Write-Output ('ENTRY_LOADING_READ {0} {1} {2}' -f (Format-EntryLoadingNumber -Value ($row.bytes / [double]1MB) -Format '0.0' -Suffix 'MiB'),
                $row.kind, $row.label)
        }
    }
    $recordObject | ConvertTo-Json -Depth 8 | Set-Content -Encoding UTF8 -LiteralPath (Join-Path $OutputRoot 'summary.json')
    if (-not [string]::IsNullOrWhiteSpace($HistoryPath)) {
        $historyDirectory = Split-Path -Parent $HistoryPath
        if (-not [string]::IsNullOrWhiteSpace($historyDirectory)) { New-Item -ItemType Directory -Force -Path $historyDirectory | Out-Null }
        [IO.File]::AppendAllText($HistoryPath, ($recordObject | ConvertTo-Json -Depth 8 -Compress) + "`n", [Text.UTF8Encoding]::new($false))
    }
    Write-Output (Format-EntryLoadingVerdictLine -Summary $summary -Record $recordObject -Previous $previous -OutputPath $OutputRoot)
    $exitCode = switch ($summary.verdict) { 'RED' { 1 } 'INCOMPLETE' { 3 } default { 0 } }
    $pruned = @(Remove-EntryLoadingOldRuns -Root (Split-Path -Parent $OutputRoot) -Keep $KeepRuns -Current $OutputRoot)
    if ($pruned.Count -gt 0) { Write-Output ('ENTRY_LOADING_NOTE removed {0} old run folder(s), kept {1}' -f $pruned.Count, $KeepRuns) }
}
catch {
    Write-Output ('ENTRY_LOADING_BUDGET verdict=INCOMPLETE error={0} output={1}' -f ($_.Exception.Message -replace '\s+', ' '), $OutputRoot)
    $exitCode = 3
}
finally {
    if ($script:ActiveEngineHandle -ne [IntPtr]::Zero) { [EntryLoadingCounters]::Close($script:ActiveEngineHandle) }
    Restore-GodotValidationPriority -Context $priorityContext
    if ($caller.PriorityClass -ne $originalPriority) { $caller.PriorityClass = $originalPriority }
}
exit $exitCode
