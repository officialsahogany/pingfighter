param(
    [string]$GodotExe = "",
    [string[]]$Resolutions = @("1920x1080"),
    [string]$Tag = "candidate"
)
# 득점의 손맛 실험(2026-09-29) 실창 Vulkan QA. 활주구슬 주머니 경고 러너와 같은 틀:
# -AllowDuringPlay + BelowNormal 확인, 고유 로그·격리 APPDATA, finally 에서 우선순위 복원.
# 캡처 PNG: <프로젝트>/.godot/pw2/captures/<Tag>_dalji_stage1_<해상도>_sf_*.png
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
    $validationPriorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName "Scoring feel Vulkan QA" -AllowDuringPlay
    if ([Diagnostics.Process]::GetCurrentProcess().PriorityClass -ne "BelowNormal") { throw "Scoring feel QA priority verification failed" }
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    # Set priority on the engine itself; the console shim can launch a Normal child.
    $engine = $godot -replace '_console\.exe$', '.exe'
    if (-not (Test-Path -LiteralPath $engine -PathType Leaf)) { throw "Scoring feel QA engine executable missing: $engine" }
    $qaRoot = Join-Path $ProjectPath (".godot\scoring_feel_qa\run_{0}_{1}" -f $PID, [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff"))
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
            $start.Arguments = "--path `"$ProjectPath`" --windowed --resolution $resolution --rendering-method mobile --rendering-driver vulkan --log-file `"$log`" --script res://tests/scoring_feel_vulkan_qa.gd -- --view=$resolution --stage=1 `"--tag=$Tag`" --variant=dalji --full-bleed"
            $process = [Diagnostics.Process]::Start($start)
            try {
                $process.PriorityClass = "BelowNormal"
                if ($process.PriorityClass -ne "BelowNormal") { throw "Scoring feel QA engine priority verification failed" }
                Write-Host "SFQA_PRIORITY pid=$($process.Id) class=$($process.PriorityClass)"
                if (-not $process.WaitForExit(300000)) { throw "Scoring feel QA process timed out pid=$($process.Id)" }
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
        if ($qaExit -ne 0) { throw "Scoring feel Vulkan exit=$qaExit log=$log" }
        if (@($lines | Where-Object { Test-GodotSeriousErrorLine -Line $_ }).Count -gt 0) { throw "Scoring feel Vulkan engine errors log=$log" }
        if (-not ($lines -match "stage1_playfield_width_fx_clip_smoke: ok Vulkan HEAD_art")) { throw "Scoring feel terminal marker missing log=$log" }
        if (-not ($lines -match '"stage":"tree_quit"')) { throw "Scoring feel graceful shutdown marker missing log=$log" }
        if (-not ($lines -match "SCORING_FEEL_QA")) { throw "Scoring feel pixel evidence missing log=$log" }
        Write-Host "Scoring feel Vulkan PASS resolution=$resolution exit=0 log=$log"
    }
}
finally {
    $env:APPDATA = $previousAppData
    Restore-GodotValidationPriority -Context $validationPriorityContext
    [Diagnostics.Process]::GetCurrentProcess().PriorityClass = $originalPriority
}
