param([string]$EvidenceRoot = 'E:/codex_tmp/copy_number_truth_work/visual')
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$project = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$originalPriority = [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass
$oldAppData = $env:APPDATA
$oldCaptureRoot = $env:COPY_NUMBER_CAPTURE_ROOT
$oldPriorityGate = $env:COPY_NUMBER_CAPTURE_PRIORITY_GATE
$context = $null
$token = '{0}_{1}' -f $PID, [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff')
$log = Join-Path $EvidenceRoot "copy_number_vulkan_$token.log"
$transcript = Join-Path $EvidenceRoot "copy_number_vulkan_$token.transcript.log"
New-Item -ItemType Directory -Force -Path $EvidenceRoot | Out-Null
Start-Transcript -Path $transcript | Out-Null
try {
    [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass = 'BelowNormal'
    if ([System.Diagnostics.Process]::GetCurrentProcess().PriorityClass -ne 'BelowNormal') { throw 'Copy number capture priority verification failed' }
    Write-Host 'COPY_NUMBER_CAPTURE_PRIORITY=BelowNormal (verified)'
    $env:COPY_NUMBER_CAPTURE_ROOT = $EvidenceRoot
    $env:APPDATA = Join-Path $EvidenceRoot 'userdata'
    $context = Assert-NoInteractiveGodotGame -ProjectPath $project -OperationName 'Copy number Vulkan captures' -AllowDuringPlay
    $godot = Resolve-GodotConsolePath
    Assert-MeasurementLaneFree -OperationName 'Copy number Vulkan launch'
    $engine = $godot -replace '_console\.exe$', '.exe'
    $gatePath = Join-Path $EvidenceRoot "copy_number_vulkan_$token.priority.json"
    $env:COPY_NUMBER_CAPTURE_PRIORITY_GATE = $gatePath
    $arguments = @('--path', $project, '--windowed', '--resolution', '2020x1246',
        '--rendering-method', 'mobile', '--rendering-driver', 'vulkan', '--log-file', $log,
        '--verbose', '--quit-after', '1200', '-s', 'res://tools/copy_number_truth_visual_qa.gd')
    $start = [Diagnostics.ProcessStartInfo]::new()
    $start.FileName = $engine
    $start.WorkingDirectory = $project
    $start.Arguments = (@($arguments | ForEach-Object {
        if ($_ -match '["\r\n]') { throw 'Unsupported quote or newline in Copy number argument' }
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
        Assert-MeasurementLaneFree -OperationName 'Copy number actual Vulkan engine launch'
        if (-not $process.Start()) { throw 'Copy number engine did not start' }
        $started = $true
        $stdout = $process.StandardOutput.ReadToEndAsync()
        $stderr = $process.StandardError.ReadToEndAsync()
        $deadline = [datetime]::UtcNow.AddSeconds(300)
        while (-not $process.WaitForExit(100)) {
            $process.Refresh()
            $process.PriorityClass = 'BelowNormal'
            if ($process.PriorityClass -ne 'BelowNormal') { throw 'Copy number engine priority verification failed' }
            if ((Test-Path -LiteralPath ($gatePath + '.ready')) -and -not (Test-Path -LiteralPath $gatePath)) {
                $receipt = @{pid=$process.Id; priority=[string]$process.PriorityClass; utc=[datetime]::UtcNow.ToString('o')}
                [IO.File]::WriteAllText($gatePath, ($receipt | ConvertTo-Json -Compress))
                Write-Host "COPY_NUMBER_ENGINE_PRIORITY pid=$($process.Id) priority=BelowNormal"
            }
            if ([datetime]::UtcNow -gt $deadline) { throw 'Copy number Vulkan fixture exceeded 300 seconds' }
        }
        $engineExit = $process.ExitCode
        $output = @($stdout.GetAwaiter().GetResult(), $stderr.GetAwaiter().GetResult()) -split "\r?\n"
    } finally {
        if ($started -and -not $process.HasExited) { $process.Kill(); $process.WaitForExit() }
        $process.Dispose()
    }
    $output | ForEach-Object { Write-Host $_ }
    $errors = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    Write-Host "COPY_NUMBER_CAPTURE_ENGINE_EXIT=$engineExit SERIOUS_ERRORS=$($errors.Count)"
    if ($engineExit -ne 0 -or $errors.Count -gt 0 -or -not (($output | Out-String).Contains('copy_number_truth_visual_qa: captures=59 resolution=2020x1246 Vulkan ok'))) { throw 'Copy number Vulkan capture gate failed' }
    Write-Host 'COPY_NUMBER_VULKAN_TERMINAL wrapper_exit=0'
} finally {
    Restore-GodotValidationPriority -Context $context
    [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass = $originalPriority
    $env:APPDATA = $oldAppData
    $env:COPY_NUMBER_CAPTURE_PRIORITY_GATE = $oldPriorityGate
    $env:COPY_NUMBER_CAPTURE_ROOT = $oldCaptureRoot
    Stop-Transcript | Out-Null
}
