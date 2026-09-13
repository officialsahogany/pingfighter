param(
    [string]$GodotExe = '',
    [string]$OutputDirectory = '',
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
)
# FB25 E1 Vulkan capture wrapper: real 2020x1246 window, production drawer + flight host,
# publishes 50% PNGs under docs/qa_evidence/fb25_e1_rev1_20260913/after by default.
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$priorityContext = $null
$savedAppData = $env:APPDATA
$savedRaw = $env:FB25_E1_QA_RAW
$savedOutput = $env:FB25_E1_QA_OUTPUT
$originalPriority = [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass
try {
    [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass = 'BelowNormal'
    $priorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'FB25 E1 Vulkan QA' -AllowDuringPlay
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $token = '{0}_{1}' -f $PID, [datetime]::UtcNow.ToString('yyyyMMddHHmmssfff')
    $logRoot = Join-Path $ProjectPath ('.godot/fb25_e1_visual_' + $token)
    New-Item -ItemType Directory -Force -Path $logRoot | Out-Null
    $env:FB25_E1_QA_RAW = $logRoot
    $env:FB25_E1_QA_OUTPUT = $OutputDirectory
    $env:APPDATA = Join-Path $logRoot 'userdata'
    New-Item -ItemType Directory -Force -Path $env:APPDATA | Out-Null
    $logPath = Join-Path $logRoot 'engine.log'
    Assert-MeasurementLaneFree -OperationName 'FB25 E1 Vulkan QA launch'
    $ErrorActionPreference = 'Continue'
    try {
        $output = & $godot --path $ProjectPath --log-file $logPath --windowed --resolution 2020x1246 --rendering-method mobile --rendering-driver vulkan -s res://tools/fb25_e1_floor_ember_visual_qa.gd 2>&1
        $engineExit = $LASTEXITCODE
    } finally { $ErrorActionPreference = 'Stop' }
    $output | Set-Content -LiteralPath (Join-Path $logRoot 'wrapper_output.log') -Encoding UTF8
    $output | Where-Object { $_ -match 'FB25_E1_CAPTURE|fb25_e1_floor_ember_visual_qa:' } | ForEach-Object { Write-Host $_ }
    Write-Host "FB25_E1_ENGINE_EXIT=$engineExit LOG=$logPath"
    $errors = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    if ($engineExit -ne 0 -or $errors.Count -gt 0 -or ($output | Out-String) -notmatch 'fb25_e1_floor_ember_visual_qa: ok') {
        throw 'FB25 E1 Vulkan QA failed; inspect retained engine/wrapper logs'
    }
    Write-Host 'FB25 E1 Vulkan QA passed.'
} finally {
    $env:APPDATA = $savedAppData
    $env:FB25_E1_QA_RAW = $savedRaw
    $env:FB25_E1_QA_OUTPUT = $savedOutput
    Restore-GodotValidationPriority -Context $priorityContext
    [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass = $originalPriority
}
