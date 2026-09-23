param(
    [string]$GodotExe = '',
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$priorityContext = $null
$previousOutput = $env:HORAN_WEAPON_OVERLAY_QA_OUTPUT
$qaName = 'horan_weapon_overlay_windowed_qa'
try {
    $priorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'Horan weapon overlay Vulkan QA' -AllowDuringPlay
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $runToken = '{0}_{1}' -f $PID, [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff')
    $outputDir = Join-Path $ProjectPath ('.tmp\horan_weapon_overlay_' + $runToken)
    New-Item -ItemType Directory -Path $outputDir -Force | Out-Null
    $env:HORAN_WEAPON_OVERLAY_QA_OUTPUT = $outputDir
    $logPath = Join-Path $outputDir 'godot.log'
    Assert-MeasurementLaneFree -OperationName 'Horan weapon overlay Vulkan launch'
    $previousPreference = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $output = & $godot --path $ProjectPath --windowed --resolution 760x750 --rendering-method forward_plus --rendering-driver vulkan --log-file $logPath -s ('res://tests/' + $qaName + '.gd') 2>&1
        $exitCode = $LASTEXITCODE
    } finally {
        $ErrorActionPreference = $previousPreference
    }
    $output | Where-Object { $_.ToString() -match '^(Godot Engine|Vulkan|HORAN_CAPTURE|HORAN_OVERLAY|horan_weapon_overlay_windowed_qa:|ERROR:|SCRIPT ERROR:)' } | ForEach-Object { Write-Host $_ }
    $text = $output | Out-String
    $errors = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    if ($exitCode -ne 0 -or $errors.Count -gt 0 -or -not $text.Contains($qaName + ': ok')) {
        throw "Horan weapon overlay QA failed (exit=$exitCode); preserved log: $logPath"
    }
    $required = @('pistol_aim_center.png','pistol_aim_right.png','commando_pistol_aim_center.png','commando_pistol_aim_right.png','ak47_aim_center.png','ak47_aim_right.png','net_gun_aim_center.png','net_gun_aim_right.png','fire_support_aim_center.png','fire_support_aim_right.png','bazooka_aim_center.png','bazooka_aim_right.png','bowling_trap_aim_center.png','bowling_trap_aim_right.png','suicide_drone_aim_center.png','suicide_drone_aim_right.png','runtime_frames.json')
    foreach ($name in $required) {
        if (-not (Test-Path -LiteralPath (Join-Path $outputDir $name))) { throw "Missing capture: $name" }
    }
    Write-Host "Horan weapon overlay Vulkan QA passed: $outputDir"
} finally {
    $env:HORAN_WEAPON_OVERLAY_QA_OUTPUT = $previousOutput
    Restore-GodotValidationPriority -Context $priorityContext
}
