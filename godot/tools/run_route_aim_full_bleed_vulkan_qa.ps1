param([string]$GodotExe = '', [ValidateSet(1,2)][int]$Stage = 1)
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
    $priorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'PW-5 Vulkan capture' -AllowDuringPlay
    if ([Diagnostics.Process]::GetCurrentProcess().PriorityClass -ne 'BelowNormal') { throw 'PW-5 caller priority failed' }
    $engine = (Resolve-GodotConsolePath -GodotExe $GodotExe) -replace '_console\.exe$', '.exe'
    $token = "${PID}_$([DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff'))"
    $output = Join-Path $ProjectPath ".godot/pw5/vulkan_$token"
    New-Item -ItemType Directory -Force -Path $output | Out-Null
    # Exact baseline source only. No checkout, cache seed, or main-tree write.
    $baselineScript = @'
import pathlib, subprocess, sys
data = subprocess.check_output(["git", "show", "02d987a835d2ea6273ac951673276d63fa1d57a2:godot/scripts/tower_ascent/tower_ascent_flow_renderer.gd"], cwd=sys.argv[2])
pathlib.Path(sys.argv[1]).write_bytes(data)
'@
    $baselineScript | & py -3 - (Join-Path $ProjectPath '.godot/pw5/baseline_renderer.gd') (Split-Path $ProjectPath -Parent)
    if ($LASTEXITCODE -ne 0) { throw 'PW-5 baseline source preparation failed' }
    $env:APPDATA = Join-Path $output 'userdata'
    New-Item -ItemType Directory -Force -Path $env:APPDATA | Out-Null
    $log = Join-Path $output 'engine.log'
    $start = [Diagnostics.ProcessStartInfo]::new()
    $start.FileName = $engine
    $start.UseShellExecute = $false
    $start.CreateNoWindow = $true
    $start.Arguments = "--path `"$ProjectPath`" --windowed --resolution 1920x1080 --rendering-method mobile --rendering-driver vulkan --log-file `"$log`" --script res://tests/route_aim_full_bleed_vulkan_qa.gd -- --stage=$Stage --tag=pw5_$token"
    $process = [Diagnostics.Process]::Start($start)
    $process.PriorityClass = 'BelowNormal'
    if ($process.PriorityClass -ne 'BelowNormal') { throw 'PW-5 engine priority failed' }
    Write-Host "PW5_PRIORITY pid=$($process.Id) class=$($process.PriorityClass) log=$log"
    $deadline = [DateTime]::UtcNow.AddSeconds(240)
    while (-not $process.WaitForExit(1000)) {
        if ([DateTime]::UtcNow -gt $deadline) { throw 'PW-5 owned QA timed out' }
    }
    $lines = @(Get-Content -Encoding UTF8 -LiteralPath $log)
    $lines | Where-Object { $_ -match 'PW5_|ERROR|SCRIPT|Vulkan|tree_quit|CAPTURE' } | ForEach-Object { Write-Host $_ }
    if ($process.ExitCode -ne 0) { throw "PW-5 Vulkan exit=$($process.ExitCode)" }
    if (@($lines | Where-Object { Test-GodotSeriousErrorLine -Line $_ }).Count -gt 0) { throw 'PW-5 Vulkan engine errors' }
    $required = if ($Stage -eq 1) { 'PW5_VULKAN_BANK dwell=8' } else { 'PW5_VULKAN_760 changed_pixels=0 bytes_equal=true' }
    if (-not ($lines -match $required) -or -not ($lines -match 'stage1_playfield_width_fx_clip_smoke: ok Vulkan HEAD_art') -or -not ($lines -match '"stage":"tree_quit"')) { throw 'PW-5 Vulkan terminal proof missing' }
    Write-Host "PW-5 Vulkan QA passed: stage=$Stage exit=0 log=$log"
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
