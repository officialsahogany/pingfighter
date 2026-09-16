param([string]$LogPath = "", [string]$GodotExe = "", [switch]$Wide)
# 건곤환문 포탈 흡입·반대편 상단 배출(WG-S1) 실창 Vulkan QA (2026-09-16). 캡처 → docs/qa/warp_gate_portal_suction_20260916/.
$ErrorActionPreference = 'Stop'
$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$originalPriority = [Diagnostics.Process]::GetCurrentProcess().PriorityClass
$validationPriorityContext = $null
try {
    [Diagnostics.Process]::GetCurrentProcess().PriorityClass = 'BelowNormal'
    $validationPriorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'warp gate portal suction windowed Vulkan QA' -AllowDuringPlay
    if ([Diagnostics.Process]::GetCurrentProcess().PriorityClass -ne 'BelowNormal') { throw 'QA must run BelowNormal' }
    $godotPath = Resolve-GodotConsolePath -GodotExe $GodotExe
    if (!$LogPath) { $LogPath = Join-Path $env:TEMP ("wg_qa_{0}_{1}.log" -f $PID, [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff')) }
    Assert-MeasurementLaneFree -OperationName 'warp gate portal suction windowed Vulkan process launch'
    $resolution = if ($Wide) { '1334x750' } else { '760x750' }
    Write-Host "WG-QA priority=BelowNormal unique_log=$LogPath resolution=$resolution"
    $ErrorActionPreference = 'Continue'
    try {
        $qaArgs = @('--verbose', '--path', $ProjectPath, '--rendering-method', 'mobile', '--rendering-driver', 'vulkan', '--resolution', $resolution, '--windowed', '--log-file', $LogPath, '--script', 'res://tests/warp_gate_portal_suction_vulkan_qa.gd')
        if ($Wide) { $qaArgs += @('--', '--wg-wide') }
        & $godotPath @qaArgs
        $qaExit = $LASTEXITCODE
    }
    finally { $ErrorActionPreference = 'Stop' }
    if ($qaExit -ne 0) { throw "WG-QA engine exit=$qaExit" }
    $lines = @(Get-Content -LiteralPath $LogPath -Encoding UTF8)
    if (@($lines | Where-Object { Test-GodotSeriousErrorLine -Line $_ }).Count -gt 0) { throw 'WG-QA emitted engine errors' }
    $marker = if ($Wide) { 'warp_gate_portal_suction_vulkan_qa: ok captures=4wide' } else { 'warp_gate_portal_suction_vulkan_qa: ok captures=4' }
    if (-not ($lines -match [regex]::Escape($marker))) { throw 'WG-QA terminal marker missing' }
    Write-Host "WG-QA wrapper passed: exit=0 marker='$marker' Vulkan $resolution"
}
finally {
    Restore-GodotValidationPriority -Context $validationPriorityContext
    [Diagnostics.Process]::GetCurrentProcess().PriorityClass = $originalPriority
}
