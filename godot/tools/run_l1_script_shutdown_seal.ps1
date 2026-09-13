param(
    [Parameter(Mandatory=$true)][string]$OutputRoot,
    [ValidatePattern('^res://(tests|tools)/[a-z0-9_]+\.gd$')]
    [string]$Script='res://tests/stage2_monkey_banana_event_smoke.gd',
    [ValidateSet('native','error','orphan','wm','root_close')][string]$ProbeMode='native',
    [int]$ExpectedExitCode=0,
    [switch]$Reverse,
    [switch]$MonkeyFacadeError,
    [string]$GodotExe=''
)
$ErrorActionPreference='Stop'
$project=(Resolve-Path (Join-Path $PSScriptRoot '..')).Path
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$priority=$null
$child=$null
$started=$false
function Stop-SealProcessTree {
    # The Windows console launcher can own a separate engine process. Kill only
    # this wrapper's still-running child and descendants, never a name match.
    if($started -and -not $child.HasExited){
        & (Join-Path $env:SystemRoot 'System32/taskkill.exe') /PID $child.Id /T /F *> $null
        $child.Refresh()
        if(-not $child.HasExited){$child.Kill()}
        $child.WaitForExit()
    }
}
try {
    $priority=Assert-NoInteractiveGodotGame -ProjectPath $project -OperationName 'L1 script SceneTree 5s seal' -AllowDuringPlay
    Assert-MeasurementLaneFree -OperationName 'L1 script SceneTree launch'
    if(Test-Path -LiteralPath $OutputRoot){throw 'Preserve existing output'}
    $null=New-Item -ItemType Directory -Path $OutputRoot
    $OutputRoot=(Resolve-Path -LiteralPath $OutputRoot).Path
    $log=Join-Path $OutputRoot ('godot_'+$PID+'_'+[DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff')+'.log')
    $psi=[Diagnostics.ProcessStartInfo]::new()
    $psi.FileName=Resolve-GodotConsolePath -GodotExe $GodotExe
    $psi.WorkingDirectory=$project
    $psi.UseShellExecute=$false
    $psi.CreateNoWindow=$true
    $psi.RedirectStandardOutput=$true
    $psi.RedirectStandardError=$true
    $psi.Arguments='--headless --path . --script '+$Script+' --log-file "'+$log+'"'
    $psi.EnvironmentVariables['L1_SCRIPT_SHUTDOWN_PROBE_MODE']=$ProbeMode
    $psi.EnvironmentVariables['L1_SCRIPT_SHUTDOWN_TRACE']='1'
    $psi.EnvironmentVariables['L1_MONKEY_FACADE_ERROR']=$(if($MonkeyFacadeError){'1'}else{'0'})
    $psi.EnvironmentVariables['L1_DISABLE_SCRIPT_INIT_FAIL_CLOSED']=$(if($Reverse -and $MonkeyFacadeError){'1'}else{'0'})
    $psi.EnvironmentVariables['L1_DISABLE_SCRIPT_SHUTDOWN']=$(if($Reverse){'1'}else{'0'})
    $psi.EnvironmentVariables['APPDATA']=Join-Path $OutputRoot 'appdata'
    $child=[Diagnostics.Process]::new()
    $child.StartInfo=$psi
    $clock=[Diagnostics.Stopwatch]::StartNew()
    $started=$child.Start()
    $child.PriorityClass='BelowNormal'
    if($child.PriorityClass -ne 'BelowNormal'){throw 'Child priority verification failed'}
    $stdout=$child.StandardOutput.ReadToEndAsync()
    $stderr=$child.StandardError.ReadToEndAsync()
    $timedOut=-not $child.WaitForExit([Math]::Max(1,5000-[int]$clock.ElapsedMilliseconds))
    if($timedOut){Stop-SealProcessTree}
    $clock.Stop()
    $out=$stdout.Result
    $err=$stderr.Result
    [IO.File]::WriteAllText((Join-Path $OutputRoot 'stdout.txt'),$out)
    [IO.File]::WriteAllText((Join-Path $OutputRoot 'stderr.txt'),$err)
    $all=$out+"`n"+$err
    $isProbe=$Script -eq 'res://tools/l1_script_shutdown_probe.gd'
    $requiresError=$MonkeyFacadeError -or ($isProbe -and $ProbeMode -eq 'error')
    $expectedError=$requiresError -and $all.Contains('L1_EXPECTED_PROPERTY_ERROR') -and $all -match "Invalid access to property or key 'tree_source_image'"
    $serious=@($all -split '\r?\n' | Where-Object {
        (Test-GodotSeriousErrorLine -Line $_) -and -not ($expectedError -and $_ -match "Invalid access to property or key 'tree_source_image'")
    })
    $shutdownWarning=$all -match 'Unreferenced static string|wait_to_finish|RID.*leaked|RIDs.*leaked|Threaded texture prewarm is still loading'
    $terminal=$all.Contains('L1_SCRIPT_FINALIZED pool=0 worker_retained=false') -and ($isProbe -or $MonkeyFacadeError -or $all.Contains('stage2_monkey_banana_event_smoke: ok'))
    $nativeStarted=$all.Contains('L1_SCRIPT_NATIVE_STARTED autoload_absent=true')
    $green=-not $timedOut -and $clock.Elapsed.TotalMilliseconds -le 5000 -and $child.ExitCode -eq $ExpectedExitCode -and $serious.Count -eq 0 -and -not $shutdownWarning -and $terminal -and (-not $requiresError -or $expectedError) -and (-not $isProbe -or $nativeStarted)
    $receipt=[ordered]@{script=$Script;probe_mode=$ProbeMode;reverse=[bool]$Reverse;monkey_facade_error=[bool]$MonkeyFacadeError;pid=$child.Id;engine_exit=$child.ExitCode;expected_exit=$ExpectedExitCode;elapsed_ms=$clock.Elapsed.TotalMilliseconds;timeout=$timedOut;terminal=$terminal;native_started=$nativeStarted;shutdown_warning=[bool]$shutdownWarning;expected_property_error=[bool]$expectedError;serious_errors=$serious;green=$green;arguments=$psi.Arguments;cwd=$project;log=$log}
    [IO.File]::WriteAllText((Join-Path $OutputRoot 'receipt.json'),($receipt | ConvertTo-Json -Depth 5))
    Write-Output ($receipt | ConvertTo-Json -Compress -Depth 4)
    if(-not $green){throw 'L1_SCRIPT_SHUTDOWN RED'}
    Write-Output 'L1_SCRIPT_SHUTDOWN GREEN'
}
finally {
    Stop-SealProcessTree
    if($null -ne $priority){Restore-GodotValidationPriority -Context $priority}
    if($null -ne $child){$child.Dispose()}
}
