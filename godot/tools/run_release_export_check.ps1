#requires -Version 5.1
param([Parameter(Mandatory = $true)][string]$ProjectPath,
    [string]$GodotExe = '', [Parameter(Mandatory = $true)][string]$OutputRoot,
    [string]$TemplateRoot = '', [ValidateRange(1, 300)][int]$BudgetSec = 300,
    [switch]$KeepArtifacts)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
. (Join-Path $PSScriptRoot 'release_export_gate.ps1')
$result = Invoke-ReleaseExportGate -ProjectPath $ProjectPath -GodotExe (Resolve-GodotConsolePath -GodotExe $GodotExe) `
    -OutputRoot $OutputRoot -TemplateRoot $TemplateRoot -BudgetSec $BudgetSec -KeepArtifacts:$KeepArtifacts
if ($result.Status -ne 'PASS') { throw (Format-ReleaseExportResult -GateResult $result) }
Write-Host 'Release export check passed.'
