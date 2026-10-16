param(
    [string]$Log = (Join-Path $env:APPDATA 'Godot/app_userdata/pingfighter/logs/godot.log'),
    [string]$Baseline = '',
    [string]$ContentionPolicy = '',
    [string]$ReportRoot = 'D:/tmp/live_play_reports',
    [switch]$NoBaseline,
    [switch]$Watch,
    [ValidateRange(0, 86400)][double]$WatchSeconds = 0,
    [string]$StopFile = '',
    # Optional read-only target for affinity/inside-outside interference reporting.
    [int]$MeasureProcessId = 0
)
$ErrorActionPreference = 'Stop'
$reportExit = 2
$contentionStatus = 'UNVERIFIED'
$reportDirectory = ''
$reportStartedUtc = [datetime]::UtcNow
try {
    if ($NoBaseline -and $Baseline) { throw '-Baseline and -NoBaseline are mutually exclusive' }
    if (-not $Watch -and ($WatchSeconds -or $StopFile)) { throw '-WatchSeconds and -StopFile require -Watch' }
    if ($Watch -and $WatchSeconds -gt 0 -and $WatchSeconds -lt 2) { throw '-WatchSeconds must be zero (until StopFile) or at least 2' }
    New-Item -ItemType Directory -Path $ReportRoot -Force | Out-Null
    $stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
    $reportDirectory = Join-Path $ReportRoot $stamp
    # Create without -Force: a concurrent invocation must never overwrite a report.
    try { New-Item -ItemType Directory -Path $reportDirectory | Out-Null }
    catch {
        if (-not (Test-Path -LiteralPath $reportDirectory -PathType Container)) { throw }
        $reportDirectory = Join-Path $ReportRoot ($stamp + '_' + [guid]::NewGuid().ToString('N'))
        New-Item -ItemType Directory -Path $reportDirectory | Out-Null
    }
    $snapshot = Join-Path $reportDirectory 'godot.log'
    $baselineSnapshot = Join-Path $reportDirectory 'baseline.log'
    function Copy-ContentionSidecar([string]$SourceLog, [string]$Destination) {
        $sourceName = if ([IO.Path]::GetFileName($SourceLog) -eq 'baseline.log') { 'baseline.contention.jsonl' } else { 'contention.jsonl' }
        $sidecar = Join-Path (Split-Path ([IO.Path]::GetFullPath($SourceLog)) -Parent) $sourceName
        if (Test-Path -LiteralPath $sidecar) { Copy-Item -LiteralPath $sidecar -Destination $Destination }
    }
    # The source may be the active or a rotated Godot log. Copy BEFORE any parsing.
    # No engine, lane guard, log rotation, source writes or source deletion here.
    Copy-Item -LiteralPath $Log -Destination $snapshot
    $contentionSnapshot = Join-Path $reportDirectory 'contention.jsonl'
    $baselineContention = Join-Path $reportDirectory 'baseline.contention.jsonl'
    if ($Watch) {
        . (Join-Path $PSScriptRoot 'live_play_contention.ps1')
        if (-not $StopFile) { $StopFile = Join-Path $reportDirectory 'STOP_WATCH' }
        Write-Output "LIVE_PLAY_WATCH report=$reportDirectory interval=2s cpu_interval=200ms stop_file=$StopFile seconds=$WatchSeconds"
        Watch-LiveContention -Path $contentionSnapshot -StopFile $StopFile -Seconds $WatchSeconds -MeasureProcessId $MeasureProcessId
        # Refresh the log only by copying after collection. Analyze copies only.
        Copy-Item -LiteralPath $Log -Destination $snapshot
    }
    else { Copy-ContentionSidecar $Log $contentionSnapshot }
    function Copy-ContentionPolicy([string]$SourceLog, [string]$Destination, [string]$Explicit = '') {
        $sourceName = if ([IO.Path]::GetFileName($SourceLog) -eq 'baseline.log') { 'baseline.contention_policy.json' } else { 'contention_policy.json' }
        $sourcePolicy = if ($Explicit) { $Explicit } else { Join-Path (Split-Path ([IO.Path]::GetFullPath($SourceLog)) -Parent) $sourceName }
        if ($Explicit -or (Test-Path -LiteralPath $sourcePolicy)) { Copy-Item -LiteralPath $sourcePolicy -Destination $Destination }
    }
    Copy-ContentionPolicy $Log (Join-Path $reportDirectory 'contention_policy.json') $ContentionPolicy
    if ($Baseline) {
        Copy-Item -LiteralPath $Baseline -Destination $baselineSnapshot
        Copy-ContentionSidecar $Baseline $baselineContention
        Copy-ContentionPolicy $Baseline (Join-Path $reportDirectory 'baseline.contention_policy.json')
    }
    $policySnapshot = Join-Path $reportDirectory 'live_play_policy.json'
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'live_play_policy.json') -Destination $policySnapshot
    $jsonPath = Join-Path $reportDirectory 'report.json'
    $textPath = Join-Path $reportDirectory 'report.txt'
    $analyzer = Join-Path $PSScriptRoot 'analyze_live_play.py'
    $arguments = @('-3', '-B', $analyzer, $snapshot, '--policy', $policySnapshot,
        '--output-json', $jsonPath, '--output-text', $textPath)
    if ($Baseline) { $arguments += @('--baseline', $baselineSnapshot) }
    & py @arguments | Out-Null
    $reportExit = $LASTEXITCODE
    if ($reportExit -notin @(0, 1)) { throw "Analyzer could not parse snapshot (exit=$reportExit)" }
    $current = Get-Content -LiteralPath $jsonPath -Raw -Encoding UTF8 | ConvertFrom-Json
    $contentionStatus = $current.policy_admission.contention
    $baselineSource = $Baseline
    if (-not $Baseline -and -not $NoBaseline) {
        # Compare complete character sets. Multi-character sessions must not silently
        # choose an unrelated or merely overlapping session. Failed policies are
        # valid historical evidence too. Only completed, parseable reports qualify.
        $characterKey = (@($current.identity.characters | Sort-Object) -join '|')
        $previous = Get-ChildItem -LiteralPath $ReportRoot -Directory |
            Where-Object { $_.CreationTimeUtc -le $reportStartedUtc -and $_.FullName -ne [IO.Path]::GetFullPath($reportDirectory) -and $_.Name -match '^\d{8}_\d{6}($|_)' } |
            Sort-Object CreationTimeUtc, Name -Descending
        foreach ($directory in $previous) {
            $oldReport = Join-Path $directory.FullName 'report.json'
            $oldSnapshot = Join-Path $directory.FullName 'godot.log'
            if (-not (Test-Path -LiteralPath $oldReport) -or -not (Test-Path -LiteralPath $oldSnapshot)) { continue }
            try { $old = Get-Content -LiteralPath $oldReport -Raw -Encoding UTF8 | ConvertFrom-Json }
            catch { continue }
            if ($old.schema -ne 1 -or $old.exit_code -notin @(0, 1)) { continue }
            if (-not $characterKey -or (@($old.identity.characters | Sort-Object) -join '|') -ne $characterKey) { continue }
            Copy-Item -LiteralPath $oldSnapshot -Destination $baselineSnapshot
            if ((Get-FileHash -LiteralPath $baselineSnapshot -Algorithm SHA256).Hash.ToLowerInvariant() -ne $old.source.sha256) {
                throw "Prior snapshot hash mismatch: $oldSnapshot"
            }
            $baselineSource = $oldSnapshot
            Copy-ContentionSidecar $oldSnapshot $baselineContention
            Copy-ContentionPolicy $oldSnapshot (Join-Path $reportDirectory 'baseline.contention_policy.json')
            & py @arguments --baseline $baselineSnapshot | Out-Null
            $reportExit = $LASTEXITCODE
            if ($reportExit -notin @(0, 1)) { throw "Analyzer could not parse baseline snapshot (exit=$reportExit)" }
            break
        }
    }
    [ordered]@{ source = [IO.Path]::GetFullPath($Log); snapshot = [IO.Path]::GetFullPath($snapshot);
        baseline_source = $baselineSource; automatic_baseline = [bool](-not $Baseline -and $baselineSource);
        copied_before_analysis = $true; watch = [bool]$Watch; contention = $current.contention.source;
        policy_admission = $current.policy_admission;
        exit_code = $reportExit; created_utc = [datetime]::UtcNow.ToString('o') } |
        ConvertTo-Json | Set-Content -LiteralPath (Join-Path $reportDirectory 'snapshot.json') -Encoding UTF8
    Get-Content -LiteralPath $textPath -Encoding UTF8 | Write-Output
}
catch {
    $reportExit = 2
    Write-Output "LIVE_PLAY_REPORT_ERROR: $($_.Exception.Message)"
}
finally {
    Write-Output "LIVE_PLAY_REPORT exit=$reportExit CONTENTION=$contentionStatus report=$reportDirectory"
}
exit $reportExit
