param(
    [Parameter(Mandatory=$true)][ValidateSet('O','G','I','GI')][string]$Arm,
    [Parameter(Mandatory=$true)][ValidateRange(1,4)][int]$Leg,
    [Parameter(Mandatory=$true)][string]$EvidenceRoot,
    [Parameter(Mandatory=$true)][string]$SourceReceipt,
    [Parameter(Mandatory=$true)][string]$ContractPath,
    [Parameter(Mandatory=$true)][string]$Tag,
    [switch]$ContendedExperiment,
    [string]$ExperimentContractPath='',
    [string]$DedicatedContractPath='',
    [string]$M4PairPlanPath='',
    [string]$ProjectPath='',
    [string]$GodotExe='C:\Users\woduq\Downloads\Godot_v4.6.2-stable_win64.exe\Godot_v4.6.2-stable_win64.exe'
)
$ErrorActionPreference='Stop'
if($Tag -notmatch '^[A-Za-z0-9_]+$'){throw 'Invalid M3 evidence tag'}
if($ContendedExperiment -and ($Arm -ne 'G' -or -not (Test-Path -LiteralPath $ExperimentContractPath -PathType Leaf))){throw 'Contended experiment requires arm G and a fixed experiment contract'}
if($ContendedExperiment){
    $experimentContract=Get-Content -Raw -Encoding UTF8 -LiteralPath $ExperimentContractPath | ConvertFrom-Json
    if($experimentContract.decision_rule_fixed -ne $true -or $experimentContract.purpose -ne 'io_gate_experiment'){
        throw 'Contention comparison decision rule must be fixed before measurement'
    }
}
if(-not $ProjectPath){$ProjectPath=(Resolve-Path (Join-Path $PSScriptRoot '..')).Path}
$repo=Split-Path $ProjectPath -Parent
$root=[IO.Path]::GetFullPath($EvidenceRoot)
$manifestPath=Join-Path $root ($Tag+'_manifest.json')
if(Test-Path -LiteralPath $manifestPath){throw 'Never overwrite a prior M3 leg'}
$owner=Get-Content -Raw -Encoding UTF8 -LiteralPath (Join-Path $root 'lane_owner.json') | ConvertFrom-Json
$m4PairPlan=$null
if($M4PairPlanPath){
    $m4PairPlan=Get-Content -Raw -Encoding UTF8 -LiteralPath $M4PairPlanPath | ConvertFrom-Json
    $m4Slot=@($m4PairPlan.slots | Where-Object {$_.tag -eq $Tag -and $_.leg -eq $Leg})
    if($Arm -ne 'GI' -or $ContendedExperiment -or $DedicatedContractPath -or
        $m4PairPlan.purpose -ne 'm4_paired_acceptance' -or $m4Slot.Count -ne 1 -or
        $m4PairPlan.window_tag -ne $owner.tag -or $m4PairPlan.lane_token -ne $owner.token -or
        $env:STUTTER_M4_BASELINE -ne $m4Slot[0].baseline -or $env:STUTTER_M4_PROFILE -ne '1'){
        throw 'Invalid M4 pair plan, mode, or window ownership'
    }
    if([IO.Path]::GetFullPath($ProjectPath) -ne $m4PairPlan.project_path -or
        [IO.Path]::GetFullPath($SourceReceipt) -ne $m4PairPlan.source_receipt -or
        (Get-FileHash -LiteralPath $SourceReceipt).Hash -ne $m4PairPlan.source_receipt_sha256 -or
        [IO.Path]::GetFullPath($ContractPath) -ne $m4PairPlan.contract_path -or
        (Get-FileHash -LiteralPath $ContractPath).Hash -ne $m4PairPlan.contract_sha256){
        throw 'M4 frozen source, contract, or isolated tree differs from pair plan'
    }
}
if($DedicatedContractPath){
    $dedicatedContract=Get-Content -Raw -Encoding UTF8 -LiteralPath $DedicatedContractPath | ConvertFrom-Json
    $authorized=@($dedicatedContract.legs | Where-Object {$_.tag -eq $Tag -and $_.arm -eq $Arm -and $_.leg -eq $Leg})
    if($ContendedExperiment -or $dedicatedContract.purpose -ne 'm3_dedicated_canonical_window' -or $authorized.Count -ne 1 -or $owner.yield_cooldown_seconds -ne 0){throw 'Invalid dedicated canonical-window contract or owner'}
}
$flag='D:\tmp\stutter_audit_0902\LANE_BUSY.flag'
if(-not(Test-Path -LiteralPath $flag) -or [IO.File]::ReadAllText($flag).Trim() -ne $owner.token){throw 'An already owned M3 window is required'}
$source=Get-Content -Raw -Encoding UTF8 -LiteralPath $SourceReceipt | ConvertFrom-Json
if($source.source_kind -ne 'base_plus_uncommitted_hash_frozen_candidate'){throw 'Explicit frozen candidate receipt required'}
$contract=Get-Content -Raw -Encoding UTF8 -LiteralPath $ContractPath | ConvertFrom-Json
if($contract.prediction.flow_target_ms -ne 3.881 -or $contract.prediction.flow_tolerance_ms -ne 0.190){throw 'Preregistered prediction changed'}
$log=Join-Path $root ($Tag+'_wrapper.log')
$row=[ordered]@{arm=$Arm;leg=$Leg;stage=7;condition='D';log=$log;wrapper_exit=$null;source_before=$false;source_after=$false;case=$null}
$manifest=[ordered]@{schema=1;batch='M3';purpose='canonical';tag=$Tag;window_tag=$owner.tag;candidate_head=$source.base_head;source_receipt=$SourceReceipt;source_receipt_sha256=(Get-FileHash -LiteralPath $SourceReceipt).Hash;contract_path=$ContractPath;contract_sha256=(Get-FileHash -LiteralPath $ContractPath).Hash;profiles=@{D=@{renderer='forward_plus';width=3840;height=2160;fullscreen=$true}};runs=@($row);started_kst=(Get-Date -Format o);exit_code=$null}
$manifest.contended=[bool]$ContendedExperiment
if($m4PairPlan){
    $manifest.m4_pair_plan_path=[IO.Path]::GetFullPath($M4PairPlanPath)
    $manifest.m4_pair_plan_sha256=(Get-FileHash -LiteralPath $M4PairPlanPath).Hash
    $manifest.m4_mode=$m4Slot[0].mode
    $manifest.m4_mode_environment=@{STUTTER_M4_BASELINE=$env:STUTTER_M4_BASELINE;STUTTER_M4_PROFILE=$env:STUTTER_M4_PROFILE}
    $manifest.m4_source_io_receipts=@()
}
if($DedicatedContractPath){
    $manifest.dedicated_contract_path=[IO.Path]::GetFullPath($DedicatedContractPath)
    $manifest.dedicated_contract_sha256=(Get-FileHash -LiteralPath $DedicatedContractPath).Hash
    $manifest.yield_cooldown_seconds=0
}
if($ContendedExperiment){
    $manifest.purpose='io_gate_experiment'
    $manifest.experiment_contract_path=[IO.Path]::GetFullPath($ExperimentContractPath)
    $manifest.experiment_contract_sha256=(Get-FileHash -LiteralPath $ExperimentContractPath).Hash
}
$caller=[Diagnostics.Process]::GetCurrentProcess()
$oldPriority=$caller.PriorityClass
$savedToken=$env:PINGFIGHTER_MEASUREMENT_LANE_TOKEN
$reverseVariables=@('STUTTER_F_TRACE_REVERSE','STUTTER_F_BOUNDARY_REVERSE','STUTTER_F_CAPTURE_FENCE_REVERSE','STUTTER_F_REV4_DISPLAY_BOOT_CACHE_REVERSE','STUTTER_F_BOOT_INPUT_GUARD_REVERSE','STUTTER_F_BOOT_INPUT_GUARD_PROBE','STUTTER_F_REV4_LOGGER_REVERSE','STUTTER_F_REV4_INPUT_ENTRY_REVERSE','STUTTER_F_REV4_OVERFLOW_ENTRY_REVERSE','STUTTER_F_REV4_LIVE_PILLAR_REVERSE','STUTTER_F5_RESTART_ALL_DEPS','STUTTER_S57_CALLBACK_QUERY_REVERSE','STUTTER_M3_REVERSE_STOWED')
$savedReverse=@{}
. (Join-Path $PSScriptRoot 'stutter_f_external_io_guard.ps1')
function Save-M3Manifest {$manifest | ConvertTo-Json -Depth 12 | Set-Content -Encoding UTF8 -LiteralPath $manifestPath}
function Assert-M3Source {
    if($m4PairPlan){
        $ioReceipt=Join-Path $root ($Tag+'_source_io_'+$manifest.m4_source_io_receipts.Count+'.json')
        $manifest.m4_source_io_receipts+= $ioReceipt
        & py -3.12 (Join-Path $PSScriptRoot 'stutter_m4_source_audit.py') --repo $repo --receipt $SourceReceipt --output $ioReceipt
    }else{
        & py -3.12 (Join-Path $PSScriptRoot 'stutter_m3_source.py') verify --repo $repo --receipt $SourceReceipt
    }
    if($LASTEXITCODE -ne 0){throw 'Frozen M3 source verification failed'}
}
try {
    $caller.PriorityClass='BelowNormal'
    if($caller.PriorityClass -ne 'BelowNormal'){throw 'Driver priority verification failed'}
    $env:PINGFIGHTER_MEASUREMENT_LANE_TOKEN=$owner.token
    foreach($name in $reverseVariables){$savedReverse[$name]=[Environment]::GetEnvironmentVariable($name,'Process');[Environment]::SetEnvironmentVariable($name,'0','Process')}
    $manifest.fixture_environment=@{}
    foreach($name in $reverseVariables){$manifest.fixture_environment[$name]='0'}
    if($m4PairPlan){
        foreach($name in @('STUTTER_M4_PARITY_REVERSE','STUTTER_M4_REVISION_REVERSE')){
            $savedReverse[$name]=[Environment]::GetEnvironmentVariable($name,'Process')
            [Environment]::SetEnvironmentVariable($name,'0','Process')
            $manifest.fixture_environment[$name]='0'
        }
    }
    Save-M3Manifest
    Assert-M3Source
    $row.source_before=$true
    $quietSince=$null
    $deadline=[datetime]::UtcNow.AddMinutes(5)
    while($true){
        if([IO.File]::ReadAllText($flag).Trim() -ne $owner.token){throw 'Lane ownership changed'}
        . 'D:\tmp\stutter_audit_0902\f_rev4_b13911a97_20260906\nightly_measurement_gate.ps1'
        if(-not (Get-F4NightlyMeasurementGate).allowed){throw 'Nightly reservation active'}
        if(([IO.DriveInfo]::new('D:\')).AvailableFreeSpace -lt 80GB){throw '80 GiB reserve reached'}
        $processes=@(Get-CimInstance Win32_Process -Filter "Name LIKE 'Godot%' OR Name LIKE 'DiskHearts%' OR Name LIKE 'Lingpia%' OR Name LIKE 'PingFighter%'")
        $sample=Get-StutterFExternalIoSample
        $clear=$processes.Count -eq 0 -and (Test-StutterFExternalIoClear $sample)
        [ordered]@{checked_kst=(Get-Date -Format o);godot_count=$processes.Count;clear=$clear;sample=$sample} | ConvertTo-Json -Compress -Depth 7 | Add-Content -Encoding UTF8 -LiteralPath (Join-Path $root ($Tag+'_io_admission.jsonl'))
        if($DedicatedContractPath -and -not $clear){throw 'Dedicated window contention observed during admission; stop and wait for control tower'}
        if($clear){if($null -eq $quietSince){$quietSince=[datetime]::UtcNow}}else{$quietSince=$null}
        if($null -ne $quietSince -and ([datetime]::UtcNow-$quietSince).TotalSeconds -ge 30){break}
        if([datetime]::UtcNow -ge $deadline){throw '30 continuous quiet seconds not established within bounded window'}
        Start-Sleep -Seconds 5
    }
    $row.measurement_launch_kst=Get-Date -Format o
    Save-M3Manifest
    $parameters=@{GodotExe=$GodotExe;ProjectPath=$ProjectPath;Probe='battle';ProbeArguments=@('--mode=steady','--stage=7','--seconds=120',('--m3-arm='+$Arm),('--m3-source-log='+$contract.source_log),('--m3-source-row-sha256='+$contract.raw_last_row_sha256));Canonical=$true;RequireExclusive=$true;RequireQuiescentIo=$true;MemoryTelemetry=$true;M1DisplayProfile=$true;WaitSeconds=120;TimeoutSeconds=600;RenderingMethod='forward_plus';Width=3840;Height=2160;Fullscreen=$true}
    if($ContendedExperiment){$parameters.ObserveIoContention=$true}
    if($DedicatedContractPath){$parameters.WaitSeconds=0}
    $output=@(& (Join-Path $PSScriptRoot 'run_stutter_f_probe.ps1') @parameters 2>&1 | Tee-Object -FilePath $log)
    $terminal=@($output | Where-Object {"$_" -match '^STUTTER_F_PROBE_OK exit=0 companion_processes=0 .*output='})
    if($terminal.Count -ne 1){throw 'Successful wrapper terminal receipt missing'}
    $row.case=([regex]::Match([string]$terminal[0],'output=(.+)$')).Groups[1].Value
    $row.wrapper_exit=0
    Assert-M3Source
    $row.source_after=$true
    $manifest.exit_code=0
} catch {
    $row.wrapper_exit=1
    $row.error=[string]$_.Exception.Message
    $manifest.exit_code=1
    if(-not $row.case -and (Test-Path -LiteralPath $log)){
        $launch=@(Get-Content -LiteralPath $log | Where-Object {$_ -like 'STUTTER_F_PROBE_START* output=*'})
        if($launch.Count -eq 1){$row.case=([string]$launch[0] -split ' output=',2)[1]}
    }
    throw
} finally {
    try {
        Save-M3Manifest
        # M4's explicit two-leg plan retains this SAME window between legs.
        # Failure still releases immediately; the pair driver releases success.
        if(-not $m4PairPlan -or $manifest.exit_code -ne 0){
            & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'manage_stutter_s57_lane.ps1') -Action release -EvidenceRoot $root -Tag $owner.tag
            if($LASTEXITCODE -ne 0){throw 'M3 window release failed'}
        }
    } finally {
        $manifest.finished_kst=Get-Date -Format o
        Save-M3Manifest
        $env:PINGFIGHTER_MEASUREMENT_LANE_TOKEN=$savedToken
        foreach($name in $savedReverse.Keys){[Environment]::SetEnvironmentVariable($name,$savedReverse[$name],'Process')}
        $caller.PriorityClass=$oldPriority
        if($caller.PriorityClass -ne $oldPriority){throw 'Driver priority restoration failed'}
    }
}
Write-Output ('M3_LEG_COMPLETE arm='+$Arm+' leg='+$Leg+' manifest='+$manifestPath)
