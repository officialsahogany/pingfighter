param([string]$GodotExe = '', [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$context = $null
$savedAppData = $env:APPDATA
try {
    $context = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'FB25 C Vulkan QA' -AllowDuringPlay
    $exe = Resolve-GodotConsolePath -GodotExe $GodotExe
    $token = '{0}_{1}' -f $PID, [datetime]::UtcNow.ToString('yyyyMMddHHmmssfff')
    $logs = Join-Path $ProjectPath ('.godot/fb25_c_visual_' + $token)
    $env:APPDATA = Join-Path $logs 'userdata'
    New-Item -ItemType Directory -Force -Path $env:APPDATA | Out-Null
    $log = Join-Path $logs 'engine.log'
    Assert-MeasurementLaneFree -OperationName 'FB25 C Vulkan launch'
    $ErrorActionPreference = 'Continue'
    try {
        $output = & $exe --path $ProjectPath --log-file $log --windowed --resolution 760x750 --rendering-method mobile --rendering-driver vulkan -s res://tools/fb25_c_casket_visual_qa.gd 2>&1
        $engineExit = $LASTEXITCODE
    } finally { $ErrorActionPreference = 'Stop' }
    $output | Set-Content -LiteralPath (Join-Path $logs 'wrapper.log') -Encoding UTF8
    $output | Where-Object { $_ -match 'FB25_C_CAPTURE|fb25_c_casket_visual_qa:' } | ForEach-Object { Write-Host $_ }
    Write-Host "FB25_C_VULKAN_ENGINE_EXIT=$engineExit LOG=$log"
    $errors = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    if ($engineExit -ne 0 -or $errors.Count -gt 0 -or ($output | Out-String) -notmatch 'fb25_c_casket_visual_qa: ok') { throw 'FB25 C Vulkan QA failed; inspect retained logs' }
    Write-Host 'FB25 C Vulkan QA passed.'
} finally {
    $env:APPDATA = $savedAppData
    Restore-GodotValidationPriority -Context $context
}
