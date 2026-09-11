param([string]$GodotExe = '', [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$priority = $null
try {
    $priority = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'Feedback24 A2 Vulkan capture' -AllowDuringPlay
    $exe = Resolve-GodotConsolePath -GodotExe $GodotExe
    $logDir = Join-Path $ProjectPath '.godot/codex_artifacts/fb24_a'
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $log = Join-Path $logDir ("a2_vulkan_{0}_{1}.log" -f $PID, [datetime]::UtcNow.ToString('yyyyMMddHHmmssfff'))
    Assert-MeasurementLaneFree -OperationName 'Feedback24 A2 Vulkan launch'
    $ErrorActionPreference = 'Continue'
    $output = & $exe --path $ProjectPath --windowed --resolution 760x750 --rendering-method mobile --rendering-driver vulkan --log-file $log -s res://tools/feedback24_a_ember_visual_qa.gd 2>&1
    $code = $LASTEXITCODE
    $ErrorActionPreference = 'Stop'
    $output | Write-Output
    $errors = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    if ($code -ne 0 -or $errors.Count -gt 0 -or -not ($output | Out-String).Contains('feedback24_a_ember_visual_qa: ok')) {
        throw "Feedback24 A2 capture failed engine_exit=$code serious_errors=$($errors.Count)"
    }
    Write-Output 'FEEDBACK24_A2_VULKAN_OK exit=0'
} finally {
    Restore-GodotValidationPriority -Context $priority
}
