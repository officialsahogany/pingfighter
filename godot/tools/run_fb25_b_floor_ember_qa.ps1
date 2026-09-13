param(
    [string]$GodotExe = '',
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$priorityContext = $null
$savedAppData = $env:APPDATA
$savedBaseline = $env:FB25_B_BASELINE_FADE
$savedRaw = $env:FB25_B_QA_RAW
$originalPriority = [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass
try {
    [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass = 'BelowNormal'
    $priorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'FB25 B Vulkan QA' -AllowDuringPlay
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $token = '{0}_{1}' -f $PID, [datetime]::UtcNow.ToString('yyyyMMddHHmmssfff')
    $logRoot = Join-Path $ProjectPath ('.godot/fb25_b_visual_' + $token)
    New-Item -ItemType Directory -Force -Path $logRoot | Out-Null
    $baselineText = & git -C (Split-Path $ProjectPath -Parent) show '1f09d2bdd37936a82c1ffbe647719f3d22214264:godot/scripts/tower_ascent/tower_ascent_transition_fade_state.gd'
    if ($LASTEXITCODE -ne 0) { throw 'Cannot read immutable F2 transition baseline' }
    $baselinePath = Join-Path $logRoot 'baseline_fade.gd'
    [IO.File]::WriteAllText($baselinePath, ($baselineText -join "`n"), [Text.UTF8Encoding]::new($false))
    $env:FB25_B_BASELINE_FADE = 'res://.godot/fb25_b_visual_' + $token + '/baseline_fade.gd'
    $env:FB25_B_QA_RAW = $logRoot
    $env:APPDATA = Join-Path $logRoot 'userdata'
    New-Item -ItemType Directory -Force -Path $env:APPDATA | Out-Null
    $logPath = Join-Path $logRoot 'engine.log'
    Assert-MeasurementLaneFree -OperationName 'FB25 B Vulkan QA launch'
    $ErrorActionPreference = 'Continue'
    try {
        $output = & $godot --path $ProjectPath --log-file $logPath --windowed --resolution 2020x1246 --rendering-method mobile --rendering-driver vulkan -s res://tools/fb25_b_floor_ember_visual_qa.gd 2>&1
        $engineExit = $LASTEXITCODE
    } finally { $ErrorActionPreference = 'Stop' }
    $output | Set-Content -LiteralPath (Join-Path $logRoot 'wrapper_output.log') -Encoding UTF8
    $output | Where-Object { $_ -match 'FB25_B_CAPTURE|fb25_b_floor_ember_visual_qa:' } | ForEach-Object { Write-Host $_ }
    Write-Host "FB25_B_ENGINE_EXIT=$engineExit LOG=$logPath"
    $errors = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    if ($engineExit -ne 0 -or $errors.Count -gt 0 -or ($output | Out-String) -notmatch 'fb25_b_floor_ember_visual_qa: ok') {
        throw 'FB25 B Vulkan QA failed; inspect retained engine/wrapper logs'
    }
    Write-Host 'FB25 B Vulkan QA passed.'
} finally {
    $env:APPDATA = $savedAppData
    $env:FB25_B_BASELINE_FADE = $savedBaseline
    $env:FB25_B_QA_RAW = $savedRaw
    Restore-GodotValidationPriority -Context $priorityContext
    [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass = $originalPriority
}
