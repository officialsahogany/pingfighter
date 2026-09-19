$ErrorActionPreference='Stop'
. 'D:/main/bosspong/godot/tools/assert_no_interactive_godot_game.ps1'
$priority=[Diagnostics.Process]::GetCurrentProcess().PriorityClass
$context=$null
$log=Join-Path $PSScriptRoot ('preview_'+$PID+'_'+[DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff')+'.log')
try {
    [Diagnostics.Process]::GetCurrentProcess().PriorityClass='BelowNormal'
    $context=Assert-NoInteractiveGodotGame -ProjectPath 'D:/main/bosspong/godot' -OperationName 'Isolated Hanji candidate comparison; no main import cache access' -AllowDuringPlay
    if ([Diagnostics.Process]::GetCurrentProcess().PriorityClass -ne 'BelowNormal') { throw 'Priority verification failed' }
    $start=[Diagnostics.ProcessStartInfo]::new()
    $start.FileName='C:/Users/woduq/Downloads/Godot_v4.6.2-stable_win64.exe/Godot_v4.6.2-stable_win64.exe'
    $start.UseShellExecute=$false
    $start.CreateNoWindow=$true
    $start.Arguments='--path "D:/codex_tmp/bosspong_mugong_hanji_20260919/docs/art_candidates/mugong_hanji_20260919/preview" --windowed --resolution 1600x1000 --rendering-method mobile --rendering-driver vulkan --log-file "'+$log+'" --script res://gallery.gd'
    $process=[Diagnostics.Process]::Start($start)
    try {
        $process.PriorityClass='BelowNormal'
        if ($process.PriorityClass -ne 'BelowNormal') { throw 'Engine priority verification failed' }
        if (-not $process.WaitForExit(60000)) { throw 'Owned preview timed out' }
        if ($process.ExitCode -ne 0) { throw 'Preview failed' }
    } finally {
        if (-not $process.HasExited) { $process.Kill(); $process.WaitForExit() }
        $process.Dispose()
    }
    $lines=Get-Content -LiteralPath $log -Encoding UTF8
    if ($lines -match 'SCRIPT ERROR|Parse Error|Failed to load') { throw 'Preview script errors' }
    $lines
    if (-not ($lines -match 'HANJI_STATIC_PREVIEW: ok')) { throw 'Terminal marker missing' }
} finally {
    Restore-GodotValidationPriority -Context $context
    [Diagnostics.Process]::GetCurrentProcess().PriorityClass=$priority
}
