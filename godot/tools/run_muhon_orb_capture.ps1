param(
    [string]$GodotExe = "",
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path,
    [string]$OutputPath = ""
)

$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "assert_no_interactive_godot_game.ps1")
. (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
. (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
$caller = [Diagnostics.Process]::GetCurrentProcess()
$originalPriority = $caller.PriorityClass
$priorityContext = $null
try {
    $priorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName "Muhon orb capture" -AllowDuringPlay
    $caller.PriorityClass = 'BelowNormal'
    if ($caller.PriorityClass -ne 'BelowNormal') { throw 'Muhon orb capture BelowNormal priority verification failed' }
    $logDir = Join-Path $ProjectPath '.godot\codex_logs'
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $stamp = "{0}_{1}" -f $PID, [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff')
    $logPath = Join-Path $logDir ("muhon_orb_capture_{0}.log" -f $stamp)
    if ([string]::IsNullOrWhiteSpace($OutputPath)) {
        $OutputPath = Join-Path $ProjectPath ('.godot\codex_captures\muhon_orb_capture_{0}.png' -f $stamp)
    }
    $godotPath = Resolve-GodotConsolePath -GodotExe $GodotExe
    Write-Output "MUHON_ORB_START priority=$($caller.PriorityClass) log=$logPath"
    $previousErrorAction = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $output = & $godotPath --path $ProjectPath --windowed --resolution 760x750 --rendering-method mobile --rendering-driver vulkan --log-file $logPath -s res://tools/muhon_orb_capture.gd -- "--output=$OutputPath" 2>&1
        $godotExit = $LASTEXITCODE
    }
    finally { $ErrorActionPreference = $previousErrorAction }
    $output | ForEach-Object { Write-Output $_ }
    $serious = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    if ($godotExit -ne 0 -or $serious.Count -gt 0 -or -not (($output | Out-String).Contains('MUHON_ORB_CAPTURE_OK'))) {
        throw "Muhon orb capture failed: exit=$godotExit serious=$($serious.Count) log=$logPath"
    }
    if (-not (Test-Path -LiteralPath $OutputPath)) { throw "Missing capture $OutputPath" }
    Write-Output "MUHON_ORB_CAPTURE_DONE $OutputPath"
}
finally {
    Restore-GodotValidationPriority -Context $priorityContext
    $caller.PriorityClass = $originalPriority
    if ($caller.PriorityClass -ne $originalPriority) { throw 'Muhon orb capture failed to restore caller priority' }
}
