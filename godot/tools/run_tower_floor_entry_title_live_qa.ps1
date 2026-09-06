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
    $priorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'FB2-9 floor entry MainScene Vulkan QA' -AllowDuringPlay
    $caller.PriorityClass = 'BelowNormal'
    if ($caller.PriorityClass -ne 'BelowNormal') { throw 'Validation priority verification failed' }
    Write-Output 'FB2-9 live QA priority verified: BelowNormal'
    if ([string]::IsNullOrWhiteSpace($OutputDir)) { $OutputDir = Join-Path $ProjectPath ".godot\fb2_9_evidence\live_$stamp" }
    New-Item -ItemType Directory -Force -Path $OutputDir | Out-Null
    $env:APPDATA = Join-Path $OutputDir 'userdata'
    New-Item -ItemType Directory -Force -Path $env:APPDATA | Out-Null
    $log = Join-Path $OutputDir "godot_$stamp.log"
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $ErrorActionPreference = 'Continue'
    $output = & $godot --path $ProjectPath --windowed --resolution 2020x1246 --rendering-method mobile --rendering-driver vulkan --log-file $log -s res://tests/tower_floor_entry_title_production_smoke.gd -- --live "--output-dir=$OutputDir" 2>&1
    $code = $LASTEXITCODE
    $ErrorActionPreference = 'Stop'
    $output | ForEach-Object { Write-Output $_ }
    $serious = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    if ($code -ne 0 -or $serious.Count -gt 0 -or -not ($output | Out-String).Contains('tower_floor_entry_title_production_smoke: ok')) {
        throw "FB2-9 live QA failed: exit=$code serious=$($serious.Count) log=$log"
    }
    foreach ($floor in @(1,2,3)) {
        if (-not (Test-Path -LiteralPath (Join-Path $OutputDir ('floor_{0:00}_title.png' -f $floor)))) { throw "Missing floor $floor capture" }
    }
    Write-Output "FB2-9 floor entry MainScene Vulkan QA passed: captures=3 output=$OutputDir log=$log"
}
finally {
    $env:APPDATA = $previousAppData
    Restore-GodotValidationPriority -Context $priorityContext
    $caller.PriorityClass = $originalPriority
    if ($caller.PriorityClass -ne $originalPriority) { throw 'Caller priority restoration failed' }
}
