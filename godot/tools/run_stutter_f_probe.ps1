param(
    [Parameter(Mandatory = $true)][string]$GodotExe,
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path,
    [ValidateSet("reward", "battle", "draw", "ember_rules")][string]$Probe = "reward",
    [string[]]$ProbeArguments = @(),
    [switch]$RewardCacheReverse,
    [switch]$CompanionPrewarmReverse,
    [switch]$ItemPrewarmReverse,
    [switch]$RequireExclusive,
    [switch]$RequireQuiescentIo,
    [switch]$ObserveIoContention,
    [switch]$P1ObserveContention,
    [switch]$PreflightOnly,
    [switch]$VerboseEngine,
    [switch]$Canonical,
    [switch]$CanonicalRing,
    [switch]$SamplesOnly,
    [switch]$MemoryTelemetry,
    [ValidateSet('mobile','forward_plus')][string]$RenderingMethod = 'mobile',
    [ValidateRange(320,7680)][int]$Width = 760,
    [ValidateRange(320,4320)][int]$Height = 750,
    [switch]$Fullscreen,
    [switch]$M1DisplayProfile,
    [ValidateRange(0,43200)][int]$WaitSeconds = 0,
    [ValidateRange(1,1800)][int]$TimeoutSeconds = 900
)

$ErrorActionPreference = "Stop"
if($P1ObserveContention -and (-not $ObserveIoContention -or $RequireExclusive)){
    throw 'P1 observation requires contention telemetry and non-exclusive execution'
}
if ($ObserveIoContention -and (-not $RequireQuiescentIo -or -not $Canonical -or $Probe -ne 'battle')) {
    throw 'ObserveIoContention requires a canonical battle probe with unchanged IO sampling enabled'
}
. (Join-Path $PSScriptRoot "assert_no_interactive_godot_game.ps1")
. (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
. (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
. (Join-Path $PSScriptRoot "stutter_f_external_io_guard.ps1")
$validationPriorityContext = $null
$caller = [Diagnostics.Process]::GetCurrentProcess()
$originalPriority = $caller.PriorityClass
$environmentNames = @("APPDATA", "STUTTER_F_PROBE_OUTPUT", "STUTTER_F3_REWARD_CACHE_REVERSE", "STUTTER_F4_LINGPET_TRANSITION_PREWARM_REVERSE", "PINGFIGHTER_BATTLE_PERF_LOG", "PINGFIGHTER_BATTLE_PERF_DETAIL", "PINGFIGHTER_BATTLE_PERF_SAMPLES", "PINGFIGHTER_BATTLE_PERF_RING", "PINGFIGHTER_BATTLE_PERF_INTERVAL_SEC")
$previousEnvironment = @{}
$environmentNames += 'STUTTER_F1_ITEM_PREWARM_REVERSE'
$environmentNames += 'STUTTER_F_PROBE_PRIORITY_GATE'
$environmentNames += 'STUTTER_M1_DISPLAY_PROFILE'
foreach ($name in $environmentNames) {
    $previousEnvironment[$name] = [Environment]::GetEnvironmentVariable($name, "Process")
}
$runToken = "stutter_f_probe_{0}_{1}_{2}" -f $Probe, $PID, [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff")
$runRoot = Join-Path $ProjectPath (".godot\codex_captures\" + $runToken)
$child = $null
$metadata = $null

function Get-FGodotProcesses {
    # Exported project binaries keep compatibility names rather than Godot*.
    # They compete for the same renderer and invalidate an exclusive leg too.
    @(Get-CimInstance Win32_Process -Filter "Name LIKE 'Godot%' OR Name LIKE 'DiskHearts%' OR Name LIKE 'Lingpia%' OR Name LIKE 'PingFighter%'" |
        Select-Object ProcessId,ParentProcessId,Name,CommandLine)
}

function Add-FDiskSample {
    param([string]$Phase)
    $diskWatch = [Diagnostics.Stopwatch]::StartNew()
    $disk = [IO.DriveInfo]::new('D:\')
    $row = @{utc=[DateTime]::UtcNow.ToString('o');phase=$Phase;free_bytes=[long]$disk.AvailableFreeSpace}
    $row.query_msec = $diskWatch.Elapsed.TotalMilliseconds
    $metadata.disk_samples += $row
    if ($row.free_bytes -lt $metadata.disk_min_free_bytes) { $metadata.disk_min_free_bytes = $row.free_bytes }
    if ($row.free_bytes -lt $metadata.disk_threshold_bytes) { $metadata.disk_environment_contaminated = $true }
}

function Stop-FOwnedChild {
    if ($null -eq $child -or $child.HasExited) { return }
    $identity = Get-CimInstance Win32_Process -Filter ("ProcessId=" + $child.Id)
    if ($null -eq $identity -or $identity.ParentProcessId -ne $PID -or
        -not ([string]$identity.CommandLine).Contains($runRoot)) {
        throw 'Cannot verify F child ownership; refusing process termination'
    }
    & (Join-Path $env:SystemRoot 'System32/taskkill.exe') /PID $child.Id /T /F | Out-Null
    [void]$child.WaitForExit(10000)
}

function Add-FExternalIoSample {
    param([string]$Phase)
    if(-not $RequireQuiescentIo){return}
    $sample=Get-StutterFExternalIoSample
    $metadata.external_io_samples+=@{phase=$Phase;sample=$sample}
    if(-not (Test-StutterFExternalIoClear $sample)){$metadata.external_io_contaminated=$true}
}

try {
    $validationPriorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName "Stutter F isolated diagnostic probe" -AllowDuringPlay
    if ($caller.PriorityClass -notin @("BelowNormal", "Idle")) { $caller.PriorityClass = "BelowNormal" }
    if ($caller.PriorityClass -notin @("BelowNormal", "Idle")) { throw "BelowNormal validation priority required" }
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    New-Item -ItemType Directory -Path $runRoot -Force | Out-Null
    $userData = Join-Path $runRoot "userdata"
    New-Item -ItemType Directory -Path $userData -Force | Out-Null
    $deadline = [DateTime]::UtcNow.AddSeconds($WaitSeconds)
    do {
        $companions = @(Get-FGodotProcesses)
        ConvertTo-Json -InputObject $companions -Depth 4 | Set-Content -Encoding UTF8 -LiteralPath (Join-Path $runRoot 'preflight_processes.json')
        $ioClear=$true
        if($RequireQuiescentIo){
            $ioSample=Get-StutterFExternalIoSample
            $ioSample | ConvertTo-Json -Depth 4 | Set-Content -Encoding UTF8 -LiteralPath (Join-Path $runRoot 'preflight_io.json')
            $ioClear=Test-StutterFExternalIoClear $ioSample
        }
        if ((-not $RequireExclusive -or $companions.Count -eq 0) -and ($ioClear -or $P1ObserveContention)) { break }
        Write-Output ('STUTTER_F_WAIT companion_processes={0} pids={1}' -f $companions.Count,($companions.ProcessId -join ','))
        if ([DateTime]::UtcNow -ge $deadline) {
            Write-Output ('STUTTER_F_BLOCKED exit=3 reason=exclusive_or_io_environment_required output={0}' -f $runRoot)
            exit 3
        }
        Start-Sleep -Seconds 5
    } while ($true)
    $scriptPath = "res://tools/stutter_f_{0}_perf_probe.gd" -f $Probe
    if ($Probe -eq 'ember_rules') { $scriptPath = 'res://tools/ember_run_life_production_qa.gd' }
    $sourcePath = Join-Path $ProjectPath ($scriptPath.Substring(6))
    if (-not (Test-Path -LiteralPath $sourcePath -PathType Leaf)) { throw "Probe source missing: $sourcePath" }
    if ($PreflightOnly) {
        Write-Output ('STUTTER_F_PREFLIGHT_OK exit=0 companion_processes={0} output={1}' -f $companions.Count,$runRoot)
        exit 0
    }
    Write-Output ("STUTTER_F_PROBE_START probe={0} priority={1} companion_processes={2} output={3}" -f $Probe, $caller.PriorityClass, $companions.Count, $runRoot)
    $env:APPDATA = $userData
    $env:STUTTER_F_PROBE_OUTPUT = $runRoot
    $env:STUTTER_F_PROBE_PRIORITY_GATE = [string][int]($Probe -in @('battle','draw','ember_rules'))
    $env:STUTTER_M1_DISPLAY_PROFILE = $null
    if ($M1DisplayProfile) {
        if ($Probe -ne 'battle') { throw 'M1 display contract requires the battle probe' }
        $env:STUTTER_M1_DISPLAY_PROFILE = @{renderer=$RenderingMethod;width=$Width;height=$Height;fullscreen=[bool]$Fullscreen;screen=0;vsync='off'} | ConvertTo-Json -Compress
    } elseif ($RenderingMethod -ne 'mobile' -or $Width -ne 760 -or $Height -ne 750 -or $Fullscreen) {
        throw 'Non-default display arguments require M1DisplayProfile (post-boot verification)'
    }
    $env:STUTTER_F3_REWARD_CACHE_REVERSE = [string][int]$RewardCacheReverse.IsPresent
    $env:STUTTER_F4_LINGPET_TRANSITION_PREWARM_REVERSE = [string][int]$CompanionPrewarmReverse.IsPresent
    $env:STUTTER_F1_ITEM_PREWARM_REVERSE = [string][int]$ItemPrewarmReverse.IsPresent
    $env:PINGFIGHTER_BATTLE_PERF_LOG = "1"
    $env:PINGFIGHTER_BATTLE_PERF_DETAIL = "1"
    $env:PINGFIGHTER_BATTLE_PERF_SAMPLES = "1"
    $env:PINGFIGHTER_BATTLE_PERF_RING = "1"
    if ($Canonical) {
        if ($Probe -ne 'battle') { throw 'Canonical windows require battle probe' }
        $env:PINGFIGHTER_BATTLE_PERF_DETAIL = "0"
        $env:PINGFIGHTER_BATTLE_PERF_RING = "0"
        $ProbeArguments += '--canonical'
    }
    if ($CanonicalRing) {
        if (-not $Canonical) { throw 'CanonicalRing requires Canonical' }
        $env:PINGFIGHTER_BATTLE_PERF_RING = '1'
        $ProbeArguments += '--canonical-ring'
    }
    if ($SamplesOnly) {
        if ($Probe -ne 'battle' -or $Canonical -or $CanonicalRing) {
            throw 'SamplesOnly requires a non-canonical battle diagnostic'
        }
        $env:PINGFIGHTER_BATTLE_PERF_DETAIL = '0'
        $env:PINGFIGHTER_BATTLE_PERF_RING = '0'
        $ProbeArguments += '--samples-only'
    }
    $env:PINGFIGHTER_BATTLE_PERF_INTERVAL_SEC = "2"
    $logPath = Join-Path $runRoot "godot.log"
    $windowArgument = if ($Fullscreen) { '--fullscreen' } else { '--windowed' }
    $arguments = @("--path", $ProjectPath, $windowArgument, "--resolution", ('{0}x{1}' -f $Width,$Height), "--rendering-method", $RenderingMethod, "--rendering-driver", "vulkan", "--log-file", $logPath, "-s", $scriptPath, "--") + $ProbeArguments
    if ($VerboseEngine) { $arguments = @('--verbose') + $arguments }
    $metadata = [ordered]@{
        schema=1; probe=$Probe; arguments=$ProbeArguments; project=$ProjectPath
        started_utc=[DateTime]::UtcNow.ToString('o'); companion_before=$companions
        companion_during=@(); priority_drift=@(); require_exclusive=[bool]$RequireExclusive
        source_sha256=(Get-FileHash -LiteralPath $sourcePath -Algorithm SHA256).Hash
        wrapper_sha256=(Get-FileHash -LiteralPath $PSCommandPath -Algorithm SHA256).Hash
        acceptance='diagnostic_only'
        m1_display_profile=[bool]$M1DisplayProfile
        requested_display=@{renderer=$RenderingMethod;width=$Width;height=$Height;fullscreen=[bool]$Fullscreen;screen=0;vsync=$(if($M1DisplayProfile){'off'}else{'unchanged'})}
        verbose_engine=[bool]$VerboseEngine
        canonical_windows=[bool]$Canonical
        canonical_ring=[bool]$CanonicalRing
        samples_only=[bool]$SamplesOnly
        item_prewarm_reverse=[bool]$ItemPrewarmReverse
        priority_gate=$null
        disk_samples=@(); disk_min_free_bytes=[long]::MaxValue
        disk_threshold_bytes=5000000000L; disk_environment_contaminated=$false
        require_quiescent_io=[bool]$RequireQuiescentIo
        observe_io_contention=[bool]$ObserveIoContention
        contended=[bool]$ObserveIoContention
        external_io_samples=@(); external_io_contaminated=$false
        external_io_guard_sha256=(Get-FileHash -LiteralPath (Join-Path $PSScriptRoot 'stutter_f_external_io_guard.ps1') -Algorithm SHA256).Hash
    }
    Add-FDiskSample -Phase 'before_launch'
    Add-FExternalIoSample -Phase 'before_launch'
    if($metadata.external_io_contaminated -and -not $ObserveIoContention){throw 'Bulk Git/LFS IO or unavailable counter before launch; leg blocked'}
    $psi = New-Object Diagnostics.ProcessStartInfo
    $psi.FileName = $godot
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    foreach ($arg in $arguments) { if ($arg.Contains('"')) { throw 'Embedded native quote is not supported' } }
    $psi.Arguments = ($arguments | ForEach-Object { '"' + $_ + '"' }) -join ' '
    if ($RequireExclusive -and @(Get-FGodotProcesses).Count -ne 0) { throw 'Exclusive environment changed before launch' }
    $child = New-Object Diagnostics.Process
    $child.StartInfo = $psi
    Assert-MeasurementLaneFree -OperationName 'Stutter F probe process launch'
    [void]$child.Start()
    $child.PriorityClass = 'BelowNormal'
    if ($child.PriorityClass -ne 'BelowNormal') { throw 'F child BelowNormal verification failed' }
    $stdout = $child.StandardOutput.ReadToEndAsync()
    $stderr = $child.StandardError.ReadToEndAsync()
    $owned = @($child.Id)
    $childDeadline = [DateTime]::UtcNow.AddSeconds($TimeoutSeconds)
    $lastProgress = [DateTime]::MinValue
    $lastMemorySample = [DateTime]::MinValue
    $lastIoSample = [DateTime]::MinValue
    $metadata.memory_telemetry = [bool]$MemoryTelemetry
    $metadata.memory_samples = @()
    while (-not $child.WaitForExit(1000)) {
        Add-FDiskSample -Phase 'running'
        if ([DateTime]::UtcNow -gt $childDeadline) { throw 'F probe watchdog expired' }
        $snapshot = @(Get-FGodotProcesses)
        foreach ($process in $snapshot) {
            if ($owned -contains [int]$process.ParentProcessId -and $owned -notcontains [int]$process.ProcessId) {
                $owned += [int]$process.ProcessId
            }
        }
        foreach ($process in $snapshot) {
            if ($owned -notcontains [int]$process.ProcessId) {
                $metadata.companion_during += @{utc=[DateTime]::UtcNow.ToString('o');pid=$process.ProcessId;command=$process.CommandLine}
                continue
            }
            $ownedProcess = Get-Process -Id $process.ProcessId -ErrorAction SilentlyContinue
            if ($null -eq $ownedProcess -or $ownedProcess.HasExited) { continue }
            if ($ownedProcess.PriorityClass -notin @('BelowNormal','Idle')) {
                $metadata.priority_drift += @{utc=[DateTime]::UtcNow.ToString('o');pid=$process.ProcessId;priority=[string]$ownedProcess.PriorityClass}
                if ($null -ne $metadata.priority_gate) { throw 'Priority changed after probe admission; leg invalid' }
                $ownedProcess.PriorityClass = 'BelowNormal'
                if ($ownedProcess.PriorityClass -ne 'BelowNormal') { throw 'F engine BelowNormal restoration failed' }
            }
        }
        $priorityRequest = Join-Path $runRoot 'priority_request.json'
        if ($null -eq $metadata.priority_gate -and (Test-Path -LiteralPath $priorityRequest)) {
            $request = Get-Content -LiteralPath $priorityRequest -Raw -Encoding UTF8 | ConvertFrom-Json
            $requestedPid = [int]$request.pid
            if ($owned -notcontains $requestedPid) { throw 'Priority request PID is not an owned process' }
            $requestedProcess = Get-Process -Id $requestedPid -ErrorAction Stop
            if ($requestedProcess.PriorityClass -notin @('BelowNormal','Idle')) { throw 'Priority admission requires BelowNormal' }
            $metadata.priority_gate = @{pid=$requestedPid;utc=[DateTime]::UtcNow.ToString('o');priority=[string]$requestedProcess.PriorityClass}
            $temporaryGrant = Join-Path $runRoot 'priority_granted.pending'
            $metadata.priority_gate | ConvertTo-Json | Set-Content -Encoding UTF8 -LiteralPath $temporaryGrant
            Move-Item -LiteralPath $temporaryGrant -Destination (Join-Path $runRoot 'priority_granted.json')
            Write-Output ('STUTTER_F_PRIORITY_READY pid={0} priority={1}' -f $requestedPid,$requestedProcess.PriorityClass)
        }
        if ($RequireExclusive -and $metadata.companion_during.Count -gt 0) { throw 'Companion entered exclusive F measurement; leg invalid' }
        if($RequireQuiescentIo -and ([DateTime]::UtcNow-$lastIoSample).TotalSeconds -ge 2){
            Add-FExternalIoSample -Phase 'during_probe'
            $lastIoSample=[DateTime]::UtcNow
            if($metadata.external_io_contaminated -and -not $ObserveIoContention){throw 'Bulk Git/LFS IO or unavailable counter during F measurement; leg invalid'}
        }
        if ($MemoryTelemetry -and ([DateTime]::UtcNow - $lastMemorySample).TotalSeconds -ge 5) {
            $memoryWatch = [Diagnostics.Stopwatch]::StartNew()
            $memoryRow = [ordered]@{utc=[DateTime]::UtcNow.ToString('o');owned=@()}
            try {
                $memory = Get-CimInstance Win32_PerfFormattedData_PerfOS_Memory -ErrorAction Stop
                $memoryRow.available_mib = [long]$memory.AvailableMBytes
                $memoryRow.committed_bytes = [long]$memory.CommittedBytes
                $memoryRow.commit_limit_bytes = [long]$memory.CommitLimit
                $memoryRow.page_reads_per_sec = [long]$memory.PageReadsPersec
                $memoryRow.pages_input_per_sec = [long]$memory.PagesInputPersec
                $memoryRow.pages_output_per_sec = [long]$memory.PagesOutputPersec
                foreach ($ownedPid in $owned) {
                    $memoryProcess = Get-Process -Id $ownedPid -ErrorAction SilentlyContinue
                    if ($null -ne $memoryProcess) {
                        $memoryRow.owned += @{pid=$ownedPid;private_bytes=$memoryProcess.PrivateMemorySize64;working_set_bytes=$memoryProcess.WorkingSet64;cpu_sec=$memoryProcess.CPU}
                    }
                }
            } catch { $memoryRow.error = $_.Exception.Message }
            $memoryRow.query_msec = $memoryWatch.Elapsed.TotalMilliseconds
            $metadata.memory_samples += $memoryRow
            $lastMemorySample = [DateTime]::UtcNow
        }
        if (([DateTime]::UtcNow - $lastProgress).TotalSeconds -ge 30) {
            Write-Output ('STUTTER_F_RUNNING pid={0} probe={1} contaminated={2}' -f $child.Id,$Probe,($metadata.companion_during.Count -gt 0))
            $lastProgress = [DateTime]::UtcNow
        }
    }
    Add-FExternalIoSample -Phase 'after_exit'
    if($metadata.external_io_contaminated -and -not $ObserveIoContention){throw 'Bulk Git/LFS IO or unavailable counter at F measurement exit; leg invalid'}
    $exitCode = $child.ExitCode
    $combined = $stdout.Result + "`n" + $stderr.Result
    $combined | Set-Content -Encoding UTF8 -LiteralPath (Join-Path $runRoot 'wrapper_output.log')
    $output = $combined -split "`r?`n"
    $metadata.engine_exit = $exitCode
    $output | Where-Object { $_.ToString() -match '^\[StutterF|^stutter_f_|^Godot Engine|^Vulkan|^SCRIPT ERROR:|^ERROR:' } | Select-Object -Unique | ForEach-Object { Write-Output $_ }
    $seriousErrors = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    $metadata.serious_errors = $seriousErrors.Count
    $marker = "stutter_f_{0}_perf_probe: ok" -f $Probe
    if ($exitCode -ne 0 -or $seriousErrors.Count -gt 0 -or -not ($output | Out-String).Contains($marker)) {
        throw "Stutter F probe failed: exit=$exitCode serious=$($seriousErrors.Count) log=$logPath"
    }
    # A successful collection is not a performance gate. Concurrency, thresholds,
    # reverse effects and pixel comparisons are checked separately in the report.
    Write-Output ("STUTTER_F_PROBE_OK exit={0} companion_processes={1} acceptance=diagnostic_only output={2}" -f $exitCode, $companions.Count, $runRoot)
}
finally {
    try { Stop-FOwnedChild }
    finally {
        try {
            if ($null -ne $metadata) {
                Add-FDiskSample -Phase 'after_exit'
                $metadata.finished_utc = [DateTime]::UtcNow.ToString('o')
                $metadata | ConvertTo-Json -Depth 8 | Set-Content -Encoding UTF8 -LiteralPath (Join-Path $runRoot 'run.json')
            }
        }
        finally {
            foreach ($name in $environmentNames) {
                [Environment]::SetEnvironmentVariable($name, $previousEnvironment[$name], "Process")
            }
            Restore-GodotValidationPriority -Context $validationPriorityContext
            if ($caller.PriorityClass -ne $originalPriority) { $caller.PriorityClass = $originalPriority }
            if ($caller.PriorityClass -ne $originalPriority) { throw "Caller priority restoration failed" }
        }
    }
}
