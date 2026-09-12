param(
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path,
    [string]$EvidenceRoot = 'D:/codex_tmp/mc_evidence_20260912'
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
$context = $null
$previousAppData = $env:APPDATA
try {
    $env:APPDATA = Join-Path $EvidenceRoot 'userdata'
    New-Item -ItemType Directory -Force -Path $env:APPDATA | Out-Null
    $context = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'MC isolated editor import' -AllowDuringPlay
    Assert-MeasurementLaneFree -OperationName 'MC isolated editor import launch'
    $godot = Resolve-GodotConsolePath
    New-Item -ItemType Directory -Force -Path $EvidenceRoot | Out-Null
    $token = '{0}_{1}' -f $PID, [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff')
    $log = Join-Path $EvidenceRoot "editor_import_$token.log"
    $stdout = Join-Path $EvidenceRoot "editor_import_$token.stdout.log"
    $stderr = Join-Path $EvidenceRoot "editor_import_$token.stderr.log"
    # A separate, non-headless editor owns this candidate's reimports.
    # It never writes the main editor's .godot directory.
    $arguments = @('--path', ('"{0}"' -f $ProjectPath), '--editor', '--import', '--log-file', ('"{0}"' -f $log))
    $process = Start-Process -FilePath $godot -ArgumentList $arguments -PassThru -WindowStyle Hidden -RedirectStandardOutput $stdout -RedirectStandardError $stderr
    $null = $process.Handle
    $process.PriorityClass = 'BelowNormal'
    if ($process.PriorityClass -ne 'BelowNormal') { throw 'MC editor priority verification failed' }
    Write-Host "MC_EDITOR_PID=$($process.Id) PRIORITY=BelowNormal LOG=$log"
    $process.WaitForExit()
    $code = $process.ExitCode
    Write-Host "MC_EDITOR_EXIT=$code"
    if ($code -ne 0) { throw "MC candidate editor import failed: $code" }
}
finally {
    $env:APPDATA = $previousAppData
    Restore-GodotValidationPriority -Context $context
}
