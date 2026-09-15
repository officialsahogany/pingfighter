param(
    [string]$GodotExe = "",
    [string[]]$Resolutions = @("2020x1246", "1920x1080", "2560x1600"),
    [int[]]$Stages = @(1, 2),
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
    $validationPriorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName "PW-2 Batch A Vulkan QA" -AllowDuringPlay
    if ([Diagnostics.Process]::GetCurrentProcess().PriorityClass -ne "BelowNormal") { throw "PW-2 Batch A priority verification failed" }
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $qaRoot = Join-Path $ProjectPath (".godot\pw2\run_{0}_{1}" -f $PID, [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff"))
    New-Item -ItemType Directory -Force -Path $qaRoot | Out-Null
    $env:APPDATA = Join-Path $qaRoot "userdata"
    New-Item -ItemType Directory -Force -Path $env:APPDATA | Out-Null
    foreach ($resolution in $Resolutions) {
        foreach ($stage in $Stages) {
            $log = Join-Path $qaRoot ("stage{0}_{1}.log" -f $stage, $resolution)
            $ErrorActionPreference = "Continue"
            try {
                & $godot --path $ProjectPath --windowed --resolution $resolution --rendering-method mobile --rendering-driver vulkan --log-file $log --script res://tests/stage1_playfield_width_fx_clip_smoke.gd -- "--view=$resolution" "--stage=$stage" "--tag=$Tag" "--variant=$Variant" "--full-bleed"
                $qaExit = $LASTEXITCODE
            }
            finally { $ErrorActionPreference = "Stop" }
            $lines = @(Get-Content -LiteralPath $log -Encoding UTF8)
            if ($qaExit -ne 0) { throw "PW-2 Batch A Vulkan exit=$qaExit log=$log" }
            if (@($lines | Where-Object { Test-GodotSeriousErrorLine -Line $_ }).Count -gt 0) { throw "PW-2 Batch A Vulkan engine errors log=$log" }
            if (-not ($lines -match "stage1_playfield_width_fx_clip_smoke: ok Vulkan HEAD_art")) { throw "PW-2 Batch A terminal marker missing log=$log" }
            if (-not ($lines -match '"stage":"tree_quit"')) { throw "PW-2 graceful shutdown marker missing log=$log" }
            Write-Host "PW-2 Batch A Vulkan PASS stage=$stage resolution=$resolution exit=0 log=$log"
        }
    }
}
finally {
    $env:APPDATA = $previousAppData
    Restore-GodotValidationPriority -Context $validationPriorityContext
    [Diagnostics.Process]::GetCurrentProcess().PriorityClass = $originalPriority
}
