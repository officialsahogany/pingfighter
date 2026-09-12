param(
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path,
    [string]$OutputDir = '',
    [string]$GodotExe = '',
    [switch]$BaselineOnly,
    [switch]$RetainedDisabled,
    [switch]$ReverseStaticRedraw,
    [switch]$ForegroundOverlays,
    [switch]$ReverseOverlayOrder
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$priority = [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass
$guard = $null
try {
    $guard = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'D1 pillar retained Vulkan seal' -AllowDuringPlay
    [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass = 'BelowNormal'
    if ([System.Diagnostics.Process]::GetCurrentProcess().PriorityClass -ne 'BelowNormal') { throw 'D1 priority verification failed' }
    if (-not $OutputDir) { $OutputDir = Join-Path $ProjectPath '.godot/codex_artifacts/d1_pillar' }
    New-Item -ItemType Directory -Force -Path $OutputDir | Out-Null
    $log = Join-Path $OutputDir ("vulkan_{0}_{1}.log" -f $PID, [datetime]::UtcNow.ToString('yyyyMMddHHmmssfff'))
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    Assert-MeasurementLaneFree -OperationName 'D1 pillar retained Vulkan launch'
    # The Windows console executable is a launcher: validate the actual engine
    # process instead of assuming its child's priority matches the launcher.
    $engine = $godot -replace '_console\.exe$', '.exe'
    if (-not (Test-Path -LiteralPath $engine)) { $engine = $godot }
    $gatePath = Join-Path $OutputDir ("priority_{0}_{1}.json" -f $PID, [datetime]::UtcNow.ToString('yyyyMMddHHmmssfff'))
    $fixtureArgs = @("--output-dir=$OutputDir", "--priority-gate=$gatePath")
    if ($BaselineOnly -or $RetainedDisabled) { $fixtureArgs += '--baseline-only' }
    if ($ReverseStaticRedraw) { $fixtureArgs += '--reverse-static-redraw' }
    if ($ForegroundOverlays) { $fixtureArgs += '--foreground-overlays' }
    if ($ReverseOverlayOrder) { $fixtureArgs += '--reverse-overlay-order' }
    $arguments = @('--path', $ProjectPath, '--windowed', '--resolution', '2020x1246',
        '--rendering-method', 'mobile', '--rendering-driver', 'vulkan', '--log-file', $log,
        '--script', 'res://tools/pillar_hud_retained_visual_qa.gd', '--') + $fixtureArgs
    $start = [Diagnostics.ProcessStartInfo]::new()
    $start.FileName = $engine
    $start.WorkingDirectory = $ProjectPath
    $start.Arguments = (@($arguments | ForEach-Object {
        if ($_ -match '["\r\n]') { throw 'Unsupported quote/newline in D1 argument' }
        '"' + $_ + '"'
    }) -join ' ')
    $start.UseShellExecute = $false
    # Keep the experiment opt-in and permit an actual no-host baseline capture.
    $start.EnvironmentVariables['PILLAR_HUD_RETAINED_ENABLE'] = if ($RetainedDisabled) { '0' } else { '1' }
    $start.CreateNoWindow = $true
    $start.RedirectStandardOutput = $true
    $start.RedirectStandardError = $true
    $start.StandardOutputEncoding = [Text.Encoding]::UTF8
    $start.StandardErrorEncoding = [Text.Encoding]::UTF8
    $process = [Diagnostics.Process]::new()
    $process.StartInfo = $start
    $started = $false
    try {
        Assert-MeasurementLaneFree -OperationName 'D1 actual Vulkan engine launch'
        if (-not $process.Start()) { throw 'D1 engine did not start' }
        $started = $true
        $stdout = $process.StandardOutput.ReadToEndAsync()
        $stderr = $process.StandardError.ReadToEndAsync()
        $process.PriorityClass = 'BelowNormal'
        if ($process.PriorityClass -ne 'BelowNormal') { throw 'D1 engine priority verification failed' }
        $receipt = @{pid=$process.Id; priority=[string]$process.PriorityClass; utc=[datetime]::UtcNow.ToString('o')}
        [IO.File]::WriteAllText($gatePath, ($receipt | ConvertTo-Json -Compress))
        Write-Output ("D1_ENGINE_PRIORITY pid={0} priority=BelowNormal" -f $process.Id)
        $deadline = [datetime]::UtcNow.AddSeconds(300)
        while (-not $process.WaitForExit(250)) {
            $process.Refresh()
            if ($process.PriorityClass -ne 'BelowNormal') {
                $process.PriorityClass = 'BelowNormal'
                if ($process.PriorityClass -ne 'BelowNormal') { throw 'D1 engine priority drift could not be corrected' }
                Write-Output ("D1_ENGINE_PRIORITY_CORRECTED pid={0}" -f $process.Id)
            }
            if ([datetime]::UtcNow -gt $deadline) { throw 'D1 Vulkan fixture exceeded 300 seconds' }
        }
        $code = $process.ExitCode
        $output = @($stdout.GetAwaiter().GetResult(), $stderr.GetAwaiter().GetResult()) -split "\r?\n"
        if (Test-Path -LiteralPath $log) { $output += [IO.File]::ReadAllLines($log) }
    } finally {
        # This handle belongs exclusively to the engine launched above.
        if ($started -and -not $process.HasExited) { $process.Kill(); $process.WaitForExit() }
        $process.Dispose()
    }
    $output | ForEach-Object { Write-Output $_.ToString() }
    Write-Output "D1_VULKAN_ENGINE_EXIT=$code"
    if ($code -ne 0 -or ($output -join "`n") -notmatch 'pillar_hud_retained_visual_qa: ok failures=0' -or @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() }).Count -gt 0) { throw "D1 Vulkan seal failed; log=$log" }
    Write-Output 'D1_VULKAN_SEAL_OK'
} finally {
    Restore-GodotValidationPriority -Context $guard
    [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass = $priority
}
