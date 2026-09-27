param(
    [string]$GodotExe = "",
    [string[]]$Resolutions = @("1280x720", "1920x1080"),
    [string]$Script = "res://tests/tower_sanjeok_club_strike_vulkan_qa.gd",
    [string]$Tag = "candidate",
    [string]$OutDir = "",
    [switch]$Sequence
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
    $validationPriorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName "Sanjeok club strike Vulkan QA" -AllowDuringPlay
    if ([Diagnostics.Process]::GetCurrentProcess().PriorityClass -ne "BelowNormal") { throw "Sanjeok club strike QA priority verification failed" }
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $qaRoot = Join-Path $ProjectPath (".godot\sanjeok_club_qa\run_{0}_{1}" -f $PID, [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff"))
    New-Item -ItemType Directory -Force -Path $qaRoot | Out-Null
    if ([string]::IsNullOrWhiteSpace($OutDir)) { $OutDir = Join-Path $qaRoot "captures" }
    New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
    $env:APPDATA = Join-Path $qaRoot "userdata"
    New-Item -ItemType Directory -Force -Path $env:APPDATA | Out-Null
    foreach ($resolution in $Resolutions) {
        $log = Join-Path $qaRoot ("{0}.log" -f $resolution)
        Assert-MeasurementLaneFree -OperationName "Sanjeok club strike Vulkan launch"
        $userArgs = @("--view=$resolution", "--tag=$Tag", "--out=$($OutDir.Replace('\', '/'))")
        if ($Sequence) { $userArgs += "--sequence" }
        $ErrorActionPreference = "Continue"
        try {
            & $godot --path $ProjectPath --windowed --resolution $resolution --rendering-method mobile --rendering-driver vulkan --log-file $log --quit-after 12000 --script $Script -- @userArgs
            $qaExit = $LASTEXITCODE
        }
        finally { $ErrorActionPreference = "Stop" }
        $lines = @(Get-Content -LiteralPath $log -Encoding UTF8)
        if ($qaExit -ne 0) { throw "Sanjeok club strike Vulkan exit=$qaExit log=$log" }
        if (@($lines | Where-Object { Test-GodotSeriousErrorLine -Line $_ }).Count -gt 0) { throw "Sanjeok club strike Vulkan engine errors log=$log" }
        if (-not ($lines -match "tower_sanjeok_club_strike_vulkan_qa: ok")) { throw "Sanjeok club strike terminal marker missing log=$log" }
        Write-Host "Sanjeok club strike Vulkan PASS resolution=$resolution exit=0 log=$log out=$OutDir"
    }
}
finally {
    $env:APPDATA = $previousAppData
    Restore-GodotValidationPriority -Context $validationPriorityContext
    [Diagnostics.Process]::GetCurrentProcess().PriorityClass = $originalPriority
}
