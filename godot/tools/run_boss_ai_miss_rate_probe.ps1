param(
    [string]$GodotExe = "",
    [string[]]$Configs = @(),
    [string[]]$Leagues = @("champion"),
    [int[]]$Stages = @(1),
    [string[]]$Styles = @("edge"),
    [int[]]$Seeds = @(1),
    [string]$Features = "off",
    [int]$MaxSeconds = 900,
    [int]$ReactionFrames = 10,
    [double]$AimSigmaPx = 9.0,
    [int]$Uncapped = 1,
    [int]$PhysicsCap = 72,
    [int]$Goal = 0,
    [string]$ResultsPath = ""
)
# 보스 AI 놓침률 측정 장치 러너(보스 AI 사람다움 개편 1단계, 2026-10-04). 실제 탑 전투를 자동 플레이어로 끝까지 치고
# 보스 쪽 공의 놓침률·놓친 원인·랠리 길이를 센다. 설정 하나 = "리그:스타일:시드[:층[:보스]]" 한 판(프로세스 하나).
# -Configs 를 주지 않으면 -Leagues x -Stages x -Styles x -Seeds 격자를 만든다(층의 보스 = 그 층 첫 칸, 1층은 달지).
# 헤드리스 + --fixed-fps 60(게임 시간은 한 프레임 1/60초, 물리는 프로젝트 72틱). -AllowDuringPlay + BelowNormal,
# 실행마다 고유 로그·격리 APPDATA, finally 에서 우선순위·환경 복원. 끝에 리그·층·스타일별 요약표(summary.md)를 남긴다.
$ErrorActionPreference = "Stop"
$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
. (Join-Path $PSScriptRoot "assert_no_interactive_godot_game.ps1")
. (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
. (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
$validationPriorityContext = $null
$originalPriority = [Diagnostics.Process]::GetCurrentProcess().PriorityClass
$previousAppData = $env:APPDATA
$envKeys = @("BAMR_LEAGUE", "BAMR_STYLE", "BAMR_SEED", "BAMR_FEATURES", "BAMR_MAX_SECONDS", "BAMR_REACTION_FRAMES", "BAMR_AIM_SIGMA_PX", "BAMR_STAGE", "BAMR_VARIANT", "BAMR_UNCAPPED", "BAMR_PHYSICS_CAP", "BAMR_GOAL")
try {
    [Diagnostics.Process]::GetCurrentProcess().PriorityClass = "BelowNormal"
    $validationPriorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName "Boss AI miss rate probe" -AllowDuringPlay
    if ([Diagnostics.Process]::GetCurrentProcess().PriorityClass -ne "BelowNormal") { throw "probe priority verification failed" }
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $runRoot = Join-Path $ProjectPath (".godot\boss_ai_miss_rate_probe\run_{0}_{1}" -f $PID, [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff"))
    New-Item -ItemType Directory -Force -Path $runRoot | Out-Null
    if ([string]::IsNullOrWhiteSpace($ResultsPath)) { $ResultsPath = Join-Path $runRoot "results.jsonl" }
    if ($Configs.Count -eq 0) {
        $Configs = @(foreach ($league in $Leagues) { foreach ($stage in $Stages) { foreach ($style in $Styles) { foreach ($seed in $Seeds) { "{0}:{1}:{2}:{3}" -f $league, $style, $seed, $stage } } } })
    }
    Write-Host ("BAMR_PLAN configs={0} features={1} reaction={2} aim_sigma={3} results={4}" -f $Configs.Count, $Features, $ReactionFrames, $AimSigmaPx, $ResultsPath)
    foreach ($config in $Configs) {
        $parts = $config.Split(":")
        $league = $parts[0]; $style = $parts[1]; $seed = $parts[2]
        $stage = $(if ($parts.Count -gt 3) { $parts[3] } else { "1" })
        $variant = $(if ($parts.Count -gt 4) { $parts[4] } else { "" })
        $tag = "{0}_{1}_{2}_s{3}{4}" -f $league, $style, $seed, $stage, $(if ($variant -ne "") { "_" + $variant } else { "" })
        $env:APPDATA = Join-Path $runRoot ("userdata_" + $tag)
        New-Item -ItemType Directory -Force -Path $env:APPDATA | Out-Null
        $env:BAMR_LEAGUE = $league; $env:BAMR_STYLE = $style; $env:BAMR_SEED = $seed; $env:BAMR_FEATURES = $Features
        $env:BAMR_MAX_SECONDS = "$MaxSeconds"; $env:BAMR_REACTION_FRAMES = "$ReactionFrames"; $env:BAMR_AIM_SIGMA_PX = "$AimSigmaPx"
        $env:BAMR_STAGE = $stage; $env:BAMR_UNCAPPED = "$Uncapped"; $env:BAMR_PHYSICS_CAP = "$PhysicsCap"; $env:BAMR_GOAL = "$Goal"
        if ($variant -ne "") { $env:BAMR_VARIANT = $variant } else { Remove-Item -LiteralPath "Env:\BAMR_VARIANT" -ErrorAction SilentlyContinue }
        $log = Join-Path $runRoot ("probe_{0}.log" -f $tag)
        $started = Get-Date
        $ErrorActionPreference = "Continue"
        try {
            $output = & $godot --headless --fixed-fps 60 --path $ProjectPath --log-file $log --script res://tools/boss_ai_miss_rate_probe.gd 2>&1
            $exitCode = $LASTEXITCODE
        } finally { $ErrorActionPreference = "Stop" }
        $elapsed = [int]((Get-Date) - $started).TotalSeconds
        $line = @($output | ForEach-Object { $_.ToString() } | Where-Object { $_.StartsWith("BAMR_PROBE_RESULT ") }) | Select-Object -Last 1
        $serious = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
        if ($null -eq $line) {
            Write-Host "BAMR_NO_RESULT tag=$tag exit=$exitCode elapsed=${elapsed}s log=$log"
            $output | Select-Object -Last 25 | ForEach-Object { Write-Host "  $_" }
            continue
        }
        $json = $line.Substring("BAMR_PROBE_RESULT ".Length)
        Add-Content -LiteralPath $ResultsPath -Value $json -Encoding UTF8
        $parsed = $json | ConvertFrom-Json
        Write-Host ("BAMR tag={0} exit={1} wall={2}s serious={3} end={4} game={5}s battle=s{6}/{7} enraged={8} tps={9} width={10} points={11}-{12} boss_miss={13:P1} ({14}/{15}) bot_miss={16:P1} exch={17}" -f `
            $tag, $exitCode, $elapsed, $serious.Count, $parsed.end_reason, $parsed.game_seconds, $parsed.battle_stage, $parsed.battle_variant, `
            $parsed.battle_enraged, $parsed.physics_tps, $parsed.playfield_width, $parsed.points_player, $parsed.points_boss, `
            [double]$parsed.boss_miss_rate, $parsed.boss_flights.missed, ([int]$parsed.boss_flights.missed + [int]$parsed.boss_flights.returned), `
            [double]$parsed.player_miss_rate, $parsed.avg_exchanges)
        if ($serious.Count -gt 0) { $serious | Select-Object -First 5 | ForEach-Object { Write-Host "  SERIOUS: $_" } }
    }
    Write-Host "BAMR_RESULTS=$ResultsPath"
    # 리그·층·스타일별 요약(판을 합쳐 비율을 다시 계산한다).
    if (Test-Path -LiteralPath $ResultsPath) {
        $rows = @(Get-Content -LiteralPath $ResultsPath -Encoding UTF8 | Where-Object { $_.Trim() -ne "" } | ForEach-Object { $_ | ConvertFrom-Json })
        $groups = $rows | Group-Object -Property { "{0}|{1}|{2}|{3}" -f $_.league, $_.stage, $_.battle_variant, $_.style }
        $lines = @("| league | floor | boss | style | matches | boss balls | missed | miss rate | mistake | reach | dash_stun | dash_miss | read_failure | immobile | near_miss | bot miss rate | rally exchanges | points (bot-boss) |", "|---|---:|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---|")
        foreach ($group in ($groups | Sort-Object Name)) {
            $first = $group.Group[0]
            $matchCount = $group.Count
            $returned = 0; $missed = 0; $pReturned = 0; $pMissed = 0; $near = 0; $exch = 0.0; $rallies = 0; $pp = 0; $bp = 0
            $causes = @{}
            foreach ($row in $group.Group) {
                $returned += [int]$row.boss_flights.returned; $missed += [int]$row.boss_flights.missed
                $pReturned += [int]$row.player_flights.returned; $pMissed += [int]$row.player_flights.missed
                $near += [int]$row.near_misses
                $exch += [double]$row.avg_exchanges * [int]$row.rallies; $rallies += [int]$row.rallies
                $pp += [int]$row.points_player; $bp += [int]$row.points_boss
                foreach ($property in $row.miss_causes.PSObject.Properties) { $causes[$property.Name] = [int]$causes[$property.Name] + [int]$property.Value }
            }
            $resolved = $returned + $missed
            $rate = $(if ($resolved -gt 0) { $missed / $resolved } else { 0.0 })
            $botRate = $(if (($pReturned + $pMissed) -gt 0) { $pMissed / ($pReturned + $pMissed) } else { 0.0 })
            $avgExch = $(if ($rallies -gt 0) { $exch / $rallies } else { 0.0 })
            $lines += ("| {0} | {1} | {2} | {3} | {4} | {5} | {6} | {7:P1} | {8} | {9} | {10} | {11} | {12} | {13} | {14} | {15:P1} | {16:N1} | {17}-{18} |" -f `
                $first.league, $first.stage, $first.battle_variant, $first.style, $matchCount, $resolved, $missed, $rate, `
                [int]$causes["mistake"], [int]$causes["reach"], [int]$causes["dash_stun"], [int]$causes["dash_miss"], [int]$causes["read_failure"], [int]$causes["immobile"], `
                $near, $botRate, $avgExch, $pp, $bp)
        }
        $summaryPath = Join-Path (Split-Path -Parent $ResultsPath) "summary.md"
        Set-Content -LiteralPath $summaryPath -Value $lines -Encoding UTF8
        $lines | ForEach-Object { Write-Host $_ }
        Write-Host "BAMR_SUMMARY=$summaryPath"
    }
}
finally {
    $env:APPDATA = $previousAppData
    foreach ($key in $envKeys) { Remove-Item -LiteralPath ("Env:\" + $key) -ErrorAction SilentlyContinue }
    Restore-GodotValidationPriority -Context $validationPriorityContext
    [Diagnostics.Process]::GetCurrentProcess().PriorityClass = $originalPriority
}
