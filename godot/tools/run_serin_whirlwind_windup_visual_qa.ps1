param(
    [string]$GodotExe = "",
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
)
$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "assert_no_interactive_godot_game.ps1")
. (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
. (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
$priorityContext = $null
$caller = [Diagnostics.Process]::GetCurrentProcess()
$originalPriority = $caller.PriorityClass
try {
    if (Test-Path -LiteralPath 'D:\tmp\stutter_audit_0902\LANE_BUSY.flag') { throw 'Serin QA waits for performance lane release' }
    $priorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'Serin windup Vulkan QA' -AllowDuringPlay
    $caller.PriorityClass = 'BelowNormal'
    if ($caller.PriorityClass -ne 'BelowNormal') { throw 'BelowNormal priority required' }
    $exe = Resolve-GodotConsolePath -GodotExe $GodotExe
    $logDir = Join-Path $ProjectPath '.tmp\serin_windup'
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $logPath = Join-Path $logDir ("vulkan_{0}_{1}.log" -f $PID, [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff'))
    Write-Output "SERIN_QA_START priority=$($caller.PriorityClass) log=$logPath"
    $ErrorActionPreference = 'Continue'
    $output = & $exe --path $ProjectPath --rendering-method mobile --rendering-driver vulkan --resolution 760x750 --log-file $logPath --script res://tools/serin_whirlwind_windup_visual_qa.gd 2>&1
    $code = $LASTEXITCODE
    $ErrorActionPreference = 'Stop'
    $output | ForEach-Object { Write-Output $_ }
    $errors = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    if ($code -ne 0 -or $errors.Count -gt 0 -or -not ($output -match 'serin_whirlwind_windup_visual_qa: ok')) { throw "Serin QA failed exit=$code serious=$($errors.Count)" }
    Write-Output 'SERIN_QA_OK exit=0'
}
finally {
    Restore-GodotValidationPriority -Context $priorityContext
    $caller.PriorityClass = $originalPriority
}
