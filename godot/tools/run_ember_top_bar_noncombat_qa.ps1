param(
    [string]$GodotExe = '',
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path,
    [string]$EvidenceRoot = (Join-Path $PSScriptRoot '../.godot/noncombat_qa')
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$priorityContext = $null
$savedAppData = $env:APPDATA
$savedRaw = $env:F2_QA_RAW
try {
    $priorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'F2 noncombat Vulkan QA' -AllowDuringPlay
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $token = '{0}_{1}' -f $PID, [datetime]::UtcNow.ToString('yyyyMMddHHmmssfff')
    $logRoot = Join-Path $EvidenceRoot ('visual_' + $token)
    New-Item -ItemType Directory -Force -Path $logRoot | Out-Null
    $env:APPDATA = Join-Path $logRoot 'userdata'
    $env:F2_QA_RAW = Join-Path $logRoot 'raw'
    New-Item -ItemType Directory -Force -Path $env:APPDATA | Out-Null
    $logPath = Join-Path $logRoot 'engine.log'
    Assert-MeasurementLaneFree -OperationName 'F2 noncombat Vulkan QA launch'
    $ErrorActionPreference = 'Continue'
    try {
        $output = & $godot --path $ProjectPath --log-file $logPath --windowed --resolution 1280x800 --rendering-method mobile --rendering-driver vulkan -s res://tools/ember_top_bar_noncombat_visual_qa.gd 2>&1
        $engineExit = $LASTEXITCODE
    } finally { $ErrorActionPreference = 'Stop' }
    $output | ForEach-Object { Write-Host $_ }
    Write-Host "NONCOMBAT_ENGINE_EXIT=$engineExit LOG=$logPath RAW=$env:F2_QA_RAW"
    $errors = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    if ($engineExit -ne 0 -or $errors.Count -gt 0 -or ($output | Out-String) -notmatch 'ember_top_bar_noncombat_visual_qa: ok') {
        throw 'F2 noncombat Vulkan QA failed'
    }
    Write-Host 'F2 noncombat Vulkan QA passed.'
} finally {
    $env:APPDATA = $savedAppData
    $env:F2_QA_RAW = $savedRaw
    Restore-GodotValidationPriority -Context $priorityContext
}
