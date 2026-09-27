param([Parameter(Mandatory = $true)][string]$SetPath, [string]$GodotExe = '', [switch]$ReverseNoChestRect, [switch]$Production, [string]$OutputSuffix = '')
$ErrorActionPreference = 'Stop'
$projectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$setFull = (Resolve-Path -LiteralPath $SetPath).Path
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$taskProcess = [System.Diagnostics.Process]::GetCurrentProcess()
$taskPriority = $taskProcess.PriorityClass
$validationContext = $null
try {
    $validationContext = Assert-NoInteractiveGodotGame -ProjectPath $projectPath -OperationName 'Byeori Live2D candidate Vulkan QA' -AllowDuringPlay
    $taskProcess.PriorityClass = 'BelowNormal'
    if ($taskProcess.PriorityClass -ne 'BelowNormal') { throw 'BelowNormal verification failed' }
    $logDir = Split-Path -Parent $setFull
    $taskLog = Join-Path $logDir ('vulkan_{0}_{1}.log' -f $PID, [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff'))
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $qaArgs = @('--path', $projectPath, '--windowed', '--rendering-method', 'forward_plus', '--rendering-driver', 'vulkan', '--log-file', $taskLog, '-s', 'res://tests/byeori_live2d_candidate_qa.gd', '--', '--visual-qa', "--set=$setFull")
    if ($ReverseNoChestRect) { $qaArgs += '--reverse-no-chest-rect' }
    if ($Production) { $qaArgs += '--production' }
    if ($OutputSuffix) { $qaArgs += "--output-suffix=$OutputSuffix" }
    $ErrorActionPreference = 'Continue'
    try { $taskOutput = & $godot @qaArgs 2>&1; $taskExit = $LASTEXITCODE }
    finally { $ErrorActionPreference = 'Stop' }
    $taskOutput | ForEach-Object { Write-Host $_ }
    $outputText = $taskOutput | Out-String
    $serious = @($taskOutput | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    if ($taskExit -ne 0 -or $serious.Count -gt 0 -or -not $outputText.Contains('byeori_live2d_candidate_qa: pass')) {
        throw "Byeori candidate QA failed: exit=$taskExit; serious=$($serious.Count); log=$taskLog"
    }
    Write-Host "BYEORI LIVE2D CANDIDATE VULKAN WRAPPER PASS; exit=0; log=$taskLog"
}
finally {
    Restore-GodotValidationPriority -Context $validationContext
    $taskProcess.PriorityClass = $taskPriority
}
