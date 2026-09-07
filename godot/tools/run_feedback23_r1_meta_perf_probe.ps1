param(
    [string]$GodotExe = '',
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path,
    [ValidateSet('reward','map','map_title','external','node','prepare')][string]$Case = 'reward',
    [ValidateSet('760x750','2020x1246','3840x2160')][string]$Resolution = '3840x2160',
    [switch]$RequireLeaves,
    [switch]$ColdBootAssets,
    [switch]$PrewarmMap,
    [switch]$RequireBudget,
    [string]$OutputDir = ''
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$caller = [Diagnostics.Process]::GetCurrentProcess()
$saved = $caller.PriorityClass
$context = $null
$lane = Get-MeasurementLaneFlagPath
$token = [Guid]::NewGuid().ToString('N')
$oldToken = $env:PINGFIGHTER_MEASUREMENT_LANE_TOKEN
$oldAppdata = $env:APPDATA
$ownedLane = $false
try {
    $nightly = @(Get-CimInstance Win32_Process | Where-Object {
        $_.ProcessId -ne $PID -and $_.Name -match '(?i)godot|powershell|pwsh' -and
        $_.CommandLine -match '(?i)LingpiaNightlySmoke|run_nightly_smoke'
    })
    if ($nightly.Count -gt 0) { throw "FB23_R1_WAIT: nightly lane is active; pids=$($nightly.ProcessId -join ',')" }
    if (Test-Path -LiteralPath $lane) { throw "FB23_R1_WAIT: measurement lane is busy: $lane" }
    $context = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'FB23 R1 meta probe' -AllowDuringPlay
    $stream = [IO.File]::Open($lane, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write, [IO.FileShare]::Read)
    try { $bytes = [Text.Encoding]::UTF8.GetBytes($token); $stream.Write($bytes, 0, $bytes.Length) }
    finally { $stream.Dispose() }
    $ownedLane = $true
    $env:PINGFIGHTER_MEASUREMENT_LANE_TOKEN = $token
    $caller.PriorityClass = 'BelowNormal'
    if ($caller.PriorityClass -ne 'BelowNormal') { throw 'BelowNormal verification failed' }
    $stamp = '{0}_{1}' -f $PID, [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff')
    if (-not $OutputDir) { $OutputDir = Join-Path $ProjectPath ".godot/codex_captures/fb23_r1_${Case}_$stamp" }
    New-Item -ItemType Directory -Force -Path $OutputDir | Out-Null
    $env:APPDATA = Join-Path $OutputDir 'userdata'
    New-Item -ItemType Directory -Force -Path $env:APPDATA | Out-Null
    $log = Join-Path $OutputDir "godot_$stamp.log"
    $sourcePaths = @(& git -c core.safecrlf=false -C (Split-Path $ProjectPath) diff --name-only -- godot/scripts godot/tools)
    $sourcePaths += @(& git -C (Split-Path $ProjectPath) ls-files --others --exclude-standard -- godot/scripts godot/tools)
    $sourceHashes = @{}
    foreach ($relative in @($sourcePaths | Sort-Object -Unique)) {
        $sourcePath = Join-Path (Split-Path $ProjectPath) $relative
        if ((Test-Path -LiteralPath $sourcePath -PathType Leaf) -and $relative -match '\.(gd|ps1|py)$') {
            $sourceHashes[$relative] = (Get-FileHash -LiteralPath $sourcePath -Algorithm SHA256).Hash
        }
    }
    @{base=(& git -C (Split-Path $ProjectPath) rev-parse HEAD); sha256=$sourceHashes} | ConvertTo-Json -Depth 4 | Set-Content -Encoding utf8 -LiteralPath (Join-Path $OutputDir 'source.json')
    $before = @(Get-CimInstance Win32_Process -Filter "Name LIKE 'Godot%'" | Select-Object ProcessId,CommandLine)
    $exe = Resolve-GodotConsolePath -GodotExe $GodotExe
    $directExe = $exe -replace '_console\.exe$', '.exe'
    if (Test-Path -LiteralPath $directExe) { $exe = $directExe }
    Assert-MeasurementLaneFree -OperationName 'FB23 R1 final launch'
    $probeScript = if ($Case -eq 'prepare') { 'res://tools/feedback23_r1_prepare_perf_probe.gd' } else { 'res://tools/feedback23_r1_meta_perf_probe.gd' }
    $arguments = @('--path', $ProjectPath, '--windowed', '--resolution', $Resolution, '--rendering-method', 'mobile', '--rendering-driver', 'vulkan', '--log-file', $log, '-s', $probeScript, '--', "--case=$Case", "--size=$Resolution", "--output-dir=$OutputDir")
    if ($RequireLeaves) { $arguments += '--require-leaves' }
    if ($ColdBootAssets) { $arguments += '--cold-boot-assets' }
    if ($PrewarmMap) { $arguments += '--prewarm-map' }
    Write-Output "FB23_R1_START case=$Case priority=BelowNormal companions=$($before.Count) output=$OutputDir"
    $psi = [Diagnostics.ProcessStartInfo]::new()
    $psi.FileName = $exe
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    foreach ($arg in $arguments) { if ($arg.Contains('"')) { throw 'Embedded quote in native argument' } }
    $psi.Arguments = ($arguments | ForEach-Object { '"' + $_ + '"' }) -join ' '
    $child = [Diagnostics.Process]::new()
    $child.StartInfo = $psi
    [void]$child.Start()
    $stdout = $child.StandardOutput.ReadToEndAsync()
    $stderr = $child.StandardError.ReadToEndAsync()
    $child.PriorityClass = 'BelowNormal'
    if ($child.PriorityClass -ne 'BelowNormal') { throw 'Godot child priority verification failed' }
    @{pid=$child.Id; priority=[string]$child.PriorityClass} | ConvertTo-Json -Compress | Set-Content -Encoding utf8 -LiteralPath (Join-Path $OutputDir 'priority_admitted.json')
    $companionsDuring = @{}
    $deadline = [DateTime]::UtcNow.AddMinutes(5)
    while (-not $child.WaitForExit(500)) {
        if ([DateTime]::UtcNow -gt $deadline) {
            $identity = Get-CimInstance Win32_Process -Filter "ProcessId=$($child.Id)"
            if ($identity.ParentProcessId -eq $PID -and $identity.CommandLine.Contains($OutputDir)) { $child.Kill() }
            throw 'FB23 owned probe watchdog expired'
        }
        if ($child.PriorityClass -ne 'BelowNormal') { throw 'Godot child priority drift; leg invalid' }
        foreach ($process in @(Get-CimInstance Win32_Process -Filter "Name LIKE 'Godot%'")) {
            if ($process.ProcessId -ne $child.Id) { $companionsDuring[[string]$process.ProcessId] = $process.CommandLine }
        }
    }
    $code = $child.ExitCode
    $output = ($stdout.Result + "`n" + $stderr.Result) -split "`r?`n"
    $output | ForEach-Object { Write-Output $_ }
    $serious = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    @{case=$Case; start_companions=$before; companions_during=$companionsDuring; native_exit=$code; serious=$serious.Count; child_pid=$child.Id; priority='BelowNormal'; acceptance='diagnostic_only'} | ConvertTo-Json -Depth 6 | Set-Content -Encoding utf8 -LiteralPath (Join-Path $OutputDir 'wrapper.json')
    if ($code -ne 0 -or $serious.Count -gt 0 -or -not (($output | Out-String).Contains('feedback23_r1_meta_perf_probe: ok'))) {
        throw "FB23_R1_RED native_exit=$code serious=$($serious.Count) log=$log"
    }
    if ($RequireBudget) {
        $reportName = if ($Case -eq 'prepare') { 'prepare.json' } else { 'measurements.json' }
        $report = Get-Content -Raw -LiteralPath (Join-Path $OutputDir $reportName) | ConvertFrom-Json
        $budgets = if ($Case -eq 'prepare') { @($report.budget) } else { @($report.rows | ForEach-Object { $_.budget }) }
        if ($budgets.Count -eq 0 -or @($budgets | Where-Object { -not $_.passed }).Count -gt 0) { throw 'FB23_R1_BUDGET_RED: cold/warm or boot/victory envelope exceeded; see JSON' }
        Write-Output 'FB23_R1_NUMERIC_BUDGET_OK environment admission remains diagnostic_only'
    }
    Write-Output "FB23_R1_WRAPPER_OK exit=0 serious=0 case=$Case output=$OutputDir"
}
finally {
    $env:APPDATA = $oldAppdata
    $env:PINGFIGHTER_MEASUREMENT_LANE_TOKEN = $oldToken
    if ($ownedLane -and (Test-Path -LiteralPath $lane) -and ([IO.File]::ReadAllText($lane) -eq $token)) { Remove-Item -LiteralPath $lane }
    Restore-GodotValidationPriority -Context $context
    $caller.PriorityClass = $saved
}
