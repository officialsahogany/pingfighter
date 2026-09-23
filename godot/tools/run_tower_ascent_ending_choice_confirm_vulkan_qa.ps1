param(
    [string]$GodotExe = "",
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path,
    [ValidatePattern('^\d{3,5}x\d{3,5}$')]
    [string]$Resolution = "760x750",
    [switch]$VerboseEngine
)

# 엔딩 선택 확정 계약(화면 전환 연출 조사 2026-09-23 §3) 실창 픽셀 QA.
# 평소 -> 호버 -> 지정 세 상태가 생산 렌더러에서 버튼 칸과 문구 줄의 화소를 실제로 바꾸는지,
# 같은 상태 재캡처의 변화가 0 인지를 ko/en/ru 로 보고 캡처를 남긴다(UI-001/UI-009).

$ErrorActionPreference = "Stop"

. (Join-Path $PSScriptRoot "assert_no_interactive_godot_game.ps1")
$validationPriorityContext = $null
$originalQaPriority = $null
try {
    $validationPriorityContext = Assert-NoInteractiveGodotGame `
        -ProjectPath $ProjectPath `
        -OperationName "Ending choice confirm Vulkan pixel QA" `
        -AllowDuringPlay

    if (Test-Path -LiteralPath "D:\tmp\stutter_audit_0902\LANE_BUSY.flag") { throw "Measurement lane is busy" }
    $originalQaPriority = [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass
    [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass = "BelowNormal"
    if ([System.Diagnostics.Process]::GetCurrentProcess().PriorityClass -ne "BelowNormal") { throw "QA priority demotion failed" }
    Write-Host "QA_PRIORITY=BelowNormal"

    . (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
    . (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $qaPath = "res://tests/tower_ascent_ending_choice_confirm_vulkan_qa.gd"
    $logDir = Join-Path $ProjectPath ".godot\codex_logs"
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $logPath = Join-Path $logDir ("tower_ascent_ending_choice_confirm_vulkan_qa_{0}_{1}.log" -f `
        $PID,
        [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff")
    )

    $previousErrorActionPreference = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        $verboseArguments = @()
        if ($VerboseEngine) { $verboseArguments = @('--verbose') }
        $output = & $godot `
            --path $ProjectPath `
            --windowed `
            --resolution $Resolution `
            --rendering-method mobile `
            --rendering-driver vulkan `
            --log-file $logPath `
            -s $qaPath @verboseArguments 2>&1
        $exitCode = $LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = $previousErrorActionPreference
    }

    $output | ForEach-Object { Write-Host $_ }
    $outputText = ($output | Out-String)
    $seriousErrors = @($output | Where-Object {
        Test-GodotSeriousErrorLine -Line $_.ToString()
    })
    $okMarker = "tower_ascent_ending_choice_confirm_vulkan_qa: ok"
    if ($exitCode -ne 0 -or $seriousErrors.Count -gt 0 -or -not $outputText.Contains($okMarker)) {
        Write-Host "Ending choice confirm QA log preserved for triage: $logPath"
        if ($exitCode -ne 0) {
            throw "$qaPath failed with exit code $exitCode"
        }
        if ($seriousErrors.Count -gt 0) {
            throw "$qaPath emitted a Godot error despite exit code 0"
        }
        throw "$qaPath did not emit its ok marker"
    }
    if ($outputText -match 'ObjectDB instances leaked') { throw "QA teardown leaked objects; log=$logPath" }
    Write-Host "QA_ENGINE_EXIT=$exitCode log=$logPath"
    Write-Host "Ending choice confirm Vulkan pixel QA passed ($Resolution)."
}
finally {
    if ($null -ne $originalQaPriority) { [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass = $originalQaPriority }
    Restore-GodotValidationPriority -Context $validationPriorityContext
}
