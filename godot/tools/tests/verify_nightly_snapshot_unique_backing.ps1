#requires -Version 5.1
# TestRoot must support junctions (for example the user TEMP directory on NTFS).
# All repositories, handles, junctions and logs are confined to this fresh root.
param(
    [string]$TestRoot = (Join-Path $env:TEMP ("nightly-n1-seal-" + [guid]::NewGuid().ToString("N"))),
    [string]$RunnerPath = (Join-Path $PSScriptRoot "..\run_nightly_smoke.ps1")
)

$ErrorActionPreference = "Stop"
$runner = [IO.Path]::GetFullPath($RunnerPath)
. (Join-Path (Split-Path $runner -Parent) 'agent_storage_budget.ps1')
$root = [IO.Path]::GetFullPath($TestRoot).TrimEnd('\', '/')
if (Test-Path -LiteralPath $root) { throw "TestRoot must be new: $root" }
New-Item -ItemType Directory -Path $root | Out-Null

function Invoke-FixtureGit {
    param([string]$Repo, [string[]]$GitArgs)
    $previous = $ErrorActionPreference
    try {
        $ErrorActionPreference = "Continue"
        $output = @(& git -C $Repo @GitArgs 2>&1)
        if ($LASTEXITCODE -ne 0) { throw ($output -join "`n") }
    }
    finally { $ErrorActionPreference = $previous }
}

function Assert-Seal {
    param([bool]$Condition, [string]$Message)
    if (-not $Condition) { throw "SEAL FAIL: $Message" }
}

$previousConfigCount = $env:GIT_CONFIG_COUNT
$configIndex = if ($previousConfigCount) { [int]$previousConfigCount } else { 0 }
[Environment]::SetEnvironmentVariable("GIT_CONFIG_KEY_$configIndex", "safe.directory", "Process")
[Environment]::SetEnvironmentVariable("GIT_CONFIG_VALUE_$configIndex", ($root.Replace('\', '/') + "/*"), "Process")
$env:GIT_CONFIG_COUNT = [string]($configIndex + 1)
try {
foreach ($leg in @("A", "B", "C")) {
    $caseRoot = Join-Path $root $leg
    $repo = Join-Path $caseRoot "repo"
    $fixtureTools = Join-Path $repo "godot\tools"
    $logical = Join-Path $caseRoot "logical"
    $storage = Join-Path $caseRoot "storage"
    $logs = Join-Path $caseRoot "logs"
    New-Item -ItemType Directory -Force -Path $fixtureTools, $logical, $storage | Out-Null
    $source = [IO.File]::ReadAllText($runner)
    $uniqueExpression = 'Join-Path $snapshotStorageRoot ("snapshot_" + $stamp)'
    Assert-Seal ($source.Contains($uniqueExpression)) "Production unique-name route missing"
    if ($leg -eq "B") {
        # Only the production backing-name expression changes in the reverse leg.
        $source = $source.Replace($uniqueExpression, 'Join-Path $snapshotStorageRoot "snapshot"')
    }
    if ($leg -eq "C") {
        $correctPath = '$snapshotCachePath = Join-Path $snapshotBackingFull "godot\.godot"'
        Assert-Seal ($source.Contains($correctPath)) "Correct production cache path missing"
        $source = $source.Replace($correctPath, '$snapshotCachePath = Join-Path $snapshotBackingFull ".godot"')
    }
    [IO.File]::WriteAllText((Join-Path $fixtureTools "run_nightly_smoke.ps1"), $source)
    Copy-Item -LiteralPath (Join-Path (Split-Path $runner -Parent) "nightly_smoke_result_policy.ps1") -Destination $fixtureTools
    Copy-Item -LiteralPath (Join-Path (Split-Path $runner -Parent) "agent_storage_budget.ps1") -Destination $fixtureTools
    Copy-Item -LiteralPath (Join-Path (Split-Path $runner -Parent) "estimate_agent_checkout.py") -Destination $fixtureTools
    # This fixture tests storage, not the separate committed inventory gate.
    [IO.File]::WriteAllText((Join-Path $fixtureTools "verify_focused_smoke_inventory.ps1"), 'exit 0')
    # The runner stops at snapshot-cache in these cases. Keep unrelated J1
    # dependencies inert and avoid recursively invoking this storage verifier.
    foreach ($name in @('assert_no_interactive_godot_game.ps1', 'release_export_gate.ps1')) {
        [IO.File]::WriteAllText((Join-Path $fixtureTools $name), '# fixture stops before export')
    }
    foreach ($relative in @('godot/tools/tests/verify_nightly_snapshot_unique_backing.ps1',
        'tools/verify_storage_cleanup.ps1', 'tools/verify_agent_storage_budget.ps1')) {
        $stubPath = Join-Path $repo $relative
        New-Item -ItemType Directory -Force -Path (Split-Path $stubPath -Parent) | Out-Null
        [IO.File]::WriteAllText($stubPath, 'Write-Host "fixture storage preflight: ok"')
    }
    # A/B exercise the full runner up to the next stage, without launching Godot.
    [IO.File]::WriteAllText((Join-Path $fixtureTools "nightly_snapshot_cache.ps1"), @'
function Sync-NightlySnapshotImportedCache {
    param($SourceProjectPath, $SnapshotProjectPath)
    throw "N1_SEAL_REACHED_SNAPSHOT_CACHE"
}
'@)
    Invoke-FixtureGit $repo @("init", "--quiet")
    Invoke-FixtureGit $repo @("add", "--", "godot/tools/run_nightly_smoke.ps1", "godot/tools/nightly_smoke_result_policy.ps1", "godot/tools/nightly_snapshot_cache.ps1")
    Invoke-FixtureGit $repo @("-c", "user.name=N1 fixture", "-c", "user.email=n1@example.invalid", "-c", "core.hooksPath=NUL", "commit", "--quiet", "-m", "Fixture")
    $oldName = if ($leg -ne "B") { "snapshot_20000101_000000" } else { "snapshot" }
    $oldPath = Join-Path $storage $oldName
    Invoke-FixtureGit $repo @("worktree", "add", "--detach", "--", $oldPath, "HEAD")
    New-Item -ItemType Directory -Force -Path (Join-Path $oldPath "godot\.godot") | Out-Null
    Set-Content -LiteralPath (Join-Path $oldPath "godot\.godot\cache-sentinel") -Value "retained-content"
    # Old runners retained this empty root directory instead of Godot's cache.
    New-Item -ItemType Directory -Path (Join-Path $oldPath ".godot") | Out-Null
    New-Item -ItemType Junction -Path (Join-Path $logical "snapshot") -Target $oldPath | Out-Null
    $heldPath = Join-Path $repo (".git\worktrees\" + $oldName + "\gitdir")
    $held = [IO.File]::Open($heldPath, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite)
    $handleEvidence = "HANDLE leg=$leg process=powershell pid=$PID path=$heldPath share=ReadWrite(no Delete)"
    Write-Host $handleEvidence
    Set-Content -LiteralPath (Join-Path $caseRoot "handle.txt") -Value $handleEvidence
    try {
        $previous = $ErrorActionPreference
        $ErrorActionPreference = "Continue"
        & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $fixtureTools "run_nightly_smoke.ps1") `
            -SnapshotRoot $logical -SnapshotStorageRoot $storage -LogDir $logs `
            -SmokeSubset "res://tests/fixture_smoke.gd" -FingerprintTimeoutSec 30 -SnapshotReserveGiB 0 `
            *> (Join-Path $caseRoot "console.log")
        $exitCode = $LASTEXITCODE
        $ErrorActionPreference = $previous
        $summary = Get-Content -LiteralPath (Join-Path $logs "LAST_RESULT.txt") -Raw
        $log = Get-Content -LiteralPath (Get-ChildItem -LiteralPath $logs -Filter "nightly_smoke_*.log" | Select-Object -First 1).FullName -Raw
        Assert-Seal ($exitCode -ne 0) "$leg must terminate at its deliberate boundary"
        Assert-Seal ($log -match 'WARN snapshot-stale: .* exit=[1-9]') "$leg must observe a real Git removal failure"
        if ($leg -eq "A") {
            Assert-Seal ($summary -match 'STAGE=snapshot-cache\b') "A must pass snapshot"
            Assert-Seal ($log -match 'N1_SEAL_REACHED_SNAPSHOT_CACHE') "A must call the next production stage"
            Assert-Seal ($log -match 'reimport_cache=retained') "A must retain prior cache"
            Assert-Seal ((Get-Content -LiteralPath (Join-Path $logical "snapshot\godot\.godot\cache-sentinel")).Trim() -eq "retained-content") "A cache contents must survive"
        }
        elseif ($leg -eq "B") {
            Assert-Seal ($summary -match 'STAGE=snapshot\s') "B must fail at snapshot"
            Assert-Seal ($log -match 'git worktree add failed') "B must reproduce fixed-name reuse failure"
        }
        else {
            Assert-Seal ($summary -match 'STAGE=snapshot-cache\b') "C must reach cache stage"
            Assert-Seal (-not (Test-Path (Join-Path $logical "snapshot\godot\.godot\cache-sentinel"))) "C must reproduce missing actual project cache"
            Assert-Seal (Test-Path (Join-Path $logical "snapshot\.godot\cache-sentinel")) "C must expose incorrect retained location"
            Write-Host "CACHE_PATH_REVERSE: expected RED reproduced"
        }
        Write-Host ("LEG={0} expected_boundary=PASS exit={1} {2}" -f $leg, $exitCode, $summary.Trim())
        $log -split "`r?`n" | Where-Object { $_ -match 'WARN snapshot-stale|Snapshot:' } | ForEach-Object { Write-Host $_ }
    }
    finally {
        $ErrorActionPreference = "Stop"
        $held.Dispose()
    }
}
# Exercise cleanup and migration with the production functions, real Git and
# real directories. AST extraction avoids running the scheduler entrypoint.
$parseErrors = $null
$tokens = $null
$ast = [Management.Automation.Language.Parser]::ParseFile($runner, [ref]$tokens, [ref]$parseErrors)
Assert-Seal ($parseErrors.Count -eq 0) "Runner must parse"
foreach ($name in @("Write-NightlyLog", "Assert-NightlySnapshotPath", "Invoke-NightlyGitCommand", "Assert-NightlySnapshotPhysicalPath", "Resolve-NightlyCacheSourceProject", "Reset-NightlySnapshot")) {
    $definition = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $name }, $false)
    . ([scriptblock]::Create($definition.Extent.Text))
}
$script:logPath = Join-Path $root "cleanup.log"
$donor = Join-Path $root 'donor-project'
$donorStorage = Join-Path $root 'donor-test-storage'
$donorLogical = Join-Path $root 'donor-test-logical'
New-Item -ItemType Directory -Force -Path (Join-Path $donor '.godot\imported') | Out-Null
Set-Content -LiteralPath (Join-Path $donor 'project.godot') -Value 'config_version=5'
Set-Content -LiteralPath (Join-Path $donor '.godot\imported\keep.ctex') -Value 'read-only-donor'
$donorHash = (Get-FileHash -LiteralPath (Join-Path $donor '.godot\imported\keep.ctex')).Hash
$resolved = Resolve-NightlyCacheSourceProject -DefaultProjectPath $repo -CacheSourceProjectPath $donor `
    -SnapshotRoot $donorLogical -SnapshotStorageRoot $donorStorage
Assert-Seal ($resolved -eq $donor) 'Explicit compatible cache donor not selected'
foreach ($unsafeRoot in @($donor, $root)) {
    $rejected = $false
    try { Resolve-NightlyCacheSourceProject -DefaultProjectPath $repo -CacheSourceProjectPath $donor -SnapshotRoot $donorLogical -SnapshotStorageRoot $unsafeRoot | Out-Null }
    catch { $rejected = $_.Exception.Message -match 'outside nightly snapshot cleanup roots' }
    Assert-Seal $rejected 'Cache donor inside cleanup scope was accepted'
}
$rejected = $false
try { Resolve-NightlyCacheSourceProject -DefaultProjectPath $repo -CacheSourceProjectPath (Join-Path $root 'missing-donor') -SnapshotRoot $donorLogical -SnapshotStorageRoot $donorStorage | Out-Null }
catch { $rejected = $_.Exception.Message -match 'existing imported cache' }
Assert-Seal $rejected 'Missing explicit cache donor was accepted'
Assert-Seal ((Get-FileHash -LiteralPath (Join-Path $donor '.godot\imported\keep.ctex')).Hash -eq $donorHash) 'Donor was modified'
Write-Output 'external cache donor: ok (selected, missing/cleanup overlap rejected, donor retained)'
$caseRoot = Join-Path $root "cleanup"
$repo = Join-Path $caseRoot "repo"
$storage = Join-Path $caseRoot "storage"
$logical = Join-Path $caseRoot "logical"
New-Item -ItemType Directory -Force -Path $repo, $storage | Out-Null
Set-Content -LiteralPath (Join-Path $repo "fixture.txt") -Value "fixture"
Invoke-FixtureGit $repo @("init", "--quiet")
Invoke-FixtureGit $repo @("add", "--", "fixture.txt")
Invoke-FixtureGit $repo @("-c", "user.name=N1 fixture", "-c", "user.email=n1@example.invalid", "-c", "core.hooksPath=NUL", "commit", "--quiet", "-m", "Fixture")
$registeredNames = @("snapshot_registered1", "snapshot-registered2")
foreach ($name in $registeredNames) {
    Invoke-FixtureGit $repo @("worktree", "add", "--detach", "--", (Join-Path $storage $name), "HEAD")
}
foreach ($i in 1..5) {
    $dir = New-Item -ItemType Directory -Path (Join-Path $storage "snapshot_leftover$i")
    Set-Content -LiteralPath (Join-Path $dir.FullName "held.txt") -Value "fixture"
    $dir.LastWriteTime = [datetime]::new(2000, 1, $i)
}
$foreign = Join-Path $storage "snapshot-unrelated"
$cache = Join-Path $storage "snapshot.godot-cache"
New-Item -ItemType Directory -Path $foreign, $cache | Out-Null
Set-Content -LiteralPath (Join-Path $foreign "keep") -Value "foreign"
Set-Content -LiteralPath (Join-Path $cache "keep") -Value "cache"
$held = [IO.File]::Open((Join-Path $storage "snapshot_leftover2\held.txt"), [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite)
try {
    $snapshot = Reset-NightlySnapshot -RepositoryRoot $repo -Head HEAD -SnapshotRoot $logical `
        -SnapshotBackingPath (Join-Path $storage "snapshot_new") -CacheBackingPath $cache
    foreach ($name in $registeredNames) { Assert-Seal (-not (Test-Path (Join-Path $storage $name))) "All registered snapshot* backings must be removed" }
    Assert-Seal (-not (Test-Path (Join-Path $storage "snapshot_leftover1"))) "Oldest leftover must be removed first"
    foreach ($i in 2..5) { Assert-Seal (Test-Path (Join-Path $storage "snapshot_leftover$i")) "Locked and newest leftovers must survive" }
    Assert-Seal (Test-Path (Join-Path $foreign "keep")) "Prefix-adjacent foreign directory must survive"
    Assert-Seal (Test-Path (Join-Path $snapshot.CachePath "keep")) "Fixed cache backing contents must survive"
    $cleanupLog = Get-Content -LiteralPath $script:logPath -Raw
    Assert-Seal ($cleanupLog -match 'snapshot_leftover1 result=removed') "Successful forced cleanup must be logged"
    Assert-Seal ($cleanupLog -match 'snapshot_leftover2 result=failed') "Locked forced cleanup must WARN and continue"
}
finally { $held.Dispose() }

$legacy = Join-Path $storage "snapshot"
New-Item -ItemType Directory -Path $legacy | Out-Null
Set-Content -LiteralPath (Join-Path $legacy "keep") -Value "unregistered"
$legacyRejected = $false
try {
    Reset-NightlySnapshot -RepositoryRoot $repo -Head HEAD -SnapshotRoot $logical `
        -SnapshotBackingPath (Join-Path $storage "snapshot_next") -CacheBackingPath $cache | Out-Null
}
catch { $legacyRejected = $_.Exception.Message -eq "Unregistered nightly snapshot storage requires manual inspection" }
Assert-Seal $legacyRejected "Exact unregistered legacy backing must fail closed"
Assert-Seal (Test-Path (Join-Path $legacy "keep")) "Rejected legacy backing must be preserved"

$migrationRoot = Join-Path $root "migration"
$migrationStorage = Join-Path $migrationRoot "storage"
$migrationLogical = Join-Path $migrationRoot "logical"
New-Item -ItemType Directory -Force -Path $migrationStorage, $migrationLogical | Out-Null
$oldLogical = Join-Path $migrationLogical "snapshot"
Invoke-FixtureGit $repo @("worktree", "add", "--detach", "--", $oldLogical, "HEAD")
New-Item -ItemType Directory -Path (Join-Path $oldLogical ".godot") | Out-Null
Set-Content -LiteralPath (Join-Path $oldLogical ".godot\keep") -Value "migrated"
$snapshot = Reset-NightlySnapshot -RepositoryRoot $repo -Head HEAD -SnapshotRoot $migrationLogical `
    -SnapshotBackingPath (Join-Path $migrationStorage "snapshot_new") -CacheBackingPath (Join-Path $migrationStorage "snapshot.godot-cache")
Assert-Seal ($snapshot.CacheState -eq "migrated") "Legacy logical cache must migrate"
Assert-Seal ((Get-Content -LiteralPath (Join-Path $snapshot.CachePath "keep")) -eq "migrated") "Migrated contents must survive"
$orphanStorage = Join-Path $root "orphan-storage"
$orphanLogical = Join-Path $root "orphan-logical"
$orphan = Join-Path $orphanStorage "snapshot_orphan"
New-Item -ItemType Directory -Force -Path (Join-Path $orphan ".godot"), $orphanLogical | Out-Null
Set-Content -LiteralPath (Join-Path $orphan ".godot\keep") -Value "orphan-cache"
New-Item -ItemType Junction -Path (Join-Path $orphanLogical "snapshot") -Target $orphan | Out-Null
$snapshot = Reset-NightlySnapshot -RepositoryRoot $repo -Head HEAD -SnapshotRoot $orphanLogical `
    -SnapshotBackingPath (Join-Path $orphanStorage "snapshot_new") -CacheBackingPath (Join-Path $orphanStorage "snapshot.godot-cache")
Assert-Seal ((Get-Content -LiteralPath (Join-Path $snapshot.CachePath "keep")) -eq "orphan-cache") "Versioned unregistered active backing must WARN and preserve cache"
Write-Host "cleanup and legacy migration: ok"

# A caller can itself be a worktree named snapshot_*. Cleanup must never
# remove its source repository, even when storage is that repository's parent.
$protectedStorage = Join-Path $root "source-protection"
$protectedRepo = Join-Path $protectedStorage "snapshot_source"
New-Item -ItemType Directory -Force -Path $protectedRepo | Out-Null
Set-Content -LiteralPath (Join-Path $protectedRepo "keep.txt") -Value "source-repository"
Invoke-FixtureGit $protectedRepo @("init", "--quiet")
Invoke-FixtureGit $protectedRepo @("add", "--", "keep.txt")
Invoke-FixtureGit $protectedRepo @("-c", "user.name=N1 fixture", "-c", "user.email=n1@example.invalid", "-c", "core.hooksPath=NUL", "commit", "--quiet", "-m", "Fixture")
foreach ($i in 1..4) {
    $dir = New-Item -ItemType Directory -Path (Join-Path $protectedStorage "snapshot_stale$i")
    $dir.LastWriteTime = [datetime]::new(2001, 1, $i)
}
(Get-Item -LiteralPath $protectedRepo).LastWriteTime = [datetime]::new(2000, 1, 1)
$protectionError = ""
try {
    Reset-NightlySnapshot -RepositoryRoot $protectedRepo -Head HEAD -SnapshotRoot (Join-Path $root "protected-logical") `
        -SnapshotBackingPath (Join-Path $protectedStorage "snapshot_new") -CacheBackingPath (Join-Path $protectedStorage "snapshot.godot-cache") | Out-Null
}
catch { $protectionError = $_.Exception.Message }
Assert-Seal (Test-Path -LiteralPath (Join-Path $protectedRepo "keep.txt")) "Cleanup deleted its source repository"
Assert-Seal ($protectionError -eq "") "Source protection must still allow a separate new snapshot: $protectionError"
foreach ($overlap in @("cache", "logical")) {
    $overlapRejected = $false
    try {
        $overlapRoot = if ($overlap -eq "logical") { $protectedRepo } else { Join-Path $root "overlap-logical" }
        $overlapCache = if ($overlap -eq "cache") { $protectedRepo } else { Join-Path $protectedStorage "snapshot.godot-cache" }
        Reset-NightlySnapshot -RepositoryRoot $protectedRepo -Head HEAD -SnapshotRoot $overlapRoot `
            -SnapshotBackingPath (Join-Path $protectedStorage "snapshot_overlap") -CacheBackingPath $overlapCache | Out-Null
    }
    catch { $overlapRejected = $_.Exception.Message -match 'must be outside' }
    Assert-Seal $overlapRejected "$overlap path overlapping the source repository must fail closed"
    Assert-Seal (Test-Path -LiteralPath (Join-Path $protectedRepo "keep.txt")) "$overlap rejection must preserve the source repository"
}
Write-Host "source repository boundary: ok"
foreach ($case in @("conflict", "failure")) {
    $caseStorage = Join-Path $root $case
    $caseLogical = Join-Path $root "$case-logical"
    $old = Join-Path $caseStorage "snapshot_old"
    New-Item -ItemType Directory -Force -Path (Join-Path $old "godot\.godot"), $caseLogical | Out-Null
    Set-Content -LiteralPath (Join-Path $old "godot\.godot\keep") -Value "real-cache"
    New-Item -ItemType Junction -Path (Join-Path $caseLogical "snapshot") -Target $old | Out-Null
    if ($case -eq "conflict") {
        New-Item -ItemType Directory -Path (Join-Path $old ".godot") | Out-Null
        Set-Content -LiteralPath (Join-Path $old ".godot\keep") -Value "other-cache"
    }
    $failed = $false
    try {
        Reset-NightlySnapshot -RepositoryRoot $repo -Head "intentionally-missing-ref" -SnapshotRoot $caseLogical `
            -SnapshotBackingPath (Join-Path $caseStorage "snapshot_new") -CacheBackingPath (Join-Path $caseStorage "snapshot.godot-cache") | Out-Null
    }
    catch { $failed = $true }
    Assert-Seal $failed "$case fixture must reject"
    $kept = if ($case -eq "conflict") { Join-Path $old "godot\.godot\keep" } else { Join-Path $caseStorage "snapshot.godot-cache\keep" }
    Assert-Seal ((Get-Content -LiteralPath $kept) -eq "real-cache") "$case must preserve actual cache"
}
Write-Host "cache conflict and failed-checkout preservation: ok"
$budgetStorage = Join-Path $root 'budget-failure'
$budgetLogical = Join-Path $root 'budget-failure-logical'
$budgetOld = Join-Path $budgetStorage 'snapshot_old'
$budgetNew = Join-Path $budgetStorage 'snapshot_new'
$budgetCache = Join-Path $budgetStorage 'snapshot.godot-cache'
New-Item -ItemType Directory -Force -Path $budgetStorage, $budgetLogical | Out-Null
Invoke-FixtureGit $repo @('worktree', 'add', '--detach', '--', $budgetOld, 'HEAD')
New-Item -ItemType Directory -Force -Path (Join-Path $budgetOld 'godot\.godot\imported') | Out-Null
Set-Content -LiteralPath (Join-Path $budgetOld 'godot\.godot\imported\keep') -Value 'budget-preserved'
New-Item -ItemType Junction -Path (Join-Path $budgetLogical 'snapshot') -Target $budgetOld | Out-Null
$budgetRejected = $false
try {
    Reset-NightlySnapshot -RepositoryRoot $repo -Head HEAD -SnapshotRoot $budgetLogical `
        -SnapshotBackingPath $budgetNew -CacheBackingPath $budgetCache -EstimatedCheckoutBytes 1PB `
        -SourceImportedPath (Join-Path $repo 'godot\.godot\imported') -ReserveGiB 80 | Out-Null
}
catch { $budgetRejected = $_.Exception.Message -match 'Insufficient storage' }
Assert-Seal $budgetRejected 'Fresh allocation budget must reject a deficit'
Assert-Seal (-not (Test-Path -LiteralPath $budgetNew)) 'Budget rejection must precede new checkout allocation'
Assert-Seal (-not (Test-Path -LiteralPath $budgetOld)) 'Fixture must reach the check after old checkout removal'
Assert-Seal ((Get-Content -LiteralPath (Join-Path $budgetCache 'imported\keep')) -eq 'budget-preserved') 'Budget rejection must retain the cache backing'
Write-Host 'retained-cache allocation failure: ok (no new checkout, cache preserved)'
$sparseRepo = Join-Path $root 'sparse-source'
$sparseStorage = Join-Path $root 'sparse-storage'
$sparseLogical = Join-Path $root 'sparse-logical'
New-Item -ItemType Directory -Force -Path (Join-Path $sparseRepo 'godot\tools'), (Join-Path $sparseRepo 'godot\tests') | Out-Null
Set-Content -LiteralPath (Join-Path $sparseRepo 'godot\tools\keep.ps1') -Value '# fixture'
Set-Content -LiteralPath (Join-Path $sparseRepo 'godot\tests\full_scope.gd') -Value '# full suite fixture'
Invoke-FixtureGit $sparseRepo @('init', '--quiet')
Invoke-FixtureGit $sparseRepo @('add', '--', 'godot/tools/keep.ps1', 'godot/tests/full_scope.gd')
Invoke-FixtureGit $sparseRepo @('-c', 'user.name=Fixture', '-c', 'user.email=fixture@example.invalid', '-c', 'core.hooksPath=NUL', 'commit', '--quiet', '-m', 'Fixture')
Invoke-FixtureGit $sparseRepo @('sparse-checkout', 'set', '--cone', 'godot/tools')
Assert-Seal (-not (Test-Path -LiteralPath (Join-Path $sparseRepo 'godot\tests\full_scope.gd'))) 'Sparse source fixture must omit tests'
$fullSnapshot = Reset-NightlySnapshot -RepositoryRoot $sparseRepo -Head HEAD -SnapshotRoot $sparseLogical `
    -SnapshotBackingPath (Join-Path $sparseStorage 'snapshot_full') -CacheBackingPath (Join-Path $sparseStorage 'snapshot.godot-cache')
Assert-Seal (Test-Path -LiteralPath (Join-Path $fullSnapshot.StoragePath 'godot\tests\full_scope.gd')) 'Sparse source truncated the full nightly snapshot'
Write-Host 'sparse source full snapshot: ok'
Write-Host "nightly snapshot unique backing: ok (A GREEN / B RED reproduced) root=$root"
}
finally {
    $env:GIT_CONFIG_COUNT = $previousConfigCount
    [Environment]::SetEnvironmentVariable("GIT_CONFIG_KEY_$configIndex", $null, "Process")
    [Environment]::SetEnvironmentVariable("GIT_CONFIG_VALUE_$configIndex", $null, "Process")
}
