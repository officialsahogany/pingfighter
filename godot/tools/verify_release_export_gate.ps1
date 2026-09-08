#requires -Version 5.1
param([string]$GatePath = (Join-Path $PSScriptRoot 'release_export_gate.ps1'))
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'nightly_smoke_result_policy.ps1')
. (Join-Path $PSScriptRoot 'assert_no_interactive_godot_game.ps1')
. $GatePath

function Assert-J1 { param([bool]$Condition, [string]$Message)
    if (-not $Condition) { throw "J1 regression: $Message" }
}

$fixtureRoot = Join-Path ([IO.Path]::GetTempPath()) ('release_gate_fixture_' + [guid]::NewGuid().ToString('N'))
$project = Join-Path $fixtureRoot 'snapshot'
$templates = Join-Path $fixtureRoot 'templates'
New-Item -ItemType Directory -Path $project, (Join-Path $templates '4.6.2.stable') -Force | Out-Null
[IO.File]::WriteAllText((Join-Path $project 'project.godot'), 'config_version=5')
[IO.File]::WriteAllText((Join-Path $templates '4.6.2.stable\windows_release_x86_64.exe'), 'fixture template')
$preset = @'
[preset.0]
name="Windows Desktop"
platform="Windows Desktop"
export_filter="all_resources"
[preset.0.options]
custom_template/release=""
binary_format/architecture="x86_64"
binary_format/embed_pck=true
'@
[IO.File]::WriteAllText((Join-Path $project 'export_presets.cfg'), $preset)
$presetHash = (Get-FileHash -LiteralPath (Join-Path $project 'export_presets.cfg')).Hash
$callerPriority = [Diagnostics.Process]::GetCurrentProcess().PriorityClass
$realProcess = ${function:Invoke-ReleaseGateProcess}
Assert-J1 (@(Get-ReleaseExportDiagnostics 'ERROR: Failed to read the root certificate store.').Count -eq 0) 'shared exact benign certificate exception'
Assert-J1 (@(Get-ReleaseExportDiagnostics 'SCRIPT ERROR: Parse Error: Failed to read the root certificate store.').Count -gt 0) 'certificate substring must never hide a script parser error'
$script:j1Mode = 'pass'
$script:j1Launches = [Collections.Generic.List[object]]::new()

# Only the process/OS boundary is simulated. Exercise the production export ->
# artifact boot -> outcome -> LAST_RESULT formatter, including exit-zero errors.
function Get-CimInstance { @() }
function Assert-NoInteractiveGodotGame {
    param($ProjectPath, $OperationName, [switch]$AllowDuringPlay)
    Assert-J1 $AllowDuringPlay.IsPresent 'gate must declare during-play support'
    [pscustomobject]@{Demoted=$false;OriginalPriorityClass=$callerPriority}
}
function Invoke-ReleaseGateProcess {
    param($Executable, $Arguments, $WorkingDirectory, $LogPrefix, $Deadline)
    Assert-J1 ([Diagnostics.Process]::GetCurrentProcess().PriorityClass -eq 'BelowNormal') 'caller must be demoted before launch'
    $script:j1Launches.Add([pscustomobject]@{Exe=$Executable;Args=@($Arguments);Cwd=$WorkingDirectory})
    if ($Arguments -contains '--version') {
        return [pscustomobject]@{ExitCode=0;Text='4.6.2.stable.official.fixture';TimedOut=$false}
    }
    if ($Arguments -contains '--export-release') {
        $exe = $Arguments[-1]
        if ($script:j1Mode -ne 'missing_artifact') {
            [IO.File]::WriteAllText($exe, 'fixture release exe')
            [IO.File]::WriteAllText([IO.Path]::ChangeExtension($exe, '.pck'), 'fixture pck')
        }
        if ($script:j1Mode -in @('export_error_zero', 'export_error_timeout')) {
            return [pscustomobject]@{ExitCode=0;Text="SCRIPT ERROR: Parse Error: bare free rejected`n   at: GDScript::reload (res://scripts/fx.gd:282)";TimedOut=($script:j1Mode -eq 'export_error_timeout')}
        }
        return [pscustomobject]@{ExitCode=0;Text='export ok';TimedOut=($script:j1Mode -eq 'timeout')}
    }
    $text = '[ApplicationQuitCoordinator] graceful headless shutdown complete'
    if ($script:j1Mode -eq 'boot_error_zero') { $text += "`nSCRIPT ERROR: Compile Error: fixture`n   at: GDScript::reload (res://scripts/late.gd:103)" }
    if ($script:j1Mode -eq 'missing_terminal') { $text = 'Godot banner only' }
    [pscustomobject]@{ExitCode=$(if ($script:j1Mode -eq 'boot_nonzero') { 3 } else { 0 });Text=$text;TimedOut=$false}
}

