param(
    [string]$GodotExe = '',
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path,
    [ValidateSet('760x750','2020x1246')][string]$Resolution = '760x750',
    [switch]$LiveProbe,
    [switch]$SingleWindowRev1 = $true,
    [switch]$SkipPerf
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$context = $null
$engineProcess = $null
$verifiedEngine = $null
$caller = [Diagnostics.Process]::GetCurrentProcess()
$priority = $caller.PriorityClass
$names = @('APPDATA','EMBER_PANEL_QA_OUTPUT','EMBER_PANEL_SKIP_PERF','EMBER_SINGLE_WINDOW_REV1_QA','STUTTER_F_PROBE_OUTPUT','TOWER_ASCENT_EMBER_RULES','PINGFIGHTER_BATTLE_PERF_LOG','PINGFIGHTER_BATTLE_PERF_DETAIL')
$previous = @{}
foreach ($name in $names) { $previous[$name] = [Environment]::GetEnvironmentVariable($name, 'Process') }
try {
    $context = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'Ember panel Vulkan QA' -AllowDuringPlay
    $caller.PriorityClass = 'BelowNormal'
    $caller.Refresh()
    if ($caller.PriorityClass -ne 'BelowNormal') { throw 'BelowNormal required' }
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $token = 'stutter_f_probe_ember_panel_{0}_{1}' -f $PID, [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff')
    $outputDir = Join-Path $ProjectPath ('.godot/ember_batch6_rev2/' + $token)
    New-Item -ItemType Directory -Force -Path $outputDir | Out-Null
    $env:APPDATA = Join-Path $outputDir 'userdata'
    New-Item -ItemType Directory -Force -Path $env:APPDATA | Out-Null
    $env:EMBER_PANEL_QA_OUTPUT = $outputDir
    $env:EMBER_PANEL_SKIP_PERF = if ($SkipPerf) { '1' } else { '0' }
    $env:EMBER_SINGLE_WINDOW_REV1_QA = if ($SingleWindowRev1) { '1' } else { '0' }
    $env:STUTTER_F_PROBE_OUTPUT = $outputDir
    $env:TOWER_ASCENT_EMBER_RULES = '1'
    $env:PINGFIGHTER_BATTLE_PERF_LOG = '1'
    $env:PINGFIGHTER_BATTLE_PERF_DETAIL = '1'
    $script = 'res://tools/ember_scoreboard_flame_panel_visual_qa.gd'
    $marker = 'ember_scoreboard_flame_panel_visual_qa: ok'
    if ($LiveProbe) {
        $script = 'res://tools/ember_scoreboard_flame_panel_live_probe.gd'
        $marker = 'EMBER_PANEL_LIVE_PROBE_OK'
    }
    Get-CimInstance Win32_Process -Filter "Name LIKE 'Godot%'" | Select-Object ProcessId,Name,CommandLine | ConvertTo-Json -Depth 3 | Set-Content -Encoding UTF8 (Join-Path $outputDir 'processes_before.json')
    Assert-MeasurementLaneFree -OperationName 'Ember panel Vulkan launch'
    $log = Join-Path $outputDir ('godot_{0}.log' -f $token)
    $stdout = Join-Path $outputDir 'stdout.txt'
    $stderr = Join-Path $outputDir 'stderr.txt'
    $arguments = @('--path',('"' + $ProjectPath + '"'),'--windowed','--resolution',$Resolution,
        '--rendering-method','mobile','--rendering-driver','vulkan','--log-file',('"' + $log + '"'),
        '-s',$script,'--','--mode=steady','--stage=1','--seconds=1','--native-window-size')
    $startInfo = [Diagnostics.ProcessStartInfo]::new()
    $startInfo.FileName = $godot
    $startInfo.Arguments = $arguments -join ' '
    $startInfo.UseShellExecute = $false
    $startInfo.CreateNoWindow = $true
    $startInfo.RedirectStandardOutput = $true
    $startInfo.RedirectStandardError = $true
    $engineProcess = [Diagnostics.Process]::new()
    $engineProcess.StartInfo = $startInfo
    if (-not $engineProcess.Start()) { throw 'QA console launch failed' }
    $stdoutTask = $engineProcess.StandardOutput.ReadToEndAsync()
    $stderrTask = $engineProcess.StandardError.ReadToEndAsync()
    $engineDeadline = [DateTime]::UtcNow.AddSeconds(180)
    while (-not $engineProcess.HasExited) {
        if ([DateTime]::UtcNow -gt $engineDeadline) {
            throw 'Owned QA exceeded 180 seconds; its verified window will be closed'
        }
        $pidFile = Join-Path $outputDir 'engine_pid.txt'
        if ($null -eq $verifiedEngine -and ($LiveProbe -or (Test-Path -LiteralPath $pidFile))) {
            if ($LiveProbe) {
                $owned = Get-CimInstance Win32_Process -Filter "ParentProcessId=$($engineProcess.Id)" | Where-Object { $_.Name -like 'Godot*' -and $_.CommandLine.Contains($log) } | Select-Object -First 1
                if ($null -eq $owned) { Start-Sleep -Milliseconds 100; continue }
                $engineId = [int]$owned.ProcessId
            } else {
                $engineId = [int]([IO.File]::ReadAllText($pidFile).Trim())
                $owned = Get-CimInstance Win32_Process -Filter "ProcessId=$engineId"
                if ($null -eq $owned -or $owned.ParentProcessId -ne $engineProcess.Id -or -not $owned.CommandLine.Contains($log)) { throw 'QA engine PID ownership mismatch' }
            }
            $verifiedEngine = Get-Process -Id $engineId
            $verifiedEngine.PriorityClass = 'BelowNormal'
            $verifiedEngine.Refresh()
            if ($verifiedEngine.PriorityClass -ne 'BelowNormal') { throw 'QA engine BelowNormal failed' }
            [IO.File]::WriteAllText((Join-Path $outputDir 'priority_ready.txt'), [string]$engineId)
            [ordered]@{engine_pid=$engineId;console_pid=$engineProcess.Id;engine_priority=[string]$verifiedEngine.PriorityClass;verified_utc=[DateTime]::UtcNow.ToString('o')} | ConvertTo-Json | Set-Content -Encoding UTF8 (Join-Path $outputDir 'priority_receipt.json')
        }
        Start-Sleep -Milliseconds 100
        $engineProcess.Refresh()
    }
    $engineProcess.WaitForExit()
    $engineExit = $engineProcess.ExitCode
    [IO.File]::WriteAllText($stdout, $stdoutTask.GetAwaiter().GetResult())
    [IO.File]::WriteAllText($stderr, $stderrTask.GetAwaiter().GetResult())
    $engineOutput = @([IO.File]::ReadAllLines($stdout)) + @([IO.File]::ReadAllLines($stderr))
    if ($null -eq $verifiedEngine) { throw 'QA engine priority was not verified' }
    $engineOutput | ForEach-Object { Write-Host $_ }
    $errors = @($engineOutput | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    if ($engineExit -ne 0 -or $errors.Count -gt 0 -or -not (($engineOutput | Out-String).Contains($marker))) {
        throw "Ember panel QA failed engine_exit=$engineExit errors=$($errors.Count) output=$outputDir"
    }
    Write-Host "EMBER_PANEL_QA_PASS engine_exit=$engineExit priority=BelowNormal output=$outputDir"
}
finally {
    if ($null -ne $verifiedEngine) {
        if (-not $verifiedEngine.HasExited) { $null = $verifiedEngine.CloseMainWindow() }
        $verifiedEngine.Dispose()
    }
    if ($null -ne $engineProcess) { $engineProcess.Dispose() }
    foreach ($name in $names) { [Environment]::SetEnvironmentVariable($name, $previous[$name], 'Process') }
    Restore-GodotValidationPriority -Context $context
    $caller.PriorityClass = $priority
    $caller.Dispose()
}
