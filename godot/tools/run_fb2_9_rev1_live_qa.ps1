param(
    [string]$GodotExe = '',
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path,
    [string]$OutputDir = ''
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$stamp = '{0}_{1}' -f $PID,[DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff')
$caller = [Diagnostics.Process]::GetCurrentProcess()
$originalPriority = $caller.PriorityClass
$previousAppData = $env:APPDATA
$priorityContext = $null
try {
    $priorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'FB2-9 rev1 reward preview and stowed title Vulkan QA' -AllowDuringPlay
    $caller.PriorityClass = 'BelowNormal'
    if ($caller.PriorityClass -ne 'BelowNormal') { throw 'Validation priority verification failed' }
    Write-Output 'FB2-9 rev1 live QA priority verified: BelowNormal'
    if ([string]::IsNullOrWhiteSpace($OutputDir)) { $OutputDir = Join-Path $ProjectPath ".godot\fb2_9_evidence\rev1_$stamp" }
    New-Item -ItemType Directory -Force -Path $OutputDir | Out-Null
    $env:APPDATA = Join-Path $OutputDir 'userdata'
    New-Item -ItemType Directory -Force -Path $env:APPDATA | Out-Null
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    foreach ($script in @(
        'res://tests/tower_ascent_map_overlay_input_smoke.gd',
        'res://tools/character_info_lingpet_stowed_capture.gd'
    )) {
        $slug = [IO.Path]::GetFileNameWithoutExtension($script)
        $log = Join-Path $OutputDir "${slug}_$stamp.log"
        $ErrorActionPreference = 'Continue'
        $output = & $godot --path $ProjectPath --windowed --resolution 2020x1246 --rendering-method mobile --rendering-driver vulkan --log-file $log -s $script -- --live "--output-dir=$OutputDir" 2>&1
        $code = $LASTEXITCODE
        $ErrorActionPreference = 'Stop'
        $output | ForEach-Object { Write-Output $_ }
        $serious = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
        if ($code -ne 0 -or $serious.Count -gt 0 -or -not ($output | Out-String).Contains("${slug}: ok")) {
            throw "FB2-9 rev1 live QA failed: script=$script exit=$code serious=$($serious.Count) log=$log"
        }
        Write-Output "FB2-9 rev1 live script passed: $slug exit=$code"
    }
    foreach ($capture in @('pending_reward_map_preview.png', 'floor_02_title.png', 'stowed_tab.png')) {
        if (-not (Test-Path -LiteralPath (Join-Path $OutputDir $capture))) { throw "Missing capture: $capture" }
    }
    Write-Output "FB2-9 rev1 Vulkan QA passed: required_captures=3 output=$OutputDir"
}
finally {
    $env:APPDATA = $previousAppData
    Restore-GodotValidationPriority -Context $priorityContext
    $caller.PriorityClass = $originalPriority
    if ($caller.PriorityClass -ne $originalPriority) { throw 'Caller priority restoration failed' }
}
