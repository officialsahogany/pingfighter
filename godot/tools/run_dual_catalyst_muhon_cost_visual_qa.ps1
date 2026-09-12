param(
    [string]$GodotExe = '',
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$validationPriorityContext = $null
$caller = [Diagnostics.Process]::GetCurrentProcess()
$originalPriority = $caller.PriorityClass
try {
    $validationPriorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'DC1 Vulkan capture' -AllowDuringPlay
    $caller.PriorityClass = 'BelowNormal'
    if ($caller.PriorityClass -ne 'BelowNormal') { throw 'DC1 priority demotion failed' }
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $logDir = Join-Path $ProjectPath '.godot/codex_logs'
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $logPath = Join-Path $logDir ('dc1_visual_{0}_{1}.log' -f $PID, [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff'))
    Assert-MeasurementLaneFree -OperationName 'DC1 Vulkan launch'
    $oldErrorAction = $ErrorActionPreference
    try {
        $ErrorActionPreference = 'Continue'
        $output = & $godot --path $ProjectPath --windowed --rendering-method mobile --rendering-driver vulkan --log-file $logPath -s res://tools/dual_catalyst_muhon_cost_visual_qa.gd 2>&1
        $code = $LASTEXITCODE
    } finally {
        $ErrorActionPreference = $oldErrorAction
    }
    $output | ForEach-Object { Write-Host $_ }
    $errors = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    if ($code -ne 0 -or $errors.Count -gt 0 -or -not ($output | Out-String).Contains('dual_catalyst_muhon_cost_visual_qa: ok')) {
        throw "DC1 Vulkan failed: exit=$code errors=$($errors.Count) log=$logPath"
    }
    Write-Host "DC1 Vulkan visual QA passed. Log: $logPath"
} finally {
    Restore-GodotValidationPriority -Context $validationPriorityContext
    $caller.PriorityClass = $originalPriority
}
