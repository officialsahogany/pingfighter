param(
    [Parameter(Mandatory=$true)][ValidateSet(1,5,7)][int]$Stage,
    [Parameter(Mandatory=$true)][string]$EvidenceRoot,
    [Parameter(Mandatory=$true)][string]$SourceReceipt,
    [Parameter(Mandatory=$true)][string]$Tag,
    [ValidateSet('A1','B1','C1','D1','D2','C2','B2','A2','E1')][string[]]$LegNames,
    [string]$GodotExe='C:\Users\woduq\Downloads\Godot_v4.6.2-stable_win64.exe\Godot_v4.6.2-stable_win64.exe',
    [string]$ProjectPath=(Resolve-Path (Join-Path $PSScriptRoot '..')).Path,
    [switch]$ReuseOwnedWindow,
    [switch]$KeepOwnedWindow
)
$ErrorActionPreference='Stop'
if($KeepOwnedWindow -and -not $ReuseOwnedWindow){throw 'Keeping a window requires explicit reuse of an already owned window'}
if($Tag -notmatch '^[A-Za-z0-9_]+$'){throw 'Invalid M1 evidence tag'}
$root=[IO.Path]::GetFullPath($EvidenceRoot)
$repo=Split-Path $ProjectPath -Parent
$manifestPath=Join-Path $root ($Tag+'_manifest.json')
if(Test-Path -LiteralPath $manifestPath){throw 'Never overwrite an existing M1 stage set'}
$source=Get-Content -Encoding UTF8 -Raw -LiteralPath $SourceReceipt | ConvertFrom-Json
if((-not $source.source_exact -and -not $source.source_admitted_with_pinned_metadata) -or -not $source.gate_head_stable){throw 'Verified committed source receipt required'}
$head=[string]$source.expected_head
$files=@($source.files | Where-Object {$_.current -notin @('absent','missing')})
$generatedMetadata=@($source.pinned_generated_metadata)
$generatedPaths=@($generatedMetadata | ForEach-Object {$_.path} | Sort-Object)
if(@($source.preserved_generated_uid_sidecars).Count -and -not $generatedMetadata.Count){throw 'Preserved metadata requires explicit hashes'}
$profiles=@{
    A=@{renderer='mobile';width=760;height=750;fullscreen=$false}
    B=@{renderer='forward_plus';width=760;height=750;fullscreen=$false}
    C=@{renderer='mobile';width=3840;height=2160;fullscreen=$true}
    D=@{renderer='forward_plus';width=3840;height=2160;fullscreen=$true}
    E=@{renderer='forward_plus';width=2020;height=1246;fullscreen=$false}
}
# Reverse the second block to expose order/thermal drift rather than always
# assigning later runs to the high-resolution Forward+ condition.
$plan=@('A1','B1','C1','D1','D2','C2','B2','A2','E1')
if($LegNames.Count){
    $selected=@($plan | Where-Object {$_ -in $LegNames})
    if(($selected -join ',') -cne ($LegNames -join ',')){throw 'M1 resumed legs must be unique and preserve canonical order'}
    $plan=$selected
}
$manifest=[ordered]@{schema=1;tag=$Tag;stage=$Stage;candidate_head=$head;project=$ProjectPath;source_receipt=$SourceReceipt;source_receipt_sha256=(Get-FileHash $SourceReceipt).Hash;profiles=$profiles;plan=$plan;seconds=120;runs=@();exit_code=$null;started_kst=(Get-Date -Format o)}
$manifest.pinned_generated_metadata=$generatedMetadata
$laneScript=Join-Path $PSScriptRoot 'manage_stutter_s57_lane.ps1'
$flag='D:\tmp\stutter_audit_0902\LANE_BUSY.flag'
$caller=[Diagnostics.Process]::GetCurrentProcess()
$oldPriority=$caller.PriorityClass
$savedToken=$env:PINGFIGHTER_MEASUREMENT_LANE_TOKEN
$reverseVariables=@('STUTTER_F_TRACE_REVERSE','STUTTER_F_BOUNDARY_REVERSE','STUTTER_F_CAPTURE_FENCE_REVERSE','STUTTER_F_REV4_DISPLAY_BOOT_CACHE_REVERSE','STUTTER_F_BOOT_INPUT_GUARD_REVERSE','STUTTER_F_BOOT_INPUT_GUARD_PROBE','STUTTER_F_REV4_LOGGER_REVERSE','STUTTER_F_REV4_INPUT_ENTRY_REVERSE','STUTTER_F_REV4_OVERFLOW_ENTRY_REVERSE','STUTTER_F_REV4_LIVE_PILLAR_REVERSE','STUTTER_F5_RESTART_ALL_DEPS','STUTTER_S57_CALLBACK_QUERY_REVERSE')
$savedReverse=@{}
foreach($name in $reverseVariables){$savedReverse[$name]=[Environment]::GetEnvironmentVariable($name,'Process')}
$owned=$false
$ownerTag=$Tag
. (Join-Path $PSScriptRoot 'stutter_f_external_io_guard.ps1')
function Save-M1Manifest { $manifest | ConvertTo-Json -Depth 12 | Set-Content -Encoding UTF8 -LiteralPath $manifestPath }
function Wait-M1QuietIo {
    param([string]$LegName)
    $deadline=[DateTime]::UtcNow.AddSeconds(180)
    $quietSince=$null
    while([DateTime]::UtcNow -lt $deadline){
        if(([IO.File]::ReadAllText($flag)).Trim() -ne $owner.token){throw 'M1 lane token changed while awaiting IO'}
        $sample=Get-StutterFExternalIoSample
        $clear=Test-StutterFExternalIoClear $sample
        $sample | ConvertTo-Json -Compress -Depth 6 | Add-Content -Encoding UTF8 -LiteralPath (Join-Path $root ($Tag+'_'+$LegName+'_io_admission.jsonl'))
        if($clear){if($null -eq $quietSince){$quietSince=[DateTime]::UtcNow}}else{$quietSince=$null}
        if($null -ne $quietSince -and ([DateTime]::UtcNow-$quietSince).TotalSeconds -ge 30){return}
        Write-Output ('M1_PRELEG_IO_WAIT stage='+$Stage+' leg='+$LegName+' clear='+$clear)
        Start-Sleep -Seconds 10
    }
    throw 'M1 requires 30 continuous seconds of clear Git/LFS IO before a new leg'
}
function Assert-M1Source {
    if((git -C $repo rev-parse HEAD) -ne $head){throw 'M1 candidate HEAD changed'}
    if((git -C $repo diff --cached --name-only)){throw 'M1 index changed'}
    $actualUntracked=@(git -C $repo ls-files --others --exclude-standard -- godot | Sort-Object)
    if(($actualUntracked -join "`n") -ne ($generatedPaths -join "`n")){throw 'M1 untracked source set changed'}
    foreach($file in $files){
        $path=Join-Path $repo $file.path
        $info=[IO.FileInfo]::new($path)
        if(-not $info.Exists){throw ('M1 source missing: '+$file.path)}
        $alwaysHash=$file.path -match '\.(gd|gdshader|tscn|tres|godot|cfg|ps1|py|import|uid)$'
        if($alwaysHash -or $info.Length -ne $file.file_size -or $info.LastWriteTimeUtc.Ticks -ne $file.file_mtime_utc_ticks){
            if((Get-FileHash -LiteralPath $path).Hash -ne $file.sha256){throw ('M1 source changed: '+$file.path)}
        }
    }
}
try {
    $caller.PriorityClass='BelowNormal'
    if($caller.PriorityClass -ne 'BelowNormal'){throw 'M1 stage driver priority failed'}
    if(-not $ReuseOwnedWindow){
        & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $laneScript -Action acquire -EvidenceRoot $root -Tag $Tag -WaitSeconds 43200 -ReservationSeconds 3300
        if($LASTEXITCODE -ne 0){throw 'M1 lane admission failed'}
    }
    $owner=Get-Content -Encoding UTF8 -Raw -LiteralPath (Join-Path $root 'lane_owner.json') | ConvertFrom-Json
    $ownerTag=[string]$owner.tag
    if(-not $ReuseOwnedWindow -and $ownerTag -ne $Tag){throw 'Unexpected M1 lane owner'}
    if(-not(Test-Path -LiteralPath $flag) -or ([IO.File]::ReadAllText($flag)).Trim() -ne $owner.token){throw 'M1 owned token no longer matches'}
    $env:PINGFIGHTER_MEASUREMENT_LANE_TOKEN=$owner.token
    foreach($name in $reverseVariables){[Environment]::SetEnvironmentVariable($name,'0','Process')}
    $manifest.fixture_environment=@{}
    foreach($name in $reverseVariables){$manifest.fixture_environment[$name]='0'}
    $owned=$true
    $manifest.window_tag=$ownerTag
    Save-M1Manifest
    foreach($name in $plan){
        Assert-M1Source
        . 'D:\tmp\stutter_audit_0902\f_rev4_b13911a97_20260906\nightly_measurement_gate.ps1'
        if(-not (Get-F4NightlyMeasurementGate).allowed){throw 'Nightly reservation became active'}
        $now=Get-Date
        $nextThree=$now.Date.AddHours(3);if($nextThree -le $now){$nextThree=$nextThree.AddDays(1)}
        if(($nextThree-$now).TotalSeconds -le 630){throw 'A fresh leg cannot finish before 03:00'}
        if(([IO.File]::ReadAllText($flag)).Trim() -ne $owner.token){throw 'M1 lane token changed'}
        if(([IO.DriveInfo]::new('D:\')).AvailableFreeSpace -lt 80GB){throw 'M1 storage reserve reached'}
        Wait-M1QuietIo -LegName $name
        $condition=$name.Substring(0,1)
        $profile=$profiles[$condition]
        $log=Join-Path $root ($Tag+'_'+$name+'.log')
        $row=[ordered]@{condition=$condition;leg=[int]$name.Substring(1);stage=$Stage;log=$log;wrapper_exit=$null;source_before=$true;source_after=$false;started_kst=(Get-Date -Format o)}
        $manifest.runs+=,$row
        Save-M1Manifest
        $parameters=@{
            GodotExe=$GodotExe;ProjectPath=$ProjectPath;Probe='battle';ProbeArguments=@('--mode=steady',('--stage='+$Stage),'--seconds=120')
            Canonical=$true;RequireExclusive=$true;RequireQuiescentIo=$true;MemoryTelemetry=$true;M1DisplayProfile=$true
            WaitSeconds=180;TimeoutSeconds=600
            RenderingMethod=$profile.renderer;Width=$profile.width;Height=$profile.height;Fullscreen=$profile.fullscreen
        }
        try {
            $output=@(& (Join-Path $PSScriptRoot 'run_stutter_f_probe.ps1') @parameters 2>&1 | Tee-Object -FilePath $log)
            $terminal=@($output | Where-Object {"$_" -match '^STUTTER_F_PROBE_OK exit=0 companion_processes=0 .*output='})
            if($terminal.Count -ne 1){throw 'M1 wrapper terminal receipt missing'}
            $row.case=([regex]::Match([string]$terminal[0],'output=(.+)$')).Groups[1].Value
            $row.wrapper_exit=0
            Assert-M1Source
            $row.source_after=$true
            $row.finished_kst=Get-Date -Format o
            Save-M1Manifest
            Write-Output ('M1_LEG_COMPLETE stage='+$Stage+' profile='+$name+' case='+$row.case)
        } catch {
            $row.wrapper_exit=1
            $row.error=[string]$_.Exception.Message
            # Failed wrappers still own a useful run.json. Preserve its case
            # from the launch receipt even when no successful terminal exists.
            if(-not $row.case -and (Test-Path -LiteralPath $log)){
                $launch=@(Get-Content -LiteralPath $log | Where-Object {$_ -like 'STUTTER_F_PROBE_START* output=*'})
                if($launch.Count -eq 1){$row.case=([string]$launch[0] -split ' output=',2)[1]}
            }
            throw
        } finally { Save-M1Manifest }
    }
    $manifest.exit_code=0
} catch {
    $manifest.exit_code=1
    $manifest.error=[string]$_.Exception.Message
    throw
} finally {
    try {
        # A bounded outer batch may pass the same owned window to another
        # stage. Failures always release it; a successful final group releases
        # normally. The outer owner must also release in its own finally.
        if($owned -and (-not $KeepOwnedWindow -or $manifest.exit_code -ne 0)){
            & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $laneScript -Action release -EvidenceRoot $root -Tag $ownerTag
            if($LASTEXITCODE -ne 0){$manifest.exit_code=1;throw 'M1 lane release failed'}
        }
    } finally {
        $manifest.finished_kst=Get-Date -Format o
        Save-M1Manifest
        $env:PINGFIGHTER_MEASUREMENT_LANE_TOKEN=$savedToken
        foreach($name in $reverseVariables){[Environment]::SetEnvironmentVariable($name,$savedReverse[$name],'Process')}
        $caller.PriorityClass=$oldPriority
        if($caller.PriorityClass -ne $oldPriority){throw 'M1 caller priority restoration failed'}
    }
}
Write-Output ('M1_STAGE_OK stage='+$Stage+' legs='+$manifest.runs.Count+' exit=0 manifest='+$manifestPath)
