param(
    [Parameter(Mandatory=$true)][string]$OutputRoot,
    [ValidateSet('metadata','native','facade_error','managed','cursor_drop','event_drop','controller_drop','scene_teardown','init_quit')][string]$Case='metadata',
    [switch]$Reverse,
    [switch]$Vulkan,
    [string]$GodotExe=''
)
$ErrorActionPreference='Stop'
$project=(Resolve-Path (Join-Path $PSScriptRoot '..')).Path
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$priority=$null
$child=$null
try {
    $priority=Assert-NoInteractiveGodotGame -ProjectPath $project -OperationName 'L1 loading quit seal' -AllowDuringPlay
    Assert-MeasurementLaneFree -OperationName 'L1 loading quit launch'
    if(Test-Path -LiteralPath $OutputRoot){throw 'Preserve existing probe output'}
    $null=New-Item -ItemType Directory -Path $OutputRoot
    $OutputRoot=(Resolve-Path -LiteralPath $OutputRoot).Path
    $log=Join-Path $OutputRoot ('godot_'+$PID+'_'+[DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff')+'.log')
    $psi=[Diagnostics.ProcessStartInfo]::new()
    $psi.FileName=Resolve-GodotConsolePath -GodotExe $GodotExe
    $psi.UseShellExecute=$false
    $psi.CreateNoWindow=$true
    $psi.RedirectStandardOutput=$true
    $psi.RedirectStandardError=$true
    $psi.Arguments='--headless --path "'+$project+'" --log-file "'+$log+'" --script res://tools/l1_loading_quit_probe.gd'
    if($Vulkan){$psi.Arguments=$psi.Arguments.Replace('--headless','--rendering-method forward_plus --rendering-driver vulkan --resolution 760x750')}
    $psi.EnvironmentVariables['L1_QUIT_CASE']=$Case
    $psi.EnvironmentVariables['L1_DISABLE_LOADING_TASK_CLEANUP']=$(if($Reverse){'1'}else{'0'})
    $psi.EnvironmentVariables['APPDATA']=Join-Path $OutputRoot 'appdata'
    $child=[Diagnostics.Process]::new()
    $child.StartInfo=$psi
    $null=$child.Start()
    $child.PriorityClass='BelowNormal'
    if($child.PriorityClass -ne 'BelowNormal'){throw 'Child priority not BelowNormal'}
    $stdout=$child.StandardOutput.ReadToEndAsync()
    $stderr=$child.StandardError.ReadToEndAsync()
    $deadline=[DateTime]::UtcNow.AddSeconds(20)
    $quitWall=$null
    $timedOut=$false
    while(-not $child.HasExited){
        if(Test-Path -LiteralPath $log){
            $stream=[IO.File]::Open($log,[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::ReadWrite)
            $reader=[IO.StreamReader]::new($stream)
            try {$content=$reader.ReadToEnd()} finally {$reader.Dispose()}
            if($content -match '\[L1-Quit\] wall=([0-9.]+)'){$quitWall=[double]::Parse($Matches[1],[Globalization.CultureInfo]::InvariantCulture)}
        }
        $wall=([DateTime]::UtcNow-[DateTime]::SpecifyKind([DateTime]'1970-01-01',[DateTimeKind]::Utc)).TotalSeconds
        if([DateTime]::UtcNow -ge $deadline -or ($null -ne $quitWall -and $wall-$quitWall -gt 4)){
            $timedOut=$true
            $child.Kill()
            break
        }
        Start-Sleep -Milliseconds 10
        $child.Refresh()
    }
    $child.WaitForExit()
    $ended=([DateTime]::UtcNow-[DateTime]::SpecifyKind([DateTime]'1970-01-01',[DateTimeKind]::Utc)).TotalSeconds
    $out=$stdout.Result
    $err=$stderr.Result
    [IO.File]::WriteAllText((Join-Path $OutputRoot 'stdout.txt'),$out)
    [IO.File]::WriteAllText((Join-Path $OutputRoot 'stderr.txt'),$err)
    $all=$out+"`n"+$err
    if($all -match '\[L1-Quit\] wall=([0-9.]+)'){$quitWall=[double]::Parse($Matches[1],[Globalization.CultureInfo]::InvariantCulture)}
    $expectedError=$Case -eq 'facade_error' -and $all.Contains('L1_EXPECTED_FACADE_ERROR')
    $serious=@($all -split '\r?\n' | Where-Object {
        (Test-GodotSeriousErrorLine -Line $_) -and -not ($expectedError -and $_ -match "Nonexistent function 'l1_missing_facade_method'")
    })
    $quitMs=$(if($null -ne $quitWall){1000*($ended-$quitWall)}else{$null})
    $threadWarning=$all -match 'Please call wait_to_finish|still loading .*keeping it off the main thread'
    $drained=$all -match '(?m)^L1_QUIT_DRAIN pool=0 native=\s*$'
    $lifecycleOk=$all -notmatch 'L1_LIFECYCLE_REMAINING=[1-9]|L1_LATE_ADMISSION=[1-9]'
    $inflight=$all -match 'L1_QUIT_INFLIGHT pool=[1-9]'
    $expectedErrorSeen=$Case -ne 'facade_error' -or $all -match "Nonexistent function 'l1_missing_facade_method'"
    $green=-not $timedOut -and $child.ExitCode -eq 0 -and $null -ne $quitMs -and $quitMs -le 2000 -and $serious.Count -eq 0 -and -not $threadWarning -and $drained -and $lifecycleOk -and $inflight -and $expectedErrorSeen
    $receipt=[ordered]@{case=$Case;reverse=[bool]$Reverse;vulkan=[bool]$Vulkan;pid=$child.Id;exit=$child.ExitCode;timeout=$timedOut;quit_ms=$quitMs;thread_warning=[bool]$threadWarning;drained=$drained;lifecycle_ok=$lifecycleOk;inflight=$inflight;serious_errors=$serious;expected_facade_error=$expectedError;green=$green;log=$log}
    [IO.File]::WriteAllText((Join-Path $OutputRoot 'receipt.json'),($receipt | ConvertTo-Json -Depth 5))
    Write-Output ($receipt | ConvertTo-Json -Compress -Depth 4)
    if(-not $green){throw 'L1_LOADING_QUIT RED'}
    Write-Output 'L1_LOADING_QUIT GREEN'
}
finally {
    if($null -ne $child -and -not $child.HasExited){$child.Kill();$child.WaitForExit()}
    if($null -ne $priority){Restore-GodotValidationPriority -Context $priority}
}
