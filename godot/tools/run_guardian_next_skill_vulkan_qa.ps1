param(
    [string]$GodotExe = "",
    [string[]]$Resolutions = @("1920x1080"),
    [string]$Tag = "candidate",
    # 다른 검증·실행과 디스크를 나눌 때 부트 프리웜이 길어진다(10/04: 300초 안에 전투에 못 들어감).
    [int]$TimeoutSec = 300
)
# 수호령 다음 스킬 게이지(2026-10-04) 실창 Vulkan QA. 득점의 손맛 실창 QA 러너와 같은 틀:
# -AllowDuringPlay + BelowNormal 확인, 고유 로그·격리 APPDATA, finally 에서 우선순위 복원.
# 캡처 PNG: <프로젝트>/.godot/pw2/captures/<Tag>_dalji_stage1_<해상도>_gn_*.png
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
    $validationPriorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName "Guardian next-skill gauge Vulkan QA" -AllowDuringPlay
    if ([Diagnostics.Process]::GetCurrentProcess().PriorityClass -ne "BelowNormal") { throw "Guardian gauge QA priority verification failed" }
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    # Set priority on the engine itself; the console shim can launch a Normal child.
    $engine = $godot -replace '_console\.exe$', '.exe'
    if (-not (Test-Path -LiteralPath $engine -PathType Leaf)) { throw "Guardian gauge QA engine executable missing: $engine" }
    $qaRoot = Join-Path $ProjectPath (".godot\guardian_gauge_qa\run_{0}_{1}" -f $PID, [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff"))
    New-Item -ItemType Directory -Force -Path $qaRoot | Out-Null
    $env:APPDATA = Join-Path $qaRoot "userdata"
    New-Item -ItemType Directory -Force -Path $env:APPDATA | Out-Null
    foreach ($resolution in $Resolutions) {
        $log = Join-Path $qaRoot ("stage1_{0}.log" -f $resolution)
        $ErrorActionPreference = "Continue"
        try {
            $start = [Diagnostics.ProcessStartInfo]::new()
            $start.FileName = $engine
            $start.UseShellExecute = $false
            $start.CreateNoWindow = $true
            $start.Arguments = "--path `"$ProjectPath`" --windowed --resolution $resolution --rendering-method mobile --rendering-driver vulkan --log-file `"$log`" --script res://tests/guardian_next_skill_vulkan_qa.gd -- --view=$resolution --stage=1 `"--tag=$Tag`" --variant=dalji --full-bleed"
            $process = [Diagnostics.Process]::Start($start)
            try {
                $process.PriorityClass = "BelowNormal"
                if ($process.PriorityClass -ne "BelowNormal") { throw "Guardian gauge QA engine priority verification failed" }
                Write-Host "GNQA_PRIORITY pid=$($process.Id) class=$($process.PriorityClass)"
                if (-not $process.WaitForExit($TimeoutSec * 1000)) { throw "Guardian gauge QA process timed out pid=$($process.Id)" }
                $qaExit = $process.ExitCode
            }
            finally {
                if (-not $process.HasExited) { $process.Kill(); $process.WaitForExit() }
                $process.Dispose()
            }
        }
        finally { $ErrorActionPreference = "Stop" }
        $lines = @(Get-Content -LiteralPath $log -Encoding UTF8)
        $lines | ForEach-Object { Write-Host $_ }
        if ($qaExit -ne 0) { throw "Guardian gauge Vulkan exit=$qaExit log=$log" }
        if (@($lines | Where-Object { Test-GodotSeriousErrorLine -Line $_ }).Count -gt 0) { throw "Guardian gauge Vulkan engine errors log=$log" }
        if (-not ($lines -match "stage1_playfield_width_fx_clip_smoke: ok Vulkan HEAD_art")) { throw "Guardian gauge terminal marker missing log=$log" }
        if (-not ($lines -match '"stage":"tree_quit"')) { throw "Guardian gauge graceful shutdown marker missing log=$log" }
        if (-not ($lines -match "GUARDIAN_GAUGE_QA")) { throw "Guardian gauge pixel evidence missing log=$log" }
        Write-Host "Guardian gauge Vulkan PASS resolution=$resolution exit=0 log=$log"
    }
}
finally {
    $env:APPDATA = $previousAppData
    Restore-GodotValidationPriority -Context $validationPriorityContext
    [Diagnostics.Process]::GetCurrentProcess().PriorityClass = $originalPriority
}
