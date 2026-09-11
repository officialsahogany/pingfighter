param(
    [string]$GodotExe = '',
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path,
    [switch]$Counterproof
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$priorityContext = $null
$savedAppData = $env:APPDATA
try {
    $priorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'Ember node modal QA' -AllowDuringPlay
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $token = '{0}_{1}' -f $PID, [datetime]::UtcNow.ToString('yyyyMMddHHmmssfff')
    $logRoot = Join-Path $ProjectPath '.godot/node_modal_qa'
    New-Item -ItemType Directory -Force -Path $logRoot | Out-Null
    $env:APPDATA = Join-Path $logRoot ('userdata_' + $token)
    New-Item -ItemType Directory -Force -Path $env:APPDATA | Out-Null
    $logPath = Join-Path $logRoot ($token + '.log')
    Assert-MeasurementLaneFree -OperationName 'Ember node modal QA launch'
    $arguments = @('--path', $ProjectPath, '--log-file', $logPath)
    if ($Counterproof) {
        $arguments += @('--headless', '-s', 'res://tests/ember_top_bar_node_modal_smoke.gd', '--', '--disable-run-projection')
    } else {
        $arguments += @('--windowed', '--resolution', '1280x800', '--rendering-method', 'mobile', '--rendering-driver', 'vulkan', '-s', 'res://tools/ember_top_bar_node_modal_visual_qa.gd')
    }
    $ErrorActionPreference = 'Continue'
    try {
        $output = & $godot @arguments 2>&1
        $engineExit = $LASTEXITCODE
    } finally { $ErrorActionPreference = 'Stop' }
    $output | ForEach-Object { Write-Host $_ }
    Write-Host "NODE_MODAL_ENGINE_EXIT=$engineExit LOG=$logPath"
    if ($Counterproof) {
        if ($engineExit -eq 1 -and ($output | Out-String) -match 'ember_mode=false player=0 boss=0' -and ($output | Out-String) -match 'ember_top_bar_node_modal_smoke: FAILED') {
            Write-Host 'NODE_MODAL_COUNTERPROOF intentional RED: disabled projection exposes legacy 0|0'
            exit 1
        }
        throw 'Counterproof did not detect the missing projection'
    }
    $errors = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    if ($engineExit -ne 0 -or $errors.Count -gt 0 -or ($output | Out-String) -notmatch 'ember_top_bar_node_modal_visual_qa: ok') {
        throw 'Ember node modal Vulkan QA failed'
    }
    Write-Host 'Ember node modal Vulkan QA passed.'
} finally {
    $env:APPDATA = $savedAppData
    Restore-GodotValidationPriority -Context $priorityContext
}
