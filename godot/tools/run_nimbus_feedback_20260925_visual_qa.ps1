param([string]$LogDir = "", [string]$GodotExe = "", [ValidateSet('all', 'hud', 'field', 'card_tooltips')][string]$OnlyRoute = 'all')
# 사용자 2026-09-25 근두운 7건 실창 Vulkan 캡처: --hud(2020x1246, 이륙 카드 링) 와 전장(760x750, 활주 궤적·궤적 1개 소비·장막 흩어짐).
# 캡처는 res://.godot/claude_captures/nimbus_feedback_20260925/ (추적 안 됨).
$ErrorActionPreference = 'Stop'
$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$originalPriority = [Diagnostics.Process]::GetCurrentProcess().PriorityClass
$validationPriorityContext = $null
try {
    [Diagnostics.Process]::GetCurrentProcess().PriorityClass = 'BelowNormal'
    $validationPriorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'Nimbus feedback 2026-09-25 windowed Vulkan QA' -AllowDuringPlay
    if ([Diagnostics.Process]::GetCurrentProcess().PriorityClass -ne 'BelowNormal') { throw 'QA must run BelowNormal' }
    $godotPath = Resolve-GodotConsolePath -GodotExe $GodotExe
    if (!$LogDir) { $LogDir = $env:TEMP }
    $routes = @(
        @{ Name = 'hud'; Resolution = '2020x1246'; Args = @('--', '--hud'); Marker = 'nimbus_feedback_20260925_visual_qa: ok route=hud captures=2' },
        @{ Name = 'field'; Resolution = '760x750'; Args = @(); Marker = 'nimbus_feedback_20260925_visual_qa: ok route=field captures=5' },
        @{ Name = 'card_tooltips'; Resolution = '1300x420'; Args = @('--', '--card-tooltips'); Marker = 'nimbus_feedback_20260925_visual_qa: ok route=card_tooltips captures=6' }
    )
    foreach ($route in @($routes | Where-Object { $OnlyRoute -eq 'all' -or $_.Name -eq $OnlyRoute })) {
        $logPath = Join-Path $LogDir ("nimbus_feedback_qa_{0}_{1}_{2}.log" -f $route.Name, $PID, [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff'))
        Assert-MeasurementLaneFree -OperationName ("Nimbus feedback QA {0} process launch" -f $route.Name)
        Write-Host ("NIMBUS-QA route={0} priority=BelowNormal unique_log={1}" -f $route.Name, $logPath)
        $ErrorActionPreference = 'Continue'
        try {
            $qaArgs = @('--verbose', '--path', $ProjectPath, '--rendering-method', 'mobile', '--rendering-driver', 'vulkan', '--resolution', $route.Resolution, '--windowed', '--log-file', $logPath, '--script', 'res://tools/nimbus_feedback_20260925_visual_qa.gd') + $route.Args
            & $godotPath @qaArgs
            $qaExit = $LASTEXITCODE
        }
        finally { $ErrorActionPreference = 'Stop' }
        if ($qaExit -ne 0) { throw ("NIMBUS-QA {0} engine exit={1}" -f $route.Name, $qaExit) }
        $lines = @(Get-Content -LiteralPath $logPath -Encoding UTF8)
        if (@($lines | Where-Object { Test-GodotSeriousErrorLine -Line $_ }).Count -gt 0) { throw ("NIMBUS-QA {0} emitted engine errors" -f $route.Name) }
        if (-not ($lines -match [regex]::Escape($route.Marker))) { throw ("NIMBUS-QA {0} terminal marker missing" -f $route.Name) }
        $lines | Where-Object { $_ -match '^NIMBUS-QA ' } | ForEach-Object { Write-Host $_ }
        Write-Host ("NIMBUS-QA route={0} passed: exit=0 marker='{1}' Vulkan {2}" -f $route.Name, $route.Marker, $route.Resolution)
    }
    Write-Host ("NIMBUS-QA wrapper passed: route(s)={0}" -f $OnlyRoute)
}
finally {
    Restore-GodotValidationPriority -Context $validationPriorityContext
    [Diagnostics.Process]::GetCurrentProcess().PriorityClass = $originalPriority
}
