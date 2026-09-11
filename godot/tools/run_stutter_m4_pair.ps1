param(
    [Parameter(Mandatory=$true)][ValidateRange(1,3)][int]$Pair,
    [Parameter(Mandatory=$true)][ValidateRange(1,999)][int]$Attempt,
    [Parameter(Mandatory=$true)][string]$EvidenceRoot,
    [Parameter(Mandatory=$true)][string]$SourceReceipt,
    [Parameter(Mandatory=$true)][string]$ContractPath,
    [Parameter(Mandatory=$true)][string]$Tag,
    [string]$ProjectPath=(Resolve-Path (Join-Path $PSScriptRoot '..')).Path,
    [string]$GodotExe='C:\Users\woduq\Downloads\Godot_v4.6.2-stable_win64.exe\Godot_v4.6.2-stable_win64.exe'
)
$ErrorActionPreference='Stop'
if($Tag -notmatch '^[A-Za-z0-9_]+$'){throw 'Invalid pair tag'}
. (Join-Path $PSScriptRoot 'stutter_m4_pair_core.ps1')
$root=[IO.Path]::GetFullPath($EvidenceRoot)
$SourceReceipt=[IO.Path]::GetFullPath($SourceReceipt)
$ContractPath=[IO.Path]::GetFullPath($ContractPath)
$owner=Get-Content -Raw -Encoding UTF8 -LiteralPath (Join-Path $root 'lane_owner.json') | ConvertFrom-Json
$flag='D:\tmp\stutter_audit_0902\LANE_BUSY.flag'
if($owner.tag -ne $Tag -or -not (Test-Path -LiteralPath $flag) -or [IO.File]::ReadAllText($flag).Trim() -ne $owner.token){
    throw 'Control-tower-scheduled, already owned pair window required'
}
$planPath=Join-Path $root ($Tag+'_pair_plan.json')
$pairPath=Join-Path $root ($Tag+'_pair_manifest.json')
if((Test-Path -LiteralPath $planPath) -or (Test-Path -LiteralPath $pairPath)){throw 'Never overwrite a pair attempt'}
$slots=@(); $position=0
foreach($mode in (Get-M4PairModes -Pair $Pair)){
    $position++
    $legTag=$Tag+'_'+$position+'_'+$mode
    $slots+= [ordered]@{position=$position;mode=$mode;baseline=$(if($mode -eq 'BEFORE'){'1'}else{'0'});
        tag=$legTag;leg=$Pair;manifest=(Join-Path $root ($legTag+'_manifest.json'))}
}
$plan=[ordered]@{schema=1;purpose='m4_paired_acceptance';pair=$Pair;attempt=$Attempt;window_tag=$Tag;lane_token=$owner.token;
    source_receipt=$SourceReceipt;source_receipt_sha256=(Get-FileHash -LiteralPath $SourceReceipt).Hash;
    contract_path=$ContractPath;contract_sha256=(Get-FileHash -LiteralPath $ContractPath).Hash;
    project_path=[IO.Path]::GetFullPath($ProjectPath);slots=$slots;
    metric='physics.update_driver.flow_update';difference='BEFORE_MINUS_AFTER';dispersion='sample_sd_of_three_paired_differences';
    acceptance='all_three_differences_positive_and_mean_gt_sample_sd';created_kst=(Get-Date -Format o)}
$plan | ConvertTo-Json -Depth 8 | Set-Content -Encoding UTF8 -LiteralPath $planPath
$result=[ordered]@{schema=1;purpose='m4_paired_acceptance';plan_path=$planPath;
    plan_sha256=(Get-FileHash -LiteralPath $planPath).Hash;pair=$Pair;attempt=$Attempt;
    started_kst=(Get-Date -Format o);switches=@();completed=$false;release_ok=$false;error=$null}
function Save-M4Pair {$result | ConvertTo-Json -Depth 10 | Set-Content -Encoding UTF8 -LiteralPath $pairPath}
$caller=[Diagnostics.Process]::GetCurrentProcess(); $priority=$caller.PriorityClass
$savedProfile=$env:STUTTER_M4_PROFILE; $savedToken=$env:PINGFIGHTER_MEASUREMENT_LANE_TOKEN
try {
    $caller.PriorityClass='BelowNormal'
    if($caller.PriorityClass -ne 'BelowNormal'){throw 'Pair driver priority verification failed'}
    $env:STUTTER_M4_PROFILE='1'; $env:PINGFIGHTER_MEASUREMENT_LANE_TOKEN=$owner.token
    Initialize-StutterFNativeIo
    Save-M4Pair
    Invoke-M4PairCore -Pair $Pair -RecordSwitch {
        param($index,$audit)
        if([IO.File]::ReadAllText($flag).Trim() -ne $owner.token){throw 'Pair lane ownership changed'}
        $audit.position=$index
        $result.switches+= $audit
        Save-M4Pair
    } -RunLeg {
        param($index,$mode)
        $slot=$slots[$index-1]
        if($slot.mode -ne $mode){throw 'Pair sequence changed'}
        & (Join-Path $PSScriptRoot 'run_stutter_m3_leg.ps1') -Arm GI -Leg $Pair -EvidenceRoot $root -SourceReceipt $SourceReceipt -ContractPath $ContractPath -Tag $slot.tag -ProjectPath $ProjectPath -GodotExe $GodotExe -M4PairPlanPath $planPath
        $leg=Get-Content -Raw -Encoding UTF8 -LiteralPath $slot.manifest | ConvertFrom-Json
        if($leg.exit_code -ne 0 -or $leg.runs[0].source_after -ne $true){throw 'Incomplete pair leg'}
    }
    $result.completed=$true
} catch {
    $result.error=[string]$_.Exception.Message
    throw
} finally {
    try {
        if(Test-Path -LiteralPath $flag){
            if([IO.File]::ReadAllText($flag).Trim() -ne $owner.token){throw 'Foreign token: refusing pair release'}
            & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'manage_stutter_s57_lane.ps1') -Action release -EvidenceRoot $root -Tag $Tag
            if($LASTEXITCODE -ne 0){throw 'Pair release failed'}
        }
        # A failing M3 leg may already have released this exact window.
        $release=Get-Content -Raw -Encoding UTF8 -LiteralPath (Join-Path $root ($Tag+'_window_end.json')) | ConvertFrom-Json
        $result.release_ok=$release.tag -eq $Tag -and $release.flag_deleted -eq $true -and $release.godot_count -eq 0
    } finally {
        $env:STUTTER_M4_PROFILE=$savedProfile; $env:PINGFIGHTER_MEASUREMENT_LANE_TOKEN=$savedToken
        $caller.PriorityClass=$priority
        $result.finished_kst=Get-Date -Format o
        Save-M4Pair
    }
}
Write-Output ('M4_PAIR_COLLECTED pair='+$Pair+' attempt='+$Attempt+' manifest='+$pairPath+' acceptance=unjudged')
