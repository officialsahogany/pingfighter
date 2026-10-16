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

function Get-CpuExperimentSummary {
    param([object[]]$Rows)
    $conditions=[ordered]@{}
    foreach ($name in @('quiet_A','quiet_AA','opposite','same')) {
        $metrics=[ordered]@{}
        foreach ($key in @('cpu_seconds','wall_seconds','frames','quiet_cpu_seconds','quiet_wall_seconds','read_mib')) {
            $v=@($Rows | Where-Object { $_.condition -eq $name -and $_.valid -and $null -ne $_.$key } | ForEach-Object { [double]$_.$key } | Sort-Object)
            $median=$null
            if ($v.Count) { $j=[int][Math]::Floor($v.Count/2); $median=if($v.Count%2){$v[$j]}else{($v[$j-1]+$v[$j])/2} }
            $metrics[$key]=@{n=$v.Count; median=$median; min=$(if($v.Count){$v[0]}else{$null}); max=$(if($v.Count){$v[-1]}else{$null})}
        }
        $conditions[$name]=$metrics
    }
    $rules=[ordered]@{}
    foreach ($key in @('quiet_cpu_seconds','quiet_wall_seconds','frames')) {
        $a=$conditions.quiet_A[$key]; $aa=$conditions.quiet_AA[$key]; $b=$conditions.opposite[$key]; $c=$conditions.same[$key]
        $complete=$a.n -ge 5 -and $aa.n -ge 5 -and $b.n -ge 5 -and $c.n -ge 5
        $rules[$key]=@{status='UNOBSERVED'; aa_min=$null; aa_max=$null; opposite_within_aa=$null; same_worse=$null}
        if ($complete) {
            $lo=[Math]::Min($a.min,$aa.min); $hi=[Math]::Max($a.max,$aa.max)
            $rules[$key]=@{status='OBSERVED'; aa_min=$lo; aa_max=$hi; opposite_within_aa=($b.min -ge $lo -and $b.max -le $hi); same_worse=($c.median -gt $hi)}
        }
    }
    return @{conditions=$conditions; rules=$rules; adopted=$false;
        rule='opposite entire range within pooled A/AA range; same median greater than A/AA max; all >=5 valid samples; null stays unknown';
        scope='Current settings pilot only; no BIOS/Lasso/power changes; global quiet gate unchanged'}
}
