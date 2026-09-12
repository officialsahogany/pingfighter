param([string]$EvidenceRoot = 'D:/codex_tmp/mc_evidence_20260912')
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$project = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$originalPriority = [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass
$oldAppData = $env:APPDATA
$oldPriorityGate = $env:MC_CAPTURE_PRIORITY_GATE
$context = $null
$token = '{0}_{1}' -f $PID, [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff')
$log = Join-Path $EvidenceRoot "C_vulkan_$token.log"
$transcript = Join-Path $EvidenceRoot "C_vulkan_$token.transcript.log"
Start-Transcript -Path $transcript | Out-Null
try {
    [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass = 'BelowNormal'
    if ([System.Diagnostics.Process]::GetCurrentProcess().PriorityClass -ne 'BelowNormal') { throw 'MC capture priority verification failed' }
    Write-Host 'MC_CAPTURE_PRIORITY=BelowNormal (verified)'
    $env:APPDATA = Join-Path $EvidenceRoot 'userdata'
    $context = Assert-NoInteractiveGodotGame -ProjectPath $project -OperationName 'MC Vulkan captures' -AllowDuringPlay
    $godot = Resolve-GodotConsolePath
    Assert-MeasurementLaneFree -OperationName 'MC Vulkan launch'
    $engine = $godot -replace '_console\.exe$', '.exe'
    $gatePath = Join-Path $EvidenceRoot "C_vulkan_$token.priority.json"
    $env:MC_CAPTURE_PRIORITY_GATE = $gatePath
    $arguments = @('--path', $project, '--windowed', '--resolution', '2020x1246',
        '--rendering-method', 'mobile', '--rendering-driver', 'vulkan', '--log-file', $log,
        '--verbose', '--quit-after', '1200', '-s', 'res://tools/mugong_card_copy_visual_qa.gd')
    $start = [Diagnostics.ProcessStartInfo]::new()
    $start.FileName = $engine
    $start.WorkingDirectory = $project
    $start.Arguments = (@($arguments | ForEach-Object {
        if ($_ -match '["\r\n]') { throw 'Unsupported quote or newline in MC argument' }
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
        Assert-MeasurementLaneFree -OperationName 'MC actual Vulkan engine launch'
        if (-not $process.Start()) { throw 'MC engine did not start' }
        $started = $true
        $stdout = $process.StandardOutput.ReadToEndAsync()
        $stderr = $process.StandardError.ReadToEndAsync()
        $deadline = [datetime]::UtcNow.AddSeconds(300)
        while (-not $process.WaitForExit(100)) {
            $process.Refresh()
            $process.PriorityClass = 'BelowNormal'
            if ($process.PriorityClass -ne 'BelowNormal') { throw 'MC engine priority verification failed' }
            if ((Test-Path -LiteralPath ($gatePath + '.ready')) -and -not (Test-Path -LiteralPath $gatePath)) {
                $receipt = @{pid=$process.Id; priority=[string]$process.PriorityClass; utc=[datetime]::UtcNow.ToString('o')}
                [IO.File]::WriteAllText($gatePath, ($receipt | ConvertTo-Json -Compress))
                Write-Host "MC_ENGINE_PRIORITY pid=$($process.Id) priority=BelowNormal"
            }
            if ([datetime]::UtcNow -gt $deadline) { throw 'MC Vulkan fixture exceeded 300 seconds' }
        }
        $engineExit = $process.ExitCode
        $output = @($stdout.GetAwaiter().GetResult(), $stderr.GetAwaiter().GetResult()) -split "\r?\n"
    } finally {
        if ($started -and -not $process.HasExited) { $process.Kill(); $process.WaitForExit() }
        $process.Dispose()
    }
    $output | ForEach-Object { Write-Host $_ }
    $errors = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    Write-Host "MC_CAPTURE_ENGINE_EXIT=$engineExit SERIOUS_ERRORS=$($errors.Count)"
    if ($engineExit -ne 0 -or $errors.Count -gt 0 -or -not (($output | Out-String).Contains('mugong_card_copy_visual_qa: captures=4 resolution=2020x1246 Vulkan ok'))) { throw 'MC Vulkan capture gate failed' }
    Write-Host 'MC_VULKAN_TERMINAL wrapper_exit=0'
} finally {
    Restore-GodotValidationPriority -Context $context
    [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass = $originalPriority
    $env:APPDATA = $oldAppData
    $env:MC_CAPTURE_PRIORITY_GATE = $oldPriorityGate
    Stop-Transcript | Out-Null
}
