param(
    [string]$GodotExe = '',
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path,
    [ValidateSet('keep','pacing_off','batch_off','lookahead_off')][string]$Variant = 'keep',
    [ValidateSet('all','perf','off')][string]$Observer = 'all',
    [switch]$Diagnostics,
    [switch]$RenderBreakdown,
    [switch]$StopAtWarmup,
    [ValidateRange(0,120)][double]$DwellSeconds=1,
    [ValidateSet('smasher','viper')][string]$Character='smasher',
    [switch]$DisableH,
    [ValidateSet('keep','transition_off','sized_textures_off','consumer_scripts_off','logo_cache_off')][string]$HRev2Variant='keep',
    [ValidateSet('keep','result_subthreads','script_subthreads_off','early_scripts_off','early_audio_off','ready_work_off','audio_harvest_batch_off')][string]$HRev1Variant='keep',
    [switch]$PreflightOnly,
    [ValidateRange(0,43200)][int]$WaitSeconds = 0
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$caller = [Diagnostics.Process]::GetCurrentProcess()
$originalPriority = $caller.PriorityClass
$priorityContext = $null
$runToken = 'stutter_g_{0}_{1}' -f $PID, [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff')
$runRoot = Join-Path $ProjectPath ('.godot/codex_captures/' + $runToken)
$child = $null

function Stop-GOwnedChild {
    if ($null -eq $child -or $child.HasExited) { return }
    $identity = Get-CimInstance Win32_Process -Filter ("ProcessId=" + $child.Id)
    if ($null -eq $identity -or $identity.ParentProcessId -ne $PID -or
        -not ([string]$identity.CommandLine).Contains($runRoot)) {
        throw 'Cannot verify G child ownership; refusing process termination'
    }
    & (Join-Path $env:SystemRoot 'System32/taskkill.exe') /PID $child.Id /T /F | Out-Null
    [void]$child.WaitForExit(10000)
}

function Get-GMeasurementBlockers {
    # All Godot processes count, including other checkouts and console hosts.
    # A Batch F shell also reserves its between-leg gaps.
    @(Get-CimInstance Win32_Process | Where-Object {
        $_.ProcessId -ne $PID -and (
            $_.Name -like 'Godot*' -or
            ($_.Name -match '^(powershell|pwsh)\.exe$' -and
             $_.CommandLine -match '(?i)(?:run_stutter_f_|stutter_f.*matrix)')
        )
    } | Select-Object ProcessId,ParentProcessId,Name,CommandLine)
}

try {
    $priorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'Stutter G diagnostic wrapper' -AllowDuringPlay
    $caller.PriorityClass = 'BelowNormal'
    if ($caller.PriorityClass -ne 'BelowNormal') { throw 'BelowNormal verification failed' }
    New-Item -ItemType Directory -Path $runRoot -Force | Out-Null
    $deadline = [DateTime]::UtcNow.AddSeconds($WaitSeconds)
    do {
        $blockers = @(Get-GMeasurementBlockers)
        $blockers | ConvertTo-Json -Depth 4 | Set-Content -Encoding UTF8 -LiteralPath (Join-Path $runRoot 'preflight_processes.json')
        if ($blockers.Count -eq 0) { break }
        Write-Output ('STUTTER_G_WAIT companion_processes={0} pids={1}' -f $blockers.Count, (($blockers.ProcessId) -join ','))
        if ([DateTime]::UtcNow -ge $deadline) {
            Write-Output ('STUTTER_G_BLOCKED exit=3 reason=exclusive_environment_required output={0}' -f $runRoot)
            exit 3
        }
        Start-Sleep -Seconds 10
    } while ($true)
    if ($PreflightOnly) {
        Write-Output ('STUTTER_G_PREFLIGHT_OK exit=0 companion_processes=0 output={0}' -f $runRoot)
        exit 0
    }
    $flags = @('battle_perf_log.flag','battle_perf_detail.flag','battle_perf_samples.flag','battle_perf_frame_ring.flag','live_gate.flag')
    foreach ($flag in $flags) {
        if (Test-Path -LiteralPath (Join-Path $ProjectPath $flag)) { throw "Flag contaminates controlled observer preset: $flag" }
    }
    if ($Diagnostics -and $Observer -ne 'all') { throw 'G2 diagnostic events require all observers; run G3 without Diagnostics' }
    if ($RenderBreakdown -and -not $Diagnostics) { throw 'Render breakdown requires Diagnostics' }
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $logPath = Join-Path $runRoot 'godot.log'
    $userData = Join-Path $runRoot 'userdata'
    New-Item -ItemType Directory -Path $userData -Force | Out-Null
    $psi = New-Object Diagnostics.ProcessStartInfo
    $psi.FileName = $godot
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    # Native argument quoting only; no shell evaluates this argument string.
    $nativeArgs = @('--path',$ProjectPath,'--windowed','--resolution','760x750','--rendering-method','mobile','--rendering-driver','vulkan','--log-file',$logPath,'--script','res://tools/stutter_g_loading_probe.gd')
    foreach ($arg in $nativeArgs) { if ($arg.Contains('"')) { throw 'Embedded native quote is not supported' } }
    $psi.Arguments = ($nativeArgs | ForEach-Object { '"' + $_ + '"' }) -join ' '
    $reverseNames = @('STUTTER_E_REV1_DISABLE_LOADING_PACING_FIXTURE','STUTTER_E_REV1_DISABLE_BATCH_HARVEST_FIXTURE','STUTTER_E_REV1_DISABLE_CROSS_STEP_LOOKAHEAD_FIXTURE')
    # Presence-based reverse fixtures must be REMOVED, not assigned "0".
    foreach ($key in @($psi.EnvironmentVariables.Keys)) {
        if ($key -match '^(STUTTER_|PINGFIGHTER_BATTLE_PERF_|PINGFIGHTER_LIVE_GATE|PINGFIGHTER_BOOT_WARMUP_)') {
            $psi.EnvironmentVariables.Remove($key)
        }
    }
    $psi.EnvironmentVariables['APPDATA'] = $userData
    $psi.EnvironmentVariables['STUTTER_G_PROBE_OUTPUT'] = $runRoot
    $psi.EnvironmentVariables['STUTTER_G_DWELL_SECONDS'] = $DwellSeconds.ToString([Globalization.CultureInfo]::InvariantCulture)
    $psi.EnvironmentVariables['STUTTER_G_CHARACTER'] = $Character
    $hRev1Flags = @{
        result_subthreads='STUTTER_H_REV1_RESULT_SUBTHREADS_FIXTURE'
        script_subthreads_off='STUTTER_H_REV1_SCRIPT_SUBTHREADS_OFF_FIXTURE'
        early_scripts_off='STUTTER_H_REV1_DISABLE_EARLY_SCRIPTS_FIXTURE'
        early_audio_off='STUTTER_H_REV1_DISABLE_EARLY_AUDIO_FIXTURE'
        ready_work_off='STUTTER_H_REV1_DISABLE_READY_WORK_FIXTURE'
        audio_harvest_batch_off='STUTTER_H_REV1_DISABLE_AUDIO_HARVEST_BATCH_FIXTURE'
    }
    if ($HRev1Variant -ne 'keep') { $psi.EnvironmentVariables[$hRev1Flags[$HRev1Variant]]='1' }
    $hRev2Flags=@{
        transition_off='STUTTER_H_REV2_DISABLE_TRANSITION_PREWARM_FIXTURE'
        sized_textures_off='STUTTER_H_REV2_DISABLE_SIZED_TEXTURES_FIXTURE'
        consumer_scripts_off='STUTTER_H_REV2_DISABLE_CONSUMER_SCRIPTS_FIXTURE'
        logo_cache_off='STUTTER_H_REV2_DISABLE_LOGO_CACHE_FIXTURE'
    }
    if ($HRev2Variant -ne 'keep') { $psi.EnvironmentVariables[$hRev2Flags[$HRev2Variant]]='1' }
    if ($DisableH) {
        $psi.EnvironmentVariables['STUTTER_H_DISABLE_INDEPENDENT_WORK_FIXTURE']='1'
        $psi.EnvironmentVariables['STUTTER_H_DISABLE_TEXTURE_BATCH_FIXTURE']='1'
        $psi.EnvironmentVariables['STUTTER_H_THREADED_CINEMATIC_BUILD_FIXTURE']='1'
    }
    if ($Variant -ne 'keep') {
        $reverseIndex = @{pacing_off=0;batch_off=1;lookahead_off=2}[$Variant]
        $psi.EnvironmentVariables[$reverseNames[$reverseIndex]] = '1'
    }
    if ($Observer -ne 'off') {
        $psi.EnvironmentVariables['PINGFIGHTER_BATTLE_PERF_LOG'] = '1'
        $psi.EnvironmentVariables['PINGFIGHTER_BATTLE_PERF_SAMPLES'] = '1'
    }
    if ($Observer -eq 'all') {
        $psi.EnvironmentVariables['PINGFIGHTER_BATTLE_PERF_DETAIL'] = '1'
        $psi.EnvironmentVariables['PINGFIGHTER_BATTLE_PERF_RING'] = '1'
        $psi.EnvironmentVariables['PINGFIGHTER_LIVE_GATE'] = '1'
    }
    if ($Diagnostics) {
        $psi.EnvironmentVariables['STUTTER_G_LOADING_DIAGNOSTICS'] = '1'
        $psi.EnvironmentVariables['PINGFIGHTER_BOOT_WARMUP_CLASSIFY'] = '1'
    }
    if ($RenderBreakdown) { $psi.EnvironmentVariables['STUTTER_G_RENDER_BREAKDOWN'] = '1' }
    if ($StopAtWarmup) { $psi.EnvironmentVariables['STUTTER_G_STOP_AT_WARMUP'] = '1' }
    $metadata = [ordered]@{
        schema=1; variant=$Variant; observer=$Observer; diagnostics=[bool]$Diagnostics
        started_utc=[DateTime]::UtcNow.ToString('o'); project=$ProjectPath
        companion_before=@(); cache_policy='imported and shader cache retained; caller must match seed for causal matrix'
        environment=@{}; child_priority=$null; companion_during=@(); acceptance='diagnostic_only'
    }
    foreach ($key in $psi.EnvironmentVariables.Keys) {
        if ($key -match '^(STUTTER_|PINGFIGHTER_BATTLE_PERF_|PINGFIGHTER_LIVE_GATE|PINGFIGHTER_BOOT_WARMUP_)') {
            $metadata.environment[$key] = $psi.EnvironmentVariables[$key]
        }
    }
    # Recheck immediately before launch. Poll throughout so later contamination
    # invalidates the leg rather than silently accepting a start-only snapshot.
    if (@(Get-GMeasurementBlockers).Count -ne 0) { throw 'Exclusive environment changed before launch' }
    $child = New-Object Diagnostics.Process
    $child.StartInfo = $psi
    [void]$child.Start()
    $metadata.child_priority = [string]$child.PriorityClass
    $stdout = $child.StandardOutput.ReadToEndAsync()
    $stderr = $child.StandardError.ReadToEndAsync()
    $owned = @($child.Id)
    $lastProgress = [DateTime]::MinValue
    $childDeadline = [DateTime]::UtcNow.AddSeconds(900)
    while (-not $child.WaitForExit(1000)) {
        if ([DateTime]::UtcNow -gt $childDeadline) { throw 'G probe watchdog expired after 900 seconds' }
        $snapshot = @(Get-GMeasurementBlockers)
        foreach ($process in $snapshot) {
            if ($owned -contains [int]$process.ParentProcessId) { $owned += [int]$process.ProcessId }
        }
        foreach ($process in $snapshot) {
            if ($owned -notcontains [int]$process.ProcessId) {
                $metadata.companion_during += @{utc=[DateTime]::UtcNow.ToString('o');pid=$process.ProcessId;command=$process.CommandLine}
            } else {
                $ownedProcess = Get-Process -Id $process.ProcessId -ErrorAction SilentlyContinue
                $priority = if ($null -ne $ownedProcess) { $ownedProcess.PriorityClass } else { $null }
                if ($null -ne $priority -and $priority -notin @('BelowNormal','Idle')) {
                    # A windowed Godot leg can be re-classed by Windows Game Mode (AboveNormal) after
                    # launch. BelowNormal exists to protect a live user game; with an exclusive
                    # environment there is nothing to protect, so re-assert, record, and only reject
                    # when a companion process was actually present.
                    try { $ownedProcess.PriorityClass = 'BelowNormal' } catch {}
                    if (-not $metadata.Contains('child_priority_drift')) { $metadata.child_priority_drift = @() }
                    $metadata.child_priority_drift += @{utc=[DateTime]::UtcNow.ToString('o');pid=$process.ProcessId;priority=[string]$priority}
                    if ($metadata.companion_during.Count -gt 0) { throw "Child priority mismatch: $priority" }
                }
                $metadata.child_priority = [string]$priority
            }
        }
        if (([DateTime]::UtcNow - $lastProgress).TotalSeconds -ge 30) {
            Write-Output ('STUTTER_G_RUNNING pid={0} variant={1} observer={2} contaminated={3}' -f $child.Id,$Variant,$Observer,($metadata.companion_during.Count -gt 0))
            $lastProgress = [DateTime]::UtcNow
        }
    }
    $text = $stdout.Result + "`n" + $stderr.Result
    $text | Set-Content -Encoding UTF8 -LiteralPath (Join-Path $runRoot 'wrapper_output.log')
    # Exit-time renderer leak reports (RID/shader 'leaked at exit', 'never freed', 'resources still in
    # use at exit') are emitted after the measured loading boundary when the probe quits mid-battle;
    # record them separately instead of rejecting the loading measurement.
    $allSerious = @($text -split "`r?`n" | Where-Object { Test-GodotSeriousErrorLine -Line $_ })
    $exitLeaks = @($allSerious | Where-Object { (Test-GodotLeakDiagnosticLine -Line $_) -or ($_ -match 'were never freed|resources still in use at exit|leaked at exit') })
    $serious = @($allSerious | Where-Object { -not ((Test-GodotLeakDiagnosticLine -Line $_) -or ($_ -match 'were never freed|resources still in use at exit|leaked at exit')) })
    $metadata.exit_leak_lines = $exitLeaks.Count
    $metadata.engine_exit = $child.ExitCode
    $metadata.serious_errors = $serious.Count
    $metadata.finished_utc = [DateTime]::UtcNow.ToString('o')
    $metadata | ConvertTo-Json -Depth 8 | Set-Content -Encoding UTF8 -LiteralPath (Join-Path $runRoot 'run.json')
    # Companion Godot processes during the leg contaminate the causal comparison but do not
    # invalidate the collected numbers; record the leg as contaminated so the matrix can continue
    # and the analyzer can exclude it from acceptance.
    if ($metadata.companion_during.Count -gt 0) {
        $metadata.acceptance = 'contaminated'
        $metadata | ConvertTo-Json -Depth 8 | Set-Content -Encoding UTF8 -LiteralPath (Join-Path $runRoot 'run.json')
    }
    if ($child.ExitCode -ne 0 -or $serious.Count -gt 0 -or $text -notmatch 'stutter_g_loading_probe: ok') {
        throw "STUTTER_G_REJECTED engine_exit=$($child.ExitCode) serious=$($serious.Count) exit_leaks=$($exitLeaks.Count) companion_events=$($metadata.companion_during.Count) output=$runRoot"
    }
    Write-Output ('STUTTER_G_PROBE_OK exit=0 companion_events={1} acceptance={2} exit_leaks={3} output={0}' -f $runRoot,$metadata.companion_during.Count,$metadata.acceptance,$exitLeaks.Count)
}
catch {
    Stop-GOwnedChild
    throw
}
finally {
    Restore-GodotValidationPriority -Context $priorityContext
    if ($caller.PriorityClass -ne $originalPriority) { $caller.PriorityClass = $originalPriority }
    if ($caller.PriorityClass -ne $originalPriority) { throw 'Caller priority restoration failed' }
}
