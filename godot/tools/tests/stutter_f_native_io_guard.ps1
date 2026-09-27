param([switch]$ReverseIgnoreErrors,[switch]$ReverseThreshold,[switch]$ReverseWarmRead,[switch]$AdmissionTiming)
$ErrorActionPreference='Stop'
$caller=[Diagnostics.Process]::GetCurrentProcess();$previous=$caller.PriorityClass
$checks=0
function Assert-NativeIo([bool]$Condition,[string]$Message){
    if(-not $Condition){throw ('N1_SEAL_FAILED: '+$Message)}
    $script:checks++
}
try{
    $caller.PriorityClass='BelowNormal'
    . (Join-Path $PSScriptRoot '../stutter_f_external_io_guard.ps1')
    if(-not ('StutterF.NativeIoSeal' -as [type])){
        $nativePath=Join-Path $PSScriptRoot '../stutter_f_native_io.cs'
        $hash=(Get-FileHash -LiteralPath $nativePath -Algorithm SHA256).Hash
        $fixture=@'
namespace StutterF {
    public static class NativeIoSeal {
        static IoRow[] InvalidHandle(CancellationToken token) {
            NativeIo.ReadCounters(IntPtr.Zero);
            throw new Exception("Invalid handle unexpectedly succeeded");
        }
        static IoRow[] Slow(CancellationToken token) {
            if(token.WaitHandle.WaitOne(5000)) token.ThrowIfCancellationRequested();
            return new IoRow[0];
        }
        public static IoRow[] Error(int budget) { return NativeIo.Run(InvalidHandle,budget); }
        public static IoRow[] Timeout(int budget) { return NativeIo.Run(Slow,budget); }
    }
}
'@
        $build="`nnamespace StutterF { public static class NativeIoBuild { public const string SourceHash = `"$hash`"; } }"
        Add-Type -TypeDefinition ([IO.File]::ReadAllText($nativePath)+$build+"`n"+$fixture)
    }
    Initialize-StutterFNativeIo
    $realCollector=(Get-Item Function:Get-StutterFNativeIoRows).ScriptBlock
    if($ReverseIgnoreErrors){
        function Test-StutterFExternalIoClear {param($Sample); return @($Sample.processes).Count -eq 0}
    }
    $before=New-Object StutterF.NativeIo+IoCounters
    $after=New-Object StutterF.NativeIo+IoCounters
    $before.ReadBytes=100;$before.WriteBytes=200
    $after.ReadBytes=33554531;$after.WriteBytes=200;$after.OtherBytes=999999999
    $row=[StutterF.NativeIo]::Difference('git-lfs',123,456,$before,$after,1.0)
    $low=Get-StutterFExternalIoSample -ProcessRows @($row)
    Assert-NativeIo ($row.IODataBytesPersec -eq 33554431) 'Read/write delta must exclude other IO bytes'
    Assert-NativeIo (Test-StutterFExternalIoClear $low) 'One byte below threshold must remain GREEN'
    $after.ReadBytes++
    $row=[StutterF.NativeIo]::Difference('git-lfs',123,456,$before,$after,1.0)
    $at=Get-StutterFExternalIoSample -ProcessRows @($row)
    if($ReverseThreshold){$at.processes=@($at.processes|Where-Object io_bytes_sec -ge 67108864)}
    Assert-NativeIo (-not (Test-StutterFExternalIoClear $at)) 'Exact 32MiB/s must be RED'
    Assert-NativeIo ($at.processes[0].io_bytes_sec -eq 33554432) 'RED must retain observed numeric rate'
    $row=[StutterF.NativeIo]::Difference('git',124,457,$before,$after,0.5)
    Assert-NativeIo ($row.IODataBytesPersec -eq 67108864) 'Rate must use measured elapsed time'
    $failed=$false
    try{$after.ReadBytes=99;[void][StutterF.NativeIo]::Difference('git',124,457,$before,$after,1.0)}catch{$failed=$true}
    Assert-NativeIo $failed 'Decreasing counters must fail, not become zero IO'
    $failed=$false
    try{[void][StutterF.NativeIo]::Difference('git',124,457,$before,$before,0.0)}catch{$failed=$true}
    Assert-NativeIo $failed 'Missing elapsed time must fail'

    function Get-StutterFNativeIoRows {param([int]$RemainingMilliseconds);[StutterF.NativeIoSeal]::Error($RemainingMilliseconds)}
    $errorSample=Get-StutterFExternalIoSample
    Assert-NativeIo ($errorSample.error -match 'GetProcessIoCounters failed') 'Native invalid-handle failure must reach sample.error'
    Write-Output ('N1_NATIVE_ERROR axis=GetProcessIoCounters invalid_handle=0 observed_error='+$errorSample.error)
    Assert-NativeIo (-not(Test-StutterFExternalIoClear $errorSample)) 'Native failure was admitted'

    # Exercise the actual consumer function and rejection statements without
    # launching Godot, acquiring a real lane, or copying their decision logic.
    $parseTokens=$null;$parseErrors=$null
    $probePath=Join-Path $PSScriptRoot '../run_stutter_f_probe.ps1'
    $probeAst=[Management.Automation.Language.Parser]::ParseFile($probePath,[ref]$parseTokens,[ref]$parseErrors)
    Assert-NativeIo ($parseErrors.Count -eq 0) 'Production probe must parse'
    $addFunction=$probeAst.Find({param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Add-FExternalIoSample'},$true)
    . ([scriptblock]::Create($addFunction.Extent.Text))
    $RequireQuiescentIo=$true
    $metadata=@{external_io_samples=@();external_io_contaminated=$false}
    Add-FExternalIoSample -Phase 'during_probe'
    Assert-NativeIo ($metadata.external_io_contaminated) 'Native error must contaminate a running leg'
    Assert-NativeIo ($metadata.external_io_samples[0].sample.error -match 'GetProcessIoCounters failed') 'Running leg must retain the actual native failure'
    $rejections=@($probeAst.FindAll({param($node)
        $node -is [Management.Automation.Language.IfStatementAst] -and
        $node.Extent.Text -match '^if\(\$metadata.external_io_contaminated -and -not \$ObserveIoContention\)\{throw '
    },$true))
    Assert-NativeIo ($rejections.Count -eq 3) 'Before/during/after IO rejection sites must all remain present'
    foreach($rejection in $rejections){
        $ObserveIoContention=$false
        $rejected=$false
        try{. ([scriptblock]::Create($rejection.Extent.Text))}catch{$rejected=$_.Exception.Message -match 'leg (blocked|invalid)'}
        Assert-NativeIo $rejected 'Production rejection must block/discard the leg after telemetry failure'
        $ObserveIoContention=$true
        . ([scriptblock]::Create($rejection.Extent.Text))
        Assert-NativeIo $metadata.external_io_contaminated 'Observation mode must retain contamination without rejecting the leg'
    }

    function Get-StutterFNativeIoRows {param([int]$RemainingMilliseconds);[StutterF.NativeIoSeal]::Timeout($RemainingMilliseconds)}
    $timeout=Get-StutterFExternalIoSample
    Write-Output ('N1_NATIVE_TIMEOUT query_msec='+$timeout.query_msec+' error='+$timeout.error)
    Assert-NativeIo ($timeout.error -match '3000ms' -and $timeout.query_msec -ge 2900 -and $timeout.query_msec -lt 4000) 'Blocked collector must retain the 3-second deadline'
    Assert-NativeIo (-not(Test-StutterFExternalIoClear $timeout)) 'Timed-out query was admitted'
    Set-Item Function:Get-StutterFNativeIoRows $realCollector
    Start-Sleep -Milliseconds 100
    $normal=Get-StutterFExternalIoSample
    Assert-NativeIo ([string]::IsNullOrEmpty($normal.error)) 'Real native query must recover after fault/timeout'
    Assert-NativeIo ($normal.backend -eq 'native_process_io' -and $normal.query_msec -lt 3000) 'Recovery must use the real native backend within budget'
    $actualBusy=@($normal.observed_processes | Where-Object io_bytes_sec -ge 33554432).Count -gt 0
    Assert-NativeIo ((Test-StutterFExternalIoClear $normal) -eq (-not $actualBusy)) 'Real numeric sample must determine GREEN or RED'
    Write-Output ('N1_NATIVE_NORMAL query_msec='+$normal.query_msec+' observed_processes='+@($normal.observed_processes).Count+' gate_clear='+(Test-StutterFExternalIoClear $normal))
    $script:n1WarmHashReads=0
    function Get-FileHash {
        param($LiteralPath,$Algorithm)
        $script:n1WarmHashReads++
        throw 'N1 forced source-file read failure'
    }
    if($ReverseWarmRead){$script:stutterFNativeIoInitialized=$false}
    $warm=Get-StutterFExternalIoSample
    Write-Output ('N1_WARM_IO hash_reads='+$script:n1WarmHashReads+' initialization_msec='+$warm.initialization_msec+' native_msec='+$warm.native_msec+' error='+$warm.error)
    Assert-NativeIo ($script:n1WarmHashReads -eq 0 -and [string]::IsNullOrEmpty($warm.error)) 'Warm query must not reopen its source file'
    Remove-Item Function:Get-FileHash
    if($AdmissionTiming){
        $stagePath=Join-Path $PSScriptRoot '../run_stutter_m1_stage.ps1'
        $stageAst=[Management.Automation.Language.Parser]::ParseFile($stagePath,[ref]$parseTokens,[ref]$parseErrors)
        $quietFunction=$stageAst.Find({param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq 'Wait-M1QuietIo'},$true)
        . ([scriptblock]::Create($quietFunction.Extent.Text))
        $root=Join-Path ([IO.Path]::GetTempPath()) ('n1_admission_'+$PID+'_'+[Guid]::NewGuid().ToString('N'))
        New-Item -ItemType Directory -Path $root | Out-Null
        $flag=Join-Path $root 'fixture_owned.flag'
        $owner=@{token=[Guid]::NewGuid().ToString('N')};$Tag='N1';$Stage=1
        [IO.File]::WriteAllText($flag,$owner.token)
        $script:n1AdmissionCalls=0
        $script:n1AdmissionLastFailure=$null
        # A real invalid-handle result interrupts the second leg. Other samples
        # are numeric quiet fixtures; the production 30-second clock is real.
        function Get-StutterFExternalIoSample {
            $script:n1AdmissionCalls++
            if($script:n1AdmissionCalls -eq 6){
                $script:n1AdmissionLastFailure=[DateTime]::UtcNow
                return $errorSample
            }
            return $low
        }
        $timing=[Diagnostics.Stopwatch]::StartNew()
        Wait-M1QuietIo -LegName 'first' | Write-Output
        $firstSeconds=$timing.Elapsed.TotalSeconds
        Assert-NativeIo ($firstSeconds -ge 30) 'First leg must wait at least 30 continuous seconds'
        $timing.Restart()
        Wait-M1QuietIo -LegName 'second' | Write-Output
        $secondSeconds=$timing.Elapsed.TotalSeconds
        $afterFailure=([DateTime]::UtcNow-$script:n1AdmissionLastFailure).TotalSeconds
        Assert-NativeIo ($secondSeconds -ge 50 -and $afterFailure -ge 40) 'Second leg must start a new quiet window and reset it on native failure'
        Write-Output ('N1_ADMISSION_TIMING first_seconds='+$firstSeconds+' second_seconds='+$secondSeconds+' after_native_error_seconds='+$afterFailure+' raw='+$root)
    }
    Write-Output ('stutter_f_native_io_guard: ok checks='+$checks)
}finally{$caller.PriorityClass=$previous}
