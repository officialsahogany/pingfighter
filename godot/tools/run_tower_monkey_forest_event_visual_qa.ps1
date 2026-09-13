param(
    [string]$GodotExe = '',
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$priorityContext = $null
$caller = [Diagnostics.Process]::GetCurrentProcess()
$originalPriority = $caller.PriorityClass
$savedAppData = $env:APPDATA
try {
    $priorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'MF-A event Vulkan QA' -AllowDuringPlay
    $caller.PriorityClass = 'BelowNormal'
    if ($caller.PriorityClass -ne 'BelowNormal') { throw 'MF-A caller priority verification failed' }
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $token = '{0}_{1}' -f $PID, [datetime]::UtcNow.ToString('yyyyMMddHHmmssfff')
    $evidence = Join-Path $ProjectPath ('.godot/mf_a_visual_' + $token)
    New-Item -ItemType Directory -Force -Path $evidence | Out-Null
    $env:APPDATA = Join-Path $evidence 'userdata'
    New-Item -ItemType Directory -Force -Path $env:APPDATA | Out-Null
    $logPath = Join-Path $evidence ('engine_' + $token + '.log')
    $startInfo = [Diagnostics.ProcessStartInfo]::new()
    $startInfo.FileName = $godot
    $startInfo.Arguments = '--path "{0}" --windowed --resolution 2020x1246 --rendering-method mobile --rendering-driver vulkan --log-file "{1}" -s res://tools/tower_monkey_forest_event_visual_qa.gd -- "--mf-a-evidence={2}"' -f $ProjectPath, $logPath, $evidence
    $startInfo.UseShellExecute = $false
    $startInfo.CreateNoWindow = $true
    $startInfo.RedirectStandardOutput = $true
    $startInfo.RedirectStandardError = $true
    $startInfo.StandardOutputEncoding = [Text.UTF8Encoding]::new()
    $startInfo.StandardErrorEncoding = [Text.UTF8Encoding]::new()
    Assert-MeasurementLaneFree -OperationName 'MF-A event Vulkan process launch'
    $qa = [Diagnostics.Process]::new()
    $qa.StartInfo = $startInfo
    if (-not $qa.Start()) { throw 'MF-A process launch failed' }
    $stdout = $qa.StandardOutput.ReadToEndAsync()
    $stderr = $qa.StandardError.ReadToEndAsync()
    $ownedIds = [Collections.Generic.HashSet[int]]::new()
    $null = $ownedIds.Add($qa.Id)
    $samples = 0
    while (-not $qa.HasExited) {
        foreach ($ownedId in @($ownedIds)) {
            foreach ($child in @(Get-CimInstance Win32_Process -Filter "ParentProcessId=$ownedId")) {
                if ($child.Name -like 'Godot*') { $null = $ownedIds.Add([int]$child.ProcessId) }
            }
            $owned = Get-Process -Id $ownedId -ErrorAction SilentlyContinue
            if ($null -ne $owned -and -not $owned.HasExited) {
                $owned.PriorityClass = 'BelowNormal'
                if ($owned.PriorityClass -ne 'BelowNormal') { throw 'MF-A Godot priority verification failed' }
                $samples += 1
            }
        }
        $null = $qa.WaitForExit(250)
    }
    $qa.WaitForExit()
    $output = ($stdout.GetAwaiter().GetResult() + $stderr.GetAwaiter().GetResult()) -split "\r?\n"
    $engineExit = $qa.ExitCode
    $qa.Dispose()
    $output | Set-Content -LiteralPath (Join-Path $evidence 'output.txt') -Encoding UTF8
    $output | ForEach-Object { Write-Host $_ }
    Write-Host "MF_A_ENGINE_EXIT=$engineExit PRIORITY=BelowNormal SAMPLES=$samples EVIDENCE=$evidence"
    $serious = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    if ($engineExit -ne 0 -or $serious.Count -gt 0 -or -not ($output | Out-String).Contains('tower_monkey_forest_event_visual_qa: ok')) {
        throw "MF-A Vulkan QA failed: exit=$engineExit serious=$($serious.Count) log=$logPath"
    }
    Write-Host 'MF-A event Vulkan QA passed.'
} finally {
    $env:APPDATA = $savedAppData
    Restore-GodotValidationPriority -Context $priorityContext
    $caller.PriorityClass = $originalPriority
}
