param(
    [string]$GodotExe = "",
    [string[]]$Resolutions = @("1920x1080", "3838x2157"),
    [string]$Script = "res://tests/stage5_wide_vulkan_qa.gd",
    [string]$Tag = "candidate"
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
    $validationPriorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName "PW9 Stage 5 Vulkan QA" -AllowDuringPlay
    if ([Diagnostics.Process]::GetCurrentProcess().PriorityClass -ne "BelowNormal") { throw "PW9 priority verification failed" }
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $qaRoot = Join-Path $ProjectPath (".godot\pw9_stage5\run_{0}_{1}" -f $PID, [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff"))
    New-Item -ItemType Directory -Force -Path $qaRoot | Out-Null
    $env:APPDATA = Join-Path $qaRoot "userdata"
    New-Item -ItemType Directory -Force -Path $env:APPDATA | Out-Null
    foreach ($resolution in $Resolutions) {
        $log = Join-Path $qaRoot ("{0}.log" -f $resolution)
        Assert-MeasurementLaneFree -OperationName "PW9 Stage 5 Vulkan launch"
        $ErrorActionPreference = "Continue"
        try {
            & $godot --path $ProjectPath --windowed --resolution $resolution --rendering-method mobile --rendering-driver vulkan --log-file $log --quit-after 6000 --script $Script -- "--view=$resolution" "--tag=$Tag"
            $qaExit = $LASTEXITCODE
        }
        finally { $ErrorActionPreference = "Stop" }
        $lines = @(Get-Content -LiteralPath $log -Encoding UTF8)
        if ($qaExit -ne 0) { throw "PW9 Stage5 Vulkan exit=$qaExit log=$log" }
        if (@($lines | Where-Object { Test-GodotSeriousErrorLine -Line $_ }).Count -gt 0) { throw "PW9 Stage5 Vulkan engine errors log=$log" }
        if (-not ($lines -match "stage1_playfield_width_fx_clip_smoke: ok Vulkan HEAD_art|stage5_wide_clip_pixel_smoke: ok|stage5_wide_mobile_parity_qa: ok|stage5_mukhyeon_wide_vulkan_qa: ok")) { throw "PW9 terminal marker missing log=$log" }
        Write-Host "PW9 Stage5 Vulkan PASS resolution=$resolution exit=0 log=$log"
    }
}
finally {
    $env:APPDATA = $previousAppData
    Restore-GodotValidationPriority -Context $validationPriorityContext
    [Diagnostics.Process]::GetCurrentProcess().PriorityClass = $originalPriority
}
