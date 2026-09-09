param(
    [string]$GodotExe = '',
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path,
    [ValidateSet('small', 'large')][string]$Size = 'large'
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$priorityContext = $null
$oldSize = $env:VICTORY_MAP_QA_SIZE
$oldOutput = $env:VICTORY_MAP_QA_OUTPUT
try {
    $priorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'Victory reward result map preview Vulkan QA' -AllowDuringPlay
    $runId = '{0}_{1}_{2}' -f $Size, $PID, [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff')
    $outputDir = Join-Path $ProjectPath ('.godot/victory_map_evidence/' + $runId)
    New-Item -ItemType Directory -Force $outputDir | Out-Null
    $env:VICTORY_MAP_QA_SIZE = $Size
    $env:VICTORY_MAP_QA_OUTPUT = $outputDir
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    Assert-MeasurementLaneFree -OperationName 'Victory reward result map preview launch'
    $previousErrorAction = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $output = & $godot --path $ProjectPath --windowed --rendering-method mobile --rendering-driver vulkan --log-file (Join-Path $outputDir 'engine.log') -s res://tools/victory_reward_result_map_preview_visual_qa.gd 2>&1
        $exitCode = $LASTEXITCODE
    } finally { $ErrorActionPreference = $previousErrorAction }
    $output | Set-Content -Encoding UTF8 (Join-Path $outputDir 'output.log')
    $output | ForEach-Object { Write-Host $_ }
    $errors = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    if ($exitCode -ne 0 -or $errors.Count -gt 0 -or -not (($output | Out-String).Contains('victory_reward_result_map_preview_visual_qa: ok'))) {
        throw "Victory map QA failed: exit=$exitCode errors=$($errors.Count) evidence=$outputDir"
    }
    Write-Host "Victory reward result map preview Vulkan QA passed: $outputDir"
} finally {
    $env:VICTORY_MAP_QA_SIZE = $oldSize
    $env:VICTORY_MAP_QA_OUTPUT = $oldOutput
    Restore-GodotValidationPriority -Context $priorityContext
}
