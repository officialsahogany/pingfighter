#requires -Version 5.1
# TestRoot must support junctions (for example the user TEMP directory on NTFS).
# All repositories, handles, junctions and logs are confined to this fresh root.
param(
    [string]$TestRoot = (Join-Path $env:TEMP ("nightly-n1-seal-" + [guid]::NewGuid().ToString("N"))),
    [string]$RunnerPath = (Join-Path $PSScriptRoot "..\run_nightly_smoke.ps1")
)

$ErrorActionPreference = "Stop"
$runner = [IO.Path]::GetFullPath($RunnerPath)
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
foreach ($leg in @("A", "B")) {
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
    [IO.File]::WriteAllText((Join-Path $fixtureTools "run_nightly_smoke.ps1"), $source)
    Copy-Item -LiteralPath (Join-Path (Split-Path $runner -Parent) "nightly_smoke_result_policy.ps1") -Destination $fixtureTools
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
    $oldName = if ($leg -eq "A") { "snapshot_20000101_000000" } else { "snapshot" }
    $oldPath = Join-Path $storage $oldName
    Invoke-FixtureGit $repo @("worktree", "add", "--detach", "--", $oldPath, "HEAD")
    New-Item -ItemType Directory -Path (Join-Path $oldPath ".godot") | Out-Null
    Set-Content -LiteralPath (Join-Path $oldPath ".godot\cache-sentinel") -Value "retained-content"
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
            -SmokeSubset "res://tests/fixture_smoke.gd" -FingerprintTimeoutSec 30 `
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
            Assert-Seal ((Get-Content -LiteralPath (Join-Path $logical "snapshot\.godot\cache-sentinel")).Trim() -eq "retained-content") "A cache contents must survive"
        }
        else {
            Assert-Seal ($summary -match 'STAGE=snapshot\s') "B must fail at snapshot"
            Assert-Seal ($log -match 'git worktree add failed') "B must reproduce fixed-name reuse failure"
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
foreach ($name in @("Write-NightlyLog", "Assert-NightlySnapshotPath", "Invoke-NightlyGitCommand", "Reset-NightlySnapshot")) {
    $definition = $ast.Find({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $name }, $false)
    . ([scriptblock]::Create($definition.Extent.Text))
}
$script:logPath = Join-Path $root "cleanup.log"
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
Write-Host "nightly snapshot unique backing: ok (A GREEN / B RED reproduced) root=$root"
}
finally {
    $env:GIT_CONFIG_COUNT = $previousConfigCount
    [Environment]::SetEnvironmentVariable("GIT_CONFIG_KEY_$configIndex", $null, "Process")
    [Environment]::SetEnvironmentVariable("GIT_CONFIG_VALUE_$configIndex", $null, "Process")
}
