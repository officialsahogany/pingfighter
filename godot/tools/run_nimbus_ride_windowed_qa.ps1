param([string]$LogPath = "", [string]$GodotExe = "", [switch]$Rev1, [switch]$Speed, [switch]$Fx1, [switch]$Seal, [switch]$Shadow, [switch]$Fx2, [switch]$Throw, [switch]$VoidHold, [switch]$MysticGlide, [switch]$CopyRev2, [switch]$NR8)
$ErrorActionPreference = 'Stop'
if (@($Rev1, $Speed, $Fx1, $Seal, $Shadow, $Fx2, $Throw, $VoidHold, $MysticGlide, $CopyRev2, $NR8 | Where-Object { $_ }).Count -gt 1) { throw 'Choose one QA route: Rev1, Speed, Fx1, Seal, Shadow, Fx2, Throw, VoidHold, MysticGlide, CopyRev2 or NR8' }
$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$originalPriority = [Diagnostics.Process]::GetCurrentProcess().PriorityClass
$validationPriorityContext = $null
try {
    [Diagnostics.Process]::GetCurrentProcess().PriorityClass = 'BelowNormal'
    $validationPriorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'NR-1 windowed Vulkan QA' -AllowDuringPlay
    if ([Diagnostics.Process]::GetCurrentProcess().PriorityClass -ne 'BelowNormal') { throw 'QA must run BelowNormal' }
    $godotPath = Resolve-GodotConsolePath -GodotExe $GodotExe
    if (!$LogPath) { $LogPath = Join-Path $env:TEMP ("nimbus_qa_{0}_{1}.log" -f $PID, [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff')) }
    Assert-MeasurementLaneFree -OperationName 'NR-1 windowed Vulkan process launch'
    Write-Host "NR-QA priority=BelowNormal unique_log=$LogPath"
    $ErrorActionPreference = 'Continue'
    try {
        $qaArgs = @('--verbose', '--path', $ProjectPath, '--rendering-method', 'mobile', '--rendering-driver', 'vulkan', '--resolution', '760x750', '--windowed', '--log-file', $LogPath, '--script', 'res://tests/smasher_nimbus_ride_windowed_qa.gd')
        if ($Rev1) { $qaArgs += @('--', '--nimbus-rev1') }
        if ($Speed) { $qaArgs += @('--', '--nimbus-speed') }
        if ($Fx1) { $qaArgs += @('--', '--nimbus-fx1') }
        if ($Seal) { $qaArgs += @('--', '--nimbus-seal') }
        if ($Shadow) { $qaArgs += @('--', '--nimbus-shadow') }
        if ($Fx2) { $qaArgs += @('--', '--nimbus-fx2') }
        if ($Throw) { $qaArgs += @('--', '--nimbus-throw') }
        if ($VoidHold) { $qaArgs += @('--', '--nimbus-void-hold') }
        if ($MysticGlide) { $qaArgs += @('--', '--nimbus-mystic-glide') }
        if ($NR8) { $qaArgs += @('--', '--nimbus-nr8') }
        if ($CopyRev2) { $qaArgs += @('--', '--nimbus-copy-rev2') }
        & $godotPath @qaArgs
        $qaExit = $LASTEXITCODE
    }
    finally { $ErrorActionPreference = 'Stop' }
    if ($qaExit -ne 0) { throw "NR-QA engine exit=$qaExit" }
    $lines = @(Get-Content -LiteralPath $LogPath -Encoding UTF8)
    if (@($lines | Where-Object { Test-GodotSeriousErrorLine -Line $_ }).Count -gt 0) { throw 'NR-QA emitted engine errors' }
    $marker = if ($NR8) { 'smasher_nimbus_ride_windowed_qa: ok captures=1 nr8' } elseif ($CopyRev2) { 'smasher_nimbus_ride_windowed_qa: ok captures=1 copy_rev2' } elseif ($MysticGlide) { 'smasher_nimbus_ride_windowed_qa: ok captures=4 mystic_glide' } elseif ($VoidHold) { 'smasher_nimbus_ride_windowed_qa: ok captures=1 void_hold' } elseif ($Throw) { 'smasher_nimbus_ride_windowed_qa: ok captures=1 throw' } elseif ($Fx2) { 'smasher_nimbus_ride_windowed_qa: ok captures=3 fx2' } elseif ($Shadow) { 'smasher_nimbus_ride_windowed_qa: ok captures=1 shadow' } elseif ($Seal) { 'smasher_nimbus_ride_windowed_qa: ok captures=2 seal' } elseif ($Fx1) { 'smasher_nimbus_ride_windowed_qa: ok captures=2 fx1' } elseif ($Speed) { 'smasher_nimbus_ride_windowed_qa: ok captures=1 speed' } elseif ($Rev1) { 'smasher_nimbus_ride_windowed_qa: ok captures=2 rev1' } else { 'smasher_nimbus_ride_windowed_qa: ok captures=6' }
    if (-not ($lines -match [regex]::Escape($marker))) { throw 'NR-QA terminal marker missing' }
    Write-Host "NR-QA wrapper passed: exit=0 marker='$marker' Vulkan 760x750"
}
finally {
    Restore-GodotValidationPriority -Context $validationPriorityContext
    [Diagnostics.Process]::GetCurrentProcess().PriorityClass = $originalPriority
}
