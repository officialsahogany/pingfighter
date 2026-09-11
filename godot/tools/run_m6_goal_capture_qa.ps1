param(
    [string]$GodotExe = '',
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path,
    [string]$EvidenceDirectory = ''
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
$validationPriorityContext = $null
$previousAppData = $env:APPDATA
try {
    $validationPriorityContext = Assert-NoInteractiveGodotGame `
        -ProjectPath $ProjectPath -OperationName 'M6 goal capture timing Vulkan QA' -AllowDuringPlay
    . (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
    . (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $token = '{0}_{1}' -f $PID, [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff')
    $logDir = Join-Path $ProjectPath '.godot\codex_logs'
    if (-not $EvidenceDirectory) { $EvidenceDirectory = Join-Path $logDir "m6_goal_$token" }
    New-Item -ItemType Directory -Force -Path $logDir, $EvidenceDirectory | Out-Null
    $env:APPDATA = Join-Path $EvidenceDirectory "userdata_$token"
    New-Item -ItemType Directory -Force -Path $env:APPDATA | Out-Null
    $logPath = Join-Path $logDir "m6_goal_capture_$token.log"
    $previousPreference = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $output = & $godot --path $ProjectPath --windowed --resolution 760x750 `
            --rendering-method forward_plus --rendering-driver vulkan `
            --log-file $logPath -s res://tests/m6_goal_capture_pixel_qa.gd `
            -- "--m6-evidence-dir=$EvidenceDirectory" 2>&1
        $code = $LASTEXITCODE
    }
    finally { $ErrorActionPreference = $previousPreference }
    $output | ForEach-Object { Write-Host $_ }
    $serious = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    if ($code -ne 0 -or $serious.Count -gt 0 -or -not ($output -join "`n").Contains('m6_goal_capture_pixel_qa: ok pairs=2')) {
        throw "M6 goal capture QA failed: engine_exit=$code errors=$($serious.Count) log=$logPath"
    }
    Write-Host "M6 goal capture Vulkan QA passed: engine_exit=0 log=$logPath"
}
finally {
    $env:APPDATA = $previousAppData
    Restore-GodotValidationPriority -Context $validationPriorityContext
}
