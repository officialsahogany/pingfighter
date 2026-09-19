param(
    [string]$GodotExe = '',
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$priorityContext = $null
$previousOutput = $env:SERIN_PAINTED_QA_OUTPUT
$qaName = 'serin_painted_windowed_qa'
try {
    $priorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'Serin painted realign Vulkan QA' -AllowDuringPlay
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $runToken = '{0}_{1}' -f $PID, [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff')
    $outputDir = Join-Path $ProjectPath ('.tmp\serin_painted_' + $runToken)
    New-Item -ItemType Directory -Path $outputDir -Force | Out-Null
    $env:SERIN_PAINTED_QA_OUTPUT = $outputDir
    $logPath = Join-Path $outputDir 'godot.log'
    Assert-MeasurementLaneFree -OperationName 'Serin painted Vulkan launch'
    $previousPreference = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $output = & $godot --path $ProjectPath --windowed --resolution 760x750 --rendering-method forward_plus --rendering-driver vulkan --log-file $logPath -s ('res://tests/' + $qaName + '.gd') 2>&1
        $exitCode = $LASTEXITCODE
    } finally {
        $ErrorActionPreference = $previousPreference
    }
    $output | Where-Object { $_.ToString() -match '^(Godot Engine|Vulkan|SERIN_CAPTURE|serin_painted_windowed_qa:|captures:|ERROR:|SCRIPT ERROR:)' } | ForEach-Object { Write-Host $_ }
    $text = $output | Out-String
    $errors = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    if ($exitCode -ne 0 -or $errors.Count -gt 0 -or -not $text.Contains($qaName + ': ok')) {
        throw "Serin painted QA failed (exit=$exitCode); preserved log: $logPath"
    }
    $required = @('idle.png','run_left.png','run_right.png','attack_left.png','attack_right.png','runtime_frames.json')
    foreach ($name in $required) {
        if (-not (Test-Path -LiteralPath (Join-Path $outputDir $name))) { throw "Missing capture: $name" }
    }
    Write-Host "Serin painted Vulkan QA passed: $outputDir"
} finally {
    $env:SERIN_PAINTED_QA_OUTPUT = $previousOutput
    Restore-GodotValidationPriority -Context $priorityContext
}
