param(
    [string]$GodotExe = "",
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
)
$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "assert_no_interactive_godot_game.ps1")
. (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
. (Join-Path $PSScriptRoot "godot_output_classifier.ps1")
$validationPriorityContext = $null
try {
    $validationPriorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName "R8 active-item field FX Vulkan QA" -AllowDuringPlay
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $logDir = Join-Path $ProjectPath ".godot/codex_logs"
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $log = Join-Path $logDir ("repair_r8_qa_{0}_{1}.log" -f $PID, [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff"))
    $oldPreference = $ErrorActionPreference
    try {
        $ErrorActionPreference = "Continue"
        $output = & $godot --path $ProjectPath --windowed --resolution 1280x860 --rendering-method mobile --rendering-driver vulkan --log-file $log --script res://tools/repair_r8_active_item_fx_visual_qa.gd 2>&1
        $code = $LASTEXITCODE
    } finally {
        $ErrorActionPreference = $oldPreference
    }
    $output | ForEach-Object { Write-Host $_ }
    $serious = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    if ($code -ne 0 -or $serious.Count -gt 0 -or ($output | Out-String) -notmatch 'repair_r8_active_item_fx_visual_qa: ok') {
        throw "R8 Vulkan QA failed: exit=$code serious_errors=$($serious.Count) log=$log"
    }
    Write-Host "R8 active-item field FX Vulkan QA passed."
} finally {
    Restore-GodotValidationPriority -Context $validationPriorityContext
}
