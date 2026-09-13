param(
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path,
    [ValidateSet('Smoke','Load','Warnings')][string]$Validation = 'Smoke',
    [string[]]$Tests = @('res://tests/tower_route_resume_serve_smoke.gd'),
    [string[]]$Paths = @(),
    [ValidateRange(0,1)][int]$Ember = 0,
    [string]$Reverse = '',
    [switch]$Visual,
    [switch]$Checkpoint,
    [string]$OutputDirectory = ''
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
$context = $null
$caller = [Diagnostics.Process]::GetCurrentProcess()
$oldPriority = $caller.PriorityClass
$oldEmber = $env:TOWER_ASCENT_EMBER_RULES
$oldReverse = $env:S9_REVERSE
$oldVisual = $env:S9_VISUAL
$oldCheckpoint = $env:S9_CHECKPOINT
try {
    $context = Assert-NoInteractiveGodotGame -ProjectPath $ProjectPath -OperationName 'S9 isolated validation' -AllowDuringPlay
    $caller.PriorityClass = 'BelowNormal'
    if ($caller.PriorityClass -ne 'BelowNormal') { throw 'Caller priority verification failed' }
    $token = 'tower_s9_outer_{0}_{1}' -f $PID, [DateTime]::UtcNow.ToString('yyyyMMddHHmmssfff')
    $private = Join-Path $env:LOCALAPPDATA ($token + '/project')
    New-Item -ItemType Directory -Path $private | Out-Null
    foreach ($directory in @('assets','scripts','scenes','shaders','tests','tools','addons')) {
        $source = Join-Path $ProjectPath $directory
        if (Test-Path -LiteralPath $source) { New-Item -ItemType Junction -Path (Join-Path $private $directory) -Target $source | Out-Null }
    }
    New-Item -ItemType Directory -Path (Join-Path $private '.godot') | Out-Null
    New-Item -ItemType Junction -Path (Join-Path $private '.godot/imported') -Target (Join-Path $ProjectPath '.godot/imported') | Out-Null
    $config = [IO.File]::ReadAllText((Join-Path $ProjectPath 'project.godot'))
    $config = [regex]::Replace($config, '(?m)^config/(?:use_custom_user_dir|custom_user_dir_name)=.*\r?\n', '')
    $config = $config.Replace('[application]', "[application]`nconfig/use_custom_user_dir=true`nconfig/custom_user_dir_name=" + '"' + $token + '"')
    [IO.File]::WriteAllText((Join-Path $private 'project.godot'), $config, [Text.UTF8Encoding]::new($false))
    if (-not $OutputDirectory) { $OutputDirectory = Join-Path $ProjectPath '.godot/s9_evidence' }
    New-Item -ItemType Directory -Force -Path $OutputDirectory | Out-Null
    $log = Join-Path $OutputDirectory ($token + '.wrapper.log')
    $env:TOWER_ASCENT_EMBER_RULES = [string]$Ember
    $env:S9_REVERSE = $Reverse
    $env:S9_VISUAL = [string][int]$Visual.IsPresent
    $env:S9_CHECKPOINT = [string][int]$Checkpoint.IsPresent
    Write-Output "S9_WRAPPER private=$private priority=$($caller.PriorityClass) log=$log"
    $wrapper = switch ($Validation) {
        'Smoke' { 'run_smoke_tests.ps1' }
        'Load' { 'run_headless_load_check.ps1' }
        'Warnings' { 'run_warning_scan.ps1' }
    }
    $arguments = @{ProjectPath=$private}
    if ($Validation -eq 'Smoke') { $arguments.Tests=$Tests; $arguments.PerTestTimeoutSec=900 }
    if ($Validation -eq 'Warnings') { $arguments.Paths=$Paths }
    & (Join-Path $PSScriptRoot $wrapper) @arguments *> $log
    if (-not $?) { throw "S9 repository wrapper failed: $log" }
    Write-Output "S9_WRAPPER_DONE validation=$Validation ember=$Ember reverse=$Reverse log=$log"
} finally {
    $env:TOWER_ASCENT_EMBER_RULES = $oldEmber
    $env:S9_REVERSE = $oldReverse
    $env:S9_VISUAL = $oldVisual
    $env:S9_CHECKPOINT = $oldCheckpoint
    Restore-GodotValidationPriority -Context $context
    $caller.PriorityClass = $oldPriority
    if ($caller.PriorityClass -ne $oldPriority) { throw 'Caller priority restoration failed' }
}
