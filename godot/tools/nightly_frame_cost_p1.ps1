# Nightly orchestration only: measurement and analysis remain M3/P1 owners.
# This gate is supplied to the existing S57 manager and M3 runner. Exclude only
# our verified ancestor nightly host; another nightly host still denies entry.
function Get-F4NightlyMeasurementGate {
    $ownerId = 0
    if (-not [int]::TryParse($env:PINGFIGHTER_P1_NIGHTLY_PID, [ref]$ownerId)) {
        return [pscustomobject]@{allowed=$false; reason='nightly owner missing'}
    }
    $processes = @(Get-CimInstance Win32_Process)
    $owner = @($processes | Where-Object { $_.ProcessId -eq $ownerId })
    $ancestorId = $PID
    $visited = @{}
    while ($ancestorId -ne $ownerId -and $ancestorId -gt 0 -and -not $visited.ContainsKey($ancestorId)) {
        $visited[$ancestorId] = $true
        $ancestor = @($processes | Where-Object { $_.ProcessId -eq $ancestorId })
        if ($ancestor.Count -ne 1) { break }
        $ancestorId = [int]$ancestor[0].ParentProcessId
    }
    $verified = $owner.Count -eq 1 -and $ancestorId -eq $ownerId -and
        $owner[0].CreationDate.ToUniversalTime().Ticks.ToString() -eq $env:PINGFIGHTER_P1_NIGHTLY_STARTED
    $others = @($processes | Where-Object {
        $_.ProcessId -ne $ownerId -and $_.Name -match '^(powershell|pwsh)(\.exe)?$' -and
        $_.CommandLine -match '(?i)-File\s+"?[^"\r\n]*[\\/]run_nightly_smoke\.ps1(?:"|\s|$)'
    })
    [pscustomobject]@{allowed=($verified -and $others.Count -eq 0); reason='nightly ancestor admission'; other_hosts=$others.Count}
}

function Invoke-P1NightlyCommand {
    param([string]$Operation, [hashtable]$Context)
    $toolRoot = $Context.Tools
    switch ($Operation) {
        'acquire' {
            & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $toolRoot 'manage_stutter_s57_lane.ps1') `
                -Action acquire -EvidenceRoot $Context.Root -Tag $Context.Tag -WaitSeconds 35 `
                -ReservationSeconds 1200 -NightlyGateScript $Context.Gate | Out-Host
        }
        'freeze' {
            & py -3 (Join-Path $toolRoot 'stutter_m3_source.py') freeze `
                --repo (Split-Path $Context.Project -Parent) --receipt $Context.Receipt | Out-Host
        }
        'leg' {
            & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $toolRoot 'run_stutter_m3_leg.ps1') `
                -FrameCostGate -ProjectPath $Context.Project -GodotExe $Context.Godot `
                -CallerOwnsLane -NightlyGateScript $Context.Gate | Out-Host
        }
        'release' {
            & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $toolRoot 'manage_stutter_s57_lane.ps1') `
                -Action release -EvidenceRoot $Context.Root -Tag $Context.Tag | Out-Host
        }
        default { throw "Unknown P1 operation: $Operation" }
    }
    return $LASTEXITCODE
}

