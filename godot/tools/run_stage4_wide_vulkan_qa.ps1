param(
    [string[]]$Resolutions = @("1920x1080", "3838x2157"),
    [string[]]$Variants = @("ponk"),
    [string]$Tag = "pw9",
    [switch]$MobileWidth,
    [switch]$MobilePixels,
    [switch]$ClipPixels
)
$ErrorActionPreference = "Stop"
if ($MobileWidth) { $Tag += "_mobile" }
$projectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
. (Join-Path $PSScriptRoot "assert_no_interactive_godot_game.ps1")
. (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
. (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
$priorityContext = $null
$originalPriority = [Diagnostics.Process]::GetCurrentProcess().PriorityClass
$previousAppData = $env:APPDATA
try {
    [Diagnostics.Process]::GetCurrentProcess().PriorityClass = "BelowNormal"
    $priorityContext = Assert-NoInteractiveGodotGame -ProjectPath $projectPath -OperationName "Stage 4 PW9 Vulkan QA" -AllowDuringPlay
    if ([Diagnostics.Process]::GetCurrentProcess().PriorityClass -ne "BelowNormal") { throw "BelowNormal verification failed" }
    $godot = Resolve-GodotConsolePath
    $run = Join-Path $projectPath (".godot/pw9_stage4/run_{0}_{1}" -f $PID, [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff"))
    New-Item -ItemType Directory -Force -Path $run | Out-Null
    $env:APPDATA = Join-Path $run "userdata"
    New-Item -ItemType Directory -Force -Path $env:APPDATA | Out-Null
    $script = "res://tests/stage4_wide_vulkan_qa.gd"
    $terminal = "^stage4_wide_vulkan_qa: ok"
    if ($MobilePixels) {
        $script = "res://tests/stage4_mobile_pixel_qa.gd"
        $terminal = "^stage4_mobile_pixel_qa: ok"
        $Resolutions = @("760x750")
        $Variants = @("mobile_pixels")
        $baseline = Join-Path $projectPath ".godot/pw9_stage4/baseline"
        New-Item -ItemType Directory -Force -Path $baseline | Out-Null
        # Export the baseline dependency graph as well as its entry scripts, so
        # the mobile replay never compares the candidate with candidate helpers.
        $baselinePaths = @(& git -C $projectPath ls-tree -r --name-only 440806ef8 -- scripts/stages/stage4)
        if ($LASTEXITCODE -ne 0) { throw "Could not enumerate baseline Stage 4 scripts" }
        foreach ($sourcePath in @($baselinePaths | Where-Object { $_.EndsWith('.gd') })) {
            $name = [IO.Path]::GetFileName($sourcePath)
            $source = & git -C $projectPath show ("440806ef8:godot/" + $sourcePath)
            if ($LASTEXITCODE -ne 0) { throw "Could not read baseline renderer $name" }
            $baselineText = (($source -join "`n") + "`n").Replace('res://scripts/stages/stage4/', 'res://.godot/pw9_stage4/baseline/')
            [IO.File]::WriteAllText((Join-Path $baseline $name), $baselineText, [Text.UTF8Encoding]::new($false))
        }
    }
    if ($ClipPixels) {
        $script = "res://tests/stage4_wide_ripple_clip_qa.gd"
        $terminal = "^stage4_wide_ripple_clip_qa: ok"
    }
    foreach ($resolution in $Resolutions) {
        foreach ($variant in $Variants) {
            $log = Join-Path $run ($variant + "_" + $resolution + ".log")
            $extra = @("--view=$resolution", "--variant=$variant", "--tag=$Tag")
            if ($MobileWidth) { $extra += "--mobile-width" }
            $ErrorActionPreference = "Continue"
            try {
                & $godot --path $projectPath --windowed --resolution $resolution --rendering-method mobile --rendering-driver vulkan --log-file $log --script $script -- @extra
                $code = $LASTEXITCODE
            }
            finally { $ErrorActionPreference = "Stop" }
            $lines = @(Get-Content -LiteralPath $log -Encoding UTF8)
            if ($code -ne 0 -or @($lines | Where-Object { Test-GodotSeriousErrorLine -Line $_ }).Count -gt 0 -or -not ($lines -match $terminal)) {
                throw "Stage 4 Vulkan QA failed: exit=$code log=$log"
            }
        }
    }
    Write-Host "Stage 4 PW9 Vulkan QA passed"
}
finally {
    $env:APPDATA = $previousAppData
    Restore-GodotValidationPriority -Context $priorityContext
    [Diagnostics.Process]::GetCurrentProcess().PriorityClass = $originalPriority
}
