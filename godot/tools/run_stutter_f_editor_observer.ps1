param(
    [Parameter(Mandatory=$true)][string]$GodotExe,
    [Parameter(Mandatory=$true)][string]$CaseFile,
    [Parameter(Mandatory=$true)][string]$OutputDirectory,
    [string]$ProjectPath=(Resolve-Path (Join-Path $PSScriptRoot '..')).Path,
    [switch]$LifecycleOnly
)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$context=$null
$projectFile=Join-Path $ProjectPath 'project.godot'
$projectBefore=$null
$projectPrepared=$null
$names=@('APPDATA','STUTTER_F_EDITOR_CASE','STUTTER_F_EDITOR_OBSERVER_OUTPUT','PINGFIGHTER_BATTLE_PERF_LOG','PINGFIGHTER_BATTLE_PERF_SAMPLES','PINGFIGHTER_BATTLE_PERF_DETAIL','PINGFIGHTER_BATTLE_PERF_RING','PINGFIGHTER_LIVE_GATE_DISABLE')
$names+='STUTTER_F_EDITOR_LIFECYCLE_ONLY'
$previous=@{}
foreach ($name in $names) { $previous[$name]=[Environment]::GetEnvironmentVariable($name,'Process') }
try {
    $context=Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'F7 owned editor observation' -AllowDuringPlay
    if (@(Get-CimInstance Win32_Process -Filter "Name LIKE 'Godot%'").Count -ne 0) { throw 'F7 must start after all other Godot lanes return' }
    if (-not (Test-Path -LiteralPath $CaseFile -PathType Leaf)) { throw 'F7 case file missing' }
    if (Test-Path -LiteralPath $OutputDirectory) { throw 'F7 output directory must be unique' }
    New-Item -ItemType Directory -Path $OutputDirectory | Out-Null
    # override.cfg is a game override, not an editor setup. Only borrow a clean
    # project config, preserve its exact bytes, and refuse to overwrite edits
    # made by another session while this observer is running.
    if (Test-Path -LiteralPath (Join-Path $ProjectPath 'override.cfg')) { throw 'F7 requires no project override.cfg' }
    $repo=(Resolve-Path (Join-Path $ProjectPath '..')).Path
    $status=@(& git -C $repo -c ('safe.directory='+$repo.Replace('\','/')) status --porcelain -- godot/project.godot)
    if ($LASTEXITCODE -ne 0 -or $status.Count -ne 0) { throw 'F7 requires a clean project.godot' }
    $projectBefore=[IO.File]::ReadAllBytes($projectFile)
    $projectText=[Text.Encoding]::UTF8.GetString($projectBefore)
    $pluginLine='enabled=PackedStringArray("res://addons/force_external_window/plugin.cfg")'
    if (-not $projectText.Contains($pluginLine) -or $projectText -match '(?m)^\[editor\]\r?$' -or
        [regex]::Matches($projectText,'(?m)^run/main_scene="[^"]*"\r?$').Count -ne 1) { throw 'Unexpected F7 project config; no settings changed' }
    $eol=if ($projectText.Contains("`r`n")) { "`r`n" } else { "`n" }
    $gameLog=(Join-Path $OutputDirectory 'game.log').Replace('\','/')
    $runArguments='--script res://tools/stutter_f_battle_perf_probe.gd --log-file "'+$gameLog+'" --rendering-method mobile --rendering-driver vulkan'
    if ($LifecycleOnly) { $runArguments+=' -- --native-window-size' }
    $runArguments=$runArguments.Replace('\','\\').Replace('"','\"')
    $projectText=$projectText -replace '(?m)^run/main_scene="[^"]*"(?=\r?$)','run/main_scene="res://tools/stutter_f_editor_entry.tscn"'
    $projectText=$projectText.Replace($pluginLine,'enabled=PackedStringArray("res://addons/force_external_window/plugin.cfg", "res://tools/stutter_f_editor_observer/plugin.cfg")')
    $projectText=$projectText.Replace('[editor_plugins]','[editor]'+$eol+$eol+'run/main_run_args="'+$runArguments+'"'+$eol+$eol+'[editor_plugins]')
    $projectPrepared=[Text.UTF8Encoding]::new($false).GetBytes($projectText)
    [IO.File]::WriteAllBytes((Join-Path $OutputDirectory 'project.before.godot'),$projectBefore)
    [IO.File]::WriteAllBytes((Join-Path $OutputDirectory 'project.observer.godot'),$projectPrepared)
    [IO.File]::WriteAllBytes($projectFile,$projectPrepared)
    $env:APPDATA=Join-Path $OutputDirectory 'stutter_f_probe_editor_userdata'
    New-Item -ItemType Directory -Path $env:APPDATA | Out-Null
    $env:STUTTER_F_EDITOR_CASE=(Resolve-Path -LiteralPath $CaseFile).Path
    $env:STUTTER_F_EDITOR_OBSERVER_OUTPUT=Join-Path $OutputDirectory 'output_line_counts.jsonl'
    $env:STUTTER_F_EDITOR_LIFECYCLE_ONLY=[string][int]$LifecycleOnly.IsPresent
    $env:PINGFIGHTER_BATTLE_PERF_LOG='1'
    $env:PINGFIGHTER_BATTLE_PERF_SAMPLES='1'
    $env:PINGFIGHTER_BATTLE_PERF_DETAIL='0'
    $env:PINGFIGHTER_BATTLE_PERF_RING='0'
    $env:PINGFIGHTER_LIVE_GATE_DISABLE='1'
    $engine=Resolve-GodotConsolePath -GodotExe $GodotExe
    $arguments=@('--editor','--path',$ProjectPath,'--rendering-method','mobile','--rendering-driver','vulkan','--log-file',(Join-Path $OutputDirectory 'editor.log'))
    if (@($arguments | Where-Object { $_.Contains('"') }).Count -gt 0) { throw 'Embedded quote unsupported' }
    $start=New-Object Diagnostics.ProcessStartInfo
    $start.FileName=$engine
    $start.Arguments=($arguments | ForEach-Object { '"'+$_+'"' }) -join ' '
    $start.UseShellExecute=$false
    $start.CreateNoWindow=$true
    $start.RedirectStandardOutput=$true
    $start.RedirectStandardError=$true
    $editor=New-Object Diagnostics.Process
    $editor.StartInfo=$start
    [void]$editor.Start()
    $editor.PriorityClass='BelowNormal'
    if ($editor.PriorityClass -ne 'BelowNormal') { throw 'Editor BelowNormal verification failed' }
    $stdout=$editor.StandardOutput.ReadToEndAsync()
    $stderr=$editor.StandardError.ReadToEndAsync()
    $owned=@($editor.Id)
    $lastCpu=@{}
    $metadata=[ordered]@{schema=1;acceptance='editor_observer_only';started_utc=[DateTime]::UtcNow.ToString('o');launcher_pid=$editor.Id;wrapper_pid=$PID;logical_processors=[Environment]::ProcessorCount;process_samples=@();companions=@();priority_errors=@()}
    if ($LifecycleOnly) { $metadata.acceptance='editor_lifecycle_only' }
    Write-Output ('F7_EDITOR_STARTED launcher_pid='+$editor.Id+' output='+$OutputDirectory)
    $sampleCount=0
    while (-not $editor.HasExited) {
        Start-Sleep -Seconds 5
        $all=@(Get-CimInstance Win32_Process -Filter "Name LIKE 'Godot%'")
        for ($pass=0; $pass -lt 4; $pass++) {
            foreach ($identity in $all) { if ($identity.ParentProcessId -in $owned -and $identity.ProcessId -notin $owned) { $owned+=$identity.ProcessId } }
        }
        foreach ($identity in $all) {
            if ($identity.ProcessId -notin $owned) {
                $metadata.companions+=@{pid=$identity.ProcessId;utc=[DateTime]::UtcNow.ToString('o')}
                continue
            }
            try {
                $process=Get-Process -Id $identity.ProcessId -ErrorAction Stop
                if ($process.HasExited) { continue }
                $drift=[string]$process.PriorityClass
                if ($process.PriorityClass -ne 'BelowNormal') { $process.PriorityClass='BelowNormal' }
                if ($process.PriorityClass -ne 'BelowNormal') { throw 'F7 owned process BelowNormal verification failed' }
                $now=[DateTime]::UtcNow
                $cpu=$process.TotalProcessorTime.TotalSeconds
                $corePercent=$null
                if ($lastCpu.ContainsKey($identity.ProcessId)) {
                    $old=$lastCpu[$identity.ProcessId]
                    $corePercent=100.0*($cpu-$old.cpu)/($now-$old.time).TotalSeconds
                }
                $lastCpu[$identity.ProcessId]=@{cpu=$cpu;time=$now}
                $metadata.process_samples+=@{pid=$identity.ProcessId;parent=$identity.ParentProcessId;utc=$now.ToString('o');cpu_core_percent=$corePercent;cpu_machine_percent=if($null -eq $corePercent){$null}else{$corePercent/[Environment]::ProcessorCount};priority_before=$drift;priority_after=[string]$process.PriorityClass;is_editor=([string]$identity.CommandLine -match '(?:^|\s)"?--editor"?(?:\s|$)');command_line=$identity.CommandLine}
            } catch {
                # CIM may still list a just-exited child. A live process whose
                # priority cannot be verified invalidates the leg, but keep the
                # host/pipes alive until its normal shutdown and collect evidence.
                $priorityError=$_.Exception.Message
                $remaining=Get-Process -Id $identity.ProcessId -ErrorAction SilentlyContinue
                if ($null -ne $remaining -and -not $remaining.HasExited) {
                    $metadata.priority_errors+=@{pid=$identity.ProcessId;utc=[DateTime]::UtcNow.ToString('o');error=$priorityError}
                }
            }
        }
        $metadata | ConvertTo-Json -Depth 6 | Set-Content -Encoding UTF8 -LiteralPath (Join-Path $OutputDirectory 'observer.json')
        $sampleCount++
        if ($sampleCount % 6 -eq 0) { Write-Output ('F7_EDITOR_OBSERVING samples='+$sampleCount+' owned_pids='+($owned -join ',')) }
    }
    $stdout.Result | Set-Content -Encoding UTF8 -LiteralPath (Join-Path $OutputDirectory 'editor_stdout.log')
    $stderr.Result | Set-Content -Encoding UTF8 -LiteralPath (Join-Path $OutputDirectory 'editor_stderr.log')
    $metadata['engine_exit']=$editor.ExitCode
    $outputLines=($stdout.Result+"`n"+$stderr.Result) -split "`r?`n"
    $seriousErrors=@($outputLines | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    $gameLines=if (Test-Path -LiteralPath $gameLog) { @(Get-Content -LiteralPath $gameLog -Encoding UTF8) } else { @() }
    $gameSeriousErrors=@($gameLines | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    $gameCollected=(@($gameLines | Where-Object { $_ -match '^\[StutterF-CanonicalEnd\]' }).Count -gt 0 -and
        @($gameLines | Where-Object { $_ -match '^stutter_f_battle_perf_probe: ok' }).Count -gt 0)
    $metadata['serious_errors']=$seriousErrors.Count
    $metadata['game_serious_errors']=$gameSeriousErrors.Count
    $metadata['game_collected']=$gameCollected
    $normalLifecycleQuit=(@($outputLines | Where-Object { $_ -match '^F7_LIFECYCLE_NORMAL_QUIT ' }).Count -eq 1)
    $metadata['normal_lifecycle_quit']=$normalLifecycleQuit
    $metadata['finished_utc']=[DateTime]::UtcNow.ToString('o')
    $metadata | ConvertTo-Json -Depth 6 | Set-Content -Encoding UTF8 -LiteralPath (Join-Path $OutputDirectory 'observer.json')
    Write-Output ('F7_EDITOR_EXIT exit='+$editor.ExitCode+' acceptance='+$metadata.acceptance)
    if ($editor.ExitCode -ne 0 -or $seriousErrors.Count -gt 0 -or $gameSeriousErrors.Count -gt 0 -or
        -not $gameCollected -or @($metadata.companions).Count -gt 0 -or @($metadata.priority_errors).Count -gt 0 -or
        ($LifecycleOnly -and -not $normalLifecycleQuit)) {
        throw ('F7 editor diagnostic invalid: exit='+$editor.ExitCode+' serious='+$seriousErrors.Count+
            ' game_serious='+$gameSeriousErrors.Count+' game_collected='+$gameCollected+' companion_samples='+@($metadata.companions).Count)
    }
}
finally {
    foreach ($name in $names) { [Environment]::SetEnvironmentVariable($name,$previous[$name],'Process') }
    Restore-GodotValidationPriority -Context $context
    if ($null -ne $projectPrepared) {
        $current=[IO.File]::ReadAllBytes($projectFile)
        if ([Convert]::ToBase64String($current) -eq [Convert]::ToBase64String($projectPrepared)) {
            [IO.File]::WriteAllBytes($projectFile,$projectBefore)
            Write-Output 'F7_PROJECT_CONFIG_RESTORED exact_bytes=true'
        } else {
            Write-Warning 'F7 project.godot changed during observation; preserved for scoped reconciliation against project.before.godot'
        }
    }
}
