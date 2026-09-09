param(
    [string]$GodotExe = "",
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
. (Join-Path $PSScriptRoot 'short_hitstop_validation_priority.ps1')
$priorityContext = $null
$monitorContext = $null
$caller = [Diagnostics.Process]::GetCurrentProcess()
$originalPriority = $caller.PriorityClass
try {
    $priorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'SW-D hitstop Vulkan QA' -AllowDuringPlay
    $caller.PriorityClass = 'BelowNormal'
    if ($caller.PriorityClass -ne 'BelowNormal') { throw 'BelowNormal priority required' }
    $exe = Resolve-GodotConsolePath -GodotExe $GodotExe
    $logDir = Join-Path $ProjectPath '.tmp/sw_d'
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $logPath = Join-Path $logDir ("vulkan_{0}_{1}.log" -f $PID, [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff'))
    $monitorContext = Start-ShortHitstopPriorityMonitor -ProjectPath $ProjectPath
    Write-Output "SWD_QA_START priority=$($caller.PriorityClass) log=$logPath"
    $ErrorActionPreference = 'Continue'
    $output = & $exe --path $ProjectPath --windowed --rendering-method mobile --rendering-driver vulkan --resolution 760x750 --log-file $logPath --script res://tools/short_hitstop_visual_qa.gd 2>&1
    $code = $LASTEXITCODE
    $ErrorActionPreference = 'Stop'
    $output | ForEach-Object { Write-Output $_ }
    $errors = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    if ($code -ne 0 -or $errors.Count -gt 0 -or -not ($output -match 'short_hitstop_visual_qa: ok')) { throw "SW-D QA failed exit=$code serious=$($errors.Count)" }
    Write-Output 'SWD_QA_OK exit=0'
}
finally {
    try { Stop-ShortHitstopPriorityMonitor -Context $monitorContext -EvidencePath ($logPath + '.priority.json') }
    finally {
        Restore-GodotValidationPriority -Context $priorityContext
        $caller.PriorityClass = $originalPriority
        if ($caller.PriorityClass -ne $originalPriority) { throw 'SW-D caller priority restoration failed' }
        Write-Output "SWD_CALLER_PRIORITY_RESTORED=$($caller.PriorityClass)"
    }
}
