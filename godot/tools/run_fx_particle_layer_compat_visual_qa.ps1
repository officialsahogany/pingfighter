param(
    [string]$GodotExe = '',
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path,
    [ValidateSet('gl_compatibility', 'mobile', 'forward_plus')]
    [string]$Renderer = 'gl_compatibility'
)
# FxParticleLayer windowed pixel QA. gl_compatibility mirrors the web build's
# WebGL2 renderer (manual particle emission unsupported); mobile/forward_plus
# exercise the GPU path through the same layer.
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$driver = if ($Renderer -eq 'gl_compatibility') { 'opengl3' } else { 'vulkan' }
$validationPriorityContext = $null
try {
    $validationPriorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName "FxParticleLayer $Renderer QA" -AllowDuringPlay
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $logDirectory = Join-Path $ProjectPath '.godot/codex_logs'
    New-Item -ItemType Directory -Force -Path $logDirectory | Out-Null
    $logPath = Join-Path $logDirectory ('fx_particle_layer_{0}_qa_{1}_{2}.log' -f $Renderer, $PID, [datetime]::UtcNow.ToString('yyyyMMddHHmmssfff'))
    Assert-MeasurementLaneFree -OperationName "FxParticleLayer $Renderer process launch"
    $savedErrorAction = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $output = & $godot --path $ProjectPath --windowed --resolution 2020x1246 --rendering-method $Renderer --rendering-driver $driver --log-file $logPath -s res://tools/fx_particle_layer_compat_visual_qa.gd 2>&1
        $engineExit = $LASTEXITCODE
    }
    finally { $ErrorActionPreference = $savedErrorAction }
    $output | ForEach-Object { Write-Host $_ }
    Write-Host "FX_PARTICLE_LAYER_ENGINE_EXIT=$engineExit RENDERER=$Renderer LOG=$logPath"
    # The Compatibility run intentionally provokes the engine's "does not support
    # manually emitting particles" warning in case B; that line is the defect
    # under test, not a QA failure.
    $errors = @($output | Where-Object {
        $line = $_.ToString()
        (Test-GodotSeriousErrorLine -Line $line) -and ($line -notmatch 'does not support manually emitting particles')
    })
    if ($engineExit -ne 0 -or $errors.Count -gt 0 -or ($output | Out-String) -notmatch 'fx_particle_layer_compat_visual_qa: ok') {
        throw "FxParticleLayer $Renderer QA did not pass"
    }
    Write-Host "FxParticleLayer $Renderer QA passed."
}
finally { Restore-GodotValidationPriority -Context $validationPriorityContext }
