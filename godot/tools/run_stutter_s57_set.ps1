param(
    [Parameter(Mandatory=$true)][ValidateRange(5,7)][int]$Stage,
    [Parameter(Mandatory=$true)][string]$Tag,
    [Parameter(Mandatory=$true)][string]$EvidenceRoot,
    [Parameter(Mandatory=$true)][string]$SourceReceipt,
    [string]$Gate='D:\codex_tmp\bosspong_g_gate_4e6817c99',
    [string]$GodotExe='C:\Users\woduq\Downloads\Godot_v4.6.2-stable_win64.exe\Godot_v4.6.2-stable_win64.exe',
    [ValidateSet('canonical','ring','entry','pilot')][string]$Kind='canonical',
    [ValidateRange(1,4)][int]$Legs=3,
    [ValidateRange(1,180)][int]$Seconds=120,
    [ValidateRange(0,2)][int]$EntryLegs=0,
    [switch]$CallbackQueryCross,
    [switch]$ReuseOwnedWindow,
    [switch]$KeepOwnedWindow
)
$ErrorActionPreference='Stop'
if($Tag -notmatch '^[A-Za-z0-9_]+$'){throw 'Invalid evidence tag'}
if($KeepOwnedWindow -and $Kind -ne 'pilot'){throw 'Only a successful fixture pilot may retain its same-stage window'}
if($EntryLegs -gt 0 -and $Kind -ne 'ring'){throw 'Appended same-stage entry legs require a ring set'}
if($CallbackQueryCross -and ($Kind -ne 'ring' -or $Stage -ne 7 -or $Legs -ne 4 -or $Seconds -ne 120)){throw 'Callback query crossing requires S7 ring B1/A1/B2/A2 at 120 seconds each'}
$root=[IO.Path]::GetFullPath($EvidenceRoot)
$project=Join-Path $Gate 'godot'
$manifestPath=Join-Path $root ($Tag+'_manifest.json')
if(Test-Path -LiteralPath $manifestPath){throw 'Evidence tag already exists'}
$source=Get-Content -LiteralPath $SourceReceipt -Raw -Encoding UTF8 | ConvertFrom-Json
if((-not $source.source_exact -and -not $source.source_admitted_with_pinned_metadata) -or -not $source.gate_head_stable){throw 'A verified source receipt is required'}
$sourceFiles=@($source.files | Where-Object { $_.current -notin @('absent','missing') } | ForEach-Object {[pscustomobject]@{path=$_.path;sha256=$_.sha256;file_size=$_.file_size;file_mtime_utc_ticks=$_.file_mtime_utc_ticks}})
$sourceUntracked=@($source.files | Where-Object {$_.current -eq 'pinned_generated_metadata'} | ForEach-Object {$_.path} | Sort-Object)
$head=[string]$source.expected_head
$laneScript=Join-Path $PSScriptRoot 'manage_stutter_s57_lane.ps1'
$flag='D:\tmp\stutter_audit_0902\LANE_BUSY.flag'
$caller=[Diagnostics.Process]::GetCurrentProcess()
$oldPriority=$caller.PriorityClass
$savedEnvironment=@{}
$variables=@('PINGFIGHTER_MEASUREMENT_LANE_TOKEN','STUTTER_F_TRACE_REVERSE','STUTTER_F_BOUNDARY_REVERSE','STUTTER_F_CAPTURE_FENCE_REVERSE','STUTTER_F_REV4_DISPLAY_BOOT_CACHE_REVERSE','STUTTER_F_BOOT_INPUT_GUARD_REVERSE','STUTTER_F_BOOT_INPUT_GUARD_PROBE','STUTTER_F_REV4_LOGGER_REVERSE','STUTTER_F_REV4_INPUT_ENTRY_REVERSE','STUTTER_F_REV4_OVERFLOW_ENTRY_REVERSE','STUTTER_F_REV4_LIVE_PILLAR_REVERSE','STUTTER_F5_RESTART_ALL_DEPS')
foreach($name in $variables){$savedEnvironment[$name]=[Environment]::GetEnvironmentVariable($name,'Process')}
$owned=$false
$variables+='STUTTER_S57_CALLBACK_QUERY_REVERSE'
$savedEnvironment['STUTTER_S57_CALLBACK_QUERY_REVERSE']=[Environment]::GetEnvironmentVariable('STUTTER_S57_CALLBACK_QUERY_REVERSE','Process')
$ownerTag=$Tag
$manifest=[ordered]@{kind=$Kind;tag=$Tag;candidate_head=$head;gate_head=$head;runtime_baseline_head='9a2e1c9bda8a229265b95f48c9c756089bed38e9';source=$sourceFiles;source_receipt=$SourceReceipt;source_receipt_sha256=(Get-FileHash -LiteralPath $SourceReceipt -Algorithm SHA256).Hash;memory_telemetry=$true;started_kst=(Get-Date -Format o);runner_sha256=(Get-FileHash -LiteralPath $PSCommandPath -Algorithm SHA256).Hash;runs=@();exit_code=$null}
function Save-S57Manifest {$manifest | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $manifestPath -Encoding UTF8}
function Assert-S57Sources {
    if((git -C $Gate rev-parse HEAD) -ne $head){throw 'Gate HEAD changed'}
    if((git -C $Gate diff --cached --name-only)){throw 'Gate index changed'}
    $actualUntracked=@(git -C $Gate ls-files --others --exclude-standard -- godot | Sort-Object)
    if(@(Compare-Object -ReferenceObject $sourceUntracked -DifferenceObject $actualUntracked).Count){throw 'Gate untracked source set changed'}
    foreach($file in $sourceFiles){
        $path=Join-Path $Gate $file.path
        $info=[IO.FileInfo]::new($path)
        if(-not $info.Exists){throw ('Source disappeared: '+$file.path)}
        $alwaysHash=$file.path -match '\.(gd|gdshader|tscn|tres|godot|cfg|ps1|py|import|uid)$'
        if($alwaysHash -or $info.Length -ne $file.file_size -or $info.LastWriteTimeUtc.Ticks -ne $file.file_mtime_utc_ticks){
            if((Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash -ne $file.sha256){throw ('Source changed: '+$file.path)}
        }
    }
}
try {
    $caller.PriorityClass='BelowNormal'
    if($caller.PriorityClass -ne 'BelowNormal'){throw 'Driver BelowNormal verification failed'}
    if(-not $ReuseOwnedWindow){
        & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $laneScript -Action acquire -EvidenceRoot $root -Tag $Tag -WaitSeconds 43200
        if($LASTEXITCODE -ne 0){throw 'Lane admission failed'}
    }
    $owner=Get-Content -LiteralPath (Join-Path $root 'lane_owner.json') -Raw -Encoding UTF8 | ConvertFrom-Json
    $ownerTag=[string]$owner.tag
    if($ownerTag -ne $Tag -and -not $ReuseOwnedWindow){throw 'Unexpected window owner tag'}
    if(-not(Test-Path -LiteralPath $flag) -or ([IO.File]::ReadAllText($flag)).Trim() -ne $owner.token){throw 'Lane token does not match owner'}
    $owned=$true
    $env:PINGFIGHTER_MEASUREMENT_LANE_TOKEN=$owner.token
    foreach($name in $variables | Where-Object {$_ -ne 'PINGFIGHTER_MEASUREMENT_LANE_TOKEN'}){[Environment]::SetEnvironmentVariable($name,'0','Process')}
    $manifest.window_tag=$ownerTag
    Save-S57Manifest
    $runPlan=@(1..$Legs | ForEach-Object {[pscustomobject]@{leg=[string]$_;kind=$Kind}})
    if($CallbackQueryCross){$runPlan=@('B1','A1','B2','A2' | ForEach-Object {[pscustomobject]@{leg=$_;kind='ring'}})}
    if($EntryLegs -gt 0){$runPlan+=@(1..$EntryLegs | ForEach-Object {[pscustomobject]@{leg=('entry'+$_);kind='entry'}})}
    foreach($plannedRun in $runPlan){
        $leg=$plannedRun.leg
        $env:STUTTER_S57_CALLBACK_QUERY_REVERSE=if($CallbackQueryCross -and $leg -in @('B1','B2')){'1'}else{'0'}
        Assert-S57Sources
        . 'D:\tmp\stutter_audit_0902\f_rev4_b13911a97_20260906\nightly_measurement_gate.ps1'
        if(-not (Get-F4NightlyMeasurementGate).allowed){throw 'Nightly reservation became active'}
        $now=Get-Date
        $nextThree=$now.Date.AddHours(3);if($nextThree -le $now){$nextThree=$nextThree.AddDays(1)}
        if(($nextThree-$now).TotalSeconds -le 630){throw 'A fresh leg cannot finish before 03:00'}
        if(([IO.File]::ReadAllText($flag)).Trim() -ne $owner.token){throw 'Lane token changed'}
        $companions=@(Get-CimInstance Win32_Process -Filter "Name LIKE 'Godot%' OR Name LIKE 'DiskHearts%' OR Name LIKE 'Lingpia%' OR Name LIKE 'PingFighter%'" | Select-Object ProcessId,ParentProcessId,CommandLine)
        if($companions.Count){
            $manifest.preleg_intrusion=$companions;Save-S57Manifest
            throw 'Companion entered before leg; commands preserved'
        }
        $disk=[long]([IO.DriveInfo]::new('D:\')).AvailableFreeSpace
        if($disk -lt 5000000000L){throw 'Disk below 5GB; no leg started'}
        $entry=$plannedRun.kind -eq 'entry'
        $ring=$Kind -ne 'canonical'
        $arguments=if($entry){@('--mode=transition',('--stage='+$Stage))}else{@('--mode=steady',('--stage='+$Stage),('--seconds='+$Seconds))}
        $log=Join-Path $root ($Tag+'_s'+$Stage+'_'+$leg+'.log')
        $fixture=@{};foreach($name in $variables | Where-Object {$_ -ne 'PINGFIGHTER_MEASUREMENT_LANE_TOKEN'}){$fixture[$name]=[Environment]::GetEnvironmentVariable($name,'Process')}
        $row=[ordered]@{stage=$Stage;leg=[string]$leg;kind=$plannedRun.kind;ring=$ring;started_kst=(Get-Date -Format o);arguments=$arguments;fixture_environment=$fixture;disk_before_bytes=$disk;log=$log;wrapper_exit=$null}
        $manifest.runs+=,$row;Save-S57Manifest
        Write-Output ('S57_LEG_BEGIN tag='+$Tag+' stage='+$Stage+' leg='+$leg+' ring='+$ring)
        $code=0
        try {
            $global:LASTEXITCODE=0
            & (Join-Path $project 'tools/run_stutter_f_probe.ps1') -GodotExe $GodotExe -ProjectPath $project -Probe battle -RequireExclusive -MemoryTelemetry -Canonical:(-not $entry) -CanonicalRing:($ring -and -not $entry) -TimeoutSeconds 600 -ProbeArguments $arguments *>&1 | Tee-Object -FilePath $log
            $code=$LASTEXITCODE
        } catch {$code=1;$_.ToString() | Tee-Object -FilePath $log -Append | Write-Output}
        $row.wrapper_exit=$code
        $row.finished_kst=Get-Date -Format o
        $row.disk_after_bytes=[long]([IO.DriveInfo]::new('D:\')).AvailableFreeSpace
        $launch=@(Get-Content -LiteralPath $log | Where-Object {$_ -match '^STUTTER_F_PROBE_START .* output='})
        if($launch.Count -eq 1){
            $case=([string]$launch[0] -split ' output=',2)[1]
            $row.case=$case
            $runPath=Join-Path $case 'run.json'
            if(Test-Path -LiteralPath $runPath){
                $run=Get-Content -LiteralPath $runPath -Raw -Encoding UTF8 | ConvertFrom-Json
                $row.companion_during=$run.companion_during
                $row.disk_min_observed_bytes=$run.disk_min_free_bytes
                $row.disk_environment_contaminated=$run.disk_environment_contaminated
            }
        }
        Save-S57Manifest
        Write-Output ('S57_LEG_END tag='+$Tag+' stage='+$Stage+' leg='+$leg+' wrapper_exit='+$code)
        if($code -ne 0){throw 'Invalid leg preserved; set stopped for diagnosis'}
        Assert-S57Sources
        if($Kind -eq 'pilot'){
            if(-not $row.case){throw 'Pilot case receipt missing'}
            $proofPrefix=Join-Path $root ($Tag+'_s'+$Stage+'_'+$leg+'_rally')
            & py (Join-Path $PSScriptRoot 'analyze_stutter_s57_frames.py') $row.case --output-prefix $proofPrefix --require-rally *>&1 | Tee-Object -FilePath ($proofPrefix+'.log')
            $row.rally_proof_exit=$LASTEXITCODE
            $row.rally_proof=$proofPrefix+'.json'
            Save-S57Manifest
            if($row.rally_proof_exit -ne 0){throw 'Production rally proof failed; pilot cannot retain the lane'}
        }
    }
    $manifest.exit_code=0
} catch {
    $manifest.exit_code=1
    $manifest.error=$_.ToString()
    Write-Output ('S57_SET_ERROR '+$manifest.error)
} finally {
    try {
        if($owned -and -not($KeepOwnedWindow -and $manifest.exit_code -eq 0)){
            & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $laneScript -Action release -EvidenceRoot $root -Tag $ownerTag
            if($LASTEXITCODE -ne 0){$manifest.exit_code=1;$manifest.release_error='Owner release failed'}
        } elseif($owned) {
            $manifest.window_left_open_for_same_stage_canonical=$true
        }
    } finally {
        $manifest.finished_kst=Get-Date -Format o
        Save-S57Manifest
        foreach($name in $variables){[Environment]::SetEnvironmentVariable($name,$savedEnvironment[$name],'Process')}
        if($caller.PriorityClass -ne $oldPriority){$caller.PriorityClass=$oldPriority}
        if($caller.PriorityClass -ne $oldPriority){throw 'Caller priority restoration failed'}
    }
}
Write-Output ('S57_SET_END tag='+$Tag+' legs='+$manifest.runs.Count+' exit='+$manifest.exit_code)
exit $manifest.exit_code
