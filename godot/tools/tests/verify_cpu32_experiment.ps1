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
    [pscustomobject]@{condition=$_.condition;valid=$true;cpu_seconds=$v;wall_seconds=$v;frames=$v;read_mib=100;quiet_cpu_seconds=$v;quiet_wall_seconds=$v}
})
$summary=Get-CpuExperimentSummary $samples
Check ($summary.rules.frames.opposite_within_aa -and $summary.rules.frames.same_worse -and -not $summary.adopted) 'rule evidence without adoption'
$samples | Where-Object condition -eq 'same' | ForEach-Object { $_.quiet_cpu_seconds=$null }
Check ((Get-CpuExperimentSummary $samples).rules.quiet_cpu_seconds.status -eq 'UNOBSERVED') 'withheld quiet metric cannot turn green'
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
