param(
    [string]$GodotExe = "",
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path,
    [switch]$AllowContendedDiagnostics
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
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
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
        $taskPath = Join-Path $outDir ("live_gate_headless_{0}.processes.json" -f $slug)
        $snapshotText = & $processProbe -ProjectPath $projectResolved -CurrentPid $PID -LogPath $logPath
        [System.IO.File]::WriteAllText($taskPath, ($snapshotText + [Environment]::NewLine), [System.Text.UTF8Encoding]::new($false))
        $snapshot = $snapshotText | ConvertFrom-Json
        $contentionCount = [int]$snapshot.contention_count
        if ($contentionCount -ne 0 -and -not $AllowContendedDiagnostics) {
            throw "headless baseline requires zero non-editor Godot companions; found $contentionCount (snapshot: $taskPath)"
        }
        if ($contentionCount -ne 0) {
            $invalidReasons.Add("companion_godot_contention:$slug")
        }

        $previousPreference = $ErrorActionPreference
        $ErrorActionPreference = "Continue"
        try {
            $output = & $godot --headless --max-fps 72 --path $projectResolved --log-file $logPath `
                -s $probeScript -- "--live-gate-probe-mode=$Mode" 2>&1
            $exitCode = $LASTEXITCODE
        }
        finally {
            $ErrorActionPreference = $previousPreference
        }
        $marker = @($output | ForEach-Object { $_.ToString() } | Where-Object {
            $_ -like '__LIVE_GATE_HEADLESS_RUN_JSON=*'
        }) | Select-Object -Last 1
        if ([string]::IsNullOrWhiteSpace($marker)) {
            throw "probe marker missing for $slug (log: $logPath)"
        }
        $payload = $marker.Substring('__LIVE_GATE_HEADLESS_RUN_JSON='.Length) | ConvertFrom-Json
        if ($exitCode -ne 0 -or [int]$payload.exit_code -ne 0) {
            throw "probe $slug failed: native=$exitCode payload=$($payload.exit_code) reason=$($payload.reason)"
        }
        $record = [ordered]@{
            mode = $Mode
            ordinal = $Ordinal
            wall_ms = [double]$payload.wall_ms
            frame_count = [int]$payload.frame_count
            fps_cap = [int]$payload.fps_cap
            display_server = [string]$payload.display_server
            contention_count = $contentionCount
            log_path = $logPath
            process_snapshot_path = $taskPath
        }
        $runRecords.Add($record)
        Write-Host ("{0} run {1}: wall={2:N3}ms frames={3} cap={4} contention={5}" -f `
            $Mode, $Ordinal, $record.wall_ms, $record.frame_count, $record.fps_cap, $contentionCount)
        return $record
    }

    $offRuns = @(
        Invoke-LiveGateProbe -Mode off -Ordinal 1
        Invoke-LiveGateProbe -Mode off -Ordinal 2
    )
    $onRuns = @(
        Invoke-LiveGateProbe -Mode on -Ordinal 1
        Invoke-LiveGateProbe -Mode on -Ordinal 2
    )

    function Get-TwoRunMedian {
        param([double[]]$Values)
        if ($Values.Count -ne 2) { throw "exactly two values required" }
        return ($Values[0] + $Values[1]) / 2.0
    }

    $offWallMedian = Get-TwoRunMedian -Values @($offRuns | ForEach-Object { [double]$_.wall_ms })
    $onWallMedian = Get-TwoRunMedian -Values @($onRuns | ForEach-Object { [double]$_.wall_ms })
    $offFrameMedian = Get-TwoRunMedian -Values @($offRuns | ForEach-Object { [double]$_.frame_count })
    $onFrameMedian = Get-TwoRunMedian -Values @($onRuns | ForEach-Object { [double]$_.frame_count })
    $wallDeltaPct = if ($offWallMedian -gt 0) { (($onWallMedian - $offWallMedian) / $offWallMedian) * 100.0 } else { 999.0 }
    $frameDeltaPct = if ($offFrameMedian -gt 0) { (($onFrameMedian - $offFrameMedian) / $offFrameMedian) * 100.0 } else { 999.0 }
    $costEquivalent = [Math]::Abs($wallDeltaPct) -le 2.0 -and [Math]::Abs($frameDeltaPct) -le 2.0
    if (-not $costEquivalent) { $invalidReasons.Add("instrumentation_cost_over_2pct") }
    foreach ($run in $runRecords) {
        if ($run.fps_cap -ne 72) { $invalidReasons.Add("fps_cap_not_72:$($run.mode)$($run.ordinal)") }
    }

    $valid = $invalidReasons.Count -eq 0
    $baseline = [ordered]@{
        version = 1
        valid = $valid
        status = if ($valid) { "measured" } else { "invalid" }
        tip = $tip
        created_at_utc = [DateTime]::UtcNow.ToString("o")
        h_ms = $onWallMedian
        runs_ms = @($onRuns | ForEach-Object { [double]$_.wall_ms })
        before = [ordered]@{
            wall_median_ms = $offWallMedian
            frame_median = $offFrameMedian
            runs = @($offRuns)
        }
        after = [ordered]@{
            wall_median_ms = $onWallMedian
            frame_median = $onFrameMedian
            runs = @($onRuns)
        }
        cost = [ordered]@{
            wall_delta_pct = $wallDeltaPct
            frame_delta_pct = $frameDeltaPct
            equivalent_within_2pct = $costEquivalent
        }
        invalid_reasons = @($invalidReasons)
    }
    $baselineJson = $baseline | ConvertTo-Json -Compress -Depth 8
    if ($valid) {
        $baselinePath = Join-Path $projectResolved ".tmp\live_gate_headless_baseline.json"
        [System.IO.File]::WriteAllText($baselinePath, ($baselineJson + [Environment]::NewLine), [System.Text.UTF8Encoding]::new($false))
        Write-Host "Baseline written: $baselinePath"
    }
    else {
        Write-Warning "Invalid diagnostic baseline was not installed for F5 acceptance."
    }
    Write-Host "__LIVE_GATE_HEADLESS_BASELINE_JSON=$baselineJson"
    if (-not $valid -and -not $AllowContendedDiagnostics) { exit 1 }
}
finally {
    if ($baselinePriorityDemoted -and $null -ne $baselinePriorityOriginal) {
        [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass = $baselinePriorityOriginal
    }
    Restore-GodotValidationPriority -Context $validationPriorityContext
}
