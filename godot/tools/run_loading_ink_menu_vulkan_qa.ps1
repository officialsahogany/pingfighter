param(
    [string]$GodotExe = '',
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path,
    [switch]$MeasureOnly
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$priorityContext = $null
$game = $null
$recorder = $null
$originalEnv = @{}
foreach ($key in @('MT_A_QA_DIR', 'MT_A_QA_WINDOW', 'MT_A_MEASURE_ONLY')) {
    $originalEnv[$key] = [Environment]::GetEnvironmentVariable($key, 'Process')
}
try {
    $priorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'MT-A Vulkan seam QA' -AllowDuringPlay
    if (-not $priorityContext.Demoted) {
        $priorityContext.Demoted = $true
        [Diagnostics.Process]::GetCurrentProcess().PriorityClass = 'BelowNormal'
    }
    if ([Diagnostics.Process]::GetCurrentProcess().PriorityClass -ne 'BelowNormal') { throw 'BelowNormal required' }
    Write-Host 'Verified validation priority: BelowNormal'
    $runToken = '{0}_{1}' -f $PID, [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff')
    $outputDir = Join-Path $ProjectPath "..\tmp\mt_a_$runToken"
    New-Item -ItemType Directory -Path $outputDir | Out-Null
    $outputDir = (Resolve-Path -LiteralPath $outputDir).Path
    $env:MT_A_QA_DIR = $outputDir
    $env:MT_A_QA_WINDOW = "MT_A_$runToken"
    $env:MT_A_MEASURE_ONLY = if ($MeasureOnly) { '1' } else { '0' }
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    # This gate explicitly requires a visible game window. Keep only helper
    # processes hidden; the GUI executable avoids a foreground console window.
    $guiGodot = $godot -replace '_console\.exe$', '.exe'
    if (Test-Path -LiteralPath $guiGodot) { $godot = $guiGodot }
    $logPath = Join-Path $outputDir 'godot.log'
    $game = Start-Process -FilePath $godot -WindowStyle Normal -PassThru -ArgumentList @(
        '--path', "`"$ProjectPath`"", '--windowed', '--resolution', '1920x1080',
        '--rendering-method', 'mobile', '--rendering-driver', 'vulkan',
        '--log-file', "`"$logPath`"", '-s', 'res://tools/loading_ink_menu_vulkan_qa.gd'
    ) -RedirectStandardOutput (Join-Path $outputDir 'stdout.log') -RedirectStandardError (Join-Path $outputDir 'stderr.log')
    $null = $game.Handle
    if ($game.PriorityClass -ne 'BelowNormal') { throw 'Godot child priority mismatch' }
    $deadline = [DateTime]::UtcNow.AddSeconds(180)
    while (-not (Test-Path -LiteralPath (Join-Path $outputDir 'window.ready'))) {
        if ($game.HasExited -or [DateTime]::UtcNow -gt $deadline) { throw "QA window failed: $outputDir" }
        Start-Sleep -Milliseconds 100
    }
    if (-not $MeasureOnly) {
        $windowProcess = Get-CimInstance Win32_Process | Where-Object {
            $_.Name -like '*Godot*' -and $_.CommandLine -like "*$outputDir*"
        } | ForEach-Object { Get-Process -Id $_.ProcessId } | Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1
        if ($null -eq $windowProcess) { throw "No visible QA window: $outputDir" }
        $captureTitle = $windowProcess.MainWindowTitle
        Write-Host "Recording QA window: $captureTitle (PID $($windowProcess.Id))"
        $ffmpeg = (Get-Command ffmpeg -ErrorAction Stop).Source
        $recorderInfo = [Diagnostics.ProcessStartInfo]::new()
        $recorderInfo.FileName = $ffmpeg
        # Windows Graphics Capture targets this HWND's Vulkan swapchain even
        # when another application covers it. Do not record the user's desktop.
        $recorderInfo.Arguments = '-hide_banner -y -f lavfi -i "gfxcapture=hwnd={0}:max_framerate=60:capture_cursor=0:width=1920:height=1080,hwdownload,format=bgra" -an -c:v libx264 -preset ultrafast -crf 20 -pix_fmt yuv420p -r 60 -fps_mode cfr "{1}"' -f $windowProcess.MainWindowHandle.ToInt64(), (Join-Path $outputDir 'boot_to_menu.mp4')
        $recorderInfo.UseShellExecute = $false
        $recorderInfo.CreateNoWindow = $true
        $recorderInfo.WindowStyle = 'Hidden'
        $recorderInfo.RedirectStandardInput = $true
        $recorderInfo.RedirectStandardError = $true
        $recorder = [Diagnostics.Process]::Start($recorderInfo)
        $recorderErrors = $recorder.StandardError.ReadToEndAsync()
        Start-Sleep -Milliseconds 1000
        if ($recorder.HasExited) { throw $recorderErrors.Result }
    }
    [IO.File]::WriteAllText((Join-Path $outputDir 'recording.ready'), 'ready')
    $deadline = [DateTime]::UtcNow.AddSeconds(300)
    while (-not $game.HasExited) {
        if ([DateTime]::UtcNow -gt $deadline) { throw "QA timeout: $outputDir" }
        Start-Sleep -Milliseconds 250
    }
    $game.WaitForExit()
    if ($null -ne $recorder) {
        if (-not $recorder.HasExited) {
            $recorder.StandardInput.WriteLine('q')
            if (-not $recorder.WaitForExit(10000)) { throw 'Recorder did not finish' }
        }
        [IO.File]::WriteAllText((Join-Path $outputDir 'ffmpeg.log'), $recorderErrors.Result)
        if ((Get-Item -LiteralPath (Join-Path $outputDir 'boot_to_menu.mp4')).Length -lt 10000) { throw "Recorder failed: $outputDir" }
    }
    $output = @(Get-Content -LiteralPath $logPath)
    $output | ForEach-Object { Write-Host $_ }
    $serious = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_ })
    Write-Host "Godot exit: $($game.ExitCode); serious errors: $($serious.Count)"
    if ($game.ExitCode -ne 0 -or $serious.Count -gt 0 -or -not (($output -join "`n").Contains('loading_ink_menu_vulkan_qa: ok'))) {
        throw "MT-A Vulkan QA failed: $outputDir"
    }
    Write-Host "MT-A Vulkan QA passed: $outputDir"
}
finally {
    foreach ($process in @($recorder, $game)) {
        if ($null -ne $process) {
            if (-not $process.HasExited) { Stop-Process -Id $process.Id -Force }
            $process.Dispose()
        }
    }
    foreach ($key in $originalEnv.Keys) { [Environment]::SetEnvironmentVariable($key, $originalEnv[$key], 'Process') }
    Restore-GodotValidationPriority -Context $priorityContext
}
