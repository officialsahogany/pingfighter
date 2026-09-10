param(
    [string]$GodotExe = '',
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path,
    [string]$OutputRoot = '',
    [switch]$RedOutline
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$context = $null
try {
    $context = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'MI-E Vulkan palette QA' -AllowDuringPlay
    if (-not $context.Demoted) {
        $context = [pscustomobject]@{ Demoted = $true; OriginalPriorityClass = [Diagnostics.Process]::GetCurrentProcess().PriorityClass }
        [Diagnostics.Process]::GetCurrentProcess().PriorityClass = 'BelowNormal'
    }
    if ([Diagnostics.Process]::GetCurrentProcess().PriorityClass -ne 'BelowNormal') { throw 'MI-E requires verified BelowNormal priority' }
    Write-Host 'Verified validation priority: BelowNormal'
    $token = '{0}_{1}' -f $PID, [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff')
    if (-not $OutputRoot) { $OutputRoot = Join-Path $ProjectPath ('.godot/codex_logs/mi_e_' + $token) }
    $runDir = Join-Path $OutputRoot $token
    New-Item -ItemType Directory -Path $runDir -Force | Out-Null
    $logPath = Join-Path $runDir 'godot.log'
    $qaArgs = @('--path', $ProjectPath, '--windowed', '--resolution', '1920x1080', '--rendering-method', 'mobile', '--rendering-driver', 'vulkan', '--log-file', $logPath, '--script', 'res://tests/main_menu_mi_e_palette_smoke.gd', '--', ('--mi-e-capture-dir=' + $runDir))
    if ($RedOutline) { $qaArgs += '--mi-e-red-outline' }
    Assert-MeasurementLaneFree -OperationName 'MI-E Vulkan process launch'
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $oldPreference = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $output = & $godot @qaArgs 2>&1
        $exitCode = $LASTEXITCODE
    } finally { $ErrorActionPreference = $oldPreference }
    $output | ForEach-Object { Write-Host $_ }
    $output | Out-String | Set-Content -LiteralPath (Join-Path $runDir 'wrapper_output.log') -Encoding UTF8
    Write-Host "MI-E evidence: $runDir; engine exit=$exitCode"
    $errors = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    if ($exitCode -ne 0 -or $errors.Count -gt 0 -or -not (($output | Out-String).Contains('main_menu_mi_e_palette_smoke: ok'))) {
        throw 'MI-E Vulkan palette QA failed; evidence preserved'
    }
    Write-Host 'MI-E Vulkan palette QA passed.'
} finally { Restore-GodotValidationPriority -Context $context }
