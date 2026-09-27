param(
    [string]$GodotExe = "",
    [string[]]$Resolutions = @("1920x1080"),
    [string]$Tag = "candidate"
)
# 활주구슬 주머니 경고(2026-09-27) 실창 Vulkan QA. stage1_hud_orb_dent_vulkan_qa 러너와 같은 틀:
# -AllowDuringPlay + BelowNormal 확인, 고유 로그·격리 APPDATA, finally 에서 우선순위 복원.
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
    $validationPriorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName "HB-FX dash pocket alert Vulkan QA" -AllowDuringPlay
    if ([Diagnostics.Process]::GetCurrentProcess().PriorityClass -ne "BelowNormal") { throw "HB-FX priority verification failed" }
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    # Set priority on the engine itself; the console shim can launch a Normal child.
    $engine = $godot -replace '_console\.exe$', '.exe'
    if (-not (Test-Path -LiteralPath $engine -PathType Leaf)) { throw "HB-FX engine executable missing: $engine" }
    $qaRoot = Join-Path $ProjectPath (".godot\hb_fx\pocket_alert_{0}_{1}" -f $PID, [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff"))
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
            $start.Arguments = "--path `"$ProjectPath`" --windowed --resolution $resolution --rendering-method mobile --rendering-driver vulkan --log-file `"$log`" --script res://tests/stage1_hud_dash_pocket_alert_vulkan_qa.gd -- --view=$resolution --stage=1 `"--tag=$Tag`" --variant=dalji --full-bleed"
            $process = [Diagnostics.Process]::Start($start)
            try {
                $process.PriorityClass = "BelowNormal"
                if ($process.PriorityClass -ne "BelowNormal") { throw "HB-FX engine priority verification failed" }
                Write-Host "HBFX_PRIORITY pid=$($process.Id) class=$($process.PriorityClass)"
                if (-not $process.WaitForExit(240000)) { throw "HB-FX owned QA process timed out pid=$($process.Id)" }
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
        if ($qaExit -ne 0) { throw "HB-FX Vulkan exit=$qaExit log=$log" }
        if (@($lines | Where-Object { Test-GodotSeriousErrorLine -Line $_ }).Count -gt 0) { throw "HB-FX Vulkan engine errors log=$log" }
        if (-not ($lines -match "stage1_playfield_width_fx_clip_smoke: ok Vulkan HEAD_art")) { throw "HB-FX terminal marker missing log=$log" }
        if (-not ($lines -match '"stage":"tree_quit"')) { throw "HB-FX graceful shutdown marker missing log=$log" }
        if (-not ($lines -match "HB_FX_POCKET_ALERT")) { throw "HB-FX pocket alert pixel evidence missing log=$log" }
        Write-Host "HB-FX pocket alert Vulkan PASS resolution=$resolution exit=0 log=$log"
    }
}
finally {
    $env:APPDATA = $previousAppData
    Restore-GodotValidationPriority -Context $validationPriorityContext
    [Diagnostics.Process]::GetCurrentProcess().PriorityClass = $originalPriority
}
