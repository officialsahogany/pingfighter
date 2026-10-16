param([string]$ProjectPath='', [string]$GodotExe='', [string]$EvidenceRoot='',
    [string]$LaneToolsPath='', [ValidateRange(5,100)][int]$Rounds=5,
    [string]$MeasureCpuSet='0xFFFF', [string]$OppositeCpuSet='0xFFFF0000',
    [ValidateRange(1,64)][int]$LoadThreads=16, [ValidateRange(60,900)][int]$LegTimeoutSec=180)
$ErrorActionPreference='Stop'
if (-not $ProjectPath) { $ProjectPath=Split-Path $PSScriptRoot -Parent }
if (-not $LaneToolsPath) { $LaneToolsPath=$PSScriptRoot }
if (-not $EvidenceRoot) { $EvidenceRoot=Join-Path $env:TEMP ('cpu32_'+[guid]::NewGuid().ToString('N')) }
[void][IO.Directory]::CreateDirectory($EvidenceRoot)
if (Test-Path (Join-Path $EvidenceRoot 'result.json')) { throw 'EvidenceRoot already contains a result; use a unique folder' }
. (Join-Path $PSScriptRoot 'measurement_cpu_experiment.ps1')
. (Join-Path $PSScriptRoot 'stutter_f_external_io_guard.ps1')
$result=[ordered]@{status='RUNNING'; blocked=$null; rows=@(); summary=$null; utc=[DateTime]::UtcNow.ToString('o'); project=$ProjectPath; measure_cpu_set=$MeasureCpuSet; opposite_cpu_set=$OppositeCpuSet; rounds=$Rounds; load_threads=$LoadThreads; settings='current BIOS/default, no Process Lasso, unchanged power limit; user-declared, not firmware verified'}
$owner=$null; $load=$null; $tag='cpu32_equivalence'; $oldToken=$env:PINGFIGHTER_MEASUREMENT_LANE_TOKEN
$caller=[Diagnostics.Process]::GetCurrentProcess(); $oldPriority=$caller.PriorityClass
$guardState=@{load=$null; lastIo=[DateTime]::MinValue}
try {
    $ownership=Join-Path $LaneToolsPath 'measurement_lane_ownership.ps1'
    if (-not (Test-Path $ownership)) { throw 'C: Standard measurement lane ownership helper missing; pass -LaneToolsPath to the reviewed owner tools' }
    . (Join-Path $LaneToolsPath 'assert_no_interactive_godot_game.ps1')
    . $ownership
    $result.lane_helper=@{path=$ownership; sha256=(Get-FileHash $ownership -Algorithm SHA256).Hash}
    Initialize-MeasurementCpu
    # Keep the standard IO helper's script-scoped native state stable when the
    # callback is invoked from the nested entry-runner script scope.
    $ioModule=New-Module -ArgumentList (Join-Path $PSScriptRoot 'stutter_f_external_io_guard.ps1') -ScriptBlock {
        param($Helper)
        . $Helper
        Initialize-StutterFNativeIo
    }
    $caller.PriorityClass='BelowNormal'
    $count=[MeasurementCpuNative]::Count(); $parent=[MeasurementCpuNative]::Mask($PID)
    $measure=Resolve-MeasureCpuMask $MeasureCpuSet $parent $count
    $opposite=Resolve-MeasureCpuMask $OppositeCpuSet $parent $count
    if (($measure -band $opposite) -ne 0) { throw 'C: Opposite CPU sets overlap' }
    $result.logical_processors=$count; $result.parent_affinity='0x{0:X}' -f $parent
    $controllerIds=@($PID)
    $ancestor=$PID
    for ($i=0; $i -lt 20; $i++) {
        $identity=Get-CimInstance Win32_Process -Filter ('ProcessId='+$ancestor)
        if (-not $identity -or -not $identity.ParentProcessId -or $controllerIds -contains [int]$identity.ParentProcessId) { break }
        $ancestor=[int]$identity.ParentProcessId; $controllerIds+=@($ancestor)
    }
    $guard={ param([int[]]$EngineIds=@())
        $allowed=$controllerIds+$EngineIds
        if ($guardState.load) {
            if ($guardState.load.process.HasExited) { throw 'C: Synthetic load exited before measurement completed' }
            $allowed+=@($guardState.load.process.Id)
        }
        $blocked=@(Get-CpuExperimentBlockers -AllowedPids $allowed)
        if ($blocked.Count) { throw ($blocked[0].category+': '+($blocked | ConvertTo-Json -Compress)) }
        if ($owner) { Assert-MeasurementLaneOwned -OperationName 'CPU32 pilot' }
        elseif (Test-Path (Get-MeasurementLaneFlagPath)) { throw 'A: Measurement lane is occupied' }
        if (([DateTime]::UtcNow-$guardState.lastIo).TotalSeconds -ge 2) {
            $io=& $ioModule { Get-StutterFExternalIoSample }
            $io | ConvertTo-Json -Depth 6 -Compress | Add-Content -Encoding UTF8 (Join-Path $EvidenceRoot 'io_guard.jsonl')
            if (-not (& $ioModule { param($Sample) Test-StutterFExternalIoClear $Sample } $io)) { throw ('A: Standard external IO guard is not clear: '+($io | ConvertTo-Json -Depth 6 -Compress)) }
            $guardState.lastIo=[DateTime]::UtcNow
        }
    }
    & $guard
    $owner=New-MeasurementLaneReservation -EvidenceRoot $EvidenceRoot -Tag $tag -ReservationSeconds 14400
    $env:PINGFIGHTER_MEASUREMENT_LANE_TOKEN=$owner.token
    foreach ($leg in @(Get-CpuExperimentOrder $Rounds)) {
        # Preserve the standard 30-second companion/IO-free admission before EVERY leg.
        Write-Output ('CPU32_STABLE_WAIT round={0} condition={1} seconds=30' -f $leg.round,$leg.condition)
        $stable=[Diagnostics.Stopwatch]::StartNew()
        while ($stable.Elapsed.TotalSeconds -lt 30) { & $guard; Start-Sleep -Seconds 1 }
        $legRoot=Join-Path $EvidenceRoot ('r{0}_{1}' -f $leg.round,$leg.condition)
        [void][IO.Directory]::CreateDirectory($legRoot)
        try {
            & $guard
            if ($leg.condition -in @('opposite','same')) {
                $loadMask=if($leg.condition -eq 'opposite'){$opposite}else{$measure}
                $load=Start-CpuExperimentLoad -Root $legRoot -Mask $loadMask -Threads $LoadThreads -Seconds 1200
                $guardState.load=$load
                & $guard
            }
            $runRoot=Join-Path $legRoot 'entry'
            $arguments=@{ProjectPath=$ProjectPath; OutputRoot=$runRoot; HistoryPath=(Join-Path $legRoot 'history.jsonl'); Legs=1; KeepRuns=0; TowerMapSeed=460283828; ExpectOpeningVariant='podo'; MeasureCpuSet=$MeasureCpuSet; LegTimeoutSec=$LegTimeoutSec; MeasurementGuard=$guard}
            if ($GodotExe) { $arguments.GodotExe=$GodotExe }
            & (Join-Path $PSScriptRoot 'run_entry_loading_budget.ps1') @arguments 2>&1 | Tee-Object -FilePath (Join-Path $legRoot 'wrapper.log') | ForEach-Object { Write-Output $_ }
            $exit=$LASTEXITCODE
            & $guard
            $rawPath=Join-Path $runRoot 'leg1/leg.json'
            if (-not (Test-Path $rawPath)) { throw 'C: Entry runner produced no leg evidence' }
            $raw=[IO.File]::ReadAllText($rawPath) | ConvertFrom-Json
            $row=@{round=$leg.round; condition=$leg.condition; valid=$raw.ok; wrapper_exit=$exit; reason=$raw.reason;
                cpu_seconds=$raw.cpu_seconds; wall_seconds=$raw.wall_seconds; frames=$raw.frames; read_mib=$raw.read_mib;
                quiet_cpu_seconds=$(if($raw.contention -eq 'quiet'){$raw.cpu_seconds}else{$null});
                quiet_wall_seconds=$(if($raw.contention -eq 'quiet'){$raw.wall_seconds}else{$null});
                contention=$raw.contention; cpu_set=$raw.cpu_set; source=$rawPath; requested_cpu_set=$raw.requested_cpu_set;
                other_cpu_cores=$raw.other_cpu_cores; other_io_mib_per_sec=$raw.other_io_mib_per_sec}
            $row.experiment_admission=Get-CpuExperimentAdmission $row
            $result.rows+=@($row)
            if (-not $raw.ok) {
                $category=if($raw.reason -match 'leg_error:([ABD]):'){$Matches[1]}else{'C'}
                throw ($category+': Entry leg invalid: '+$raw.reason)
            }
        } finally { if ($load) { Stop-CpuExperimentLoad $load; $load=$null; $guardState.load=$null } }
        $result | ConvertTo-Json -Depth 12 | Set-Content -Encoding UTF8 (Join-Path $EvidenceRoot 'progress.json')
    }
    $result.status='PILOT_COMPLETE_NOT_ADOPTED'
} catch {
    $message=$_.Exception.Message; $category='C'
    if ($message -match '^([ABCD]):') { $category=$Matches[1] }
    $result.status='BLOCKED'; $result.blocked=@{category=$category; reason=$message; utc=[DateTime]::UtcNow.ToString('o')}
} finally {
    if ($load) { Stop-CpuExperimentLoad $load }
    if ($owner) { Remove-MeasurementLaneReservation -Token $owner.token -Tag $tag }
    $env:PINGFIGHTER_MEASUREMENT_LANE_TOKEN=$oldToken; $caller.PriorityClass=$oldPriority
    $result.summary=Get-CpuExperimentSummary -Rows $result.rows
    $result | ConvertTo-Json -Depth 14 | Set-Content -Encoding UTF8 (Join-Path $EvidenceRoot 'result.json')
}
$code=if($result.status -eq 'BLOCKED'){3}else{0}
Write-Output ('CPU32_EQUIVALENCE exit={0} status={1} evidence={2}' -f $code,$result.status,$EvidenceRoot)
exit $code
