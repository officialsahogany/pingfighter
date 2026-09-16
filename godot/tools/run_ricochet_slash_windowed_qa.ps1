param([string]$GodotExe = '', [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path, [switch]$IconsOnly, [switch]$Rs2, [switch]$Rs4, [switch]$Rs5, [switch]$Rs6, [switch]$Fx1, [switch]$Fx2, [switch]$Rs7, [switch]$Rs8, [switch]$Rs11, [switch]$AudioSmoke)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$priority = $null
try {
    $priority = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'RS-1 windowed Vulkan QA' -AllowDuringPlay
    $engine = Resolve-GodotConsolePath -GodotExe $GodotExe
    $qaScript = if ($IconsOnly) { 'res://tools/ricochet_slash_icon_qa.gd' } else { 'res://tools/ricochet_slash_windowed_qa.gd' }
    $terminal = if ($IconsOnly) { 'ricochet_slash_icon_qa: ok' } else { 'ricochet_slash_windowed_qa: ok' }
    $qaArgs = if ($Rs11 -and -not $IconsOnly) { @('--', '--rs11') } elseif ($Rs8 -and -not $IconsOnly) { @('--', '--rs8') } elseif ($Rs7 -and -not $IconsOnly) { @('--', '--rs7') } elseif ($Fx2 -and -not $IconsOnly) { @('--', '--fx2') } elseif ($Fx1 -and -not $IconsOnly) { @('--', '--fx1') } elseif ($Rs6 -and -not $IconsOnly) { @('--', '--rs6') } elseif ($Rs5 -and -not $IconsOnly) { @('--', '--rs5') } elseif ($Rs4 -and -not $IconsOnly) { @('--', '--rs4') } elseif ($Rs2 -and -not $IconsOnly) { @('--', '--rs2') } else { @() }
    $log = Join-Path $ProjectPath ('.godot/rs1_windowed_{0}_{1}.log' -f $PID, [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff'))
    if ($AudioSmoke) {
        $qaScript = 'res://tests/viper_ricochet_slash_smoke.gd'
        $terminal = 'viper_ricochet_slash_smoke: ok'
        $qaArgs = @()
    }
    Assert-MeasurementLaneFree -OperationName 'RS-1 windowed Vulkan launch'
    $previousError = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $output = & $engine --path $ProjectPath --windowed --resolution 760x750 --rendering-method mobile --log-file $log --script $qaScript --quit-after 900 @qaArgs 2>&1
        $engineExit = $LASTEXITCODE
    } finally { $ErrorActionPreference = $previousError }
    $output | ForEach-Object { Write-Output $_ }
    $errors = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    if ($engineExit -ne 0 -or $errors.Count -gt 0 -or -not ($output -join "`n").Contains($terminal)) { throw 'RS-1 windowed QA failed' }
    Write-Output 'RS1_WINDOWED_QA_PASS exit=0 Vulkan 760x750'
} finally { Restore-GodotValidationPriority -Context $priority }
