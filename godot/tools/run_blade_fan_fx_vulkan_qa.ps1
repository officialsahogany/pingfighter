param(
    [string]$GodotExe = '',
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
)

# 세린 월영참/혈영참 부채꼴 검기 BF-FX-1 픽셀 씰(부채꼴 영역 강한 임계 lit / 바깥 0 / 팔레트 우세 /
# 이전·이후 캡처)을 실창 Vulkan 으로 돌린다. 헤드리스 러너는 viper_blade_fan_fx_smoke 의 픽셀 레그를
# 건너뛰므로 이 래퍼가 그 레그의 정본이다. 캡처: godot/.godot/codex_logs/blade_fan_fx/*.png

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$context = $null
$originalPriority = [Diagnostics.Process]::GetCurrentProcess().PriorityClass
try {
    $context = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'Blade fan FX Vulkan QA' -AllowDuringPlay
    [Diagnostics.Process]::GetCurrentProcess().PriorityClass = 'BelowNormal'
    if ([Diagnostics.Process]::GetCurrentProcess().PriorityClass -ne 'BelowNormal') {
        throw 'Blade fan FX Vulkan QA could not verify BelowNormal priority.'
    }
    Write-Host 'Blade fan FX Vulkan QA: verified priority=BelowNormal'
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $logDir = Join-Path $ProjectPath '.godot\codex_logs'
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $tests = @('viper_blade_fan_fx_smoke')
    foreach ($test in $tests) {
        Assert-MeasurementLaneFree -OperationName "Blade fan FX Vulkan launch: $test"
        $log = Join-Path $logDir ('{0}_vulkan_{1}_{2}.log' -f $test, $PID, [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff'))
        $previous = $ErrorActionPreference
        try {
            $ErrorActionPreference = 'Continue'
            $raw = @(& $godot --path $ProjectPath --windowed --resolution 760x750 --rendering-method mobile --rendering-driver vulkan --log-file $log --script "res://tests/$test.gd" 2>&1)
            $code = $LASTEXITCODE
        }
        finally { $ErrorActionPreference = $previous }
        $lines = @($raw | ForEach-Object { $_.ToString() })
        $lines | Write-Output
        if ($code -ne 0 -or $lines -notcontains "${test}: ok" -or
            @($lines | Where-Object { Test-GodotSeriousErrorLine -Line $_ }).Count -gt 0 -or
            -not ($lines -match 'Vulkan')) {
            throw "Blade fan FX Vulkan QA failed (exit $code): $log"
        }
        Write-Host "BLADE_FAN_FX_VULKAN_TEST_OK test=$test log=$log"
    }
    Write-Host 'Blade fan FX Vulkan QA: ok tests=1'
}
finally {
    Restore-GodotValidationPriority -Context $context
    [Diagnostics.Process]::GetCurrentProcess().PriorityClass = $originalPriority
    if ([Diagnostics.Process]::GetCurrentProcess().PriorityClass -ne $originalPriority) {
        throw 'Blade fan FX Vulkan QA failed to restore caller priority.'
    }
}
