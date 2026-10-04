param([string]$GodotExe = '', [ValidateSet(1,2)][int]$Stage = 1, [string]$View = '1920x1080')
$ErrorActionPreference = 'Stop'
$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
. (Join-Path $PSScriptRoot 'invoke_godot_validation_process.ps1')
$priorityContext = $null
$originalPriority = [Diagnostics.Process]::GetCurrentProcess().PriorityClass
$previousAppData = $env:APPDATA
try {
    [Diagnostics.Process]::GetCurrentProcess().PriorityClass = 'BelowNormal'
    $priorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'Magnet orb Vulkan capture' -AllowDuringPlay
    if ([Diagnostics.Process]::GetCurrentProcess().PriorityClass -ne 'BelowNormal') { throw 'Magnet orb QA caller priority failed' }
    $engine = (Resolve-GodotConsolePath -GodotExe $GodotExe) -replace '_console\.exe$', '.exe'
    $token = "${PID}_$([DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff'))"
    $output = Join-Path $ProjectPath ".godot/magnet_orb_qa/vulkan_$token"
    New-Item -ItemType Directory -Force -Path $output | Out-Null
    $env:APPDATA = Join-Path $output 'userdata'
    New-Item -ItemType Directory -Force -Path $env:APPDATA | Out-Null
    $log = Join-Path $output 'engine.log'
    $qaResult = Invoke-GodotValidationProcess -GodotPath $engine -ProjectPath $ProjectPath -OperationName 'Magnet orb Vulkan capture' -TimeoutSec 300 -Arguments @(
        '--path', $ProjectPath, '--windowed', '--resolution', $View,
        '--rendering-method', 'mobile', '--rendering-driver', 'vulkan',
        '--log-file', $log, '--script', 'res://tests/tower_route_magnet_orb_vulkan_qa.gd',
        '--', "--stage=$Stage", "--tag=magnet_$token", "--view=$View"
    )
    Write-Host "MAGNET_ORB_QA_PRIORITY pid=$($qaResult.ProcessId) class=BelowNormal samples=$($qaResult.PrioritySamples) log=$log"
    $lines = @(Get-Content -Encoding UTF8 -LiteralPath $log)
    $lines | Where-Object { $_ -cmatch '^(MAGNET_|PW1_CAPTURE|ERROR:|SCRIPT ERROR:|Vulkan)' } | ForEach-Object { Write-Host $_ }
    if ($qaResult.ExitCode -ne 0) { throw "Magnet orb Vulkan exit=$($qaResult.ExitCode)" }
    if (@($lines | Where-Object { Test-GodotSeriousErrorLine -Line $_ }).Count -gt 0) { throw 'Magnet orb Vulkan engine errors' }
    foreach ($required in @('MAGNET_ORB_VULKAN stage=', 'stage1_playfield_width_fx_clip_smoke: ok Vulkan HEAD_art', '"stage":"tree_quit"')) {
        if (-not ($lines -match [regex]::Escape($required))) { throw "Magnet orb Vulkan terminal proof missing: $required" }
    }
    Write-Host "Magnet orb Vulkan QA passed: stage=$Stage view=$View exit=0 log=$log"
}
finally {
    $env:APPDATA = $previousAppData
    Restore-GodotValidationPriority -Context $priorityContext
    [Diagnostics.Process]::GetCurrentProcess().PriorityClass = $originalPriority
}
