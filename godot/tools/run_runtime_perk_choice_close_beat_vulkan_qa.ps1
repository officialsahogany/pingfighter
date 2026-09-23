param(
    [string]$GodotExe = "",
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path,
    [ValidatePattern('^\d{3,5}x\d{3,5}$')]
    [string]$Resolution = "1334x750",
    [switch]$VerboseEngine
)

# 무공 선택 닫힘 여운(화면 전환 연출 조사 2026-09-23 §5-1) 실창 픽셀 QA.
# 확정 프레임 판 이음, 판 0.24초 단조 걷힘, 곡선 위 카드 실채색과 하강, 끝 잔여 0, 여운을 뗀
# 반증(확정 프레임 칼 컷)을 1334x750 SubViewport 에서 보고 캡처를 남긴다.

$ErrorActionPreference = "Stop"

. (Join-Path $PSScriptRoot "assert_no_interactive_godot_game.ps1")
$validationPriorityContext = $null
$originalQaPriority = $null
try {
    $validationPriorityContext = Assert-NoInteractiveGodotGame `
        -ProjectPath $ProjectPath `
        -OperationName "Runtime perk choice close beat Vulkan pixel QA" `
        -AllowDuringPlay

    if (Test-Path -LiteralPath "D:\tmp\stutter_audit_0902\LANE_BUSY.flag") { throw "Measurement lane is busy" }
    $originalQaPriority = [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass
    [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass = "BelowNormal"
    if ([System.Diagnostics.Process]::GetCurrentProcess().PriorityClass -ne "BelowNormal") { throw "QA priority demotion failed" }
    Write-Host "QA_PRIORITY=BelowNormal"

    . (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
    . (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $qaPath = "res://tests/runtime_perk_choice_close_beat_vulkan_qa.gd"
    $logDir = Join-Path $ProjectPath ".godot\codex_logs"
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $logPath = Join-Path $logDir ("runtime_perk_choice_close_beat_vulkan_qa_{0}_{1}.log" -f `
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
    $okMarker = "runtime_perk_choice_close_beat_vulkan_qa: ok"
    if ($exitCode -ne 0 -or $seriousErrors.Count -gt 0 -or -not $outputText.Contains($okMarker)) {
        Write-Host "Perk choice close beat QA log preserved for triage: $logPath"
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
    Write-Host "Runtime perk choice close beat Vulkan pixel QA passed ($Resolution)."
}
finally {
    if ($null -ne $originalQaPriority) { [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass = $originalQaPriority }
    Restore-GodotValidationPriority -Context $validationPriorityContext
}
