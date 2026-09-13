param([string]$LogPath = "", [string]$GodotExe = "", [switch]$Rev1, [switch]$Speed)
$ErrorActionPreference = 'Stop'
if ($Rev1 -and $Speed) { throw 'Choose one QA route: Rev1 or Speed' }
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
        & $godotPath @qaArgs
        $qaExit = $LASTEXITCODE
    }
    finally { $ErrorActionPreference = 'Stop' }
    if ($qaExit -ne 0) { throw "NR-QA engine exit=$qaExit" }
    $lines = @(Get-Content -LiteralPath $LogPath -Encoding UTF8)
    if (@($lines | Where-Object { Test-GodotSeriousErrorLine -Line $_ }).Count -gt 0) { throw 'NR-QA emitted engine errors' }
    $captureCount = if ($Speed) { 1 } elseif ($Rev1) { 2 } else { 6 }
    if (-not ($lines -match "smasher_nimbus_ride_windowed_qa: ok captures=$captureCount")) { throw 'NR-QA terminal marker missing' }
    Write-Host "NR-QA wrapper passed: exit=0 captures=$captureCount Vulkan 760x750"
}
finally {
    Restore-GodotValidationPriority -Context $validationPriorityContext
    [Diagnostics.Process]::GetCurrentProcess().PriorityClass = $originalPriority
}
