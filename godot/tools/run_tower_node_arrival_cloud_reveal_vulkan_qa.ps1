param(
    [string]$GodotExe = "",
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path,
    [ValidatePattern('^\d{3,5}x\d{3,5}$')]
    [string]$Resolution = "1334x750",
    [switch]$VerboseEngine
)

# 노드 도착 구름 걷힘(화면 전환 연출 조사 2026-09-23 §5-1) 실창 픽셀 QA.
# 첫 프레임 검정 연속, 가림의 단조 감소와 0.25초 가운데 트임, 0.12초 구름 대 종전 검은 막 반증,
# 꼬리 뒤 잔여 0 을 1334x750 과 760x750 SubViewport 에서 보고 캡처를 남긴다.

$ErrorActionPreference = "Stop"

. (Join-Path $PSScriptRoot "assert_no_interactive_godot_game.ps1")
$validationPriorityContext = $null
$originalQaPriority = $null
try {
    $validationPriorityContext = Assert-NoInteractiveGodotGame `
        -ProjectPath $ProjectPath `
        -OperationName "Tower node arrival cloud reveal Vulkan pixel QA" `
        -AllowDuringPlay

    if (Test-Path -LiteralPath "D:\tmp\stutter_audit_0902\LANE_BUSY.flag") { throw "Measurement lane is busy" }
    $originalQaPriority = [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass
    [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass = "BelowNormal"
    if ([System.Diagnostics.Process]::GetCurrentProcess().PriorityClass -ne "BelowNormal") { throw "QA priority demotion failed" }
    Write-Host "QA_PRIORITY=BelowNormal"

    . (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
    . (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $qaPath = "res://tests/tower_node_arrival_cloud_reveal_vulkan_qa.gd"
    $logDir = Join-Path $ProjectPath ".godot\codex_logs"
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $logPath = Join-Path $logDir ("tower_node_arrival_cloud_reveal_vulkan_qa_{0}_{1}.log" -f `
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
    $okMarker = "tower_node_arrival_cloud_reveal_vulkan_qa: ok"
    if ($exitCode -ne 0 -or $seriousErrors.Count -gt 0 -or -not $outputText.Contains($okMarker)) {
        Write-Host "Node arrival cloud reveal QA log preserved for triage: $logPath"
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
    Write-Host "Tower node arrival cloud reveal Vulkan pixel QA passed ($Resolution)."
}
finally {
    if ($null -ne $originalQaPriority) { [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass = $originalQaPriority }
    Restore-GodotValidationPriority -Context $validationPriorityContext
}
