param([string]$LogPath = "", [string]$GodotExe = "", [string]$View = "1920x1080")
# 혼란의 틈(날씨) 실창 Vulkan QA (2026-10-05). 캡처 → godot/.godot/weather_rift_qa/.
$ErrorActionPreference = 'Stop'
$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$originalPriority = [Diagnostics.Process]::GetCurrentProcess().PriorityClass
$validationPriorityContext = $null
try {
    [Diagnostics.Process]::GetCurrentProcess().PriorityClass = 'BelowNormal'
    $validationPriorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'weather rift windowed Vulkan QA' -AllowDuringPlay
    if ([Diagnostics.Process]::GetCurrentProcess().PriorityClass -ne 'BelowNormal') { throw 'QA must run BelowNormal' }
    $godotPath = Resolve-GodotConsolePath -GodotExe $GodotExe
    if (!$LogPath) { $LogPath = Join-Path $env:TEMP ("weather_rift_qa_{0}_{1}.log" -f $PID, [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff')) }
    Assert-MeasurementLaneFree -OperationName 'weather rift windowed Vulkan process launch'
    Write-Host "RIFT-QA priority=BelowNormal unique_log=$LogPath view=$View"
    $ErrorActionPreference = 'Continue'
    try {
        $qaArgs = @('--verbose', '--path', $ProjectPath, '--rendering-method', 'mobile', '--rendering-driver', 'vulkan', '--resolution', $View, '--windowed', '--log-file', $LogPath, '--script', 'res://tests/weather_rift_vulkan_qa.gd', '--', "--view=$View")
        & $godotPath @qaArgs
        $qaExit = $LASTEXITCODE
    }
    finally { $ErrorActionPreference = 'Stop' }
    $lines = @(Get-Content -LiteralPath $LogPath -Encoding UTF8)
    $lines | Where-Object { $_ -match 'RIFT-QA' } | ForEach-Object { Write-Host $_ }
    if ($qaExit -ne 0) { throw "RIFT-QA engine exit=$qaExit" }
    if (@($lines | Where-Object { Test-GodotSeriousErrorLine -Line $_ }).Count -gt 0) { throw 'RIFT-QA emitted engine errors' }
    $marker = 'weather_rift_vulkan_qa: ok captures=8'
    if (-not ($lines -match [regex]::Escape($marker))) { throw 'RIFT-QA terminal marker missing' }
    Write-Host "RIFT-QA wrapper passed: exit=0 marker='$marker' Vulkan $View"
}
finally {
    Restore-GodotValidationPriority -Context $validationPriorityContext
    [Diagnostics.Process]::GetCurrentProcess().PriorityClass = $originalPriority
}
