param(
    [string]$GodotExe = "",
    [ValidateSet("battle", "mobile", "clip")][string]$Mode = "battle",
    [string[]]$Resolutions = @("1920x1080", "3838x2157"),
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
    $validationPriorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName "PW9 Stage 7 Vulkan QA" -AllowDuringPlay
    if ([Diagnostics.Process]::GetCurrentProcess().PriorityClass -ne "BelowNormal") { throw "PW9 priority verification failed" }
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $qaRoot = Join-Path $ProjectPath (".godot\pw9_stage7\run_{0}_{1}" -f $PID, [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff"))
    New-Item -ItemType Directory -Force -Path $qaRoot | Out-Null
    $env:APPDATA = Join-Path $qaRoot "userdata"
    New-Item -ItemType Directory -Force -Path $env:APPDATA | Out-Null
    $testName = "stage7_wide_vulkan_qa"
    if ($Mode -eq "mobile") { $testName = "stage7_wide_mobile_pixel_qa"; $Resolutions = @("760x750") }
    if ($Mode -eq "clip") { $testName = "stage7_wide_fx_clip_qa" }
    if ($Mode -eq "mobile" -and $Tag -eq "baseline") {
        # Reproduce the reference without changing any tracked runtime file.
        $repoRoot = (Resolve-Path (Join-Path $ProjectPath "..")).Path
        $baselineRoot = Join-Path $ProjectPath ".godot\pw9_stage7\baseline_sources"
        New-Item -ItemType Directory -Force -Path $baselineRoot | Out-Null
        $sourcePrefix = "godot/scripts/stages/stage7/"
        $paths = @(& git -C $repoRoot ls-tree -r --name-only 440806ef8 -- $sourcePrefix | Where-Object { $_.EndsWith('.gd') })
        if ($LASTEXITCODE -ne 0 -or $paths.Count -eq 0) { throw "PW9 baseline tree unavailable" }
        foreach ($path in $paths) {
            $source = (& git -C $repoRoot show "440806ef8:$path") -join "`n"
            if ($LASTEXITCODE -ne 0) { throw "PW9 baseline source unavailable: $path" }
            $source = $source.Replace('res://scripts/stages/stage7/', 'res://.godot/pw9_stage7/baseline_sources/')
            [IO.File]::WriteAllText((Join-Path $baselineRoot ([IO.Path]::GetFileName($path))), $source + "`n", [Text.UTF8Encoding]::new($false))
        }
    }
    foreach ($resolution in $Resolutions) {
        $log = Join-Path $qaRoot ("{0}_{1}.log" -f $testName, $resolution)
        $ErrorActionPreference = "Continue"
        try {
            & $godot --path $ProjectPath --windowed --resolution $resolution --rendering-method mobile --rendering-driver vulkan --log-file $log --script "res://tests/$testName.gd" -- "--view=$resolution" "--tag=$Tag"
            $qaExit = $LASTEXITCODE
        }
        finally { $ErrorActionPreference = "Stop" }
        $lines = @(Get-Content -LiteralPath $log -Encoding UTF8)
        if ($qaExit -ne 0) { throw "PW9 Stage 7 Vulkan exit=$qaExit log=$log" }
        if (@($lines | Where-Object { Test-GodotSeriousErrorLine -Line $_ }).Count -gt 0) { throw "PW9 Stage 7 Vulkan engine errors log=$log" }
        if (-not ($lines -match "$testName`: ok")) { throw "PW9 Stage 7 terminal marker missing log=$log" }
        Write-Host "PW9 Stage 7 Vulkan PASS mode=$Mode resolution=$resolution exit=0 log=$log"
    }
}
finally {
    $env:APPDATA = $previousAppData
    Restore-GodotValidationPriority -Context $validationPriorityContext
    [Diagnostics.Process]::GetCurrentProcess().PriorityClass = $originalPriority
}
