param([string]$LogPath = "", [string]$GodotExe = "")
# 사막화 날씨 넓은 전장(1334) 배치·잔여 실창 Vulkan QA (2026-09-20). 캡처는 docs/qa/sand_weather_wide_20260920/.
$ErrorActionPreference = 'Stop'
$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$originalPriority = [Diagnostics.Process]::GetCurrentProcess().PriorityClass
$validationPriorityContext = $null
try {
    [Diagnostics.Process]::GetCurrentProcess().PriorityClass = 'BelowNormal'
    $validationPriorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'sand weather wide windowed Vulkan QA' -AllowDuringPlay
    if ([Diagnostics.Process]::GetCurrentProcess().PriorityClass -ne 'BelowNormal') { throw 'QA must run BelowNormal' }
    $godotPath = Resolve-GodotConsolePath -GodotExe $GodotExe
    if (!$LogPath) {
        $logDir = Join-Path $ProjectPath 'codex_logs'
        if (-not (Test-Path -LiteralPath $logDir)) { New-Item -ItemType Directory -Path $logDir | Out-Null }
        $LogPath = Join-Path $logDir ("sand_weather_wide_qa_{0}_{1}.log" -f $PID, [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff'))
    }
    Assert-MeasurementLaneFree -OperationName 'sand weather wide windowed Vulkan process launch'
    Write-Host "SAND-QA priority=BelowNormal unique_log=$LogPath resolution=1334x750"
    $ErrorActionPreference = 'Continue'
    try {
        $qaArgs = @('--verbose', '--path', $ProjectPath, '--rendering-method', 'mobile', '--rendering-driver', 'vulkan', '--resolution', '1334x750', '--windowed', '--log-file', $LogPath, '--script', 'res://tests/sand_weather_wide_vulkan_qa.gd')
        & $godotPath @qaArgs
        $qaExit = $LASTEXITCODE
    }
    finally { $ErrorActionPreference = 'Stop' }
    if ($qaExit -ne 0) { throw "SAND-QA engine exit=$qaExit" }
    $lines = @(Get-Content -LiteralPath $LogPath -Encoding UTF8)
    if (@($lines | Where-Object { Test-GodotSeriousErrorLine -Line $_ }).Count -gt 0) { throw 'SAND-QA emitted engine errors' }
    $marker = 'sand_weather_wide_vulkan_qa: ok captures=3'
    if (-not ($lines -match [regex]::Escape($marker))) { throw 'SAND-QA terminal marker missing' }
    Write-Host "SAND-QA wrapper passed: exit=0 marker='$marker' Vulkan 1334x750"
}
finally {
    Restore-GodotValidationPriority -Context $validationPriorityContext
    [Diagnostics.Process]::GetCurrentProcess().PriorityClass = $originalPriority
}
