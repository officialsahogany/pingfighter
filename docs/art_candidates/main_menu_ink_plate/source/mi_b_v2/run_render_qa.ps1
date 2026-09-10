param([string]$GodotExe = '')
$ErrorActionPreference = 'Stop'
$taskRepo = (Resolve-Path (Join-Path $PSScriptRoot '../../../../..')).Path
$taskProject = Join-Path $taskRepo 'godot'
$qaDir = Join-Path $taskRepo 'docs/art_candidates/main_menu_ink_plate/qa/mi_b_v2'
. (Join-Path $taskProject 'tools/assert_no_interactive_godot_game.ps1')
. (Join-Path $taskProject 'tools/resolve_godot_exe.ps1')
. (Join-Path $taskProject 'tools/godot_output_classifier.ps1')
$priorityContext = $null
try {
    $priorityContext = Assert-NoInteractiveGodotGame -ProjectPath $taskProject -OperationName 'MI-B v2 candidate Vulkan composition' -AllowDuringPlay
    if (-not [bool]$priorityContext.Demoted) {
        $original = [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass
        [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass = 'BelowNormal'
        $priorityContext = [pscustomobject]@{ Demoted = $true; OriginalPriorityClass = $original }
    }
    $actual = [System.Diagnostics.Process]::GetCurrentProcess().PriorityClass
    if ($actual -ne 'BelowNormal') { throw "Expected BelowNormal, got $actual" }
    Write-Host "Verified validation priority: $actual"
    Assert-MeasurementLaneFree -OperationName 'MI-B v2 candidate Vulkan launch'
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $token = '{0}_{1}' -f $PID, [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff')
    $logPath = Join-Path $qaDir "vulkan_$token.log"
    $savedErrorPreference = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $output = & $godot --path $taskProject --windowed --resolution 1920x1080 --rendering-method mobile --rendering-driver vulkan --log-file $logPath --script (Join-Path $PSScriptRoot 'render_qa.gd') 2>&1
        $code = $LASTEXITCODE
    } finally { $ErrorActionPreference = $savedErrorPreference }
    $output | ForEach-Object { Write-Host $_ }
    $serious = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    if ($code -ne 0 -or $serious.Count -gt 0 -or -not (($output | Out-String).Contains('MI-B v2 candidate Vulkan QA: ok'))) {
        throw "Candidate Vulkan QA failed: exit=$code serious=$($serious.Count), log=$logPath"
    }
    Write-Host "MI-B v2 candidate Vulkan wrapper: PASS (exit $code)"
} finally { Restore-GodotValidationPriority -Context $priorityContext }
