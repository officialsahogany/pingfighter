param(
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path,
    [string]$OutputDir = '',
    [string]$GodotExe = '',
    [switch]$ReverseImmediate,
    [switch]$ReverseSum,
    [switch]$ReversePrepare
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$originalPriority = [Diagnostics.Process]::GetCurrentProcess().PriorityClass
$guard = $null
try {
    $guard = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'Top-bar frame cost Vulkan seal' -AllowDuringPlay
    [Diagnostics.Process]::GetCurrentProcess().PriorityClass = 'BelowNormal'
    Assert-MeasurementLaneFree -OperationName 'Top-bar Vulkan seal launch'
    if (-not $OutputDir) { $OutputDir = Join-Path $ProjectPath ('.godot/codex_artifacts/top_bar_cost_{0}_{1}' -f $PID, [datetime]::UtcNow.ToString('yyyyMMddHHmmssfff')) }
    New-Item -ItemType Directory -Force -Path $OutputDir | Out-Null
    $tag = '{0}_{1}' -f $PID, [datetime]::UtcNow.ToString('yyyyMMddHHmmssfff')
    $log = Join-Path $OutputDir "godot_$tag.log"
    $gate = Join-Path $OutputDir "priority_$tag.json"
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $engine = $godot -replace '_console\.exe$', '.exe'
    if (-not (Test-Path -LiteralPath $engine)) { $engine = $godot }
    $arguments = @('--path', $ProjectPath, '--windowed', '--resolution', '1920x1080', '--rendering-method', 'mobile',
        '--rendering-driver', 'vulkan', '--log-file', $log, '--script', 'res://tests/top_bar_frame_cost_smoke.gd', '--',
        '--pixels', "--output-dir=$OutputDir", "--priority-gate=$gate")
    if ($ReverseImmediate) { $arguments += '--reverse-immediate' }
    if ($ReverseSum) { $arguments += '--reverse-sum' }
    if ($ReversePrepare) { $arguments += '--reverse-prepare' }
    $start = [Diagnostics.ProcessStartInfo]::new()
    $start.FileName = $engine
    $start.WorkingDirectory = $ProjectPath
    $start.Arguments = (@($arguments | ForEach-Object {
        if ($_ -match '["\r\n]') { throw 'Unsupported quote/newline in QA argument' }
        '"' + $_ + '"'
    }) -join ' ')
    $start.UseShellExecute = $false
    $start.CreateNoWindow = $true
    $start.RedirectStandardOutput = $true
    $start.RedirectStandardError = $true
    $start.StandardOutputEncoding = [Text.Encoding]::UTF8
    $start.StandardErrorEncoding = [Text.Encoding]::UTF8
    $process = [Diagnostics.Process]::new()
    $process.StartInfo = $start
    $started = $false
    try {
        Assert-MeasurementLaneFree -OperationName 'Top-bar actual engine launch'
        if (-not $process.Start()) { throw 'Top-bar engine did not start' }
        $started = $true
        $stdout = $process.StandardOutput.ReadToEndAsync()
        $stderr = $process.StandardError.ReadToEndAsync()
        $process.PriorityClass = 'BelowNormal'
        if ($process.PriorityClass -ne 'BelowNormal') { throw 'Actual engine priority was not BelowNormal' }
        [IO.File]::WriteAllText($gate, (@{pid=$process.Id;priority=[string]$process.PriorityClass;utc=[datetime]::UtcNow.ToString('o')} | ConvertTo-Json -Compress))
        Write-Output "TOP_BAR_ENGINE_PRIORITY pid=$($process.Id) priority=BelowNormal"
        $deadline = [datetime]::UtcNow.AddSeconds(300)
        while (-not $process.WaitForExit(250)) {
            $process.Refresh()
            if ($process.PriorityClass -ne 'BelowNormal') {
                $process.PriorityClass = 'BelowNormal'
                if ($process.PriorityClass -ne 'BelowNormal') { throw 'Actual engine priority drift' }
            }
            if ([datetime]::UtcNow -gt $deadline) { throw 'Top-bar seal exceeded 300 seconds' }
        }
        $code = $process.ExitCode
        $output = @($stdout.GetAwaiter().GetResult(), $stderr.GetAwaiter().GetResult()) -split "\r?\n"
    } finally {
        # This handle belongs exclusively to the QA launched above.
        if ($started -and -not $process.HasExited) { $process.Kill(); $process.WaitForExit() }
        $process.Dispose()
    }
    $output | ForEach-Object { Write-Output $_.ToString() }
    Write-Output "TOP_BAR_ENGINE_EXIT=$code log=$log"
    if ($code -ne 0 -or ($output -join "`n") -notmatch 'top_bar_frame_cost_smoke: ok failures=0' -or @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() }).Count -gt 0) {
        throw "Top-bar seal failed; log=$log"
    }
    Write-Output 'TOP_BAR_FRAME_COST_SEAL_OK'
} finally {
    Restore-GodotValidationPriority -Context $guard
    [Diagnostics.Process]::GetCurrentProcess().PriorityClass = $originalPriority
}
