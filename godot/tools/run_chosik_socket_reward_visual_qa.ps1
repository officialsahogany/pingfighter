param(
    [ValidateSet("yeomam", "seomyeong")]
    [string]$Branch = "yeomam",
    [string]$GodotExe = "",
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
)

# 초식 소켓 강화(선풍각 슬라이스) 실창 Vulkan 캡처. 실제 메인 씬을 세린으로 부팅해 제품 기둥 HUD 위에서
# 보상 화면 입구·종파 선택(큰 그림·hover·정적 LOD)·구슬 채우기(빛·차오름·섬광·hover·정적 LOD·넷째 구슬)·5단 완성 보상·HUD 색·초식구슬 툴팁(보상 화면·전투)을 25장 찍는다.
# 결과: <project>/.godot/codex_captures/chosik_socket_reward/<branch>/ (docs/chosik_socket_upgrade_design.md §10.5)

$ErrorActionPreference = "Stop"

. (Join-Path $PSScriptRoot "assert_no_interactive_godot_game.ps1")
$validationPriorityContext = $null
try {
    $validationPriorityContext = Assert-NoInteractiveGodotGame `
        -ProjectPath $ProjectPath `
        -OperationName "Chosik socket reward Vulkan visual QA" `
        -AllowDuringPlay

    . (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
    . (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $qaPath = "res://tools/chosik_socket_reward_visual_qa.gd"
    $logDir = Join-Path $ProjectPath ".godot\codex_logs"
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $logPath = Join-Path $logDir ("chosik_socket_reward_visual_qa_{0}_{1}.log" -f $PID, [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff"))

    $previousErrorActionPreference = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        # Off-screen, no-focus child window so a running game keeps its focus.
        $output = & $godot `
            --path $ProjectPath `
            --windowed `
            --position 2600,80 `
            --rendering-method mobile `
            --rendering-driver vulkan `
            --log-file $logPath `
            -s $qaPath -- "--branch=$Branch" 2>&1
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
    if (
        $exitCode -ne 0 `
        -or $seriousErrors.Count -gt 0 `
        -or -not $outputText.Contains("chosik_socket_reward_visual_qa: ok") `
        -or -not $outputText.Contains("[ChosikRewardQA] captures=25")
    ) {
        Write-Host "Chosik socket reward visual QA log preserved for triage: $logPath"
        throw "$qaPath failed: exit=$exitCode serious_errors=$($seriousErrors.Count)"
    }
    Remove-Item -LiteralPath $logPath -Force
    Write-Host "Chosik socket reward Vulkan visual QA passed ($Branch)."
}
finally {
    Restore-GodotValidationPriority -Context $validationPriorityContext
}