function Invoke-NightlyFrameCostP1 {
    param([string]$ProjectPath, [string]$GodotExe, [string]$EvidenceRoot,
        [string]$ContractPath='D:\tmp\stutter_audit_0902\m3_loadout_20260910\m3_preregistered_before_measurement.json')
    $ErrorActionPreference = 'Stop'
    $tag = 'nightly_p1_' + (Get-Date -Format 'yyyyMMdd_HHmmss') + '_' + [guid]::NewGuid().ToString('N')
    $root = Join-Path $EvidenceRoot $tag
    $ownerPath = Join-Path $root 'lane_owner.json'
    $context = @{Tools=(Join-Path $ProjectPath 'tools'); Root=$root; Tag=$tag; Project=$ProjectPath;
        Godot=$GodotExe; Gate=$PSCommandPath; Receipt=(Join-Path $root 'source_receipt.json')}
    # PSCommandPath in a function refers to this dot-sourced file.
    $names = @('PINGFIGHTER_P1_RUN_CONFIG','PINGFIGHTER_MEASUREMENT_LANE_TOKEN',
        'PINGFIGHTER_P1_NIGHTLY_PID','PINGFIGHTER_P1_NIGHTLY_STARTED')
    $saved = @{}
    foreach ($name in $names) { $saved[$name] = [Environment]::GetEnvironmentVariable($name, 'Process') }
    $acquired = $false
    $legStarted = $false
    $code = 2
    $reason = 'configuration unavailable'
    try {
        [void][IO.Directory]::CreateDirectory($root)
        if (-not (Test-Path -LiteralPath $ContractPath -PathType Leaf)) { throw 'P1 contract missing' }
        $env:PINGFIGHTER_P1_NIGHTLY_PID = $PID.ToString()
        $self = Get-CimInstance Win32_Process -Filter "ProcessId=$PID"
        $env:PINGFIGHTER_P1_NIGHTLY_STARTED = $self.CreationDate.ToUniversalTime().Ticks.ToString()
        $admission = Invoke-P1NightlyCommand acquire $context
        if ($admission -ne 0) { throw "P1 admission refused: $admission" }
        $acquired = $true
        $owner = Get-Content -LiteralPath $ownerPath -Raw -Encoding UTF8 | ConvertFrom-Json
        $parsedToken = [guid]::Empty
        if ($owner.tag -ne $tag -or -not [guid]::TryParse($owner.token, [ref]$parsedToken)) { throw 'Invalid P1 owner receipt' }
        $env:PINGFIGHTER_MEASUREMENT_LANE_TOKEN = $owner.token
        if ((Invoke-P1NightlyCommand freeze $context) -ne 0) { throw 'P1 source freeze failed' }
        $configPath = Join-Path $root 'run_config.json'
        @{source_receipt=$context.Receipt; evidence_root=$root; contract_path=$ContractPath;
            tag=$tag; project_path=$ProjectPath} | ConvertTo-Json | Set-Content -LiteralPath $configPath -Encoding UTF8
        $env:PINGFIGHTER_P1_RUN_CONFIG = $configPath
        $legStarted = $true
        $code = Invoke-P1NightlyCommand leg $context
        if ($code -notin @(0,1,2)) { $code = 1 }
        $reason = 'measured gate terminal'
    }
    catch {
        $code = if ($legStarted) { 1 } else { 2 }
        $reason = $_.Exception.Message
    }
    finally {
        try {
            if ($acquired) {
                if ((Invoke-P1NightlyCommand release $context) -ne 0) { throw 'P1 window release failed' }
                # S57 retains the receipt after release. Remove only our own
                # successfully released receipt; the manager owns flag deletion.
                Remove-Item -LiteralPath $ownerPath -ErrorAction Stop
            }
        }
        catch { $code = 1; $reason = $_.Exception.Message }
        finally {
            foreach ($name in $names) { [Environment]::SetEnvironmentVariable($name, $saved[$name], 'Process') }
        }
    }
    Write-Host "FRAME_COST_P1_NIGHTLY exit=$code legs=$([int]$legStarted) reason=$reason evidence=$root"
    [pscustomobject]@{ExitCode=$code; Reason=$reason; EvidenceRoot=$root}
}

function Complete-NightlyFrameCostP1 {
    param([int]$P1Code, [int]$RemainingCode)
    if ($RemainingCode -ne 0 -or $P1Code -eq 1) {
        return [pscustomobject]@{ExitCode=1; Result='FAIL'; Stage='frame-cost-p1-or-suite'}
    }
    if ($P1Code -eq 2) {
        Set-NightlyIncompleteCheckpoint -CheckpointStage 'frame-cost-p1-blocked'
        return [pscustomobject]@{ExitCode=2; Result='INCOMPLETE'; Stage='frame-cost-p1-blocked'}
    }
    [pscustomobject]@{ExitCode=0; Result='PASS'; Stage='complete'}
}
