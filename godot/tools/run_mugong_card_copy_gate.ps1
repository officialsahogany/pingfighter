param(
    [ValidateSet('Smoke', 'Warning', 'Load')][string]$Gate = 'Smoke',
    [string]$Label = 'mc',
    [string[]]$Tests = @(),
    [string[]]$Paths = @(),
    [switch]$ReverseCopy,
    [switch]$ReverseTuning,
    [string]$EvidenceRoot = 'D:/codex_tmp/mc_evidence_20260912'
)
$ErrorActionPreference = 'Stop'
$oldAppData = $env:APPDATA
$oldCopyReverse = $env:MC_COPY_REVERSE
$oldTuningReverse = $env:MC_TUNING_REVERSE
$originalPriority = [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass
$gateExit = 1
$project = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
New-Item -ItemType Directory -Force -Path $EvidenceRoot | Out-Null
$slug = $Label -replace '[^A-Za-z0-9_.-]', '_'
$token = '{0}_{1}_{2}' -f $slug, $PID, [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff')
$log = Join-Path $EvidenceRoot "$token.transcript.log"
$receipt = Join-Path $EvidenceRoot "$token.receipt.json"
Start-Transcript -Path $log | Out-Null
try {
    # The standard guard scopes interactive play to one project path. This
    # candidate shares the machine with the main worktree, so always demote.
    [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass = 'BelowNormal'
    if ([System.Diagnostics.Process]::GetCurrentProcess().PriorityClass -ne 'BelowNormal') {
        throw 'MC gate priority verification failed'
    }
    Write-Host 'MC_GATE_PRIORITY=BelowNormal (verified)'
    $env:APPDATA = Join-Path $EvidenceRoot 'userdata'
    New-Item -ItemType Directory -Force -Path $env:APPDATA | Out-Null
    $env:MC_COPY_REVERSE = if ($ReverseCopy) { '1' } else { '' }
    $env:MC_TUNING_REVERSE = if ($ReverseTuning) { '1' } else { '' }
    switch ($Gate) {
        'Smoke' {
            if ($Tests.Count -eq 0) { throw 'MC smoke gate requires an exact test list' }
            & (Join-Path $PSScriptRoot 'run_smoke_tests.ps1') -Tests $Tests
        }
        'Warning' {
            if ($Paths.Count -eq 0) { throw 'MC warning gate requires an exact path list' }
            & (Join-Path $PSScriptRoot 'run_warning_scan.ps1') -Paths $Paths
        }
        'Load' { & (Join-Path $PSScriptRoot 'run_headless_load_check.ps1') }
    }
    $gateExit = 0
}
catch {
    Write-Host ($_ | Out-String)
}
finally {
    [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass = $originalPriority
    $env:APPDATA = $oldAppData
    $env:MC_COPY_REVERSE = $oldCopyReverse
    $env:MC_TUNING_REVERSE = $oldTuningReverse
    Write-Host "MC_GATE_TERMINAL label=$Label gate=$Gate wrapper_exit=$gateExit"
    Stop-Transcript | Out-Null
    [pscustomobject]@{
        label = $Label; gate = $Gate; wrapper_exit = $gateExit
        head = (& git -C $project rev-parse HEAD)
        tests = $Tests; paths = $Paths
        reverse_copy = $ReverseCopy.IsPresent; reverse_tuning = $ReverseTuning.IsPresent
        transcript = $log; utc = [DateTime]::UtcNow.ToString('o')
    } | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $receipt -Encoding UTF8
}
Write-Host "MC_GATE_RECEIPT=$receipt"
exit $gateExit