try {
    $cases = @('pass', 'export_error_zero', 'export_error_timeout', 'boot_error_zero', 'missing_terminal', 'boot_nonzero', 'missing_artifact', 'timeout')
    foreach ($mode in $cases) {
        $script:j1Mode = $mode
        $script:j1Launches.Clear()
        $gate = Invoke-ReleaseExportGate -ProjectPath $project -GodotExe 'fixture_editor.exe' -TemplateRoot $templates -OutputRoot $fixtureRoot
        $expected = if ($mode -eq 'pass') { 'PASS' } else { 'FAIL' }
        Assert-J1 ($gate.Status -eq $expected) "$mode expected $expected, got $($gate.Status) $($gate.Reason)"
        $outcome = Get-NightlyExportOutcome -GateResult $gate
        Assert-J1 ($outcome.ExitCode -eq $(if ($expected -eq 'PASS') {0} else {1})) "$mode nightly exit promotion"
        $detail = Format-ReleaseExportResult $gate
        $summary = New-NightlySmokeSummary -Timestamp (Get-Date) -Result $outcome.Result -Stage export -ExitCode $outcome.ExitCode `
            -ElapsedSec 1 -Source snapshot -Head fixture -LogPath fixture.log -Detail $detail
        [IO.File]::WriteAllText((Join-Path $fixtureRoot 'LAST_RESULT.txt'), $summary)
        if ($mode -in @('export_error_zero', 'export_error_timeout')) {
            Assert-J1 ($summary -match 'res://scripts/fx.gd:282') 'LAST_RESULT must retain export error script and line'
            Assert-J1 ($script:j1Launches.Count -eq 2) 'failed export must not boot a stale artifact'
            Write-Host "J1 FAILURE_EXAMPLE $summary"
        }
        if ($mode -eq 'export_error_timeout') { Assert-J1 ($gate.Reason -eq 'export_budget_exceeded') 'timeout must preserve both its reason and prior parse diagnostics' }
        if ($mode -eq 'boot_error_zero') { Assert-J1 ($summary -match 'res://scripts/late.gd:103') 'LAST_RESULT must retain boot error script and line' }
        if ($mode -eq 'pass') {
            $boot = $script:j1Launches[-1]
            Assert-J1 ($boot.Exe -eq $gate.Executable -and [IO.Path]::ChangeExtension($boot.Exe, '.pck') -eq $gate.Pack) 'boot must execute the exported EXE with its same-basename PCK'
            Assert-J1 ($boot.Args -notcontains '--path' -and $boot.Args -notcontains '--main-pack' -and $boot.Args -contains '--headless' -and $boot.Cwd -eq $gate.OutputDir) 'Release boot must use adjacent artifacts without unsupported path overrides'
        }
        Assert-J1 ((Get-FileHash -LiteralPath (Join-Path $project 'export_presets.cfg')).Hash -eq $presetHash) "$mode preset restoration"
        Assert-J1 ([Diagnostics.Process]::GetCurrentProcess().PriorityClass -eq $callerPriority) "$mode caller priority restoration"
        Assert-J1 ((Test-NightlyShouldWriteSuccess $summary) -eq ($expected -eq 'PASS')) "$mode LAST_SUCCESS policy"
        Write-Host "J1 CASE=$mode EXPECTED=$expected ok"
    }
    $before = $script:j1Launches.Count
    $blocked = Invoke-ReleaseExportGate -ProjectPath $project -GodotExe 'fixture_editor.exe' `
        -TemplateRoot (Join-Path $fixtureRoot 'missing_templates') -OutputRoot $fixtureRoot
    Assert-J1 ($blocked.Status -eq 'BLOCKED' -and $blocked.Reason -match 'release_template_missing') 'missing template must BLOCK, never SKIP or pack fallback'
    Assert-J1 ($script:j1Launches.Count -eq $before) 'missing template must launch no engine'
    Assert-J1 ((Get-NightlyExportOutcome $blocked).ExitCode -eq 1) 'BLOCKED must be nonzero'
    $invalidRejected = $false
    try { $null = Get-NightlyExportOutcome ([pscustomobject]@{Status='SKIP'}) } catch { $invalidRejected=$true }
    Assert-J1 $invalidRejected 'SKIP/unknown results must fail closed'
    $failedAfterExport = New-NightlySmokeSummary -Timestamp (Get-Date) -Result FAIL -Stage load -ExitCode 1 `
        -ElapsedSec 1 -Source snapshot -Head fixture -LogPath fixture.log -Detail 'STAGE=export RESULT=PASS'
    Assert-J1 (-not (Test-NightlyShouldWriteSuccess $failedAfterExport)) 'export PASS must never overwrite a later nightly FAIL'

    # Verify the real native process owner/timeout and final launch guard using
    # PowerShell as a harmless stand-in; no Godot or export templates are needed.
    Set-Item Function:Invoke-ReleaseGateProcess $realProcess
    $script:j1BlockLaunch = $false
    function Assert-MeasurementLaneFree {
        param($OperationName)
        if ($script:j1BlockLaunch) { throw 'fixture late lane block' }
    }
    [Diagnostics.Process]::GetCurrentProcess().PriorityClass = 'BelowNormal'
    $nativeShell = (Get-Process -Id $PID).Path
    $native = Invoke-ReleaseGateProcess -Executable $nativeShell `
        -Arguments @('-NoProfile', '-Command', 'Write-Output 123') -WorkingDirectory $fixtureRoot `
        -LogPrefix (Join-Path $fixtureRoot 'native') -Deadline ([datetime]::UtcNow.AddSeconds(10))
    Assert-J1 ($native.ExitCode -eq 0 -and $native.Text -match '123') 'real process stdout and exit'
    $timeout = Invoke-ReleaseGateProcess -Executable $nativeShell `
        -Arguments @('-NoProfile', '-Command', 'Start-Sleep -Seconds 10') -WorkingDirectory $fixtureRoot `
        -LogPrefix (Join-Path $fixtureRoot 'native_timeout') -Deadline ([datetime]::UtcNow.AddSeconds(1))
    Assert-J1 $timeout.TimedOut 'real owned process timeout'
    $script:j1BlockLaunch = $true
    $lateBlocked = $false
    try {
        $null = Invoke-ReleaseGateProcess -Executable 'must_never_start.exe' -Arguments @() -WorkingDirectory $fixtureRoot `
            -LogPrefix (Join-Path $fixtureRoot 'late_block') -Deadline ([datetime]::UtcNow.AddSeconds(10))
    } catch { $lateBlocked = $_.Exception.Message -eq 'fixture late lane block' }
    Assert-J1 $lateBlocked 'late lane guard before process start'
    Write-Host 'verify_release_export_gate: ok (9 pipeline cases, native output/timeout, late lane guard, summary/priority/preset seals)'
}
finally {
    [Diagnostics.Process]::GetCurrentProcess().PriorityClass = $callerPriority
    # This invocation owns only its GUID-named temporary fixture directory.
    $full = [IO.Path]::GetFullPath($fixtureRoot)
    $temp = [IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\')
    if (-not $full.StartsWith($temp + '\', [StringComparison]::OrdinalIgnoreCase) -or
        [IO.Path]::GetFileName($full) -notlike 'release_gate_fixture_*') { throw 'Unsafe fixture cleanup target' }
    Remove-Item -LiteralPath $full -Recurse -Force
}
& (Join-Path $PSScriptRoot 'verify_nightly_export_stage.ps1')
exit 0
