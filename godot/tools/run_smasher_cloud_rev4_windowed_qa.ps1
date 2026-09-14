param(
    [string]$GodotExe = '',
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$priorityContext = $null
$previousOutput = $env:HAN_PIXEL_QA_OUTPUT
$qaName = 'smasher_cloud_rev4_windowed_qa'
try {
    $priorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'Han Miryang pixel motion Vulkan QA' -AllowDuringPlay
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $runToken = '{0}_{1}' -f $PID, [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff')
    $outputDir = Join-Path $ProjectPath ('.tmp\smasher_cloud_rev4_' + $runToken)
    New-Item -ItemType Directory -Path $outputDir -Force | Out-Null
    $env:HAN_PIXEL_QA_OUTPUT = $outputDir
    $logPath = Join-Path $outputDir 'godot.log'
    Assert-MeasurementLaneFree -OperationName 'Han pixel motion Vulkan launch'
    $previousPreference = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $output = & $godot --path $ProjectPath --windowed --resolution 760x750 --rendering-method forward_plus --rendering-driver vulkan --log-file $logPath -s ('res://tests/' + $qaName + '.gd') -- --cloud-rev4 2>&1
        $exitCode = $LASTEXITCODE
    } finally {
        $ErrorActionPreference = $previousPreference
    }
    $output | Where-Object { $_.ToString() -match '^(Godot Engine|Vulkan|pixel live (leg|hit):|smasher_cloud_rev4_windowed_qa:|NR_ART1_CAPTURE|captures:|ERROR:|SCRIPT ERROR:)' } | ForEach-Object { Write-Host $_ }
    $text = $output | Out-String
    $errors = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    if ($exitCode -ne 0 -or $errors.Count -gt 0 -or -not $text.Contains($qaName + ': ok')) {
        throw "Han pixel motion QA failed (exit=$exitCode); preserved log: $logPath"
    }
    $required = @('ground_idle.png','nimbus_flight.png','flight_left_wall.png','flight_right_wall.png','ground_left_wall.png','ground_right_wall.png','runtime_frames.json')
    foreach ($name in $required) {
        if (-not (Test-Path -LiteralPath (Join-Path $outputDir $name))) { throw "Missing capture: $name" }
    }
    Write-Host "Han pixel motion Vulkan QA passed: $outputDir"
} finally {
    $env:HAN_PIXEL_QA_OUTPUT = $previousOutput
    Restore-GodotValidationPriority -Context $priorityContext
}
