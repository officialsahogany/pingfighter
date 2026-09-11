param(
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path,
    [string]$OutputDir = '',
    [string]$GodotExe = '',
    [switch]$BaselineOnly,
    [switch]$ReverseStaticRedraw
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$priority = [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass
$guard = $null
try {
    $guard = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'D1 pillar retained Vulkan seal' -AllowDuringPlay
    [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass = 'BelowNormal'
    if ([System.Diagnostics.Process]::GetCurrentProcess().PriorityClass -ne 'BelowNormal') { throw 'D1 priority verification failed' }
    if (-not $OutputDir) { $OutputDir = Join-Path $ProjectPath '.godot/codex_artifacts/d1_pillar' }
    New-Item -ItemType Directory -Force -Path $OutputDir | Out-Null
    $log = Join-Path $OutputDir ("vulkan_{0}_{1}.log" -f $PID, [datetime]::UtcNow.ToString('yyyyMMddHHmmssfff'))
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    Assert-MeasurementLaneFree -OperationName 'D1 pillar retained Vulkan launch'
    $oldError = $ErrorActionPreference
    $fixtureArgs = @("--output-dir=$OutputDir")
    if ($BaselineOnly) { $fixtureArgs += '--baseline-only' }
    if ($ReverseStaticRedraw) { $fixtureArgs += '--reverse-static-redraw' }
    $ErrorActionPreference = 'Continue'
    try {
        $output = & $godot --path $ProjectPath --windowed --resolution 2020x1246 --rendering-method mobile --rendering-driver vulkan --log-file $log --script res://tools/pillar_hud_retained_visual_qa.gd -- @fixtureArgs 2>&1
        $code = $LASTEXITCODE
    } finally { $ErrorActionPreference = $oldError }
    $output | ForEach-Object { Write-Output $_.ToString() }
    Write-Output "D1_VULKAN_ENGINE_EXIT=$code"
    if ($code -ne 0 -or ($output -join "`n") -notmatch 'pillar_hud_retained_visual_qa: ok failures=0' -or @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() }).Count -gt 0) { throw "D1 Vulkan seal failed; log=$log" }
    Write-Output 'D1_VULKAN_SEAL_OK'
} finally {
    Restore-GodotValidationPriority -Context $guard
    [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass = $priority
}
