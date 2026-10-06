param([string]$LogPath = "", [string]$GodotExe = "", [string]$View = "1920x1080", [string]$Tag = "")
# 세린 무영발·연환무영각 벽 타기 로프 실창 Vulkan QA (2026-10-06). 캡처 → godot/.godot/viper_rope_qa/.
$ErrorActionPreference = 'Stop'
$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$originalPriority = [Diagnostics.Process]::GetCurrentProcess().PriorityClass
$validationPriorityContext = $null
try {
    [Diagnostics.Process]::GetCurrentProcess().PriorityClass = 'BelowNormal'
    $validationPriorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'viper marshal rope windowed Vulkan QA' -AllowDuringPlay
    if ([Diagnostics.Process]::GetCurrentProcess().PriorityClass -ne 'BelowNormal') { throw 'QA must run BelowNormal' }
    $godotPath = Resolve-GodotConsolePath -GodotExe $GodotExe
    if (!$LogPath) { $LogPath = Join-Path $env:TEMP ("viper_rope_qa_{0}_{1}.log" -f $PID, [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff')) }
    Assert-MeasurementLaneFree -OperationName 'viper marshal rope windowed Vulkan process launch'
    Write-Host "ROPE-QA priority=BelowNormal unique_log=$LogPath view=$View tag=$Tag"
    $ErrorActionPreference = 'Continue'
    try {
        $qaArgs = @('--verbose', '--path', $ProjectPath, '--rendering-method', 'mobile', '--rendering-driver', 'vulkan', '--resolution', $View, '--windowed', '--log-file', $LogPath, '--script', 'res://tests/viper_marshal_rope_vulkan_qa.gd', '--', "--view=$View", "--tag=$Tag")
        & $godotPath @qaArgs
        $qaExit = $LASTEXITCODE
    }
    finally { $ErrorActionPreference = 'Stop' }
    $lines = @(Get-Content -LiteralPath $LogPath -Encoding UTF8)
    $lines | Where-Object { $_ -match 'ROPE-QA' } | ForEach-Object { Write-Host $_ }
    if ($qaExit -ne 0) { throw "ROPE-QA engine exit=$qaExit" }
    if (@($lines | Where-Object { Test-GodotSeriousErrorLine -Line $_ }).Count -gt 0) { throw 'ROPE-QA emitted engine errors' }
    $marker = 'viper_marshal_rope_vulkan_qa: ok'
    if (-not ($lines -match [regex]::Escape($marker))) { throw 'ROPE-QA terminal marker missing' }
    Write-Host "ROPE-QA wrapper passed: exit=0 marker='$marker' Vulkan $View"
}
finally {
    Restore-GodotValidationPriority -Context $validationPriorityContext
    [Diagnostics.Process]::GetCurrentProcess().PriorityClass = $originalPriority
}
