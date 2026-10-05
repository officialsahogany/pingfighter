param(
    [string]$GodotExe = '',
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path,
    [ValidateRange(1, 2)][int]$Stage = 1,
    [ValidateSet('smasher', 'viper', 'soldier', 'optimus', 'blacksmith')][string]$Character = 'smasher'
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$caller = [Diagnostics.Process]::GetCurrentProcess()
$originalPriority = $caller.PriorityClass
$originalAppData = $env:APPDATA
$priorityContext = $null
$owned = $null
try {
    $priorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'Molewang v2 icon Vulkan QA' -AllowDuringPlay
    $caller.PriorityClass = 'BelowNormal'
    if ($caller.PriorityClass -ne 'BelowNormal') { throw 'Could not verify caller priority' }
    $stamp = 's{0}_{1}_{2}_{3}' -f $Stage,$Character,$PID,[DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff')
    $run = Join-Path $ProjectPath ('.tmp/molewang_icon_qa/runner_' + $stamp)
    $env:APPDATA = Join-Path $run 'userdata'
    New-Item -ItemType Directory -Force -Path $env:APPDATA | Out-Null
    $log = Join-Path $run 'godot.log'
    $stdout = Join-Path $run 'stdout.log'
    $stderr = Join-Path $run 'stderr.log'
    # Use the GUI engine directly, so the verified process is the Vulkan owner.
    $engine = (Resolve-GodotConsolePath -GodotExe $GodotExe) -replace '_console\.exe$', '.exe'
    $owned = Start-Process -FilePath $engine -ArgumentList @('--path', "`"$ProjectPath`"", '--windowed',
        '--resolution', '1920x1080', '--rendering-method', 'mobile', '--rendering-driver', 'vulkan',
        '--log-file', "`"$log`"", '--script', 'res://tests/molewang_vision_tunnel_raid_icon_visual_qa.gd',
        '--', "--stage=$Stage", "--character=$Character") -WindowStyle Hidden -PassThru `
        -RedirectStandardOutput $stdout -RedirectStandardError $stderr
    $null = $owned.Handle
    $owned.PriorityClass = 'BelowNormal'
    if ($owned.PriorityClass -ne 'BelowNormal') { throw 'Could not verify Vulkan process priority' }
    Write-Output "MOLEWANG_ICON_QA_START pid=$($owned.Id) priority=$($owned.PriorityClass) stage=$Stage character=$Character log=$log"
    $deadline = [DateTime]::UtcNow.AddMinutes(12)
    while (-not $owned.WaitForExit(200)) {
        if ([DateTime]::UtcNow -gt $deadline) { throw 'Owned icon QA exceeded twelve minutes' }
    }
    $lines = @(Get-Content -LiteralPath $stdout -Encoding UTF8) + @(Get-Content -LiteralPath $stderr -Encoding UTF8)
    $lines | ForEach-Object { Write-Output $_ }
    $serious = @($lines | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    $text = $lines -join "`n"
    if ($owned.ExitCode -ne 0 -or $serious.Count -gt 0 -or
        -not $text.Contains('molewang_vision_tunnel_raid_icon_visual_qa: ok') -or
        -not $text.Contains('molewang_vision_tunnel_raid_battle_visual_qa: ok')) {
        throw "Icon QA failed: exit=$($owned.ExitCode) serious=$($serious.Count) log=$log"
    }
    Write-Output "MOLEWANG_ICON_QA_PASS exit=0 stage=$Stage character=$Character viewport=1920x1080 log=$log"
}
finally {
    if ($null -ne $owned) {
        if (-not $owned.HasExited) {
            $null = $owned.CloseMainWindow()
            if (-not $owned.WaitForExit(3000)) { $owned.Kill() }
        }
        $owned.Dispose()
    }
    $env:APPDATA = $originalAppData
    Restore-GodotValidationPriority -Context $priorityContext
    $caller.PriorityClass = $originalPriority
}
