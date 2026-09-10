param(
    [string]$GodotExe = '',
    [string]$ProjectPath = (Join-Path $PSScriptRoot '..')
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$validationPriorityContext = $null
try {
    $validationPriorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'S6 private Vulkan discard QA' -AllowDuringPlay
    if (-not [bool]$validationPriorityContext.Demoted) {
        $previousPriority = [Diagnostics.Process]::GetCurrentProcess().PriorityClass
        [Diagnostics.Process]::GetCurrentProcess().PriorityClass = 'BelowNormal'
        $validationPriorityContext = [pscustomobject]@{ Demoted = $true; OriginalPriorityClass = $previousPriority }
    }
    if ([Diagnostics.Process]::GetCurrentProcess().PriorityClass -ne 'BelowNormal') { throw 'S6 QA requires BelowNormal priority' }
    Write-Output 'S6 QA verified BelowNormal priority; children inherit it.'
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $logDirectory = Join-Path $ProjectPath '.godot/codex_logs'
    New-Item -ItemType Directory -Force -Path $logDirectory | Out-Null
    $logPath = Join-Path $logDirectory ('s6_visual_{0}_{1}.log' -f $PID, [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff'))
    Assert-MeasurementLaneFree -OperationName 'S6 Vulkan supervisor launch'
    $ErrorActionPreference = 'Continue'
    $output = @(& $godot --headless --path $ProjectPath --log-file $logPath --script 'res://tools/tower_ascent_run_end_discard_visual_qa.gd' 2>&1)
    $code = $LASTEXITCODE
    $ErrorActionPreference = 'Stop'
    $output | ForEach-Object { Write-Output $_.ToString() }
    Write-Output ('S6_VISUAL_CHILD_SUPERVISOR_EXIT={0} log={1}' -f $code, $logPath)
    $errors = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    if ($code -ne 0 -or $errors.Count -gt 0 -or -not (($output | Out-String).Contains('tower_ascent_run_end_discard_visual_qa: ok'))) {
        throw 'S6 visual QA failed; inspect retained logs.'
    }
    Write-Output 'S6_VISUAL_WRAPPER: ok'
} finally {
    Restore-GodotValidationPriority -Context $validationPriorityContext
}
