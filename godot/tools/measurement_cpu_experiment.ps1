. (Join-Path $PSScriptRoot 'measurement_cpu.ps1')

function Get-CpuExperimentOrder {
    param([ValidateRange(5,100)][int]$Rounds = 5)
    $conditions = @('quiet_A','opposite','quiet_AA','same')
    for ($r=0; $r -lt $Rounds; $r++) {
        for ($i=0; $i -lt 4; $i++) { [pscustomobject]@{round=$r+1; condition=$conditions[($i+$r)%4]} }
    }
}

function Get-CpuExperimentBlockers {
    param([int[]]$AllowedPids=@(), [object[]]$Rows, [switch]$Injected)
    if (-not $Injected) { $Rows = @(Get-CimInstance Win32_Process -ErrorAction Stop) }
    foreach ($p in $Rows) {
        if ($AllowedPids -contains [int]$p.ProcessId) { continue }
        $name=[string]$p.Name; $cmd=[string]$p.CommandLine
        if ($name -match '^(Godot.*|pingfighter|Lingpia.*|DiskHearts.*)\.exe$') {
            $category = if ($cmd -match '(?i)--headless|--editor|(?:^|\s)-e(?:\s|$)') { 'A' } else { 'B' }
            [pscustomobject]@{category=$category; pid=$p.ProcessId; reason='Godot process'; name=$name}
        } elseif ([string]$p.ExecutablePath -like 'F:\sk2kor*') {
            [pscustomobject]@{category='A'; pid=$p.ProcessId; reason='SK2 workspace process'; name=$name}
        } elseif ($name -match '^(powershell|pwsh|cmd|python|py)\.exe$' -and
            $cmd -match '(?i)(run_head_full_check|run_nightly_smoke|run_entry_loading_budget|run_stutter_|run_cpu32_equivalence)\.(ps1|py)') {
            [pscustomobject]@{category='A'; pid=$p.ProcessId; reason='measurement host'; name=$name}
        }
    }
}

function Start-CpuExperimentLoad {
    param([string]$Root, [uint64]$Mask, [ValidateRange(1,64)][int]$Threads=16, [int]$Seconds=1200)
    $ready=Join-Path $Root 'load_ready.json'; $stop=Join-Path $Root 'load_stop'
    if (Test-Path $ready) { throw 'Load evidence must be unique' }
    $psi=[Diagnostics.ProcessStartInfo]::new()
    $psi.FileName='powershell.exe'; $psi.UseShellExecute=$false; $psi.CreateNoWindow=$true
    $worker=Join-Path $PSScriptRoot 'measurement_cpu_load.ps1'
    $psi.Arguments='-NoProfile -ExecutionPolicy Bypass -File "{0}" -Mask "0x{1:X}" -Threads {2} -Seconds {3} -ReadyFile "{4}" -StopFile "{5}"' -f $worker,$Mask,$Threads,$Seconds,$ready,$stop
    $p=[Diagnostics.Process]::Start($psi)
    $handle=[pscustomobject]@{process=$p; stop=$stop; ready=$ready; mask=$Mask; threads=$Threads; seconds=$Seconds; owner=$PID; started_ticks=$p.StartTime.ToUniversalTime().Ticks}
    try {
        $deadline=[DateTime]::UtcNow.AddSeconds(20)
        while (-not (Test-Path $ready)) {
            if ($p.HasExited -or [DateTime]::UtcNow -gt $deadline) { throw 'Synthetic load failed to become ready' }
            Start-Sleep -Milliseconds 50
        }
        $record=[IO.File]::ReadAllText($ready) | ConvertFrom-Json
        if ($record.pid -ne $p.Id -or $record.mask -ne ('0x{0:X}' -f $Mask) -or $record.threads -ne $Threads -or $record.priority -ne 'Normal') { throw 'Synthetic load configuration mismatch' }
        return $handle
    } catch { Stop-CpuExperimentLoad $handle; throw }
}

function Stop-CpuExperimentLoad {
    param($Load)
    if (-not $Load) { return }
    $p=$Load.process
    if ($Load.owner -ne $PID -or $p.StartTime.ToUniversalTime().Ticks -ne $Load.started_ticks) { throw 'Foreign load cleanup refused' }
    [IO.File]::WriteAllText($Load.stop,'stop')
    if (-not $p.WaitForExit(5000)) { $p.Kill(); $p.WaitForExit() }
    $p.Dispose()
}

function ConvertTo-CpuExperimentNumber {
    param($Value)
    if ($null -eq $Value -or $Value -is [bool] -or $Value -is [string]) { return $null }
    try { $number=[double]$Value } catch { return $null }
    if ([double]::IsNaN($number) -or [double]::IsInfinity($number) -or $number -lt 0) { return $null }
    return $number
}

