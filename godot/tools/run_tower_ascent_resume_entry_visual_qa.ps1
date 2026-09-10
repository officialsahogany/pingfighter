param(
    [string]$GodotExe = '',
    [string]$ProjectPath = (Join-Path $PSScriptRoot '..'),
    [switch]$MenuOnly
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$validationPriorityContext = $null
try {
    $validationPriorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'S4 private Vulkan resume QA' -AllowDuringPlay
    if (-not [bool]$validationPriorityContext.Demoted) {
        $previousPriority = [Diagnostics.Process]::GetCurrentProcess().PriorityClass
        [Diagnostics.Process]::GetCurrentProcess().PriorityClass = 'BelowNormal'
        $validationPriorityContext = [pscustomobject]@{ Demoted = $true; OriginalPriorityClass = $previousPriority }
    }
    if ([Diagnostics.Process]::GetCurrentProcess().PriorityClass -ne 'BelowNormal') { throw 'S4 QA requires BelowNormal priority' }
    Write-Output 'S4 QA verified BelowNormal priority; children inherit it.'
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $logDirectory = Join-Path $ProjectPath '.godot/codex_logs'
    New-Item -ItemType Directory -Force -Path $logDirectory | Out-Null
    $logPath = Join-Path $logDirectory ('s4_visual_{0}_{1}.log' -f $PID, [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff'))
    $ErrorActionPreference = 'Continue'
    $arguments = @('--headless', '--path', $ProjectPath, '--log-file', $logPath, '--script', 'res://tools/tower_ascent_resume_entry_visual_qa.gd')
    if ($MenuOnly) { $arguments += @('--', '--s4-menu-only') }
    Assert-MeasurementLaneFree -OperationName 'S4 Vulkan supervisor launch'
    $output = @(& $godot @arguments 2>&1)
    $code = $LASTEXITCODE
    $ErrorActionPreference = 'Stop'
    $output | ForEach-Object { Write-Output $_.ToString() }
    Write-Output ('S4_VISUAL_WRAPPER_EXIT={0} log={1}' -f $code, $logPath)
    $errors = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    if ($code -ne 0 -or $errors.Count -gt 0 -or -not (($output | Out-String).Contains('tower_ascent_resume_entry_visual_qa: ok'))) {
        throw 'S4 visual QA failed; inspect retained logs.'
    }
} finally {
    Restore-GodotValidationPriority -Context $validationPriorityContext
}
