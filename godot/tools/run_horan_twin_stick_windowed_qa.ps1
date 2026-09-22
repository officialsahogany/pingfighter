param(
    [string]$GodotExe = '',
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$priorityContext = $null
$previousOutput = $env:HORAN_TWIN_STICK_QA_OUTPUT
$qaName = 'horan_twin_stick_windowed_qa'
try {
    $priorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'Horan twin-stick aim Vulkan QA' -AllowDuringPlay
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $runToken = '{0}_{1}' -f $PID, [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff')
    $outputDir = Join-Path $ProjectPath ('.tmp\horan_twin_stick_' + $runToken)
    New-Item -ItemType Directory -Path $outputDir -Force | Out-Null
    $env:HORAN_TWIN_STICK_QA_OUTPUT = $outputDir
    $logPath = Join-Path $outputDir 'godot.log'
    Assert-MeasurementLaneFree -OperationName 'Horan twin-stick Vulkan launch'
    $previousPreference = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $output = & $godot --path $ProjectPath --windowed --resolution 760x750 --rendering-method forward_plus --rendering-driver vulkan --log-file $logPath -s ('res://tests/' + $qaName + '.gd') 2>&1
        $exitCode = $LASTEXITCODE
    } finally {
        $ErrorActionPreference = $previousPreference
    }
    $output | Where-Object { $_.ToString() -match '^(Godot Engine|Vulkan|HORAN_CAPTURE|HORAN_OVERLAY|horan_twin_stick_windowed_qa:|captures:|ERROR:|SCRIPT ERROR:)' } | ForEach-Object { Write-Host $_ }
    $text = $output | Out-String
    $errors = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    if ($exitCode -ne 0 -or $errors.Count -gt 0 -or -not $text.Contains($qaName + ': ok')) {
        throw "Horan twin-stick QA failed (exit=$exitCode); preserved log: $logPath"
    }
    $required = @('aim_idle_center.png','aim_idle_left.png','aim_idle_right.png','aim_walk_left_right.png','aim_walk_right_left.png','fire_recoil.png','dash_sprint_left_hold.png','dash_recovery_mid.png','club_strike_right.png','runtime_frames.json')
    foreach ($name in $required) {
        if (-not (Test-Path -LiteralPath (Join-Path $outputDir $name))) { throw "Missing capture: $name" }
    }
    Write-Host "Horan twin-stick Vulkan QA passed: $outputDir"
} finally {
    $env:HORAN_TWIN_STICK_QA_OUTPUT = $previousOutput
    Restore-GodotValidationPriority -Context $priorityContext
}