function Get-CpuExperimentAdmission {
    param($Row)
    # Experiment-only interpretation. Never replace entry-budget contention or
    # relax the shared measurement lane. The same-CCD leg is a raw counterproof.
    $scope='unobserved'; $cpu=$null
    if ($Row.requested_cpu_set -eq 'inherit') {
        $scope='global'
        $cpu=ConvertTo-CpuExperimentNumber $Row.other_cpu_cores
    } elseif ($Row.requested_cpu_set -match '^0x[0-9a-fA-F]+$') {
        $scope='inside_cpu_set'
        if ($Row.cpu_set.status -eq 'observed') { $cpu=ConvertTo-CpuExperimentNumber $Row.cpu_set.other_cpu_inside_cores }
    }
    $io=ConvertTo-CpuExperimentNumber $Row.other_io_mib_per_sec
    $contention='unknown'
    if ($null -ne $cpu -and $null -ne $io) {
        $contention=if($cpu -le 1.6 -and $io -le 10){'quiet'}else{'contended'}
    }
    $required=$Row.condition -ne 'same'
    $admitted=$Row.valid -eq $true -and (-not $required -or $contention -eq 'quiet')
    $reason=if($Row.valid -ne $true){'invalid_leg'}elseif(-not $required){'raw_counterproof'}elseif($contention -eq 'quiet'){'quiet'}else{$contention}
    return @{definition='experiment_cpu_set_v1'; scope=$scope; contention=$contention;
        other_cpu_cores=$cpu; other_io_mib_per_sec=$io; max_other_cpu_cores=1.6; max_other_io_mib_per_sec=10;
        quiet_required=$required; admitted=$admitted; reason=$reason}
}

function Get-CpuExperimentSummary {
    param([object[]]$Rows)
    $conditions=[ordered]@{}
    $admission=[ordered]@{}
    foreach ($name in @('quiet_A','quiet_AA','opposite','same')) {
        $cohort=@($Rows | Where-Object condition -eq $name)
        $accepted=@($cohort | Where-Object { (Get-CpuExperimentAdmission $_).admitted })
        $admission[$name]=@{total=$cohort.Count; admitted=$accepted.Count; rejected=$cohort.Count-$accepted.Count;
            reasons=@($cohort | ForEach-Object { (Get-CpuExperimentAdmission $_).reason } | Group-Object | ForEach-Object { @{reason=$_.Name; n=$_.Count} })}
        $metrics=[ordered]@{}
        foreach ($key in @('cpu_seconds','wall_seconds','frames','quiet_cpu_seconds','quiet_wall_seconds','read_mib')) {
            $v=@($accepted | ForEach-Object { ConvertTo-CpuExperimentNumber $_.$key } | Where-Object { $null -ne $_ } | Sort-Object)
            $median=$null
            if ($v.Count) { $j=[int][Math]::Floor($v.Count/2); $median=if($v.Count%2){$v[$j]}else{($v[$j-1]+$v[$j])/2} }
            $metrics[$key]=@{n=$v.Count; median=$median; min=$(if($v.Count){$v[0]}else{$null}); max=$(if($v.Count){$v[-1]}else{$null})}
        }
        $conditions[$name]=$metrics
    }
    $rules=[ordered]@{}
    foreach ($key in @('cpu_seconds','wall_seconds','frames')) {
        $a=$conditions.quiet_A[$key]; $aa=$conditions.quiet_AA[$key]; $b=$conditions.opposite[$key]; $c=$conditions.same[$key]
        $complete=$a.n -ge 5 -and $aa.n -ge 5 -and $b.n -ge 5 -and $c.n -ge 5
        foreach ($name in @('quiet_A','quiet_AA','opposite','same')) {
            if ($admission[$name].rejected -gt 0 -or $conditions[$name][$key].n -ne $admission[$name].total) { $complete=$false }
        }
        $rules[$key]=@{status='UNOBSERVED'; aa_min=$null; aa_max=$null; opposite_within_aa=$null; same_worse=$null}
        if ($complete) {
            $lo=[Math]::Min($a.min,$aa.min); $hi=[Math]::Max($a.max,$aa.max)
            $rules[$key]=@{status='OBSERVED'; aa_min=$lo; aa_max=$hi; opposite_within_aa=($b.min -ge $lo -and $b.max -le $hi); same_worse=($c.median -gt $hi)}
        }
    }
    return @{conditions=$conditions; admission=$admission; rules=$rules; adopted=$false;
        rule='raw CPU/wall/frames: opposite entire range within pooled A/AA range; same median greater than A/AA max; all >=5 admitted samples, no rejected or missing samples; null stays unknown';
        scope='Experiment only: explicit masks use inside-set quiet, inherit uses global quiet; same uses valid raw values; entry-budget global quiet and shared lane unchanged'}
}
