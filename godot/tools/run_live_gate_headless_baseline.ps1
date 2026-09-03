param(
    [string]$GodotExe = "",
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path,
    [switch]$AllowContendedDiagnostics,
    [switch]$StutterEProductionComparison,
    [ValidateSet("boot_warmup_finished", "battle_playable")]
    [string]$ProbeStopBoundary = "boot_warmup_finished",
    [string]$FixturePath = "",
    [string]$BaselinePath = ""
)

$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "assert_no_interactive_godot_game.ps1")
. (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")

$validationPriorityContext = $null
$baselinePriorityOriginal = $null
$baselinePriorityDemoted = $false
try {
    $validationPriorityContext = Assert-NoInteractiveGodotGame `
        -ProjectPath $ProjectPath `
        -OperationName "BattlePerf live-gate headless baseline" `
        -AllowDuringPlay

    $baselinePriorityOriginal = [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass
    if ($baselinePriorityOriginal -ne 'BelowNormal' -and $baselinePriorityOriginal -ne 'Idle') {
        [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass = 'BelowNormal'
        $baselinePriorityDemoted = $true
    }
    $baselinePriorityEffective = [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass
    if ($baselinePriorityEffective -ne 'BelowNormal' -and $baselinePriorityEffective -ne 'Idle') {
        throw "headless baseline requires BelowNormal priority; got $baselinePriorityEffective"
    }
    Write-Host "Verified headless baseline priority: $baselinePriorityEffective"

    $projectResolved = [System.IO.Path]::GetFullPath($ProjectPath).TrimEnd('\', '/')
    $repoRoot = Split-Path -Parent $projectResolved
    $safeRepo = $repoRoot.Replace('\', '/')
    $previousPreference = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        $tipOutput = @(& git -c "safe.directory=$safeRepo" -C $repoRoot rev-parse HEAD 2>$null)
        $gitExitCode = $LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = $previousPreference
    }
    if ($gitExitCode -ne 0 -or $tipOutput.Count -eq 0) {
        throw "failed to resolve git tip for $repoRoot"
    }
    $tip = ([string]$tipOutput[0]).Trim()
    $godot = $null
    if ([string]::IsNullOrWhiteSpace($FixturePath)) {
        $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    }
    $outDir = Join-Path $projectResolved ".tmp\live_gate_headless"
    New-Item -ItemType Directory -Force -Path $outDir | Out-Null
    $processProbe = Join-Path $PSScriptRoot "capture_live_gate_processes.ps1"
    $probeScript = "res://tools/battle_perf_live_gate_headless_probe.gd"
    $runRecords = [System.Collections.Generic.List[object]]::new()
    $invalidReasons = [System.Collections.Generic.List[string]]::new()

    function Invoke-LiveGateProbe {
        param(
            [Parameter(Mandatory = $true)]
            [ValidateSet("off", "on")]
            [string]$Mode,
            [Parameter(Mandatory = $true)]
            [int]$Ordinal
        )
        $stamp = [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff")
        $slug = "{0}_{1}_{2}_{3}" -f $Mode, $Ordinal, $PID, $stamp
        $logPath = Join-Path $outDir ("live_gate_headless_{0}.log" -f $slug)
        $startTaskPath = Join-Path $outDir ("live_gate_headless_{0}.processes.start.json" -f $slug)
        $endTaskPath = Join-Path $outDir ("live_gate_headless_{0}.processes.end.json" -f $slug)
        $startSnapshotText = & $processProbe -ProjectPath $projectResolved -CurrentPid $PID -LogPath $logPath
        [System.IO.File]::WriteAllText($startTaskPath, ($startSnapshotText + [Environment]::NewLine), [System.Text.UTF8Encoding]::new($false))
        $startSnapshot = $startSnapshotText | ConvertFrom-Json
        $contentionStartCount = [int]$startSnapshot.contention_count
        if ($contentionStartCount -ne 0 -and -not $AllowContendedDiagnostics) {
            throw "headless baseline requires zero non-editor Godot companions; found $contentionStartCount (snapshot: $startTaskPath)"
        }

        $previousPreference = $ErrorActionPreference
        $previousLiveGate = $env:PINGFIGHTER_LIVE_GATE
        $previousLiveGateDisable = $env:PINGFIGHTER_LIVE_GATE_DISABLE
        $previousLoadingBudgetFixture = $env:STUTTER_E_DISABLE_LOADING_BUDGET_FIXTURE
        $previousTextureWindowFixture = $env:STUTTER_E_DISABLE_TEXTURE_REQUEST_WINDOW_FIXTURE
        $previousDeferredRuntimeFixture = $env:STUTTER_E_DISABLE_DEFERRED_RUNTIME_PREWARM_FIXTURE
        $previousStage1OggFixture = $env:STUTTER_E_DISABLE_STAGE1_OGG_FIXTURE
        $ErrorActionPreference = "Continue"
        try {
            if ($StutterEProductionComparison) {
                $env:PINGFIGHTER_LIVE_GATE = "1"
                $env:PINGFIGHTER_LIVE_GATE_DISABLE = "0"
                if ($Mode -eq "off") {
                    $env:STUTTER_E_DISABLE_LOADING_BUDGET_FIXTURE = "1"
                    $env:STUTTER_E_DISABLE_TEXTURE_REQUEST_WINDOW_FIXTURE = "1"
                    $env:STUTTER_E_DISABLE_DEFERRED_RUNTIME_PREWARM_FIXTURE = "1"
                    $env:STUTTER_E_DISABLE_STAGE1_OGG_FIXTURE = "1"
                }
                else {
                    Remove-Item Env:STUTTER_E_DISABLE_LOADING_BUDGET_FIXTURE -ErrorAction SilentlyContinue
                    Remove-Item Env:STUTTER_E_DISABLE_TEXTURE_REQUEST_WINDOW_FIXTURE -ErrorAction SilentlyContinue
                    Remove-Item Env:STUTTER_E_DISABLE_DEFERRED_RUNTIME_PREWARM_FIXTURE -ErrorAction SilentlyContinue
                    Remove-Item Env:STUTTER_E_DISABLE_STAGE1_OGG_FIXTURE -ErrorAction SilentlyContinue
                }
            }
            elseif ($Mode -eq "on") {
                $env:PINGFIGHTER_LIVE_GATE = "1"
                $env:PINGFIGHTER_LIVE_GATE_DISABLE = "0"
            }
            else {
                $env:PINGFIGHTER_LIVE_GATE = "0"
                $env:PINGFIGHTER_LIVE_GATE_DISABLE = "1"
            }
            $output = & $godot --headless --max-fps 72 --path $projectResolved --log-file $logPath `
                -s $probeScript -- "--live-gate-probe-mode=$Mode" `
                "--live-gate-probe-stop=$ProbeStopBoundary" 2>&1
            $exitCode = $LASTEXITCODE
        }
        finally {
            $env:PINGFIGHTER_LIVE_GATE = $previousLiveGate
            $env:PINGFIGHTER_LIVE_GATE_DISABLE = $previousLiveGateDisable
            $env:STUTTER_E_DISABLE_LOADING_BUDGET_FIXTURE = $previousLoadingBudgetFixture
            $env:STUTTER_E_DISABLE_TEXTURE_REQUEST_WINDOW_FIXTURE = $previousTextureWindowFixture
            $env:STUTTER_E_DISABLE_DEFERRED_RUNTIME_PREWARM_FIXTURE = $previousDeferredRuntimeFixture
            $env:STUTTER_E_DISABLE_STAGE1_OGG_FIXTURE = $previousStage1OggFixture
            $ErrorActionPreference = $previousPreference
        }
        $endSnapshotText = & $processProbe -ProjectPath $projectResolved -CurrentPid $PID -LogPath $logPath
        [System.IO.File]::WriteAllText($endTaskPath, ($endSnapshotText + [Environment]::NewLine), [System.Text.UTF8Encoding]::new($false))
        $endSnapshot = $endSnapshotText | ConvertFrom-Json
        $contentionEndCount = [int]$endSnapshot.contention_count
        $contentionCount = [Math]::Max($contentionStartCount, $contentionEndCount)
        $marker = @($output | ForEach-Object { $_.ToString() } | Where-Object {
            $_ -like '__LIVE_GATE_HEADLESS_RUN_JSON=*'
        }) | Select-Object -Last 1
        if ([string]::IsNullOrWhiteSpace($marker)) {
            throw "probe marker missing for $slug (log: $logPath)"
        }
        # Windows PowerShell 5 rejects a standards-valid empty JSON property
        # name. Probe buckets normalize current labels, and this keeps older
        # diagnostic logs readable if an unattributed label still arrives.
        $payloadJson = $marker.Substring('__LIVE_GATE_HEADLESS_RUN_JSON='.Length).Replace('"":', '"unattributed":')
        $payload = $payloadJson | ConvertFrom-Json
        if ($exitCode -ne 0 -or [int]$payload.exit_code -ne 0) {
            throw "probe $slug failed: native=$exitCode payload=$($payload.exit_code) reason=$($payload.reason)"
        }
        $record = [ordered]@{
            mode = $Mode
            ordinal = $Ordinal
            production_variant = if ($StutterEProductionComparison) {
                if ($Mode -eq "off") { "reverse" } else { "candidate" }
            }
            else { "live_gate_$Mode" }
            stop_boundary = [string]$payload.stop_boundary
            wall_ms = [double]$payload.wall_ms
            frame_count = [int]$payload.frame_count
            frame_metrics = $payload.frame_metrics
            boot_warmup_classification = $payload.boot_warmup_classification
            post_warmup_classification = $payload.post_warmup_classification
            fps_cap = [int]$payload.fps_cap
            display_server = [string]$payload.display_server
            gate_active = [bool]$payload.gate_active
            contention_count = $contentionCount
            contention_start_count = $contentionStartCount
            contention_end_count = $contentionEndCount
            log_path = $logPath
            process_snapshot_path = $startTaskPath
            process_snapshot_start_path = $startTaskPath
            process_snapshot_end_path = $endTaskPath
        }
        $runRecords.Add($record)
        $expectedGateActive = $StutterEProductionComparison -or $Mode -eq "on"
        if ($record.gate_active -ne $expectedGateActive) {
            throw "probe $slug gate activation mismatch: expected=$expectedGateActive actual=$($record.gate_active)"
        }
        Write-Host ("{0} run {1}: wall={2:N3}ms frames={3} cap={4} contention={5}->{6}" -f `
            $Mode, $Ordinal, $record.wall_ms, $record.frame_count, $record.fps_cap, $contentionStartCount, $contentionEndCount)
        return $record
    }

    if ([string]::IsNullOrWhiteSpace($FixturePath)) {
        foreach ($runSpec in @(
            @{ mode = "off"; ordinal = 1 },
            @{ mode = "on"; ordinal = 1 },
            @{ mode = "off"; ordinal = 2 },
            @{ mode = "on"; ordinal = 2 }
        )) {
            [void](Invoke-LiveGateProbe -Mode $runSpec.mode -Ordinal $runSpec.ordinal)
        }
    }
    else {
        $fixtureResolved = [System.IO.Path]::GetFullPath($FixturePath)
        $fixture = Get-Content -LiteralPath $fixtureResolved -Raw | ConvertFrom-Json
        foreach ($fixtureRun in @($fixture.runs)) {
            $contentionStartCount = if ($null -ne $fixtureRun.PSObject.Properties['contention_start_count']) {
                [int]$fixtureRun.contention_start_count
            }
            else {
                [int]$fixtureRun.contention_count
            }
            $contentionEndCount = if ($null -ne $fixtureRun.PSObject.Properties['contention_end_count']) {
                [int]$fixtureRun.contention_end_count
            }
            else {
                [int]$fixtureRun.contention_count
            }
            $runRecords.Add([ordered]@{
                mode = [string]$fixtureRun.mode
                ordinal = [int]$fixtureRun.ordinal
                wall_ms = [double]$fixtureRun.wall_ms
                frame_count = [int]$fixtureRun.frame_count
                fps_cap = [int]$fixtureRun.fps_cap
                display_server = "fixture"
                gate_active = [bool]$fixtureRun.gate_active
                contention_count = [Math]::Max($contentionStartCount, $contentionEndCount)
                contention_start_count = $contentionStartCount
                contention_end_count = $contentionEndCount
                log_path = $fixtureResolved
                process_snapshot_path = $fixtureResolved
                process_snapshot_start_path = $fixtureResolved
                process_snapshot_end_path = $fixtureResolved
            })
        }
    }

    $offRuns = @($runRecords | Where-Object { $_.mode -eq "off" } | Sort-Object ordinal)
    $onRuns = @($runRecords | Where-Object { $_.mode -eq "on" } | Sort-Object ordinal)
    if ($offRuns.Count -ne 2 -or $onRuns.Count -ne 2) {
        throw "baseline requires alternating off/on/off/on records with two runs per mode"
    }
    $actualOrder = @($runRecords | ForEach-Object { "$($_.mode)$($_.ordinal)" }) -join ","
    if ($actualOrder -ne "off1,on1,off2,on2") {
        throw "baseline run order must be off1,on1,off2,on2; got $actualOrder"
    }
    foreach ($run in $runRecords) {
        $expectedGateActive = $StutterEProductionComparison -or $run.mode -eq "on"
        if ($run.gate_active -ne $expectedGateActive) {
            $invalidReasons.Add("gate_activation_mismatch:$($run.mode)$($run.ordinal)")
        }
        if ($run.contention_count -ne 0) {
            $invalidReasons.Add("companion_godot_contention:$($run.mode)$($run.ordinal)")
        }
        if ($run.frame_count -le 0) {
            $invalidReasons.Add("frame_count_not_positive:$($run.mode)$($run.ordinal)")
        }
    }

    function Get-TwoRunMedian {
        param([double[]]$Values)
        if ($Values.Count -ne 2) { throw "exactly two values required" }
        return ($Values[0] + $Values[1]) / 2.0
    }

    $offWallMedian = Get-TwoRunMedian -Values @($offRuns | ForEach-Object { [double]$_.wall_ms })
    $onWallMedian = Get-TwoRunMedian -Values @($onRuns | ForEach-Object { [double]$_.wall_ms })
    $offFrameMedian = Get-TwoRunMedian -Values @($offRuns | ForEach-Object { [double]$_.frame_count })
    $onFrameMedian = Get-TwoRunMedian -Values @($onRuns | ForEach-Object { [double]$_.frame_count })
    $offFrameTimeRuns = @($offRuns | ForEach-Object {
        if ($_.frame_count -gt 0) { [double]$_.wall_ms / [double]$_.frame_count } else { 999.0 }
    })
    $onFrameTimeRuns = @($onRuns | ForEach-Object {
        if ($_.frame_count -gt 0) { [double]$_.wall_ms / [double]$_.frame_count } else { 999.0 }
    })
    $offFrameTimeMedian = Get-TwoRunMedian -Values $offFrameTimeRuns
    $onFrameTimeMedian = Get-TwoRunMedian -Values $onFrameTimeRuns
    $wallDeltaPct = if ($offWallMedian -gt 0) { (($onWallMedian - $offWallMedian) / $offWallMedian) * 100.0 } else { 999.0 }
    $rawFrameCountDeltaPct = if ($offFrameMedian -gt 0) { (($onFrameMedian - $offFrameMedian) / $offFrameMedian) * 100.0 } else { 999.0 }
    $frameTimeDeltaPct = if ($offFrameTimeMedian -gt 0) { (($onFrameTimeMedian - $offFrameTimeMedian) / $offFrameTimeMedian) * 100.0 } else { 999.0 }
    $wallNoiseFloorPct = if ($offWallMedian -gt 0) { ([Math]::Abs($offRuns[0].wall_ms - $offRuns[1].wall_ms) / $offWallMedian) * 100.0 } else { 999.0 }
    $frameNoiseFloorPct = if ($offFrameTimeMedian -gt 0) { ([Math]::Abs($offFrameTimeRuns[0] - $offFrameTimeRuns[1]) / $offFrameTimeMedian) * 100.0 } else { 999.0 }
    $wallReportThresholdPct = $wallNoiseFloorPct + 5.0
    $frameReportThresholdPct = $frameNoiseFloorPct + 5.0
    $costSlowerThanNoiseFloor = $wallDeltaPct -gt $wallReportThresholdPct -or $frameTimeDeltaPct -gt $frameReportThresholdPct
    foreach ($run in $runRecords) {
        if ($run.fps_cap -ne 72) { $invalidReasons.Add("fps_cap_not_72:$($run.mode)$($run.ordinal)") }
    }

    $valid = $invalidReasons.Count -eq 0
    $baseline = [ordered]@{
        version = 1
        comparison = if ($StutterEProductionComparison) { "stutter_e_production" } else { "live_gate_overhead" }
        valid = $valid
        status = if ($valid) { "measured" } else { "invalid" }
        tip = $tip
        created_at_utc = [DateTime]::UtcNow.ToString("o")
        h_ms = $onWallMedian
        runs_ms = @($onRuns | ForEach-Object { [double]$_.wall_ms })
        before = [ordered]@{
            wall_median_ms = $offWallMedian
            frame_median = $offFrameMedian
            average_frame_ms_median = $offFrameTimeMedian
            runs = @($offRuns)
        }
        after = [ordered]@{
            wall_median_ms = $onWallMedian
            frame_median = $onFrameMedian
            average_frame_ms_median = $onFrameTimeMedian
            runs = @($onRuns)
        }
        cost = [ordered]@{
            wall_delta_pct = $wallDeltaPct
            frame_time_delta_pct = $frameTimeDeltaPct
            frame_delta_pct = $frameTimeDeltaPct
            raw_frame_count_delta_pct = $rawFrameCountDeltaPct
            frame_metric = "wall_ms_per_frame"
            wall_noise_floor_pct = $wallNoiseFloorPct
            frame_noise_floor_pct = $frameNoiseFloorPct
            wall_report_threshold_pct = $wallReportThresholdPct
            frame_report_threshold_pct = $frameReportThresholdPct
            slower_than_noise_floor = $costSlowerThanNoiseFloor
            affects_baseline_validity = $false
        }
        invalid_reasons = @($invalidReasons)
    }
    $baselineJson = $baseline | ConvertTo-Json -Compress -Depth 8
    if ($valid) {
        $resolvedBaselinePath = if ([string]::IsNullOrWhiteSpace($BaselinePath)) {
            if ($StutterEProductionComparison) {
                Join-Path $projectResolved ".tmp\stutter_e_loading_comparison.json"
            }
            else {
                Join-Path $projectResolved ".tmp\live_gate_headless_baseline.json"
            }
        }
        else {
            [System.IO.Path]::GetFullPath($BaselinePath)
        }
        $baselineParent = Split-Path -Parent $resolvedBaselinePath
        if (-not [string]::IsNullOrWhiteSpace($baselineParent)) {
            New-Item -ItemType Directory -Force -Path $baselineParent | Out-Null
        }
        [System.IO.File]::WriteAllText($resolvedBaselinePath, ($baselineJson + [Environment]::NewLine), [System.Text.UTF8Encoding]::new($false))
        Write-Host "Baseline written: $resolvedBaselinePath"
    }
    else {
        Write-Warning "Invalid diagnostic baseline was not installed for F5 acceptance."
    }
    Write-Host "__LIVE_GATE_HEADLESS_BASELINE_JSON=$baselineJson"
    if (-not $valid) { exit 1 }
}
finally {
    if ($baselinePriorityDemoted -and $null -ne $baselinePriorityOriginal) {
        [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass = $baselinePriorityOriginal
    }
    Restore-GodotValidationPriority -Context $validationPriorityContext
}
