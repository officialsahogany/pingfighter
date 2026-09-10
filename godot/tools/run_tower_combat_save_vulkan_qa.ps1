param(
    [string]$GodotExe = '',
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path,
    [string]$OutputDirectory = ''
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'godot_output_classifier.ps1')
$validationPriorityContext = $null
$previousCaptureDirectory = $env:S5_CAPTURE_DIR
try {
    $validationPriorityContext = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'S5 combat save Vulkan QA' -AllowDuringPlay
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    $tag = '{0}_{1}' -f $PID, [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff')
    if (-not $OutputDirectory) { $OutputDirectory = Join-Path $ProjectPath ('.godot/codex_captures/s5_rev2_' + $tag) }
    New-Item -ItemType Directory -Force -Path $OutputDirectory | Out-Null
    $env:S5_CAPTURE_DIR = [IO.Path]::GetFullPath($OutputDirectory)
    $logPath = Join-Path $OutputDirectory ('supervisor_' + $tag + '.log')
    $previousPreference = $ErrorActionPreference
    try {
        $ErrorActionPreference = 'Continue'
        # Supervisor is headless; its isolated wait child opens the Vulkan
        # window, using its own user directory, PID log and child lane guard.
        $output = & $godot --headless --path $ProjectPath --log-file $logPath --script res://tests/tower_combat_checkpoint_smoke.gd -- --s5-capture 2>&1
        $actualExit = $LASTEXITCODE
    } finally { $ErrorActionPreference = $previousPreference }
    $output | ForEach-Object { Write-Host $_ }
    $body = $output | Out-String
    $errors = @($output | Where-Object { Test-GodotSeriousErrorLine -Line $_.ToString() })
    $captures = @(Get-ChildItem -LiteralPath $OutputDirectory -Filter '*.png')
    if ($actualExit -ne 0 -or $errors.Count -gt 0 -or $body -notmatch 'tower_combat_checkpoint_smoke: ok' -or $captures.Count -lt 6) {
        throw "S5 Vulkan QA failed exit=$actualExit errors=$($errors.Count) captures=$($captures.Count) log=$logPath"
    }
    Write-Host "S5 combat save Vulkan QA passed. captures=$($captures.Count) output=$OutputDirectory"
} finally {
    $env:S5_CAPTURE_DIR = $previousCaptureDirectory
    Restore-GodotValidationPriority -Context $validationPriorityContext
}
