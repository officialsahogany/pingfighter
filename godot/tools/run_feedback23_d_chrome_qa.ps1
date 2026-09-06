param(
    [string]$GodotExe = '',
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path,
    [string]$OutputDir = '',
    [switch]$ReverseSwap,
    [switch]$ReverseFloor
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$caller = [Diagnostics.Process]::GetCurrentProcess()
$saved = $caller.PriorityClass
$context = $null
try {
    $laneFlag = Get-MeasurementLaneFlagPath
    if (Test-Path -LiteralPath $laneFlag) { Write-Output 'FB23_D_QA_WAIT measurement lane is busy' }
    while (Test-Path -LiteralPath $laneFlag) { Start-Sleep -Seconds 2 }
    $context = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'FB23 D chrome Vulkan QA' -AllowDuringPlay
    $caller.PriorityClass = 'BelowNormal'
    if ($caller.PriorityClass -ne 'BelowNormal') { throw 'BelowNormal priority verification failed' }
    $stamp = '{0}_{1}' -f $PID, [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff')
    if (-not $OutputDir) { $OutputDir = Join-Path $ProjectPath "../docs/qa_evidence/feedback23_d/run_$stamp" }
    New-Item -ItemType Directory -Force -Path $OutputDir | Out-Null
    $log = Join-Path $OutputDir "vulkan_$stamp.log"
    $exe = Resolve-GodotConsolePath -GodotExe $GodotExe
    $arguments = @('--path', $ProjectPath, '--windowed', '--resolution', '760x750', '--rendering-method', 'mobile', '--rendering-driver', 'vulkan', '--log-file', $log, '-s', 'res://tests/feedback23_d_chrome_smoke.gd', '--', '--live', "--output-dir=$OutputDir")
    if ($ReverseSwap) { $arguments += '--reverse-swap' }
    if ($ReverseFloor) { $arguments += '--reverse-floor' }
    Write-Output "FB23_D_QA_START priority=BelowNormal log=$log"
    $previous = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try { $output = & $exe @arguments 2>&1; $code = $LASTEXITCODE }
    finally { $ErrorActionPreference = $previous }
    $output | ForEach-Object { Write-Output $_ }
    $serious = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    if ($code -ne 0 -or $serious.Count -gt 0 -or -not (($output | Out-String).Contains('feedback23_d_chrome_smoke: ok'))) {
        throw "FB23 D QA RED exit=$code serious=$($serious.Count) log=$log"
    }
    $receipt = Get-Content -Raw -LiteralPath (Join-Path $OutputDir 'receipts.json') | ConvertFrom-Json
    if (-not $receipt.ok -or $receipt.captures.Count -ne 38 -or $receipt.cases -ne 253) { throw 'FB23 D incomplete capture/route receipts' }
    foreach ($file in $receipt.captures) { if (-not (Test-Path -LiteralPath (Join-Path $OutputDir $file))) { throw "Missing capture $file" } }
    Write-Output 'FB23_D_QA_WRAPPER_OK exit=0 serious=0 captures=38 cases=253 priority=BelowNormal'
}
finally {
    Restore-GodotValidationPriority -Context $context
    $caller.PriorityClass = $saved
    if ($caller.PriorityClass -ne $saved) { throw 'Caller priority restoration failed' }
}
