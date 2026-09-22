param(
    [string]$GodotExe = "",
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path,
    [ValidatePattern('^\d{3,5}x\d{3,5}$')]
    [string]$Resolution = "1920x1080",
    [ValidateSet(760, 1334)]
    [int]$GameplayWidth = 760,
    [string]$OutputPath = "",
    [switch]$VerboseEngine
)

# 상단 미니 점수판 머리 표지("결정전!" / "연장전!") 실창 Vulkan 캡처.
# 케이스별 PNG + 3배 크롭을 남기고 표지 창의 밝은 미색 픽셀 수를 대조군(0)과 비교한다.

$ErrorActionPreference = "Stop"

. (Join-Path $PSScriptRoot "assert_no_interactive_godot_game.ps1")
$validationPriorityContext = $null
$previousOutput = $env:EMBER_HUD_QA_OUTPUT
$previousGameplayWidth = $env:EMBER_HUD_QA_FIELD_WIDTH
$originalQaPriority = $null
try {
    $env:EMBER_HUD_QA_FIELD_WIDTH = [string]$GameplayWidth
    if ($OutputPath) { $env:EMBER_HUD_QA_OUTPUT = [IO.Path]::GetFullPath($OutputPath) }
    $validationPriorityContext = Assert-NoInteractiveGodotGame `
        -ProjectPath $ProjectPath `
        -OperationName "Top mini last-ember label Vulkan visual QA" `
        -AllowDuringPlay

    if (Test-Path -LiteralPath "D:\tmp\stutter_audit_0902\LANE_BUSY.flag") { throw "Measurement lane is busy" }
    $originalQaPriority = [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass
    [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass = "BelowNormal"
    if ([System.Diagnostics.Process]::GetCurrentProcess().PriorityClass -ne "BelowNormal") { throw "QA priority demotion failed" }
    Write-Host "QA_PRIORITY=BelowNormal"

    . (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
    . (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $qaPath = "res://tools/scoreboard_top_mini_last_ember_label_visual_qa.gd"
    $logDir = Join-Path $ProjectPath ".godot\codex_logs"
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $logPath = Join-Path $logDir ("scoreboard_top_mini_last_ember_label_visual_qa_{0}_{1}.log" -f `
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
    $okMarker = "scoreboard_top_mini_last_ember_label_visual_qa: ok"
    if ($exitCode -ne 0 -or $seriousErrors.Count -gt 0 -or -not $outputText.Contains($okMarker)) {
        Write-Host "Top mini last-ember label visual QA log preserved for triage: $logPath"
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
    Write-Host "Top mini last-ember label Vulkan visual QA passed ($Resolution, field width $GameplayWidth)."
}
finally {
    $env:EMBER_HUD_QA_OUTPUT = $previousOutput
    $env:EMBER_HUD_QA_FIELD_WIDTH = $previousGameplayWidth
    if ($null -ne $originalQaPriority) { [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass = $originalQaPriority }
    Restore-GodotValidationPriority -Context $validationPriorityContext
}
