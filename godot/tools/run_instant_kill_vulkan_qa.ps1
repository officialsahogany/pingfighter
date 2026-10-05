param([string]$LogPath = "", [string]$GodotExe = "", [string]$View = "1920x1080", [int]$Stage = 1, [string]$Tag = "", [ValidateSet("shield", "rock")][string]$Scenario = "shield", [switch]$Final)
# 즉살 연출 실창 Vulkan QA (2026-10-05). 캡처 → godot/.godot/instant_kill_qa/.
$ErrorActionPreference = 'Stop'
$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$originalPriority = [Diagnostics.Process]::GetCurrentProcess().PriorityClass
$validationPriorityContext = $null
try {
    [Diagnostics.Process]::GetCurrentProcess().PriorityClass = 'BelowNormal'
    $validationPriorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'instant kill windowed Vulkan QA' -AllowDuringPlay
    if ([Diagnostics.Process]::GetCurrentProcess().PriorityClass -ne 'BelowNormal') { throw 'QA must run BelowNormal' }
    $godotPath = Resolve-GodotConsolePath -GodotExe $GodotExe
    if (!$LogPath) { $LogPath = Join-Path $env:TEMP ("instant_kill_qa_{0}_{1}.log" -f $PID, [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff')) }
    Assert-MeasurementLaneFree -OperationName 'instant kill windowed Vulkan process launch'
    Write-Host "KILL-QA priority=BelowNormal unique_log=$LogPath view=$View stage=$Stage tag=$Tag scenario=$Scenario final=$Final"
    $ErrorActionPreference = 'Continue'
    try {
        $qaArgs = @('--verbose', '--path', $ProjectPath, '--rendering-method', 'mobile', '--rendering-driver', 'vulkan', '--resolution', $View, '--windowed', '--log-file', $LogPath, '--script', 'res://tests/instant_kill_vulkan_qa.gd', '--', "--view=$View", "--stage=$Stage", "--tag=$Tag", "--scenario=$Scenario", ("--final=" + [int][bool]$Final))
        & $godotPath @qaArgs
        $qaExit = $LASTEXITCODE
    }
    finally { $ErrorActionPreference = 'Stop' }
    $lines = @(Get-Content -LiteralPath $LogPath -Encoding UTF8)
    $lines | Where-Object { $_ -match 'KILL-QA' } | ForEach-Object { Write-Host $_ }
    if ($qaExit -ne 0) { throw "KILL-QA engine exit=$qaExit" }
    if (@($lines | Where-Object { Test-GodotSeriousErrorLine -Line $_ }).Count -gt 0) { throw 'KILL-QA emitted engine errors' }
    $marker = 'instant_kill_vulkan_qa: ok'
    if (-not ($lines -match [regex]::Escape($marker))) { throw 'KILL-QA terminal marker missing' }
    Write-Host "KILL-QA wrapper passed: exit=0 marker='$marker' Vulkan $View stage=$Stage"
}
finally {
    Restore-GodotValidationPriority -Context $validationPriorityContext
    [Diagnostics.Process]::GetCurrentProcess().PriorityClass = $originalPriority
}
