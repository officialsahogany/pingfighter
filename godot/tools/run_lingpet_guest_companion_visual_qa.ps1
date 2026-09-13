param([string]$GodotExe = "", [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$validationPriorityContext = $null
$callerPriority = [Diagnostics.Process]::GetCurrentProcess().PriorityClass
try {
    [Diagnostics.Process]::GetCurrentProcess().PriorityClass = 'BelowNormal'
    if ([Diagnostics.Process]::GetCurrentProcess().PriorityClass -ne 'BelowNormal') { throw 'BelowNormal priority required' }
    $validationPriorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'MF-C guest Vulkan QA' -AllowDuringPlay
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $logDir = Join-Path $ProjectPath '.godot/codex_logs'
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $logPath = Join-Path $logDir ('mf_c_visual_{0}_{1}.log' -f $PID, [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff'))
    $ErrorActionPreference = 'Continue'
    $output = & $godot --path $ProjectPath --windowed --rendering-method mobile --rendering-driver vulkan --resolution 2020x1246 --log-file $logPath -s res://tools/lingpet_guest_companion_visual_qa.gd 2>&1
    $exitCode = $LASTEXITCODE
    $ErrorActionPreference = 'Stop'
    $output | ForEach-Object { Write-Host $_ }
    $serious = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    if ($exitCode -ne 0 -or $serious.Count -gt 0 -or -not ($output | Out-String).Contains('lingpet_guest_companion_visual_qa: ok')) { throw "MF-C Vulkan failed: exit=$exitCode serious=$($serious.Count) log=$logPath" }
    foreach ($capture in @('guest_entry','guest_120s','guest_info','restored_info')) {
        if (-not (Test-Path -LiteralPath (Join-Path $ProjectPath ".godot/codex_captures/mf_c/$capture.png"))) { throw "Missing $capture capture" }
    }
    Write-Host 'MF-C guest Vulkan visual QA passed.'
}
finally {
    Restore-GodotValidationPriority -Context $validationPriorityContext
    [Diagnostics.Process]::GetCurrentProcess().PriorityClass = $callerPriority
}
