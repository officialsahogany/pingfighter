param(
    [string]$GodotExe = "",
    [string[]]$Variants = @("cheongringwi", "molewang", "arachne"),
    [string[]]$Resolutions = @("1920x1080", "3838x2157"),
    [switch]$VerboseEngine
)
$ErrorActionPreference = "Stop"
$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
. (Join-Path $PSScriptRoot "assert_no_interactive_godot_game.ps1")
. (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
. (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
$priorityContext = $null
$originalPriority = [Diagnostics.Process]::GetCurrentProcess().PriorityClass
$previousAppData = $env:APPDATA
try {
    [Diagnostics.Process]::GetCurrentProcess().PriorityClass = "BelowNormal"
    $priorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName "PW9 Stage 2 Vulkan QA" -AllowDuringPlay
    if ([Diagnostics.Process]::GetCurrentProcess().PriorityClass -ne "BelowNormal") { throw "Priority verification failed" }
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $diagnosticArgs = @()
    if ($VerboseEngine) { $diagnosticArgs += '--verbose' }
    $qaRoot = Join-Path $ProjectPath (".godot\pw9_stage2\vulkan_{0}_{1}" -f $PID, [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff"))
    New-Item -ItemType Directory -Force -Path $qaRoot | Out-Null
    $env:APPDATA = Join-Path $qaRoot "userdata"
    New-Item -ItemType Directory -Force -Path $env:APPDATA | Out-Null
    foreach ($variant in $Variants) {
        foreach ($resolution in $Resolutions) {
            $log = Join-Path $qaRoot ("{0}_{1}.log" -f $variant, $resolution)
            Assert-MeasurementLaneFree -OperationName "PW9 Stage 2 Vulkan launch"
            $ErrorActionPreference = "Continue"
            try {
                & $godot @diagnosticArgs --path $ProjectPath --windowed --resolution $resolution --rendering-method mobile --rendering-driver vulkan --log-file $log --script res://tests/stage2_wide_vulkan_qa.gd -- "--variant=$variant" "--view=$resolution" "--output=$qaRoot/captures"
                $qaExit = $LASTEXITCODE
            }
            finally { $ErrorActionPreference = "Stop" }
            $lines = @(Get-Content -LiteralPath $log -Encoding UTF8)
            if ($qaExit -ne 0) { throw "PW9 Stage 2 Vulkan exit=$qaExit log=$log" }
            if (@($lines | Where-Object { Test-GodotSeriousErrorLine -Line $_ }).Count -gt 0) { throw "PW9 Stage 2 Vulkan engine errors log=$log" }
            if (-not ($lines -match "stage2_wide_vulkan_qa: ok Vulkan")) { throw "PW9 Stage 2 terminal marker missing log=$log" }
            if (-not ($lines -match '"stage":"scene_teardown_done"')) { throw "PW9 Stage 2 scene retirement missing log=$log" }
            if (-not ($lines -match '"stage":"tree_quit"')) { throw "PW9 Stage 2 graceful shutdown missing log=$log" }
            Write-Host "PW9 Stage 2 Vulkan PASS variant=$variant resolution=$resolution exit=0 log=$log"
        }
    }
}
finally {
    $env:APPDATA = $previousAppData
    Restore-GodotValidationPriority -Context $priorityContext
    [Diagnostics.Process]::GetCurrentProcess().PriorityClass = $originalPriority
}
