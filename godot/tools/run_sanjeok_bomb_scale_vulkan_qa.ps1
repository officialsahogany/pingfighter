param(
    [string]$GodotExe = "",
    [string[]]$Resolutions = @("1334x750", "2020x1246"),
    [string]$Script = "res://tests/tower_sanjeok_bomb_scale_vulkan_qa.gd",
    [string]$Tag = "candidate",
    [string]$SourceDir = "D:/main/bosspong/godot/assets"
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
    $validationPriorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName "SB1 Sanjeok bomb scale Vulkan QA" -AllowDuringPlay
    if ([Diagnostics.Process]::GetCurrentProcess().PriorityClass -ne "BelowNormal") { throw "SB1 priority verification failed" }
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $qaRoot = Join-Path $ProjectPath (".godot\sb1_sanjeok_bomb_scale\run_{0}_{1}" -f $PID, [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff"))
    New-Item -ItemType Directory -Force -Path $qaRoot | Out-Null
    $env:APPDATA = Join-Path $qaRoot "userdata"
    New-Item -ItemType Directory -Force -Path $env:APPDATA | Out-Null
    foreach ($resolution in $Resolutions) {
        $log = Join-Path $qaRoot ("{0}.log" -f $resolution)
        Assert-MeasurementLaneFree -OperationName "SB1 Sanjeok bomb scale Vulkan launch"
        $ErrorActionPreference = "Continue"
        try {
            & $godot --path $ProjectPath --windowed --resolution $resolution --rendering-method mobile --rendering-driver vulkan --log-file $log --quit-after 6000 --script $Script -- "--view=$resolution" "--tag=$Tag" "--source-dir=$SourceDir"
            $qaExit = $LASTEXITCODE
        }
        finally { $ErrorActionPreference = "Stop" }
        $lines = @(Get-Content -LiteralPath $log -Encoding UTF8)
        if ($qaExit -ne 0) { throw "SB1 Sanjeok bomb scale Vulkan exit=$qaExit log=$log" }
        if (@($lines | Where-Object { Test-GodotSeriousErrorLine -Line $_ }).Count -gt 0) { throw "SB1 Sanjeok bomb scale Vulkan engine errors log=$log" }
        if (-not ($lines -match "tower_sanjeok_bomb_scale_vulkan_qa: ok")) { throw "SB1 terminal marker missing log=$log" }
        Write-Host "SB1 Sanjeok bomb scale Vulkan PASS resolution=$resolution exit=0 log=$log"
    }
}
finally {
    $env:APPDATA = $previousAppData
    Restore-GodotValidationPriority -Context $validationPriorityContext
    [Diagnostics.Process]::GetCurrentProcess().PriorityClass = $originalPriority
}
