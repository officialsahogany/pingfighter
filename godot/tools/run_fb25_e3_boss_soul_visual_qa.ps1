param(
    [string]$GodotExe = '',
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$validationPriorityContext = $null
try {
    $validationPriorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'FB25 E3 Boss soul Vulkan QA' -AllowDuringPlay
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $logDirectory = Join-Path $ProjectPath '.godot/codex_logs'
    New-Item -ItemType Directory -Force -Path $logDirectory | Out-Null
    $logPath = Join-Path $logDirectory ('fb25_e3_soul_qa_{0}_{1}.log' -f $PID, [datetime]::UtcNow.ToString('yyyyMMddHHmmssfff'))
    Assert-MeasurementLaneFree -OperationName 'FB25 E3 Soul Vulkan process launch'
    $savedErrorAction = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $output = & $godot --path $ProjectPath --windowed --resolution 2020x1246 --rendering-method mobile --rendering-driver vulkan --log-file $logPath -s res://tools/fb25_e3_boss_soul_visual_qa.gd 2>&1
        $engineExit = $LASTEXITCODE
    }
    finally { $ErrorActionPreference = $savedErrorAction }
    $output | ForEach-Object { Write-Host $_ }
    Write-Host "FB25_E3_ENGINE_EXIT=$engineExit LOG=$logPath"
    $errors = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    if ($engineExit -ne 0 -or $errors.Count -gt 0 -or ($output | Out-String) -notmatch 'fb25_e3_boss_soul_visual_qa: ok') {
        throw 'FB25 E3 Boss soul Vulkan QA did not pass'
    }
    Write-Host 'FB25 E3 Boss soul Vulkan QA passed.'
}
finally { Restore-GodotValidationPriority -Context $validationPriorityContext }
