param([string]$Script = 'res://tools/fb24_d_socket_visual_qa.gd', [string]$Terminal = 'fb24_d_socket_visual_qa: ok')
$ErrorActionPreference = 'Stop'
$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$context = $null
$caller = [Diagnostics.Process]::GetCurrentProcess()
$originalPriority = $caller.PriorityClass
$originalEvidenceDir = $env:FB24_D_EVIDENCE_DIR
try {
	if (-not $env:FB24_D_EVIDENCE_DIR) { $env:FB24_D_EVIDENCE_DIR = Join-Path ([IO.Path]::GetTempPath()) 'fb24_d_qa' }
	New-Item -ItemType Directory -Force -Path $env:FB24_D_EVIDENCE_DIR | Out-Null
    $context = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'FB24 D windowed Vulkan QA' -AllowDuringPlay
    $caller.PriorityClass = [Diagnostics.ProcessPriorityClass]::BelowNormal
    $caller.Refresh()
    if ($caller.PriorityClass -ne [Diagnostics.ProcessPriorityClass]::BelowNormal) { throw 'BelowNormal verification failed' }
    $godot = Resolve-GodotConsolePath
    $log = Join-Path $env:FB24_D_EVIDENCE_DIR ('vulkan_{0}_{1}.log' -f $PID,[DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff'))
    Assert-MeasurementLaneFree -OperationName 'FB24 D Vulkan launch'
    $ErrorActionPreference = 'Continue'
    $output = & $godot --path $ProjectPath --windowed --resolution 2020x1246 --rendering-method mobile --rendering-driver vulkan --log-file $log --quit-after 3000 -s $Script 2>&1
    $code = $LASTEXITCODE
    $ErrorActionPreference = 'Stop'
    $output | ForEach-Object { Write-Output $_ }
    $errors = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    if ($code -ne 0 -or $errors.Count -gt 0 -or -not (($output | Out-String).Contains($Terminal))) { throw "FB24 D QA failed engine_exit=$code errors=$($errors.Count) log=$log" }
    Write-Output "FB24_D_VULKAN_PASS engine_exit=$code log=$log"
}
finally {
    $env:FB24_D_EVIDENCE_DIR = $originalEvidenceDir
    Restore-GodotValidationPriority -Context $context
    $caller.PriorityClass = $originalPriority
    $caller.Dispose()
}
