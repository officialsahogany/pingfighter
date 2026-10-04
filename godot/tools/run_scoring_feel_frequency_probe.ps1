param(
    [string]$GodotExe = "",
    [string[]]$Configs = @("champion:neutral:1", "champion:edge:1"),
    [string]$Features = "on",
    [int]$MaxSeconds = 900,
    [int]$ReactionFrames = 10,
    [double]$AimSigmaPx = 9.0,
    [switch]$Skills,
    [int]$Aware = 1,
    [string]$ResultsPath = ""
)
# 득점의 손맛 실험 빈도 프로브 러너(2026-09-29). 실제 1층 달지 전투를 자동 플레이어로 끝까지 치고 결정타·무너짐을 센다.
# 설정 하나 = "리그:스타일:시드[:층[:보스]]"(층·보스는 2026-10-01 추가, 기본 1층 달지). 헤드리스 + --fixed-fps 60(실시간과 무관하게 한 프레임 1/60초)로 빠르게 돈다.
# -AllowDuringPlay + BelowNormal, 실행마다 고유 로그·격리 APPDATA, finally 에서 우선순위·환경 복원.
$ErrorActionPreference = "Stop"
$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
. (Join-Path $PSScriptRoot "assert_no_interactive_godot_game.ps1")
. (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
. (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
$validationPriorityContext = $null
$originalPriority = [Diagnostics.Process]::GetCurrentProcess().PriorityClass
$previousAppData = $env:APPDATA
$envKeys = @("SFB_LEAGUE", "SFB_STYLE", "SFB_SEED", "SFB_FEATURES", "SFB_MAX_SECONDS", "SFB_REACTION_FRAMES", "SFB_AIM_SIGMA_PX", "SFB_SKILLS", "SFB_AWARE", "SFB_STAGE", "SFB_VARIANT")
try {
    [Diagnostics.Process]::GetCurrentProcess().PriorityClass = "BelowNormal"
    $validationPriorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName "Scoring feel frequency probe" -AllowDuringPlay
    if ([Diagnostics.Process]::GetCurrentProcess().PriorityClass -ne "BelowNormal") { throw "probe priority verification failed" }
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $runRoot = Join-Path $ProjectPath (".godot\scoring_feel_probe\run_{0}_{1}" -f $PID, [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff"))
    New-Item -ItemType Directory -Force -Path $runRoot | Out-Null
    if ([string]::IsNullOrWhiteSpace($ResultsPath)) { $ResultsPath = Join-Path $runRoot "results.jsonl" }
    foreach ($config in $Configs) {
        $parts = $config.Split(":")
        $league = $parts[0]; $style = $parts[1]; $seed = $parts[2]
        $stage = $(if ($parts.Count -gt 3) { $parts[3] } else { "1" })
        $variant = $(if ($parts.Count -gt 4) { $parts[4] } else { "" })
        $tag = "{0}_{1}_{2}{3}{4}" -f $league, $style, $seed, $(if ($stage -ne "1" -or $variant -ne "") { "_s{0}{1}" -f $stage, $(if ($variant -ne "") { "_" + $variant } else { "" }) } else { "" }), $(if ($Skills) { "_skills" } else { "" })
        $env:APPDATA = Join-Path $runRoot ("userdata_" + $tag)
        New-Item -ItemType Directory -Force -Path $env:APPDATA | Out-Null
        $env:SFB_LEAGUE = $league; $env:SFB_STYLE = $style; $env:SFB_SEED = $seed; $env:SFB_FEATURES = $Features
        $env:SFB_MAX_SECONDS = "$MaxSeconds"; $env:SFB_REACTION_FRAMES = "$ReactionFrames"; $env:SFB_AIM_SIGMA_PX = "$AimSigmaPx"
        $env:SFB_SKILLS = $(if ($Skills) { "1" } else { "0" })
        $env:SFB_AWARE = "$Aware"
        $env:SFB_STAGE = $stage
        if ($variant -ne "") { $env:SFB_VARIANT = $variant } else { Remove-Item -LiteralPath "Env:\SFB_VARIANT" -ErrorAction SilentlyContinue }
        $log = Join-Path $runRoot ("probe_{0}.log" -f $tag)
        $started = Get-Date
        $ErrorActionPreference = "Continue"
        try {
            $output = & $godot --headless --fixed-fps 60 --path $ProjectPath --log-file $log --script res://tools/scoring_feel_frequency_probe.gd 2>&1
            $exitCode = $LASTEXITCODE
        } finally { $ErrorActionPreference = "Stop" }
        $elapsed = [int]((Get-Date) - $started).TotalSeconds
        $line = @($output | ForEach-Object { $_.ToString() } | Where-Object { $_.StartsWith("SFB_PROBE_RESULT ") }) | Select-Object -Last 1
        $serious = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
        if ($null -eq $line) {
            Write-Host "PROBE_NO_RESULT tag=$tag exit=$exitCode elapsed=${elapsed}s log=$log"
            $output | Select-Object -Last 25 | ForEach-Object { Write-Host "  $_" }
            continue
        }
        $json = $line.Substring("SFB_PROBE_RESULT ".Length)
        Add-Content -LiteralPath $ResultsPath -Value $json -Encoding UTF8
        $parsed = $json | ConvertFrom-Json
        Write-Host ("PROBE tag={0} exit={1} wall={2}s serious={3} end={4} game={5}s points={6}-{7} rallies={8} exch={9} breaks={10} decisive={11} hits={12} charge={13} stage={14} variant={15} ember={16}/{17}" -f `
            $tag, $exitCode, $elapsed, $serious.Count, $parsed.end_reason, $parsed.game_seconds, $parsed.points_player, $parsed.points_boss, `
            $parsed.rallies, $parsed.avg_exchanges, $parsed.breaks, $parsed.decisive_points, $parsed.player_hits, $parsed.charge_total, `
            $parsed.stage, $parsed.variant, $parsed.boss_ember, $parsed.player_ember)
        if ($serious.Count -gt 0) { $serious | Select-Object -First 5 | ForEach-Object { Write-Host "  SERIOUS: $_" } }
    }
    Write-Host "PROBE_RESULTS=$ResultsPath"
}
finally {
    $env:APPDATA = $previousAppData
    foreach ($key in $envKeys) { Remove-Item -LiteralPath ("Env:\" + $key) -ErrorAction SilentlyContinue }
    Restore-GodotValidationPriority -Context $validationPriorityContext
    [Diagnostics.Process]::GetCurrentProcess().PriorityClass = $originalPriority
}
