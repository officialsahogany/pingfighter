param(
    [ValidateSet('Smoke', 'Red', 'Visual', 'Warning', 'Load')][string]$Mode = 'Smoke',
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
$caller = [Diagnostics.Process]::GetCurrentProcess()
$originalPriority = $caller.PriorityClass
$context = $null
$oldRed = $env:W1_EMPTY_ACCENT
$stamp = '{0}_{1}' -f $PID, [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff')
$logDir = Join-Path $ProjectPath '.godot'
$transcript = Join-Path $logDir "w1_${Mode}_${stamp}.log"
try {
    $context = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName "W1 $Mode" -AllowDuringPlay
    $caller.PriorityClass = 'BelowNormal'
    if ($caller.PriorityClass -ne 'BelowNormal') { throw 'W1 priority demotion failed' }
    Write-Host "W1_PRIORITY=$($caller.PriorityClass)"
    if ($Mode -eq 'Red') { $env:W1_EMPTY_ACCENT = '1' } else { Remove-Item Env:W1_EMPTY_ACCENT -ErrorAction SilentlyContinue }
    if ($Mode -in @('Smoke', 'Red')) {
        $runner = Join-Path $PSScriptRoot 'run_smoke_tests.ps1'
        $ErrorActionPreference = 'Continue'
        & powershell -NoProfile -ExecutionPolicy Bypass -File $runner -ProjectPath $ProjectPath -Tests 'res://tests/perk_choice_per_card_description_smoke.gd' *> $transcript
        $childExit = $LASTEXITCODE
        $ErrorActionPreference = 'Stop'
        Get-Content $transcript | Write-Host
        Write-Host "W1_CHILD_EXIT=$childExit"
        $raw = Get-Content $transcript -Raw
        if ($Mode -eq 'Red') {
            if ($childExit -eq 0 -or $raw -notmatch 'W1_EMPTY_ACCENT_REJECTED' -or $raw -match 'Parse Error|Compile Error|lane is busy') { throw 'W1 intentional RED was not detected correctly' }
            Write-Host 'w1_reward_accent_reverse: expected_RED=1 child_exit=1 ok'
        } elseif ($childExit -ne 0) { throw 'W1 smoke failed' }
    } elseif ($Mode -eq 'Visual') {
        $engine = Resolve-GodotConsolePath
        $engineLog = Join-Path $logDir "w1_engine_${stamp}.log"
        Assert-MeasurementLaneFree -OperationName 'W1 Vulkan launch'
        $ErrorActionPreference = 'Continue'
        & $engine --path $ProjectPath --windowed --resolution 2020x1246 --rendering-method mobile --rendering-driver vulkan --log-file $engineLog -s res://tools/w1_reward_accent_visual_qa.gd *> $transcript
        $childExit = $LASTEXITCODE
        $ErrorActionPreference = 'Stop'
        Get-Content $transcript | Write-Host
        Write-Host "W1_CHILD_EXIT=$childExit"
        $raw = Get-Content $transcript -Raw
        if ($childExit -ne 0 -or $raw -match 'SCRIPT ERROR:|ERROR:' -or $raw -notmatch 'w1_reward_accent_visual_qa: ok') { throw 'W1 Vulkan QA failed' }
    } else {
        if ($Mode -eq 'Warning') {
            & (Join-Path $PSScriptRoot 'run_warning_scan.ps1') -ProjectPath $ProjectPath -Paths @('res://tests/perk_choice_per_card_description_smoke.gd', 'res://tools/tower_reward_pick_visual_qa.gd', 'res://tools/w1_reward_accent_visual_qa.gd') *> $transcript
        } else {
            & (Join-Path $PSScriptRoot 'run_headless_load_check.ps1') -ProjectPath $ProjectPath *> $transcript
        }
        Get-Content $transcript | Write-Host
        if ((Get-Content $transcript -Raw) -match 'SCRIPT ERROR:|ERROR:') { throw "W1 $Mode emitted errors" }
    }
    Write-Host "w1_reward_accent_wrapper: mode=$Mode ok"
}
finally {
    if ($null -eq $oldRed) { Remove-Item Env:W1_EMPTY_ACCENT -ErrorAction SilentlyContinue } else { $env:W1_EMPTY_ACCENT = $oldRed }
    Restore-GodotValidationPriority -Context $context
    $caller.PriorityClass = $originalPriority
}
