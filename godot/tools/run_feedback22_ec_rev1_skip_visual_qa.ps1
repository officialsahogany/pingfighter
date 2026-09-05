param(
    [string]$GodotExe = "",
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path,
    [string]$OutputDir = ""
)
$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "assert_no_interactive_godot_game.ps1")
. (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
. (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
$previousAppData = $env:APPDATA
$previousCaptureDir = $env:FB22_EC_CAPTURE_DIR
$originalPriority = [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass
$priorityContext = $null
$runToken = "{0}_{1}" -f $PID, [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff")
if ($OutputDir -eq "") { $OutputDir = "D:\codex_tmp\fb22_ec_visual_$runToken" }
try {
    $priorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName "FB22 EC rev1 skip Vulkan QA" -AllowDuringPlay
    [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass = 'BelowNormal'
    if ([System.Diagnostics.Process]::GetCurrentProcess().PriorityClass -ne 'BelowNormal') { throw 'Priority verification failed' }
    New-Item -ItemType Directory -Force -Path $OutputDir | Out-Null
    $env:APPDATA = Join-Path $ProjectPath ".godot\codex_userdata\fb22_ec_$runToken"
    New-Item -ItemType Directory -Force -Path $env:APPDATA | Out-Null
    $env:FB22_EC_CAPTURE_DIR = $OutputDir
    $logPath = Join-Path $OutputDir "session_$runToken.log"
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    Write-Host "Priority=BelowNormal; windowed Vulkan; log=$logPath"
    $previousErrorActionPreference = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $output = & $godot --path $ProjectPath --windowed --resolution 760x750 --rendering-method mobile --rendering-driver vulkan --log-file $logPath -s res://tools/feedback22_ec_rev1_skip_visual_qa.gd 2>&1
        $exitCode = $LASTEXITCODE
    } finally { $ErrorActionPreference = $previousErrorActionPreference }
    $output | ForEach-Object { Write-Host $_ }
    $errors = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    foreach ($capture in @('roll2_after_space.png', 'roll3_after_escape.png', 'battle_resumed.png')) {
        if (-not (Test-Path -LiteralPath (Join-Path $OutputDir $capture))) { throw "Missing capture: $capture" }
    }
    if ($exitCode -ne 0 -or $errors.Count -gt 0 -or ($output | Out-String) -notmatch 'feedback22_ec_rev1_skip_visual_qa: ok') {
        throw "FB22 EC Vulkan QA failed: exit=$exitCode errors=$($errors.Count); log=$logPath"
    }
    Write-Host "FB22 EC rev1 Vulkan QA passed: $OutputDir"
} finally {
    $env:APPDATA = $previousAppData
    $env:FB22_EC_CAPTURE_DIR = $previousCaptureDir
    Restore-GodotValidationPriority -Context $priorityContext
    [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass = $originalPriority
}
