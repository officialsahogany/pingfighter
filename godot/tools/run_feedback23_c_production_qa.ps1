param(
    [string]$GodotExe = '',
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path,
    [ValidateSet('new_run', 'teddy')][string]$Case = 'new_run',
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
    $priorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'FB23-C production Vulkan QA' -AllowDuringPlay
    $caller.PriorityClass = 'BelowNormal'
    if ($caller.PriorityClass -ne 'BelowNormal') { throw 'Validation priority verification failed' }
    Write-Output 'FB23-C QA priority verified: BelowNormal'
    if ([string]::IsNullOrWhiteSpace($OutputDir)) { $OutputDir = Join-Path $ProjectPath ".godot\fb23_c\${Case}_$stamp" }
    New-Item -ItemType Directory -Force -Path $OutputDir | Out-Null
    $env:APPDATA = Join-Path $OutputDir 'userdata'
    New-Item -ItemType Directory -Force -Path $env:APPDATA | Out-Null
    $log = Join-Path $OutputDir "godot_$stamp.log"
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $ErrorActionPreference = 'Continue'
    $output = & $godot --path $ProjectPath --windowed --resolution 2020x1246 --rendering-method mobile --rendering-driver vulkan --log-file $log -s res://tools/feedback23_c_production_qa.gd -- "--case=$Case" "--output-dir=$OutputDir" 2>&1
    $code = $LASTEXITCODE
    $ErrorActionPreference = 'Stop'
    $output | ForEach-Object { Write-Output $_ }
    $serious = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    if ($code -ne 0 -or $serious.Count -gt 0 -or -not ($output | Out-String).Contains('feedback23_c_production_qa: ok')) {
        throw "FB23-C QA failed: exit=$code serious=$($serious.Count) log=$log"
    }
    Write-Output "FB23-C production Vulkan QA passed: case=$Case output=$OutputDir log=$log"
}
finally {
    $env:APPDATA = $previousAppData
    Restore-GodotValidationPriority -Context $priorityContext
    $caller.PriorityClass = $originalPriority
    if ($caller.PriorityClass -ne $originalPriority) { throw 'Caller priority restoration failed' }
}
