param(
    [string]$GodotExe = '',
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path,
    [string]$OutputDirectory = '',
    [ValidateRange(0,1)][int]$Ember = 0
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$context = $null
$caller = [Diagnostics.Process]::GetCurrentProcess()
$oldPriority = $caller.PriorityClass
$oldEmber = $env:TOWER_ASCENT_EMBER_RULES
$oldCapture = $env:S10_QUIT_CAPTURE
try {
    $context = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'S10 windowed shutdown timing' -AllowDuringPlay
    $caller.PriorityClass = 'BelowNormal'
    if ($caller.PriorityClass -ne 'BelowNormal') { throw 'Caller demotion failed' }
    $resolved = Resolve-GodotConsolePath -GodotExe $GodotExe
    $engine = $resolved.Replace('_console.exe', '.exe')
    if (-not (Test-Path -LiteralPath $engine)) { throw 'Direct engine executable required for process exit timestamp' }
    $token = 'tower_s10_quit_{0}_{1}' -f $PID, [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff')
    $private = Join-Path $env:LOCALAPPDATA ($token + '/project')
    New-Item -ItemType Directory -Path $private | Out-Null
    foreach ($directory in Get-ChildItem -LiteralPath $ProjectPath -Directory) {
        if ($directory.Name -eq '.godot') { continue }
        New-Item -ItemType Junction -Path (Join-Path $private $directory.Name) -Target $directory.FullName | Out-Null
    }
    New-Item -ItemType Directory -Path (Join-Path $private '.godot') | Out-Null
    New-Item -ItemType Junction -Path (Join-Path $private '.godot/imported') -Target (Join-Path $ProjectPath '.godot/imported') | Out-Null
    $config = [IO.File]::ReadAllText((Join-Path $ProjectPath 'project.godot'))
    $config = [regex]::Replace($config, '(?m)^config/(?:use_custom_user_dir|custom_user_dir_name)=.*\r?\n', '')
    $config = $config.Replace('[application]', "[application]`nconfig/use_custom_user_dir=true`nconfig/custom_user_dir_name=" + '"' + $token + '"')
    [IO.File]::WriteAllText((Join-Path $private 'project.godot'), $config, [Text.UTF8Encoding]::new($false))
    if (-not $OutputDirectory) { $OutputDirectory = Join-Path $ProjectPath ('.godot/codex_captures/' + $token) }
    New-Item -ItemType Directory -Force -Path $OutputDirectory | Out-Null
    $log = Join-Path $OutputDirectory ($token + '.log')
    $env:TOWER_ASCENT_EMBER_RULES = [string]$Ember
    $env:S10_QUIT_CAPTURE = Join-Path $OutputDirectory ($token + '.png')
    Assert-MeasurementLaneFree -OperationName 'S10 Vulkan child launch'
    $arguments = @('--path', ('"' + $private + '"'), '--windowed', '--resolution', '2020x1246', '--rendering-driver', 'vulkan', '--log-file', ('"' + $log + '"'), '--script', 'res://tools/tower_checkpoint_shutdown_qa.gd')
    $child = Start-Process -FilePath $engine -ArgumentList $arguments -WindowStyle Hidden -PassThru
    $child.PriorityClass = 'BelowNormal'
    if ($child.PriorityClass -ne 'BelowNormal') { throw 'Owned child demotion failed' }
    Write-Output "S10_QUIT_CHILD pid=$($child.Id) priority=$($child.PriorityClass) log=$log"
    if (-not $child.WaitForExit(360000)) {
        Stop-Process -Id $child.Id -Force
        throw 'Owned S10 quit QA timed out; no timing acceptance'
    }
    $exitCode = $child.ExitCode
    $exitWallUsec = [long](($child.ExitTime.ToUniversalTime() - [datetime]'1970-01-01').Ticks / 10)
    $body = [IO.File]::ReadAllText($log)
    $timings = @([regex]::Matches($body, 'APPLICATION_QUIT_TIMING (\{[^\r\n]+\})') | ForEach-Object { $_.Groups[1].Value | ConvertFrom-Json })
    $quit = @($timings | Where-Object stage -eq 'tree_quit')
    $errors = @($body -split '\r?\n' | Where-Object { Test-GodotSeriousErrorLine -Line $_ })
    $tail = if ($quit.Count -eq 1) { $exitWallUsec - [long]$quit[0].wall_unix_usec } else { -1 }
    $report = [pscustomobject]@{pid=$child.Id; ember=$Ember; exit=$exitCode; process_exit_wall_usec=$exitWallUsec; post_tree_quit_usec=$tail; stages=$timings; log=$log; capture=$env:S10_QUIT_CAPTURE; serious_errors=$errors.Count}
    $report | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath ($log + '.timing.json') -Encoding UTF8
    $report | ConvertTo-Json -Compress -Depth 6 | Write-Output
    if ($exitCode -ne 0 -or $errors.Count -gt 0 -or $quit.Count -ne 1 -or $body -notmatch 'S10_QUIT_CHECKS assertions=7 failures=\[\]') { throw "S10 quit QA failed exit=$exitCode errors=$($errors.Count) log=$log" }
    Write-Output 'S10 windowed shutdown QA passed. exit=0'
} finally {
    $env:TOWER_ASCENT_EMBER_RULES = $oldEmber
    $env:S10_QUIT_CAPTURE = $oldCapture
    Restore-GodotValidationPriority -Context $context
    $caller.PriorityClass = $oldPriority
    if ($caller.PriorityClass -ne $oldPriority) { throw 'Caller priority restoration failed' }
}
