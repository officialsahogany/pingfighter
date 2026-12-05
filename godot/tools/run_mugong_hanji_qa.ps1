param(
    [ValidateSet('Import','Visual')][string]$Mode='Visual',
    [string]$Script='res://tests/mugong_hanji_watercolor_visual_qa.gd',
    [string]$Resolution='1920x1080',
    [string]$GodotExe='',
    [string]$ProjectPath=(Resolve-Path (Join-Path $PSScriptRoot '..')).Path
)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$context=$null
$caller=[Diagnostics.Process]::GetCurrentProcess()
$previous=$caller.PriorityClass
try {
    if ([IO.Path]::GetFullPath($ProjectPath).StartsWith('C:\main\bosspong', [StringComparison]::OrdinalIgnoreCase)) { throw 'Isolated project required' }
    $context=Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName "Mugong hanji $Mode" -AllowDuringPlay
    $caller.PriorityClass='BelowNormal'
    if ([Diagnostics.Process]::GetCurrentProcess().PriorityClass -ne 'BelowNormal') { throw 'Caller priority not BelowNormal' }
    $godot=Resolve-GodotConsolePath -GodotExe $GodotExe
    $token='{0}_{1}' -f $PID,[DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff')
    $logDir=Join-Path $ProjectPath '.godot/codex_logs'
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $log=Join-Path $logDir "mugong_hanji_${Mode}_$token.log"
    $argsText='--path "'+$ProjectPath+'" --windowed --rendering-method mobile --rendering-driver vulkan --log-file "'+$log+'"'
    if ($Mode -eq 'Import') { $argsText+=' --editor --import' }
    else { $argsText+=' --resolution '+$Resolution+' --script '+$Script }
    $psi=[Diagnostics.ProcessStartInfo]::new()
    $psi.FileName=$godot; $psi.Arguments=$argsText; $psi.UseShellExecute=$false
    $psi.CreateNoWindow=$true; $psi.WindowStyle='Hidden'
    $process=[Diagnostics.Process]::Start($psi)
    $process.PriorityClass='BelowNormal'
    if ($process.PriorityClass -ne 'BelowNormal') { throw 'Engine priority not BelowNormal' }
    Write-Host "MUGONG_HANJI_STARTED mode=$Mode pid=$($process.Id) priority=$($process.PriorityClass) log=$log"
    # Own importer/QA exits itself. Never terminate another editor or game.
    $process.WaitForExit()
    $code=$process.ExitCode; $process.Dispose()
    $lines=Get-Content -LiteralPath $log -Encoding UTF8
    $errors=@($lines | Where-Object { Test-GodotSeriousErrorLine -Line $_ })
    if ($code -ne 0 -or $errors.Count -gt 0) {
        $errors | Select-Object -First 16 | Write-Output
        throw "Mugong $Mode failed exit=$code errors=$($errors.Count) log=$log"
    }
    if ($Mode -eq 'Visual' -and -not ($lines -match 'mugong_hanji_watercolor_visual_qa: ok')) { throw 'Visual terminal marker missing' }
    Write-Host "MUGONG_HANJI_${Mode}_OK engine_exit=$code priority=BelowNormal log=$log"
} finally {
    Restore-GodotValidationPriority -Context $context
    $caller.PriorityClass=$previous
}
