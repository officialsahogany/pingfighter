param(
    [string]$GodotExe = '',
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path,
    [ValidateSet('760x750','2020x1246')][string]$Resolution = '760x750',
    [ValidateSet(3,8)][int]$Count = 3,
    [switch]$ReducedFx,
    [switch]$Perf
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
$names = @('APPDATA','EMBER_ROW_RESOLUTION','EMBER_ROW_COUNT','EMBER_ROW_LOD','EMBER_ROW_PERF','STUTTER_F_PROBE_OUTPUT','TOWER_ASCENT_EMBER_RULES','PINGFIGHTER_BATTLE_PERF_LOG','PINGFIGHTER_BATTLE_PERF_DETAIL')
$previous = @{}
foreach ($name in $names) { $previous[$name] = [Environment]::GetEnvironmentVariable($name, 'Process') }
try {
    $context = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'Ember victory row Vulkan QA' -AllowDuringPlay
    $caller.PriorityClass = 'BelowNormal'
    $caller.Refresh()
    if ($caller.PriorityClass -ne 'BelowNormal') { throw 'BelowNormal required' }
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $token = 'stutter_f_probe_ember_row_{0}_{1}' -f $PID, [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff')
    $outputDir = Join-Path $ProjectPath ('.godot/ember_batch7b/' + $token)
    New-Item -ItemType Directory -Force -Path $outputDir | Out-Null
    $env:APPDATA = Join-Path $outputDir 'userdata'
    New-Item -ItemType Directory -Force -Path $env:APPDATA | Out-Null
    $env:EMBER_ROW_RESOLUTION = $Resolution
    $env:EMBER_ROW_COUNT = [string]$Count
    $env:EMBER_ROW_LOD = if ($ReducedFx) { '1' } else { '0' }
    $env:EMBER_ROW_PERF = if ($Perf) { '1' } else { '0' }
    $env:STUTTER_F_PROBE_OUTPUT = $outputDir
    $env:TOWER_ASCENT_EMBER_RULES = '1'
    $env:PINGFIGHTER_BATTLE_PERF_LOG = '1'
    $env:PINGFIGHTER_BATTLE_PERF_DETAIL = '1'
    $script = 'res://tools/ember_victory_muhon_row_live_probe.gd'
    $marker = 'EMBER_VICTORY_ROW_LIVE_OK'
    Get-CimInstance Win32_Process -Filter "Name LIKE 'Godot%'" | Select-Object ProcessId,Name,CommandLine | ConvertTo-Json -Depth 3 | Set-Content -Encoding UTF8 (Join-Path $outputDir 'processes_before.json')
    Assert-MeasurementLaneFree -OperationName 'Ember victory row Vulkan launch'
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
        if ($null -eq $verifiedEngine) {
            $owned = Get-CimInstance Win32_Process -Filter "ParentProcessId=$($engineProcess.Id)" | Where-Object { $_.Name -like 'Godot*' -and $_.CommandLine.Contains($log) } | Select-Object -First 1
            if ($null -eq $owned) { Start-Sleep -Milliseconds 100; continue }
            $engineId = [int]$owned.ProcessId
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
    $engineOutput | Where-Object { $_ -match '^EMBER_ROW|^EMBER_VICTORY|^SCRIPT ERROR|^ERROR|^stutter_f_battle_perf_probe:|^Vulkan' } | ForEach-Object { Write-Host $_ }
    $errors = @($engineOutput | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    if ($engineExit -ne 0 -or $errors.Count -gt 0 -or -not (($engineOutput | Out-String).Contains($marker))) {
        throw "Ember victory row QA failed engine_exit=$engineExit errors=$($errors.Count) output=$outputDir"
    }
    Write-Host "EMBER_ROW_QA_PASS engine_exit=$engineExit priority=BelowNormal output=$outputDir"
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
