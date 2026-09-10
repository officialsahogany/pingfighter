param(
    [Parameter(Mandatory=$true)][ValidateSet('acquire','release','status')][string]$Action,
    [Parameter(Mandatory=$true)][string]$EvidenceRoot,
    [Parameter(Mandatory=$true)][string]$Tag,
    [string]$NightlyGateScript='D:\tmp\stutter_audit_0902\f_rev4_b13911a97_20260906\nightly_measurement_gate.ps1',
    [ValidateRange(0,86400)][int]$WaitSeconds=0,
    [ValidateRange(60,14400)][int]$ReservationSeconds=3300,
    [ValidateSet(0,600)][int]$YieldCooldownSeconds=600
)
$ErrorActionPreference='Stop'
if($Tag -notmatch '^[A-Za-z0-9_]+$'){throw 'Invalid tag'}
$root=[IO.Path]::GetFullPath($EvidenceRoot)
[void][IO.Directory]::CreateDirectory($root)
$flag='D:\tmp\stutter_audit_0902\LANE_BUSY.flag'
$ownerPath=Join-Path $root 'lane_owner.json'
$cooldownPath=Join-Path $root 'lane_reacquire_after.json'
$caller=[Diagnostics.Process]::GetCurrentProcess()
$previousPriority=$caller.PriorityClass
$acquired=$false
$token=$null
function Get-S57Processes {
    @(Get-CimInstance Win32_Process -Filter "Name LIKE 'Godot%' OR Name LIKE 'DiskHearts%' OR Name LIKE 'Lingpia%' OR Name LIKE 'PingFighter%'" |
        Select-Object ProcessId,ParentProcessId,CreationDate,CommandLine)
}
try {
    $caller.PriorityClass='BelowNormal'
    if($caller.PriorityClass -ne 'BelowNormal'){throw 'Caller priority verification failed'}
    if($Action -eq 'status'){
        $processes=@(Get-S57Processes)
        [pscustomobject]@{checked_kst=(Get-Date -Format o);flag_exists=(Test-Path -LiteralPath $flag);processes=$processes} | ConvertTo-Json -Depth 5
        exit 0
    }
    if($Action -eq 'release'){
        $owner=Get-Content -LiteralPath $ownerPath -Raw -Encoding UTF8 | ConvertFrom-Json
        if($owner.tag -ne $Tag){throw 'Tag does not own this window'}
        if(-not (Test-Path -LiteralPath $flag)){throw 'Owned flag disappeared before release'}
        if(([IO.File]::ReadAllText($flag)).Trim() -ne $owner.token){throw 'Foreign token; refusing release'}
        $releaseCooldownSeconds=600
        if($null -ne $owner.PSObject.Properties['yield_cooldown_seconds']){
            $releaseCooldownSeconds=[int]$owner.yield_cooldown_seconds
            if($releaseCooldownSeconds -notin @(0,600)){throw 'Invalid owned yield cooldown'}
        }
        $processes=@(Get-S57Processes)
        $now=[DateTimeOffset]::Now
        Remove-Item -LiteralPath $flag
        $receipt=[ordered]@{tag=$Tag;ended_kst=$now.ToString('o');earliest_reacquire_kst=$now.AddSeconds($releaseCooldownSeconds).ToString('o');yield_cooldown_seconds=$releaseCooldownSeconds;processes=$processes;godot_count=$processes.Count;flag_deleted=(-not(Test-Path -LiteralPath $flag))}
        $receipt | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $cooldownPath -Encoding UTF8
        $receipt | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $root ($Tag+'_window_end.json')) -Encoding UTF8
        $env:PINGFIGHTER_MEASUREMENT_LANE_TOKEN=$null
        Write-Output ('S57_WINDOW_END tag='+$Tag+' next='+$receipt.earliest_reacquire_kst+' godot='+$processes.Count+' flag_deleted='+$receipt.flag_deleted)
        exit 0
    }
    . $NightlyGateScript
    $deadline=[DateTimeOffset]::Now.AddSeconds($WaitSeconds)
    $quietSince=$null
    $lastLog=[DateTimeOffset]::MinValue
    while($true){
        $now=[DateTimeOffset]::Now
        $processes=@(Get-S57Processes)
        $nightly=Get-F4NightlyMeasurementGate
        $busy=Test-Path -LiteralPath $flag
        $cooldown=0.0
        if(Test-Path -LiteralPath $cooldownPath){
            $prior=Get-Content -LiteralPath $cooldownPath -Raw -Encoding UTF8 | ConvertFrom-Json
            $cooldown=([DateTimeOffset]::Parse($prior.earliest_reacquire_kst)-$now).TotalSeconds
        }
        # User-authorized dedicated time removes only the courtesy yield interval.
        # Token ownership, nightly exclusion, zero Godot and 30-second quiet remain.
        $priorCooldownWaived=$YieldCooldownSeconds -eq 0 -and $cooldown -gt 0
        if($YieldCooldownSeconds -eq 0){$cooldown=0.0}
        $nextThree=$now.LocalDateTime.Date.AddHours(3)
        if($nextThree -le $now.LocalDateTime){$nextThree=$nextThree.AddDays(1)}
        $enoughBeforeThree=($nextThree-$now.LocalDateTime).TotalSeconds -gt $ReservationSeconds
        $available=$processes.Count -eq 0 -and -not $busy -and $nightly.allowed -and $cooldown -le 0 -and $enoughBeforeThree
        if($available){if($null -eq $quietSince){$quietSince=$now}}else{$quietSince=$null}
        $quietSeconds=if($null -ne $quietSince){($now-$quietSince).TotalSeconds}else{0}
        if(($now-$lastLog).TotalSeconds -ge 30){
            $row=[ordered]@{tag=$Tag;checked_kst=$now.ToString('o');processes=$processes;godot_count=$processes.Count;flag_present=$busy;nightly=$nightly;cooldown_seconds=[Math]::Max(0,$cooldown);yield_cooldown_seconds=$YieldCooldownSeconds;prior_cooldown_waived=$priorCooldownWaived;quiet_seconds=$quietSeconds;fits_before_0300=$enoughBeforeThree}
            $row | ConvertTo-Json -Compress -Depth 6 | Add-Content -LiteralPath (Join-Path $root ($Tag+'_admission_wait.jsonl')) -Encoding UTF8
            Write-Output ('S57_WAIT tag='+$Tag+' kst='+$now.ToString('o')+' godot='+$processes.Count+' flag='+$busy+' nightly='+$nightly.allowed+' quiet='+[int]$quietSeconds+' cooldown='+[int][Math]::Max(0,$cooldown))
            $lastLog=$now
        }
        if($available -and $quietSeconds -ge 30){
            $token=[Guid]::NewGuid().ToString('N')
            try {$stream=[IO.File]::Open($flag,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)}
            catch [IO.IOException] {$quietSince=$null;continue}
            try {$bytes=[Text.Encoding]::UTF8.GetBytes($token);$stream.Write($bytes,0,$bytes.Length)} finally {$stream.Dispose()}
            $acquired=$true
            $env:PINGFIGHTER_MEASUREMENT_LANE_TOKEN=$token
            $after=@(Get-S57Processes)
            if($after.Count){throw 'Companion appeared during token acquisition'}
            $owner=[ordered]@{tag=$Tag;token=$token;started_kst=$now.ToString('o');owner_pid=$PID;reservation_seconds=$ReservationSeconds;yield_cooldown_seconds=$YieldCooldownSeconds}
            $owner | ConvertTo-Json | Set-Content -LiteralPath $ownerPath -Encoding UTF8
            $receipt=[ordered]@{tag=$Tag;started_kst=$now.ToString('o');owner_pid=$PID;godot_count=0;quiet_seconds=$quietSeconds;nightly=$nightly;reservation_seconds=$ReservationSeconds;yield_cooldown_seconds=$YieldCooldownSeconds;prior_cooldown_waived=$priorCooldownWaived}
            $receipt | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $root ($Tag+'_window_start.json')) -Encoding UTF8
            Write-Output ('S57_WINDOW_BEGIN tag='+$Tag+' kst='+$now.ToString('o')+' companion=0 token_saved=true')
            break
        }
        if($now -ge $deadline){Write-Output ('S57_ADMISSION_BLOCKED tag='+$Tag+' measurement_started=false');exit 3}
        Start-Sleep -Seconds 5
    }
} catch {
    if($acquired -and (Test-Path -LiteralPath $flag) -and ([IO.File]::ReadAllText($flag)).Trim() -eq $token){
        Remove-Item -LiteralPath $flag
        $now=[DateTimeOffset]::Now
        @{tag=$Tag;ended_kst=$now.ToString('o');earliest_reacquire_kst=$now.AddSeconds($YieldCooldownSeconds).ToString('o');yield_cooldown_seconds=$YieldCooldownSeconds;acquisition_failed=$true} | ConvertTo-Json | Set-Content -LiteralPath $cooldownPath -Encoding UTF8
    }
    throw
} finally {
    if($caller.PriorityClass -ne $previousPriority){$caller.PriorityClass=$previousPriority}
    if($caller.PriorityClass -ne $previousPriority){throw 'Caller priority restoration failed'}
}
