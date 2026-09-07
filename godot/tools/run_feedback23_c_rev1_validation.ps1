param(
    [ValidateSet('Smoke', 'Warning', 'Load', 'QA')][string]$Gate = 'Smoke',
    [string[]]$Tests = @('res://tests/tower_ascent_vertical_slice_smoke.gd', 'res://tests/tower_floor_entry_title_production_smoke.gd', 'res://tests/tower_map_floor_reveal_cloud_contract_smoke.gd'),
    [string]$OutputDir = 'D:/tmp/fb23_c_rev1_evidence'
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
$projectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$caller = [Diagnostics.Process]::GetCurrentProcess()
$originalPriority = $caller.PriorityClass
$priorityContext = $null
$priorityMonitor = $null
$monitorResult = $null
$monitorStop = [Threading.ManualResetEvent]::new($false)
$exitCode = 1
$stamp = '{0}_{1}' -f $PID, [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff')
try {
    # This task treats every existing lane flag as busy, including old flags.
    if (Test-Path -LiteralPath (Get-MeasurementLaneFlagPath)) { throw 'FB23-C rev1: measurement lane busy; wait for owner removal.' }
    $priorityContext = Assert-NoInteractiveGodotGame -ProjectPath $projectPath -OperationName "FB23-C rev1 $Gate" -AllowDuringPlay
    # An isolated checkout has no matching interactive game. Demote even then;
    # the standard guard otherwise returns without changing caller priority.
    $caller.PriorityClass = 'BelowNormal'
    if ($caller.PriorityClass -ne 'BelowNormal') { throw 'FB23-C rev1 caller priority verification failed' }
    Write-Output "FB23C_REV1_PRIORITY gate=$Gate caller=$PID priority=$($caller.PriorityClass)"
    New-Item -ItemType Directory -Force -Path $OutputDir | Out-Null
    $priorityMonitor = [PowerShell]::Create()
    [void]$priorityMonitor.AddScript({
        param($targetPath, $stop)
        $observed = @{}
        do {
            Get-CimInstance Win32_Process -Filter "Name LIKE 'Godot%'" -ErrorAction SilentlyContinue | ForEach-Object {
                if (([string]$_.CommandLine).Replace('/', '\').Contains($targetPath.Replace('/', '\'))) {
                    try {
                        $child = Get-Process -Id $_.ProcessId -ErrorAction Stop
                        if (-not $observed.ContainsKey($child.Id)) {
                            $observed[$child.Id] = [pscustomobject]@{ PID=$child.Id; Checks=0; Demotions=0; BelowNormal=$true }
                        }
                        # The Windows console launcher may spawn the windowed
                        # engine at Normal. Enforce the task priority on that
                        # project-scoped child too, then read it back.
                        if ($child.PriorityClass -ne 'BelowNormal') {
                            $child.PriorityClass = 'BelowNormal'
                            $observed[$child.Id].Demotions++
                        }
                        $child.Refresh()
                        $priority = $child.PriorityClass.ToString()
                        $observed[$child.Id].Checks++
                        $observed[$child.Id].BelowNormal = $observed[$child.Id].BelowNormal -and ($priority -eq 'BelowNormal')
                    } catch {
                        if ($null -ne $child -and -not $child.HasExited -and $observed.ContainsKey($child.Id)) {
                            $observed[$child.Id].BelowNormal = $false
                        }
                    }
                }
            }
        } while (-not $stop.WaitOne(250))
        $observed.Values
    }).AddArgument($projectPath).AddArgument($monitorStop)
    $monitorResult = $priorityMonitor.BeginInvoke()
    if (Test-Path -LiteralPath (Get-MeasurementLaneFlagPath)) { throw 'FB23-C rev1: measurement lane became busy; wait.' }
    switch ($Gate) {
        'Smoke' { & (Join-Path $PSScriptRoot 'run_smoke_tests.ps1') -Tests $Tests }
        'Warning' {
            & (Join-Path $PSScriptRoot 'run_warning_scan.ps1') -Paths @(
                'scripts/tower_ascent/tower_ascent_flow_runtime.gd',
                'scripts/tower_ascent/tower_ascent_flow_map_progress.gd',
                'scripts/tower_ascent/tower_ascent_flow_state.gd',
                'scripts/tower_ascent/tower_ascent_flow_map_overlay_runtime.gd',
                'tests/tower_ascent_vertical_slice_smoke.gd',
                'tests/tower_floor_entry_title_production_smoke.gd',
                'tests/tower_map_floor_reveal_cloud_contract_smoke.gd',
                'tools/feedback23_c_production_qa.gd'
            )
        }
        'Load' { & (Join-Path $PSScriptRoot 'run_headless_load_check.ps1') }
        'QA' { & (Join-Path $PSScriptRoot 'run_feedback23_c_production_qa.ps1') -Case new_run -OutputDir (Join-Path $OutputDir "new_run_$stamp") }
    }
    $exitCode = 0
}
finally {
    [void]$monitorStop.Set()
    $priorityFailed = $false
    if ($null -ne $monitorResult) {
        try {
            $childChecks = @($priorityMonitor.EndInvoke($monitorResult))
            $childChecks | ConvertTo-Json -Depth 3 | Set-Content -Encoding utf8 (Join-Path $OutputDir "priority_${Gate}_$stamp.json")
            $priorityFailed = $childChecks.Count -eq 0 -or @($childChecks | Where-Object { -not $_.BelowNormal }).Count -gt 0
            Write-Output "FB23C_REV1_CHILD_PRIORITY gate=$Gate verified=$(-not $priorityFailed) processes=$($childChecks.Count) checks=$(($childChecks | Measure-Object Checks -Sum).Sum)"
        } catch { $priorityFailed = $true }
        if ($priorityFailed) { $exitCode = 1 }
    }
    if ($null -ne $priorityMonitor) { $priorityMonitor.Dispose() }
    $monitorStop.Dispose()
    Restore-GodotValidationPriority -Context $priorityContext
    $caller.PriorityClass = $originalPriority
    if ($caller.PriorityClass -ne $originalPriority) { throw 'FB23-C rev1 caller priority restoration failed' }
    Write-Output "FB23C_REV1_VALIDATION gate=$Gate exit=$exitCode caller_priority_restored=$($caller.PriorityClass)"
    if ($priorityFailed) { throw 'FB23-C rev1 Godot child priority verification failed' }
}
