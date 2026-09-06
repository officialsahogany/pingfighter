param(
    [string]$GodotExe = "",
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path,
    [string]$OutputDir = ""
)

$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "assert_no_interactive_godot_game.ps1")
. (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
. (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
$caller = [Diagnostics.Process]::GetCurrentProcess()
$originalPriority = $caller.PriorityClass
$priorityContext = $null
try {
    $priorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName "FB23 D1 current chrome capture" -AllowDuringPlay
    $caller.PriorityClass = 'BelowNormal'
    if ($caller.PriorityClass -ne 'BelowNormal') { throw 'FB23 D1 BelowNormal priority verification failed' }
    if ([string]::IsNullOrWhiteSpace($OutputDir)) {
        $OutputDir = Join-Path $ProjectPath '../docs/art_candidates/feedback23_d_gauge/qa'
    }
    New-Item -ItemType Directory -Force -Path $OutputDir | Out-Null
    $logPath = Join-Path $OutputDir ("d1_vulkan_{0}_{1}.log" -f $PID, [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff'))
    $godotPath = Resolve-GodotConsolePath -GodotExe $GodotExe
    Write-Output "FB23_D1_START priority=$($caller.PriorityClass) log=$logPath"
    $previousErrorAction = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $output = & $godotPath --path $ProjectPath --windowed --resolution 760x750 --rendering-method mobile --rendering-driver vulkan --log-file $logPath -s res://tools/feedback23_d1_current_chrome_capture.gd -- "--output-dir=$OutputDir" 2>&1
        $godotExit = $LASTEXITCODE
    }
    finally { $ErrorActionPreference = $previousErrorAction }
    $output | ForEach-Object { Write-Output $_ }
    $serious = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    if ($godotExit -ne 0 -or $serious.Count -gt 0 -or -not (($output | Out-String).Contains('FB23_D1_CURRENT_CHROME_OK'))) {
        throw "FB23 D1 capture failed: exit=$godotExit serious=$($serious.Count) log=$logPath"
    }
    $receipt = Get-Content -LiteralPath (Join-Path $OutputDir 'capture_receipts.json') -Raw | ConvertFrom-Json
    if (-not $receipt.ok -or $receipt.captures.Count -ne 6) { throw 'FB23 D1 incomplete receipts' }
    foreach ($capture in $receipt.captures) {
        if (-not (Test-Path -LiteralPath (Join-Path $OutputDir $capture.file))) { throw "Missing capture $($capture.file)" }
    }
    Write-Output "FB23_D1_WRAPPER_OK exit=$godotExit serious=0 captures=6 priority=$($caller.PriorityClass)"
}
finally {
    Restore-GodotValidationPriority -Context $priorityContext
    $caller.PriorityClass = $originalPriority
    if ($caller.PriorityClass -ne $originalPriority) { throw 'FB23 D1 failed to restore caller priority' }
}
