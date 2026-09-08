param(
    [string]$GodotExe = '',
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path,
    [ValidateSet('760x750', '2020x1246')][string]$Resolution = '760x750'
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$context = $null
$caller = [Diagnostics.Process]::GetCurrentProcess()
$originalPriority = $caller.PriorityClass
try {
    $context = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'Ember Batch 3 Vulkan QA' -AllowDuringPlay
    $caller.PriorityClass = [Diagnostics.ProcessPriorityClass]::BelowNormal
    $caller.Refresh()
    if ($caller.PriorityClass -ne [Diagnostics.ProcessPriorityClass]::BelowNormal) { throw 'QA priority verification failed' }
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $logDir = Join-Path $ProjectPath '.godot/codex_logs'
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $log = Join-Path $logDir ('ember_batch3_{0}_{1}.log' -f $PID, [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff'))
    Assert-MeasurementLaneFree -OperationName 'Ember Batch 3 Vulkan process launch'
    $ErrorActionPreference = 'Continue'
    $output = & $godot --path $ProjectPath --windowed --resolution $Resolution --rendering-method mobile --rendering-driver vulkan --log-file $log -s res://tools/ember_scoreboard_currency_visual_qa.gd 2>&1
    $engineExit = $LASTEXITCODE
    $ErrorActionPreference = 'Stop'
    $output | ForEach-Object { Write-Host $_ }
    $errors = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    if ($engineExit -ne 0 -or $errors.Count -gt 0 -or -not (($output | Out-String).Contains('ember_scoreboard_currency_visual_qa: ok'))) {
        throw "Ember Batch 3 Vulkan QA failed engine_exit=$engineExit errors=$($errors.Count) log=$log"
    }
    Write-Host "Ember Batch 3 Vulkan QA passed ($Resolution) engine_exit=$engineExit priority=BelowNormal log=$log"
}
finally {
    Restore-GodotValidationPriority -Context $context
    $caller.PriorityClass = $originalPriority
    $caller.Dispose()
}
