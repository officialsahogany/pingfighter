param(
    [string]$GodotExe = '',
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$priorityContext = $null
$previousOutput = $env:HORAN_FIELD_ART_QA_OUTPUT
$qaName = 'commando_hwangyeok_field_art_windowed_qa'
try {
    $priorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'Horan field art Vulkan QA' -AllowDuringPlay
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $runToken = '{0}_{1}' -f $PID, [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff')
    $outputDir = Join-Path $ProjectPath ('.tmp\horan_field_art_' + $runToken)
    New-Item -ItemType Directory -Path $outputDir -Force | Out-Null
    $env:HORAN_FIELD_ART_QA_OUTPUT = $outputDir
    $logPath = Join-Path $outputDir 'godot.log'
    Assert-MeasurementLaneFree -OperationName 'Horan field art Vulkan launch'
    $previousPreference = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $output = & $godot --path $ProjectPath --windowed --resolution 760x750 --rendering-method forward_plus --rendering-driver vulkan --log-file $logPath -s ('res://tests/' + $qaName + '.gd') 2>&1
        $exitCode = $LASTEXITCODE
    } finally {
        $ErrorActionPreference = $previousPreference
    }
    $output | Where-Object { $_.ToString() -match '^(Godot Engine|Vulkan|commando_hwangyeok_field_art_windowed_qa:|ERROR:|SCRIPT ERROR:)' } | ForEach-Object { Write-Host $_ }
    $text = $output | Out-String
    $errors = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    if ($exitCode -ne 0 -or $errors.Count -gt 0 -or -not $text.Contains($qaName + ': ok')) {
        throw "Horan field art QA failed (exit=$exitCode); preserved log: $logPath"
    }
    $required = @('firebird_poses.png','firebird_flap_f0.png','firebird_flap_f3.png','bazooka_shell_up.png','bicha_only.png','bicha_over_released_shell.png','shell_shadow_release.png','shell_shadow_landing.png','bicha_hanji_wind.png','trap_installed.png','trap_capturing.png','trap_launch.png','in_game_scale_board.png','field_art_metrics.json')
    foreach ($name in $required) {
        if (-not (Test-Path -LiteralPath (Join-Path $outputDir $name))) { throw "Missing capture: $name" }
    }
    Write-Host "Horan field art Vulkan QA passed: $outputDir"
} finally {
    $env:HORAN_FIELD_ART_QA_OUTPUT = $previousOutput
    Restore-GodotValidationPriority -Context $priorityContext
}
