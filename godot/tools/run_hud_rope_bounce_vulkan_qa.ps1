param([string]$GodotExe = '', [string]$Resolution = '1920x1080')
$ErrorActionPreference = 'Stop'
$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$priorityContext = $null
$originalPriority = [Diagnostics.Process]::GetCurrentProcess().PriorityClass
$previousAppData = $env:APPDATA
$process = $null
try {
    [Diagnostics.Process]::GetCurrentProcess().PriorityClass = 'BelowNormal'
    $priorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'PW-4 Vulkan capture' -AllowDuringPlay
    if ([Diagnostics.Process]::GetCurrentProcess().PriorityClass -ne 'BelowNormal') { throw 'PW-4 caller priority failed' }
    $engine = (Resolve-GodotConsolePath -GodotExe $GodotExe) -replace '_console\.exe$', '.exe'
    $token = "${PID}_$([DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff'))"
    $output = Join-Path $ProjectPath ".godot/pw4/vulkan_$token"
    New-Item -ItemType Directory -Force -Path $output | Out-Null
    $env:APPDATA = Join-Path $output 'userdata'
    New-Item -ItemType Directory -Force -Path $env:APPDATA | Out-Null
    $log = Join-Path $output 'engine.log'
    $start = [Diagnostics.ProcessStartInfo]::new()
    $start.FileName = $engine
    $start.UseShellExecute = $false
    $start.CreateNoWindow = $true
    $start.Arguments = "--path `"$ProjectPath`" --windowed --resolution $Resolution --rendering-method mobile --rendering-driver vulkan --log-file `"$log`" --script res://tests/hud_rope_bounce_vulkan_qa.gd -- --view=$Resolution --stage=1 --tag=pw4_$token --full-bleed"
    $process = [Diagnostics.Process]::Start($start)
    $process.PriorityClass = 'BelowNormal'
    if ($process.PriorityClass -ne 'BelowNormal') { throw 'PW-4 engine priority failed' }
    Write-Host "PW4_PRIORITY pid=$($process.Id) class=$($process.PriorityClass) log=$log"
    $deadline = [DateTime]::UtcNow.AddSeconds(240)
    while (-not $process.WaitForExit(1000)) {
        if ([DateTime]::UtcNow -gt $deadline) { throw 'PW-4 owned QA timed out' }
    }
    $lines = @(Get-Content -Encoding UTF8 -LiteralPath $log)
    $lines | Where-Object { $_ -match 'PW4_|ERROR|SCRIPT|Vulkan|tree_quit' } | ForEach-Object { Write-Host $_ }
    if ($process.ExitCode -ne 0) { throw "PW-4 Vulkan exit=$($process.ExitCode)" }
    if (@($lines | Where-Object { Test-GodotSeriousErrorLine -Line $_ }).Count -gt 0) { throw 'PW-4 Vulkan engine errors' }
    if (-not ($lines -match 'PW4_VULKAN bright_pixels=') -or -not ($lines -match 'stage1_playfield_width_fx_clip_smoke: ok Vulkan HEAD_art') -or -not ($lines -match '"stage":"tree_quit"')) { throw 'PW-4 Vulkan terminal proof missing' }
    Write-Host "PW-4 Vulkan QA passed: exit=0 log=$log"
}
finally {
    if ($null -ne $process) {
        if (-not $process.HasExited) { $process.Kill(); $process.WaitForExit() }
        $process.Dispose()
    }
    $env:APPDATA = $previousAppData
    Restore-GodotValidationPriority -Context $priorityContext
    [Diagnostics.Process]::GetCurrentProcess().PriorityClass = $originalPriority
}
