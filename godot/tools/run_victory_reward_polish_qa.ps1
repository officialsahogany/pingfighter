param([ValidateSet('before','after')][string]$Phase = 'after')
$ErrorActionPreference = 'Stop'
$project = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$context = $null
$caller = [Diagnostics.Process]::GetCurrentProcess()
$priority = $caller.PriorityClass
$oldPhase = $env:VICTORY_POLISH_PHASE
try {
    $context = Assert-NoInteractiveGodotGame -ProjectPath $project -OperationName 'Victory reward polish Vulkan QA' -AllowDuringPlay
    $caller.PriorityClass = [Diagnostics.ProcessPriorityClass]::BelowNormal
    $caller.Refresh()
    if ($caller.PriorityClass -ne [Diagnostics.ProcessPriorityClass]::BelowNormal) { throw 'BelowNormal verification failed' }
    $env:VICTORY_POLISH_PHASE = $Phase
    $dir = Join-Path $project '../docs/art_candidates/victory_reward_polish_20260913/qa'
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    $log = Join-Path $dir ('vulkan_{0}_{1}_{2}.log' -f $Phase,$PID,[DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff'))
    $godot = Resolve-GodotConsolePath
    Assert-MeasurementLaneFree -OperationName 'Victory reward polish Vulkan launch'
    $ErrorActionPreference = 'Continue'
    $output = & $godot --path $project --windowed --resolution 760x750 --rendering-method mobile --rendering-driver vulkan --log-file $log --quit-after 3000 -s res://tools/victory_reward_polish_visual_qa.gd 2>&1
    $code = $LASTEXITCODE
    $ErrorActionPreference = 'Stop'
    $output | ForEach-Object { Write-Output $_ }
    $errors = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    if ($code -ne 0 -or $errors.Count -gt 0 -or -not (($output | Out-String).Contains('victory_reward_polish_visual_qa: ok'))) { throw "Victory polish QA failed engine_exit=$code errors=$($errors.Count) log=$log" }
    Write-Output "VICTORY_REWARD_POLISH_VULKAN_PASS phase=$Phase engine_exit=$code log=$log"
}
finally {
    $env:VICTORY_POLISH_PHASE = $oldPhase
    Restore-GodotValidationPriority -Context $context
    $caller.PriorityClass = $priority
    $caller.Dispose()
}
