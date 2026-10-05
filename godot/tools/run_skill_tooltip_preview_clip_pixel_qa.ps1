param(
    [string]$GodotExe = "",
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path,
    [double]$Scale = 2.0,
    [int]$Samples = 16,
    [int]$StepMs = 300,
    [string]$Resolution = "2400x1400",
    # 반증 전용: 미리보기 잘라내기를 끈다. 이때는 유출이 0 보다 커야 검사가 실제 유출을 본다는 증거가 된다.
    [switch]$NoClip
)

# 초식 툴팁 미리보기 창 잘라내기 실창 Vulkan 픽셀 검사(리뷰 P2 2026-10-05). 생산 경로로 효과 종류마다 창을 그려, 창 안쪽 구멍 밖으로
# 새는 픽셀을 장면 있음/없음 두 그림의 차이로 센다. 결과: <project>/.godot/codex_captures/skill_tooltip_preview_clip/

$ErrorActionPreference = "Stop"

. (Join-Path $PSScriptRoot "assert_no_interactive_godot_game.ps1")
$validationPriorityContext = $null
try {
    $validationPriorityContext = Assert-NoInteractiveGodotGame `
        -ProjectPath $ProjectPath `
        -OperationName "Skill tooltip preview clip pixel QA" `
        -AllowDuringPlay

    . (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
    . (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $qaPath = "res://tools/skill_tooltip_preview_clip_pixel_qa.gd"
    $logDir = Join-Path $ProjectPath ".godot\codex_logs"
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $logPath = Join-Path $logDir ("skill_tooltip_preview_clip_pixel_qa_{0}_{1}.log" -f $PID, [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff"))
    $outDir = Join-Path $ProjectPath ".godot\codex_captures\skill_tooltip_preview_clip"
    $qaArgs = @("--out=$outDir", "--scale=$Scale", "--samples=$Samples", "--step_ms=$StepMs")
    if ($NoClip) {
        $qaArgs += "--no_clip"
    }

    $previousErrorActionPreference = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        # Off-screen, no-focus child window so a running game keeps its focus.
        $output = & $godot `
            --path $ProjectPath `
            --windowed `
            --position 2600,80 `
            --resolution $Resolution `
            --rendering-method mobile `
            --rendering-driver vulkan `
            --log-file $logPath `
            -s $qaPath -- @qaArgs 2>&1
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
    if ($NoClip) {
        # 반증 실행: 검사가 유출을 실제로 보아야 한다(종료 코드 1 + 유출 > 0).
        $spillLine = @($output | Where-Object { $_.ToString() -match "\[PreviewClipQA\] total_spill_px=(\d+)" }) | Select-Object -Last 1
        $spill = 0
        if ($spillLine -and $spillLine.ToString() -match "total_spill_px=(\d+)") {
            $spill = [int]$Matches[1]
        }
        if ($seriousErrors.Count -gt 0 -or $spill -le 0) {
            Write-Host "Skill tooltip preview clip QA log preserved for triage: $logPath"
            throw "$qaPath counterproof did not see spill: spill=$spill serious_errors=$($seriousErrors.Count)"
        }
        Write-Host "Skill tooltip preview clip pixel QA counterproof saw spill_px=$spill with clipping disabled."
        # 반증 성공: Godot 종료 코드 1(유출 실패)이 이 래퍼의 결과로 새지 않게 한다.
        $global:LASTEXITCODE = 0
        return
    }
    if (
        $exitCode -ne 0 `
        -or $seriousErrors.Count -gt 0 `
        -or -not $outputText.Contains("skill_tooltip_preview_clip_pixel_qa: ok") `
        -or -not $outputText.Contains("[PreviewClipQA] total_spill_px=0")
    ) {
        Write-Host "Skill tooltip preview clip QA log preserved for triage: $logPath"
        throw "$qaPath failed: exit=$exitCode serious_errors=$($seriousErrors.Count)"
    }
    Remove-Item -LiteralPath $logPath -Force
    Write-Host "Skill tooltip preview clip pixel QA passed."
}
finally {
    Restore-GodotValidationPriority -Context $validationPriorityContext
}
