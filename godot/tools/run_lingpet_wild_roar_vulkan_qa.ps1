param([string]$LogPath = "", [string]$GodotExe = "", [string]$View = "1920x1080", [int]$Stage = 1, [int]$Level = 1, [string]$Tag = "")
# 산왕호령(잔나몽 수호령) 연출 실창 Vulkan QA (2026-10-06). 캡처 → godot/.godot/wild_roar_qa/.
$ErrorActionPreference = 'Stop'
$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$originalPriority = [Diagnostics.Process]::GetCurrentProcess().PriorityClass
$validationPriorityContext = $null
try {
    [Diagnostics.Process]::GetCurrentProcess().PriorityClass = 'BelowNormal'
    $validationPriorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'wild roar windowed Vulkan QA' -AllowDuringPlay
    if ([Diagnostics.Process]::GetCurrentProcess().PriorityClass -ne 'BelowNormal') { throw 'QA must run BelowNormal' }
    $godotPath = Resolve-GodotConsolePath -GodotExe $GodotExe
    if (!$LogPath) { $LogPath = Join-Path $env:TEMP ("wild_roar_qa_{0}_{1}.log" -f $PID, [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff')) }
    Assert-MeasurementLaneFree -OperationName 'wild roar windowed Vulkan process launch'
    Write-Host "ROAR-QA priority=BelowNormal unique_log=$LogPath view=$View stage=$Stage level=$Level tag=$Tag"
    $ErrorActionPreference = 'Continue'
    try {
        $qaArgs = @('--verbose', '--path', $ProjectPath, '--rendering-method', 'mobile', '--rendering-driver', 'vulkan', '--resolution', $View, '--windowed', '--log-file', $LogPath, '--script', 'res://tests/lingpet_wild_roar_vulkan_qa.gd', '--', "--view=$View", "--stage=$Stage", "--level=$Level", "--tag=$Tag")
        & $godotPath @qaArgs
        $qaExit = $LASTEXITCODE
    }
    finally { $ErrorActionPreference = 'Stop' }
    $lines = @(Get-Content -LiteralPath $LogPath -Encoding UTF8)
    $lines | Where-Object { $_ -match 'ROAR-QA' } | ForEach-Object { Write-Host $_ }
    if ($qaExit -ne 0) { throw "ROAR-QA engine exit=$qaExit" }
    if (@($lines | Where-Object { Test-GodotSeriousErrorLine -Line $_ }).Count -gt 0) { throw 'ROAR-QA emitted engine errors' }
    $marker = 'lingpet_wild_roar_vulkan_qa: ok'
    if (-not ($lines -match [regex]::Escape($marker))) { throw 'ROAR-QA terminal marker missing' }
    Write-Host "ROAR-QA wrapper passed: exit=0 marker='$marker' Vulkan $View stage=$Stage level=$Level"
}
finally {
    Restore-GodotValidationPriority -Context $validationPriorityContext
    [Diagnostics.Process]::GetCurrentProcess().PriorityClass = $originalPriority
}
