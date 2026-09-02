#requires -Version 5.1

$ErrorActionPreference = "Stop"

. (Join-Path $PSScriptRoot "nightly_smoke_result_policy.ps1")
. (Join-Path $PSScriptRoot "nightly_snapshot_cache.ps1")

function Assert-Status {
    param(
        [string]$Label,
        [int]$Expected,
        [int]$Actual
    )

    if ($Actual -ne $Expected) {
        throw "$Label expected $Expected, got $Actual"
    }
}

# Tee-Object writes each logged line to the success stream. The aggregate
# policy must read the final explicit status instead of comparing the entire
# noisy output array to a scalar.
$noisyPass = @("engine output", "terminal ok", 0)
$noisyFail = @("engine output", "terminal failure", 1)

$legacyArrayComparison = (($noisyPass -eq 0) -and ($noisyPass -eq 0))
if ($legacyArrayComparison) {
    throw "nightly fixture no longer reproduces the legacy array-comparison bug"
}

Assert-Status "pass/pass" 0 (Get-NightlyCombinedExitCode `
    -LoadOutput $noisyPass -SmokeOutput $noisyPass)
Assert-Status "pass/fail" 1 (Get-NightlyCombinedExitCode `
    -LoadOutput $noisyPass -SmokeOutput $noisyFail)
Assert-Status "fail/pass" 1 (Get-NightlyCombinedExitCode `
    -LoadOutput $noisyFail -SmokeOutput $noisyPass)

$invalidRejected = $false
try {
    $null = Get-NightlyCombinedExitCode `
        -LoadOutput @("engine output without status") `
        -SmokeOutput $noisyPass
}
catch {
    $invalidRejected = $_.Exception.Message -match "invalid status code"
}
if (-not $invalidRejected) {
    throw "nightly status policy accepted output without a final status code"
}

$fixtureTime = [datetime]::Parse("2026-09-03T03:00:00+09:00")
$incomplete = New-NightlySmokeSummary `
    -Timestamp $fixtureTime `
    -Result "INCOMPLETE" `
    -Stage "smoke" `
    -ExitCode "pending" `
    -ElapsedSec 12 `
    -Source "snapshot" `
    -Head "0123456789abcdef" `
    -LogPath "C:\logs\nightly.log"
if ($incomplete -notmatch 'RESULT=INCOMPLETE STAGE=smoke EXIT=pending' -or
    $incomplete -notmatch 'SOURCE=snapshot HEAD=0123456789abcdef') {
    throw "nightly summary omitted required state fields"
}

$aborted = ConvertTo-NightlyAbortedSummary `
    -Summary $incomplete `
    -DetectedAt ([datetime]::Parse("2026-09-03T04:00:00+09:00"))
if ($aborted -notmatch 'RESULT=ABORTED STAGE=smoke' -or
    $aborted -match 'RESULT=INCOMPLETE' -or
    $aborted -notmatch 'DETECTED=') {
    throw "nightly policy failed to promote INCOMPLETE to ABORTED"
}

$pass = New-NightlySmokeSummary `
    -Timestamp $fixtureTime `
    -Result "PASS" `
    -Stage "complete" `
    -ExitCode "0" `
    -ElapsedSec 30 `
    -Source "live" `
    -Head "0123456789abcdef" `
    -LogPath "C:\logs\nightly.log"
if (-not (Test-NightlyShouldWriteSuccess -Summary $pass)) {
    throw "nightly policy rejected PASS for LAST_SUCCESS"
}
if (Test-NightlyShouldWriteSuccess -Summary $incomplete) {
    throw "nightly policy accepted INCOMPLETE for LAST_SUCCESS"
}
if ($null -ne (ConvertTo-NightlyAbortedSummary -Summary $pass)) {
    throw "nightly policy promoted a completed result to ABORTED"
}

$cacheFixtureRoot = Join-Path ([System.IO.Path]::GetTempPath()) (
    "nightly_snapshot_cache_fixture_{0}" -f [guid]::NewGuid().ToString("N")
)
$sourceFixture = Join-Path $cacheFixtureRoot "source"
$snapshotFixture = Join-Path $cacheFixtureRoot "snapshot"
$relativeAsset = "assets\fixture.png"
$relativeImport = "$relativeAsset.import"
$relativeArtifact = "fixture.png-deadbeef.ctex"
try {
    foreach ($root in @($sourceFixture, $snapshotFixture)) {
        New-Item -ItemType Directory -Force -Path (Join-Path $root "assets") | Out-Null
        Set-Content -LiteralPath (Join-Path $root $relativeAsset) -Value "same source" -NoNewline -Encoding ASCII
        Set-Content `
            -LiteralPath (Join-Path $root $relativeImport) `
            -Value "[remap]`npath=`"res://.godot/imported/$relativeArtifact`"" `
            -Encoding UTF8
    }
    $sourceArtifactRoot = Join-Path $sourceFixture ".godot\imported"
    New-Item -ItemType Directory -Force -Path $sourceArtifactRoot | Out-Null
    Set-Content `
        -LiteralPath (Join-Path $sourceArtifactRoot $relativeArtifact) `
        -Value "compatible cache" `
        -NoNewline `
        -Encoding ASCII

    $sync = Sync-NightlySnapshotImportedCache `
        -SourceProjectPath $sourceFixture `
        -SnapshotProjectPath $snapshotFixture
    $snapshotArtifact = Join-Path (Join-Path $snapshotFixture ".godot\imported") $relativeArtifact
    if ($sync.CopiedArtifacts -ne 1 -or
        -not (Test-Path -LiteralPath $snapshotArtifact -PathType Leaf)) {
        throw "nightly snapshot cache failed to copy a hash-compatible artifact"
    }

    Set-Content `
        -LiteralPath (Join-Path $snapshotFixture $relativeAsset) `
        -Value "different source" `
        -NoNewline `
        -Encoding ASCII
    $sync = Sync-NightlySnapshotImportedCache `
        -SourceProjectPath $sourceFixture `
        -SnapshotProjectPath $snapshotFixture
    if ($sync.InvalidatedArtifacts -ne 1 -or
        (Test-Path -LiteralPath $snapshotArtifact)) {
        throw "nightly snapshot cache retained an incompatible artifact"
    }
}
finally {
    if (Test-Path -LiteralPath $cacheFixtureRoot) {
        Remove-Item -LiteralPath $cacheFixtureRoot -Recurse -Force
    }
}

Write-Host "nightly smoke status policy: ok"
