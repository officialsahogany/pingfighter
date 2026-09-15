param(
    [string]$GodotExe = "",
    [string[]]$Resolutions = @("1920x1080"),
    [int[]]$Stages = @(1),
    [string]$Tag = "candidate",
    [string]$Variant = "dalji"
)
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
    $validationPriorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName "HB-FX orb dent Vulkan QA" -AllowDuringPlay
    if ([Diagnostics.Process]::GetCurrentProcess().PriorityClass -ne "BelowNormal") { throw "HB-FX priority verification failed" }
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    # Set priority on the engine itself; the console shim can launch a Normal child.
    $engine = $godot -replace '_console\.exe$', '.exe'
    if (-not (Test-Path -LiteralPath $engine -PathType Leaf)) { throw "HB-FX engine executable missing: $engine" }
    $qaRoot = Join-Path $ProjectPath (".godot\hb_fx\run_{0}_{1}" -f $PID, [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff"))
    New-Item -ItemType Directory -Force -Path $qaRoot | Out-Null
    $env:APPDATA = Join-Path $qaRoot "userdata"
    New-Item -ItemType Directory -Force -Path $env:APPDATA | Out-Null
    foreach ($resolution in $Resolutions) {
        foreach ($stage in $Stages) {
            $log = Join-Path $qaRoot ("stage{0}_{1}.log" -f $stage, $resolution)
            $ErrorActionPreference = "Continue"
            try {
                $start = [Diagnostics.ProcessStartInfo]::new()
                $start.FileName = $engine
                $start.UseShellExecute = $false
                $start.CreateNoWindow = $true
                $start.Arguments = "--path `"$ProjectPath`" --windowed --resolution $resolution --rendering-method mobile --rendering-driver vulkan --log-file `"$log`" --script res://tests/stage1_hud_orb_dent_vulkan_qa.gd -- --view=$resolution --stage=$stage `"--tag=$Tag`" `"--variant=$Variant`" --full-bleed"
                $process = [Diagnostics.Process]::Start($start)
                try {
                    $process.PriorityClass = "BelowNormal"
                    if ($process.PriorityClass -ne "BelowNormal") { throw "HB-FX engine priority verification failed" }
                    Write-Host "HBFX_PRIORITY pid=$($process.Id) class=$($process.PriorityClass)"
                    if (-not $process.WaitForExit(120000)) { throw "HB-FX owned QA process timed out pid=$($process.Id)" }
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
            if ($stage -eq 1 -and $Variant -eq "dalji" -and -not ($lines -match "HB_FX_PIXEL")) { throw "HB-FX dent pixel evidence missing log=$log" }
            Write-Host "HB-FX Vulkan PASS stage=$stage resolution=$resolution exit=0 log=$log"
        }
    }
}
finally {
    $env:APPDATA = $previousAppData
    Restore-GodotValidationPriority -Context $validationPriorityContext
    [Diagnostics.Process]::GetCurrentProcess().PriorityClass = $originalPriority
}
