param(
    [string]$GodotExe = '',
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path,
    [ValidateSet('all','podo','gaksi')][string]$Variant = 'all',
    [switch]$Reverse
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$priorityContext = $null
$caller = [Diagnostics.Process]::GetCurrentProcess()
$oldPriority = $caller.PriorityClass
$names = @('P2_RESULT_VARIANT_OUTPUT','P2_RESULT_VARIANT_ONLY','P2_RESULT_VARIANT_REVERSE','APPDATA')
$saved = @{}
foreach ($name in $names) { $saved[$name] = [Environment]::GetEnvironmentVariable($name,'Process') }
try {
    $priorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'P2 result variant Vulkan QA' -AllowDuringPlay
    $caller.PriorityClass = 'BelowNormal'
    if ($caller.PriorityClass -ne 'BelowNormal') { throw 'P2 QA priority verification failed' }
    $token = '{0}_{1}_{2}' -f $Variant,$PID,[DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff')
    $outputDir = Join-Path $ProjectPath ('.godot/p2_variant_qa/' + $token)
    New-Item -ItemType Directory -Force -Path $outputDir | Out-Null
    $env:P2_RESULT_VARIANT_OUTPUT = $outputDir
    $env:P2_RESULT_VARIANT_ONLY = if ($Variant -eq 'all') { '' } else { $Variant }
    $env:P2_RESULT_VARIANT_REVERSE = [string][int]$Reverse.IsPresent
    $env:APPDATA = Join-Path $outputDir 'userdata'
    New-Item -ItemType Directory -Force -Path $env:APPDATA | Out-Null
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    Assert-MeasurementLaneFree -OperationName 'P2 result variant Vulkan launch'
    $oldError = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $output = & $godot --verbose --path $ProjectPath --windowed --resolution 760x750 --rendering-method mobile --rendering-driver vulkan --log-file (Join-Path $outputDir 'engine.log') -s res://tests/stage1_result_texture_variant_smoke.gd 2>&1
        $engineExit = $LASTEXITCODE
    } finally { $ErrorActionPreference = $oldError }
    $output | Set-Content -Encoding UTF8 (Join-Path $outputDir 'output.log')
    $output | ForEach-Object { Write-Host $_ }
    $serious = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    $leaks = @($output | Where-Object { Test-GodotLeakDiagnosticLine -Line $_.ToString() })
    Write-Output "P2_VARIANT_QA_RESULT engine_exit=$engineExit errors=$($serious.Count) leaks=$($leaks.Count) reverse=$Reverse output=$outputDir"
    if ($engineExit -ne 0 -or $serious.Count -gt 0 -or $leaks.Count -gt 0 -or -not (($output | Out-String).Contains('stage1_result_texture_variant_smoke: ok'))) { throw 'P2 variant QA failed; see result receipt' }
    Write-Output 'P2_VARIANT_QA_OK exit=0'
} finally {
    foreach ($name in $names) { [Environment]::SetEnvironmentVariable($name,$saved[$name],'Process') }
    Restore-GodotValidationPriority -Context $priorityContext
    $caller.PriorityClass = $oldPriority
}
