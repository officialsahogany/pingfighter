#requires -Version 5.1
param([string]$RunnerPath = (Join-Path $PSScriptRoot 'run_nightly_smoke.ps1'))
$ErrorActionPreference = 'Stop'
$root = Join-Path ([IO.Path]::GetTempPath()) ('nightly_export_fixture_' + [guid]::NewGuid().ToString('N'))
$repo = Join-Path $root 'repo'
$fixtureTools = Join-Path $repo 'godot\tools'
New-Item -ItemType Directory -Path $fixtureTools -Force | Out-Null
$nativeShell = (Get-Process -Id $PID).Path
$previousCase = $env:J1_NIGHTLY_CASE
$cases = @('pass', 'export_failure', 'templates_missing', 'later_load_failure',
    'smoke_inventory_failure', 'storage_lifecycle_failure', 'storage_budget_failure')
try {
    Copy-Item -LiteralPath $RunnerPath -Destination (Join-Path $fixtureTools 'run_nightly_smoke.ps1')
    # Derive the dependency list from the runner itself so a newly added
    # dot-source cannot silently break this fixture. Stub overrides written
    # below still take precedence over anything copied here.
    $runnerText = [IO.File]::ReadAllText($RunnerPath)
    $needed = [regex]::Matches($runnerText, '(?m)^\.\s+\(Join-Path \$tools "([^"]+)"\)') |
        ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique
    foreach ($name in $needed) {
        $source = Join-Path $PSScriptRoot $name
        if (-not (Test-Path -LiteralPath $source)) { continue }
        Copy-Item -LiteralPath $source -Destination (Join-Path $fixtureTools $name)
    }
    [IO.File]::WriteAllText((Join-Path $repo 'godot\project.godot'), 'config_version=5')
    [IO.File]::WriteAllText((Join-Path $fixtureTools 'resolve_godot_exe.ps1'), 'function Resolve-GodotConsolePath { param($GodotExe) return "fixture_never_launched.exe" }')
    [IO.File]::WriteAllText((Join-Path $fixtureTools 'verify_committed_symbol_integrity.ps1'), 'Write-Host "fixture symbol: ok"')
    [IO.File]::WriteAllText((Join-Path $fixtureTools 'run_smoke_tests.ps1'), 'Write-Host "fixture smoke: ok"')
    # P1 became a required runner boundary after this fixture was written.
    # Keep its real outcome policy; replace only numeric/measurement execution.
    $fixtureTestTools = Join-Path $fixtureTools 'tests'
    New-Item -ItemType Directory -Path $fixtureTestTools -Force | Out-Null
    [IO.File]::WriteAllText((Join-Path $fixtureTestTools 'test_frame_cost_p1.py'), 'print("fixture P1 numeric: ok")')
    $fixtureP1 = Join-Path $fixtureTools 'nightly_frame_cost_p1.ps1'
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'nightly_frame_cost_p1.ps1') -Destination $fixtureP1
    [IO.File]::AppendAllText($fixtureP1, @'

function Invoke-NightlyFrameCostP1 {
    param($ProjectPath, $GodotExe, $EvidenceRoot)
    if ($ProjectPath -notmatch 'snapshot') { throw 'P1 fixture must receive the snapshot project' }
    Write-Host 'fixture P1 measurement: ok'
    [pscustomobject]@{ExitCode=0;Reason='fixture';EvidenceRoot=$EvidenceRoot}
}
'@)
    [IO.File]::WriteAllText((Join-Path $fixtureTools 'verify_focused_smoke_inventory.ps1'), @'
param($RepoRoot, $Treeish)
if (-not (Test-Path -LiteralPath (Join-Path $RepoRoot '.git')) -or $Treeish -notmatch '^[0-9a-f]{40,64}$') {
    throw 'inventory must receive the source repository and pinned revision'
}
Write-Host 'fixture inventory: entered'
if ($env:J1_NIGHTLY_CASE -eq 'smoke_inventory_failure') { throw 'intentional inventory failure' }
Write-Host 'fixture inventory: ok'
'@)
    foreach ($relative in @('godot/tools/tests/verify_nightly_snapshot_unique_backing.ps1',
        'tools/verify_storage_cleanup.ps1', 'tools/verify_agent_storage_budget.ps1')) {
        $stubPath = Join-Path $repo $relative
        New-Item -ItemType Directory -Path (Split-Path $stubPath -Parent) -Force | Out-Null
        [IO.File]::WriteAllText($stubPath, @'
Write-Host "fixture storage lifecycle: $([IO.Path]::GetFileName($PSCommandPath))"
if ($env:J1_NIGHTLY_CASE -eq 'storage_lifecycle_failure') { throw 'intentional storage lifecycle failure' }
'@)
    }
    # Keep the pure budget policy; replace checkout sizing and machine-specific
    # free-space/pagefile probes so this tiny fixture has no Python/disk dependency.
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'agent_storage_budget.ps1') `
        -Destination (Join-Path $fixtureTools 'fixture_storage_budget_policy.ps1')
    [IO.File]::WriteAllText((Join-Path $fixtureTools 'agent_storage_budget.ps1'), @'
. (Join-Path $PSScriptRoot 'fixture_storage_budget_policy.ps1')
function Get-AgentCheckoutEstimate { param($RepositoryRoot, $Head) return 1024 }
function Get-AgentStorageSample { [pscustomobject]@{fixture=$true} }
function Assert-AgentStorageBudget {
    param($Destination, $EstimatedBytes, $ReserveGiB)
    if ($ReserveGiB -ne 0) { throw 'fixture must explicitly request zero reserve' }
    $available = if ($env:J1_NIGHTLY_CASE -eq 'storage_budget_failure') { 0 } else { 1MB }
    $budget = Get-AgentStorageBudget -AvailableBytes $available -EstimatedBytes $EstimatedBytes -ReserveBytes 0
    Write-Host "fixture storage budget: allowed=$($budget.Allowed)"
    if (-not $budget.Allowed) { throw 'intentional storage budget failure' }
    return $budget
}
'@)
    [IO.File]::WriteAllText((Join-Path $fixtureTools 'run_headless_load_check.ps1'), @'
if ($env:J1_NIGHTLY_CASE -eq 'later_load_failure') { throw 'intentional later load failure' }
Write-Host 'fixture load: ok'
'@)
    # External preflight checks and export/engine boundaries are replaced. The
    # runner, snapshot machinery, result policy, catch/finally and summary I/O execute.
    [IO.File]::WriteAllText((Join-Path $fixtureTools 'release_export_gate.ps1'), @'
function New-ReleaseExportResult {
    param($Status, $Reason, $ElapsedSec, $OutputDir)
    [pscustomobject]@{Status=$Status;Reason=$Reason;ElapsedSec=$ElapsedSec;OutputDir=$OutputDir;Diagnostics=@()}
}
function Format-ReleaseExportResult {
    param($GateResult)
    "STAGE=export RESULT=$($GateResult.Status) REASON=$($GateResult.Reason) DIAGNOSTICS=$($GateResult.Diagnostics -join ';')"
}
function Invoke-ReleaseExportGate {
    param($ProjectPath,$GodotExe,$OutputRoot,$BudgetSec,$TemplateRoot)
    if ($ProjectPath -notmatch 'snapshot') { throw 'actual nightly did not supply snapshot project' }
    $status = 'PASS'
    if ($env:J1_NIGHTLY_CASE -eq 'export_failure') { $status='FAIL' }
    if ($env:J1_NIGHTLY_CASE -eq 'templates_missing') { $status='BLOCKED' }
    Write-Host 'STAGE=export PHASE=fixture-boundary'
    $gate = New-ReleaseExportResult -Status $status -Reason $env:J1_NIGHTLY_CASE -ElapsedSec 1 -OutputDir $OutputRoot
    if ($status -eq 'FAIL') { $gate.Diagnostics=@('res://scripts/host.gd:282') }
    return $gate
}
'@)
    & git -C $repo init --quiet
    if ($LASTEXITCODE -ne 0) { throw 'fixture git init failed' }
    # This freshly generated test repository has no user WIP.
    & git -C $repo -c core.autocrlf=false add -- godot tools
    & git -C $repo -c core.hooksPath= -c user.name=J1Fixture -c user.email=j1-fixture@localhost commit --quiet -m 'fixture inputs'
    if ($LASTEXITCODE -ne 0) { throw 'fixture commit failed' }
    foreach ($case in $cases) {
        $env:J1_NIGHTLY_CASE = $case
        $caseRoot = Join-Path $root $case
        $logDir = Join-Path $caseRoot 'logs'
        New-Item -ItemType Directory -Path $caseRoot -Force | Out-Null
        $output = Join-Path $caseRoot 'console.log'
        & $nativeShell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $fixtureTools 'run_nightly_smoke.ps1') `
            -Source snapshot -LogDir $logDir -SnapshotRoot (Join-Path $caseRoot 'logical') `
            -SnapshotStorageRoot (Join-Path $caseRoot 'backing') -SnapshotReserveGiB 0 *> $output
        $exitCode = $LASTEXITCODE
        $summary = [IO.File]::ReadAllText((Join-Path $logDir 'LAST_RESULT.txt'))
        $expected = if ($case -eq 'pass') { 'PASS' } elseif ($case -eq 'templates_missing') { 'BLOCKED' } else { 'FAIL' }
        $expectedExit = if ($case -eq 'pass') { 0 } else { 1 }
        if ($exitCode -ne $expectedExit -or $summary -notmatch ('\| RESULT=' + $expected + ' STAGE=')) {
            Get-Content -LiteralPath $output -Tail 35 | Write-Host
            throw "nightly export integration $case expected=$expected/$expectedExit actual=$exitCode $summary"
        }
        if ((Test-Path -LiteralPath (Join-Path $logDir 'LAST_SUCCESS.txt')) -ne ($case -eq 'pass')) {
            throw "nightly export integration $case wrote incorrect LAST_SUCCESS"
        }
        if ($case -eq 'export_failure' -and $summary -notmatch 'res://scripts/host.gd:282') { throw 'nightly dropped script/line in LAST_RESULT' }
        if ($case -in @('export_failure','templates_missing') -and $summary -notmatch 'STAGE=export EXIT=1') { throw 'nightly lost export failure stage' }
        $log = Get-Content -LiteralPath (Get-ChildItem -LiteralPath $logDir -Filter 'nightly_smoke_*.log')[0].FullName -Raw
        if ($log -notmatch 'fixture inventory: entered') { throw 'nightly skipped inventory preflight' }
        $preflightStage = switch ($case) {
            'smoke_inventory_failure' { 'smoke-inventory' }
            'storage_lifecycle_failure' { 'storage-lifecycle' }
            'storage_budget_failure' { 'snapshot' }
            default { '' }
        }
        if ($preflightStage) {
            if ($summary -notmatch ("STAGE=$preflightStage EXIT=1")) { throw "nightly lost $case stage" }
            if ($log -match 'STAGE=export PHASE=fixture-boundary' -or
                (Test-Path -LiteralPath (Join-Path $caseRoot 'logical\snapshot'))) {
                throw 'failed preflight must not create a snapshot or reach export'
            }
        }
        else {
            if ($log -notmatch 'STAGE=export PHASE=fixture-boundary') { throw 'nightly failed to persist export phase output' }
            foreach ($name in @('verify_nightly_snapshot_unique_backing.ps1', 'verify_storage_cleanup.ps1', 'verify_agent_storage_budget.ps1')) {
                if (-not $log.Contains("fixture storage lifecycle: $name")) { throw "nightly skipped storage check: $name" }
            }
            if ($log -notmatch 'Storage preflight: .*"Allowed":true') { throw 'nightly skipped allocation budget' }
        }
        Write-Host "NIGHTLY_EXPORT_CASE=$case RESULT=$expected EXIT=$exitCode LAST_SUCCESS=$($case -eq 'pass')"
        if ($case -eq 'export_failure') { Write-Host "NIGHTLY_FAILURE_EXAMPLE $($summary.Trim())" }
    }
    Write-Host "verify_nightly_export_stage: ok (actual runner, $($cases.Count) cases, no Godot launched)"
}
finally {
    $env:J1_NIGHTLY_CASE = $previousCase
    $full = [IO.Path]::GetFullPath($root)
    $temp = [IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\')
    if (-not $full.StartsWith($temp + '\', [StringComparison]::OrdinalIgnoreCase) -or
        [IO.Path]::GetFileName($full) -notlike 'nightly_export_fixture_*') { throw 'Unsafe nightly fixture cleanup target' }
    # Remove only this fixture's junctions before recursively deleting its root.
    foreach ($case in $cases) {
        $link = Join-Path $root "$case\logical\snapshot"
        if ((Test-Path -LiteralPath $link) -and (Get-Item -LiteralPath $link).Attributes -band [IO.FileAttributes]::ReparsePoint) {
            [IO.Directory]::Delete($link, $false)
        }
    }
    Remove-Item -LiteralPath $full -Recurse -Force
}
exit 0
