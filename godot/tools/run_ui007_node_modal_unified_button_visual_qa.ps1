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
    $validationPriorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath `
        -OperationName "UI-007 node modal Vulkan QA" -AllowDuringPlay
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $logDir = Join-Path $ProjectPath ".godot\codex_logs"
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $logPath = Join-Path $logDir ("ui007_vulkan_{0}_{1}.log" -f $PID, [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff"))
    $previousPreference = $ErrorActionPreference
    try {
        $ErrorActionPreference = "Continue"
        $output = & $godot --path $ProjectPath --windowed --rendering-method mobile `
            --rendering-driver vulkan --log-file $logPath `
            -s res://tests/ui007_node_modal_unified_button_smoke.gd -- --ui007-capture 2>&1
        $exitCode = $LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = $previousPreference
    }
    $output | ForEach-Object { Write-Host $_ }
    $textOutput = $output | Out-String
    $serious = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    if ($exitCode -ne 0 -or $serious.Count -gt 0 -or
        $textOutput -notmatch 'ui007_node_modal_unified_button_visual_qa: captures=42 renderer=vulkan' -or
        $textOutput -notmatch 'ui007_node_modal_unified_button_smoke: ok') {
        throw "UI-007 Vulkan QA failed (exit=$exitCode, errors=$($serious.Count)); log=$logPath"
    }
    Write-Host "UI-007 node modal Vulkan visual QA passed. captures=42"
}
finally {
    Restore-GodotValidationPriority -Context $validationPriorityContext
}
