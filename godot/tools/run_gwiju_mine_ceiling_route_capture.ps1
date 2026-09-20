param(
    [string]$GodotExe = "",
    [string]$Resolution = "1334x750",
    [string]$Script = "res://tools/gwiju_mine_ceiling_route_capture.gd"
)
# 귀주뢰 천장(보스 뒷벽) 경로 실창 Vulkan 캡처 래퍼 (2026-09-20).
# 표준 계약: -AllowDuringPlay 선언, BelowNormal 우선순위 검증, 측정 레인 플래그 확인, PID/타임스탬프 고유 로그,
# finally 에서 호출자 우선순위 복원. user:// 는 실행별 APPDATA 로 격리한다.
$ErrorActionPreference = "Stop"
$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
. (Join-Path $PSScriptRoot "assert_no_interactive_godot_game.ps1")
. (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
. (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
$validationPriorityContext = $null
$originalPriority = [Diagnostics.Process]::GetCurrentProcess().PriorityClass
$previousAppData = $env:APPDATA
try {
    [Diagnostics.Process]::GetCurrentProcess().PriorityClass = "BelowNormal"
    $validationPriorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName "Gwiju mine ceiling route Vulkan capture" -AllowDuringPlay
    if ([Diagnostics.Process]::GetCurrentProcess().PriorityClass -ne "BelowNormal") { throw "Gwiju mine capture priority verification failed" }
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $qaRoot = Join-Path $ProjectPath (".godot\gwiju_mine_ceiling_route\run_{0}_{1}" -f $PID, [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff"))
    New-Item -ItemType Directory -Force -Path $qaRoot | Out-Null
    $env:APPDATA = Join-Path $qaRoot "userdata"
    New-Item -ItemType Directory -Force -Path $env:APPDATA | Out-Null
    $log = Join-Path $qaRoot ("{0}.log" -f $Resolution)
    Assert-MeasurementLaneFree -OperationName "Gwiju mine ceiling route Vulkan launch"
    $ErrorActionPreference = "Continue"
    try {
        & $godot --path $ProjectPath --windowed --resolution $Resolution --rendering-method mobile --rendering-driver vulkan --log-file $log --quit-after 1800 --script $Script
        $qaExit = $LASTEXITCODE
    }
    finally { $ErrorActionPreference = "Stop" }
    $lines = @(Get-Content -LiteralPath $log -Encoding UTF8)
    if ($qaExit -ne 0) { throw "Gwiju mine ceiling route capture exit=$qaExit log=$log" }
    if (@($lines | Where-Object { Test-GodotSeriousErrorLine -Line $_ }).Count -gt 0) { throw "Gwiju mine ceiling route capture engine errors log=$log" }
    if (-not ($lines -match "gwiju_mine_ceiling_route_capture: ok")) { throw "Gwiju mine ceiling route terminal marker missing log=$log" }
    $evidence = @($lines | Where-Object { $_ -like "gwiju_mine_ceiling_route_capture: evidence=*" })
    Write-Host "Gwiju mine ceiling route capture PASS resolution=$Resolution exit=0 log=$log"
    foreach ($line in $evidence) { Write-Host $line }
}
finally {
    $env:APPDATA = $previousAppData
    Restore-GodotValidationPriority -Context $validationPriorityContext
    [Diagnostics.Process]::GetCurrentProcess().PriorityClass = $originalPriority
}
