param(
    [ValidateSet('Import', 'Decode', 'Windowed', 'Smoke', 'Warnings', 'Load')][string]$Mode = 'Decode',
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path,
    [string]$GodotExe = '',
    [string[]]$Tests = @('res://tests/sound_work1_ui_cues_smoke.gd'),
    [string[]]$Paths = @()
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
$caller = [Diagnostics.Process]::GetCurrentProcess()
$originalPriority = $caller.PriorityClass
$context = $null
$transcribing = $false
try {
    $context = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName "Sound work1 $Mode" -AllowDuringPlay
    $caller.PriorityClass = 'BelowNormal'
    if ($caller.PriorityClass -ne 'BelowNormal') { throw 'BelowNormal verification failed' }
    $exe = Resolve-GodotConsolePath -GodotExe $GodotExe
    $logDir = Join-Path $ProjectPath '.godot/codex_logs'
    New-Item -ItemType Directory -Force -Path $logDir | Out-Null
    $token = "sound_work1_${Mode}_${PID}_$([DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff'))"
    $log = Join-Path $logDir "$token.log"
    if ($Mode -in @('Smoke', 'Warnings', 'Load')) {
        Start-Transcript -LiteralPath $log | Out-Null
        $transcribing = $true
        Write-Output "SOUND_WORK1_START mode=$Mode priority=$($caller.PriorityClass) log=$log"
        switch ($Mode) {
            'Smoke' { & (Join-Path $PSScriptRoot 'run_smoke_tests.ps1') -ProjectPath $ProjectPath -GodotExe $exe -Tests $Tests }
            'Warnings' {
                if ($Paths.Count -eq 0) {
                    $repo = Split-Path $ProjectPath -Parent
                    $changed = @(git -C $repo diff 8a5920984006246abd0519257a75880e77ca9f7b --name-only -- '*.gd')
                    $untracked = @(git -C $repo ls-files --others --exclude-standard -- '*.gd')
                    $Paths = @(($changed + $untracked) | Sort-Object -Unique | ForEach-Object { $_ -replace '^godot/', 'res://' })
                }
                & (Join-Path $PSScriptRoot 'run_warning_scan.ps1') -ProjectPath $ProjectPath -GodotExe $exe -Paths $Paths
            }
            'Load' { & (Join-Path $PSScriptRoot 'run_headless_load_check.ps1') -ProjectPath $ProjectPath -GodotExe $exe }
        }
        Write-Output "SOUND_WORK1_OK mode=$Mode priority=$($caller.PriorityClass) log=$log"
        return
    }
    $arguments = @('--path', $ProjectPath, '--log-file', $log)
    if ($Mode -eq 'Import') {
        if ($ProjectPath -notlike 'D:*codex_tmp*bosspong_sound_work1*') { throw 'Import is restricted to the isolated sound-work1 tree' }
        $arguments += @('--headless', '--editor', '--import')
    } elseif ($Mode -eq 'Decode') {
        $arguments += @('--headless', '--script', 'res://tools/sound_work1_decode_probe.gd')
    } else {
        $arguments += @('--rendering-method', 'forward_plus', '--rendering-driver', 'vulkan', '--script', 'res://tools/sound_work1_windowed_qa.gd')
    }
    Write-Output "SOUND_WORK1_START mode=$Mode priority=$($caller.PriorityClass) log=$log"
    # Keep native stderr separate on Windows PowerShell 5.1.
    & $exe @arguments 1> (Join-Path $logDir "$token.stdout.log") 2> (Join-Path $logDir "$token.stderr.log")
    $code = $LASTEXITCODE
    Get-Content -LiteralPath (Join-Path $logDir "$token.stdout.log") -Encoding utf8
    Get-Content -LiteralPath (Join-Path $logDir "$token.stderr.log") -Encoding utf8
    if ($code -ne 0) { throw "Sound work1 $Mode exited $code; log=$log" }
    if (Select-String -LiteralPath $log -Pattern 'SCRIPT ERROR|Parse Error' -Quiet) { throw "Sound work1 $Mode emitted script errors; log=$log" }
    Write-Output "SOUND_WORK1_OK mode=$Mode exit=$code priority=$($caller.PriorityClass) log=$log"
} finally {
    if ($transcribing) { Stop-Transcript | Out-Null }
    $caller.PriorityClass = $originalPriority
    if ($caller.PriorityClass -ne $originalPriority) { throw 'Caller priority restoration failed' }
}
