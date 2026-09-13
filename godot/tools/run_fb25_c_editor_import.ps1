param([string]$GodotExe = '')
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
$project = (Resolve-Path (Join-Path $PSScriptRoot '../.godot/fb25_c_editor_import')).Path
$context = $null
try {
    $context = Assert-NoInteractiveGodotGame -ProjectPath $project -OperationName 'FB25 C isolated editor import' -AllowDuringPlay
    $exe = Resolve-GodotConsolePath -GodotExe $GodotExe
    $token = '{0}_{1}' -f $PID, [datetime]::UtcNow.ToString('yyyyMMddHHmmssfff')
    $log = Join-Path $project ('editor_' + $token + '.log')
    Assert-MeasurementLaneFree -OperationName 'FB25 C editor launch'
    $process = Start-Process -FilePath $exe -ArgumentList @('--editor', '--path', $project, '--log-file', $log, '--rendering-method', 'mobile', '--rendering-driver', 'vulkan', '--quit') -WindowStyle Hidden -PassThru
    $process.PriorityClass = 'BelowNormal'
    if ($process.PriorityClass -ne 'BelowNormal') { throw 'Editor priority verification failed' }
    $process.WaitForExit()
    Write-Host "FB25_C_EDITOR_EXIT=$($process.ExitCode) LOG=$log"
    if ($process.ExitCode -ne 0) { throw 'Task-owned editor import failed' }
} finally {
    Restore-GodotValidationPriority -Context $context
}
