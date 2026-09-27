param([string]$GodotExe = '', [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$priority = $null
try {
    $priority = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'Yeonmyo Vision Bonghongwe windowed Vulkan QA' -AllowDuringPlay
    $engine = Resolve-GodotConsolePath -GodotExe $GodotExe
    $qaScript = 'res://tests/yeonmyo_vision_bonghongwe_visual_qa.gd'
    $terminal = 'yeonmyo_vision_bonghongwe_visual_qa: ok'
    $log = Join-Path $ProjectPath ('.godot/yeonmyo_vision_bonghongwe_windowed_{0}_{1}.log' -f $PID, [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff'))
    Assert-MeasurementLaneFree -OperationName 'Yeonmyo Vision Bonghongwe windowed Vulkan launch'
    $previousError = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $output = & $engine --path $ProjectPath --windowed --resolution 1100x750 --log-file $log --script $qaScript --quit-after 900 2>&1
        $engineExit = $LASTEXITCODE
    } finally { $ErrorActionPreference = $previousError }
    $output | ForEach-Object { Write-Output $_ }
    $errors = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    if ($engineExit -ne 0 -or $errors.Count -gt 0 -or -not ($output -join "`n").Contains($terminal)) { throw 'Yeonmyo Vision Bonghongwe windowed QA failed' }
    Write-Output 'YEONMYO_VISION_BONGHONGWE_WINDOWED_QA_PASS exit=0 Vulkan 1100x750'
} finally { Restore-GodotValidationPriority -Context $priority }
