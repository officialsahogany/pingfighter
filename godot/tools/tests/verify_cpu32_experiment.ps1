param([string]$LaneToolsPath='', [switch]$PlanOnly)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '../measurement_cpu_experiment.ps1')
function Check($Condition,$Name) { if (-not $Condition) { throw "Experiment test failed: $Name" } }
$plan=@(Get-CpuExperimentOrder -Rounds 5)
Check ($plan.Count -eq 20) 'five rounds includes A/AA'
foreach ($name in @('quiet_A','quiet_AA','opposite','same')) { Check (@($plan | Where-Object condition -eq $name).Count -eq 5) "$name count" }
Check ($plan[0].condition -ne $plan[4].condition) 'rotating order'
$rows=@([pscustomobject]@{ProcessId=1;Name='Godot.exe';CommandLine='--headless';ExecutablePath='E:\godot.exe'},
    [pscustomobject]@{ProcessId=2;Name='7k2.exe';CommandLine='';ExecutablePath='F:\sk2kor-distribution\bin\7k2.exe'},
    [pscustomobject]@{ProcessId=3;Name='Godot.exe';CommandLine='--path D:\main\bosspong\godot';ExecutablePath='E:\godot.exe'})
$blocks=@(Get-CpuExperimentBlockers -Rows $rows -Injected)
Check (($blocks.category -join ',') -eq 'A,A,B') 'other measurement SK2 and player block'
Check (@(Get-CpuExperimentBlockers -Rows $rows -Injected -AllowedPids @(1,2,3)).Count -eq 0) 'owned processes only excluded'
$samples=@($plan | ForEach-Object {
    $v=if($_.condition -eq 'same'){30}else{10}
    $loaded=$_.condition -in @('opposite','same')
    [pscustomobject]@{condition=$_.condition;valid=$true;cpu_seconds=$v;wall_seconds=$v;frames=$v;read_mib=100;
        quiet_cpu_seconds=$(if($loaded){$null}else{$v});quiet_wall_seconds=$(if($loaded){$null}else{$v});
        requested_cpu_set='0xFFFF';other_cpu_cores=$(if($loaded){16}else{1});other_io_mib_per_sec=1;
        cpu_set=@{status='observed';other_cpu_inside_cores=$(if($_.condition -eq 'same'){16}else{1});other_cpu_outside_cores=$(if($_.condition -eq 'opposite'){15}else{0})}}
})
$summary=Get-CpuExperimentSummary $samples
foreach($key in @('cpu_seconds','wall_seconds','frames')) {
    Check ($summary.rules[$key].opposite_within_aa -and $summary.rules[$key].same_worse -and -not $summary.adopted) "raw $key evidence without adoption"
}
Check ($summary.conditions.same.quiet_cpu_seconds.n -eq 0 -and $summary.rules.cpu_seconds.status -eq 'OBSERVED') 'same counterproof uses raw values despite global quiet null'
$probe=$samples | Where-Object condition -eq 'opposite' | Select-Object -First 1
Check ((Get-CpuExperimentAdmission $probe).admitted) 'explicit opposite CCD locally quiet despite global contention'
$probe.cpu_set.other_cpu_inside_cores=1.6; $probe.other_io_mib_per_sec=10
Check ((Get-CpuExperimentAdmission $probe).admitted) 'inclusive CPU and IO boundaries'
$probe.cpu_set.other_cpu_inside_cores=1.60001
Check (-not (Get-CpuExperimentAdmission $probe).admitted) 'inside contention rejected'
Check ((Get-CpuExperimentSummary $samples).rules.cpu_seconds.status -eq 'UNOBSERVED') 'rejected opposite sample cannot turn green'
$probe.cpu_set.other_cpu_inside_cores=1; $probe.other_io_mib_per_sec=10.00001
Check (-not (Get-CpuExperimentAdmission $probe).admitted) 'external IO contention rejected'
$probe.other_io_mib_per_sec=1
foreach($invalid in @($null,[double]::NaN,[double]::PositiveInfinity,-1,'1',$true)) {
    $probe.cpu_set.other_cpu_inside_cores=$invalid
    Check ((Get-CpuExperimentAdmission $probe).contention -eq 'unknown') 'invalid inside CPU is unknown'
}
$probe.cpu_set.other_cpu_inside_cores=1; $probe.cpu_set.status='unobserved'
Check (-not (Get-CpuExperimentAdmission $probe).admitted) 'unobserved split cannot fall back to global'
$probe.cpu_set.status='observed'; $probe.other_io_mib_per_sec=$null
Check (-not (Get-CpuExperimentAdmission $probe).admitted) 'missing IO cannot turn green'
$probe.other_io_mib_per_sec=1; $probe.requested_cpu_set='inherit'
Check (-not (Get-CpuExperimentAdmission $probe).admitted) 'inherit retains global contention despite quiet inside'
$probe.other_cpu_cores=1
Check ((Get-CpuExperimentAdmission $probe).admitted -and (Get-CpuExperimentAdmission $probe).scope -eq 'global') 'inherit global quiet'
$probe.requested_cpu_set='0xFFFF'; $probe.other_cpu_cores=16
foreach($name in @('quiet_A','quiet_AA','opposite')) {
    $q=$samples | Where-Object condition -eq $name | Select-Object -First 1
    $q.cpu_set.other_cpu_inside_cores=2
    Check (-not (Get-CpuExperimentAdmission $q).admitted) "$name requires quiet admission"
    $q.cpu_set.other_cpu_inside_cores=1
}
$same=$samples | Where-Object condition -eq 'same' | Select-Object -First 1
Check ((Get-CpuExperimentAdmission $same).admitted -and (Get-CpuExperimentAdmission $same).contention -eq 'contended') 'same raw counterproof does not require quiet'
$same.valid=$false
Check (-not (Get-CpuExperimentAdmission $same).admitted) 'invalid same counterproof still rejected'
$same.valid=$true; $same.cpu_seconds=$null
Check ((Get-CpuExperimentSummary $samples).rules.cpu_seconds.status -eq 'UNOBSERVED') 'missing raw metric cannot turn green'
$same.cpu_seconds=30
# Five good observations must not hide a rejected sixth observation.
$extra=$probe.PSObject.Copy(); $extra.cpu_set=@{status='observed';other_cpu_inside_cores=2}
$withRejected=Get-CpuExperimentSummary @($samples+$extra)
Check ($withRejected.admission.opposite.admitted -eq 5 -and $withRejected.admission.opposite.rejected -eq 1 -and $withRejected.rules.cpu_seconds.status -eq 'UNOBSERVED') 'all rejected observations remain visible'
if ($PlanOnly) { Write-Output 'CPU32_EXPERIMENT_PLAN_TESTS exit=0 native_worker=not_run'; exit 0 }
# Actual worker cleanup under a deliberately thrown failure, under the real lane.
if (-not $LaneToolsPath) { $LaneToolsPath=Split-Path $PSScriptRoot -Parent }
. (Join-Path $LaneToolsPath 'assert_no_interactive_godot_game.ps1')
. (Join-Path $LaneToolsPath 'measurement_lane_ownership.ps1')
if (Test-Path (Get-MeasurementLaneFlagPath)) { throw 'A: existing lane blocks worker test' }
Check (@(Get-CpuExperimentBlockers -AllowedPids @($PID)).Count -eq 0) 'native worker test no other measurements/player'
Initialize-MeasurementCpu
$root=Join-Path $env:TEMP ('cpu32_test_'+[guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($root)
$owner=$null; $load=$null; $loadPid=0
try {
    $owner=New-MeasurementLaneReservation -EvidenceRoot $root -Tag 'cpu32_worker_test' -ReservationSeconds 60
    $mask=[MeasurementCpuNative]::Mask($PID)
    # One available logical CPU, one second: only worker lifecycle evidence.
    $one=[uint64]1
    while (($mask -band $one) -eq 0) { $one=$one -shl 1 }
    $load=Start-CpuExperimentLoad -Root $root -Mask $one -Threads 1 -Seconds 2
    $loadPid=$load.process.Id
    Check ([MeasurementCpuNative]::Mask($loadPid) -eq $one) 'real worker affinity'
    try { throw 'injected measurement failure' } catch { Check ($_.Exception.Message -eq 'injected measurement failure') 'reverse entered' }
} finally {
    if ($load) { Stop-CpuExperimentLoad $load }
    if ($owner) { Remove-MeasurementLaneReservation -Token $owner.token -Tag 'cpu32_worker_test' }
}
Check (-not (Get-Process -Id $loadPid -ErrorAction SilentlyContinue)) 'worker gone after failure'
Check (-not (Test-Path (Get-MeasurementLaneFlagPath))) 'owned lane released'
Write-Output ('CPU32_WORKER_EVIDENCE '+$root)
Write-Output 'CPU32_EXPERIMENT_TESTS exit=0'
