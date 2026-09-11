#requires -Version 5.1
<#
.SYNOPSIS
    Nightly FULL-suite smoke runner for 환격전 (Godot).

.DESCRIPTION
    The automatic pre-push / CI gate only runs a small focused subset. This job
    closes that gap on a schedule: it runs the committed-symbol integrity gate
    in -Full mode, a real Release export and artifact boot, the headless load check, and the FULL smoke suite (all
    *_smoke.gd under godot/tests). It captures the complete console output to a
    persistent timestamped log, records PASS/FAIL in LAST_RESULT.txt, prunes old
    logs, and exits with the suite's status.

    Non-blocking by design: a failure is logged for review, never pushed or
    committed. The GDScript warning scan is intentionally NOT run here -- it
    already runs on every real `git push` (pre-push `full` mode) and is the
    known intermittently-flaky step, which would add false FAILs to the log.

    Register it with install_nightly_smoke_task.ps1 (Windows Scheduled Task),
    or run on demand:
        powershell -ExecutionPolicy Bypass -File godot\tools\run_nightly_smoke.ps1

.PARAMETER GodotExe
    Explicit Godot console exe (forwarded to the sub-scripts). Falls back to the
    usual env / PATH / disk-search resolution.

.PARAMETER LogDir
    Where to write logs. Default: %LOCALAPPDATA%\LingpiaNightlySmoke (per-user,
    persistent, never committed).

.PARAMETER KeepLast
    Number of recent run logs to retain (default 30). Failing logs are retained
    like any other; only count-based pruning is applied.

.PARAMETER Source
    Run from the live checkout or from a detached snapshot of its current HEAD.
    The default is snapshot so a nightly run cannot observe mid-run WIP changes.

.PARAMETER SmokeSubset
    Optional res:// smoke paths for a small diagnostic run. The default remains
    the full *_smoke.gd suite.

.PARAMETER SnapshotRoot
    Logical snapshot parent. Default: %LOCALAPPDATA%\LingpiaNightlySmoke.

.PARAMETER SnapshotStorageRoot
    Backing parent. Default: LingpiaNightlySmoke on the repository drive.

.PARAMETER CacheSourceProjectPath
    Optional existing Godot project to read compatible imported artifacts from.
    Defaults to the source checkout. This donor is never modified by this runner.
#>
param(
    [string]$GodotExe = "",
    [string]$LogDir = "",
    [ValidateRange(1, 3650)]
    [int]$KeepLast = 30,
    [ValidateSet("live", "snapshot")]
    [string]$Source = "snapshot",
    [string[]]$SmokeSubset = @(),
    [ValidateRange(1, 86400)]
    [int]$PerTestTimeoutSec = 300,
    [ValidateRange(1, 3600)]
    [int]$FingerprintTimeoutSec = 600,
    [string]$SnapshotRoot = "",
    [string]$SnapshotStorageRoot = "",
    [string]$CacheSourceProjectPath = "",
    [ValidateRange(0, 10000)]
    [double]$SnapshotReserveGiB = 80,
    [ValidateRange(1, 300)]
    [int]$ExportBudgetSec = 300,
    [string]$ExportTemplateRoot = ""
)

$ErrorActionPreference = "Stop"
$tools = $PSScriptRoot

. (Join-Path $tools "nightly_smoke_result_policy.ps1")
. (Join-Path $tools "nightly_snapshot_cache.ps1")
. (Join-Path $tools "agent_storage_budget.ps1")
. (Join-Path $tools "assert_no_interactive_godot_game.ps1")
. (Join-Path $tools "release_export_gate.ps1")

function Write-NightlyLog {
    param([AllowEmptyString()][string]$Message)

    Add-Content -LiteralPath $script:logPath -Value $Message -Encoding UTF8
    Write-Host $Message
}

function Get-NightlySourceFingerprint {
    param(
        [Parameter(Mandatory = $true)]
        [string]$RepositoryRoot,
        [Parameter(Mandatory = $true)]
        [int]$TimeoutSec
    )

    $job = Start-Job -ScriptBlock {
        param($Root)
        $ErrorActionPreference = "Continue"
        try {
            $headLines = @(& git -C $Root rev-parse HEAD 2>$null)
            if ($LASTEXITCODE -ne 0 -or $headLines.Count -eq 0) {
                throw "git rev-parse HEAD failed"
            }
            $head = $headLines[0].ToString().Trim()

            $branchLines = @(& git -C $Root symbolic-ref --short -q HEAD 2>$null)
            $branch = if ($branchLines.Count -gt 0) {
                $branchLines[0].ToString().Trim()
            }
            else {
                "(detached)"
            }

            $diffLines = @(& git -C $Root diff --stat 2>$null)
            if ($LASTEXITCODE -ne 0) {
                throw "git diff --stat failed"
            }
            $diffStat = if ($diffLines.Count -gt 0) {
                $diffLines[$diffLines.Count - 1].ToString().Trim()
            }
            else {
                "(clean)"
            }

            $statusLines = @(& git -C $Root status --porcelain=v1 --untracked-files=all 2>$null)
            if ($LASTEXITCODE -ne 0) {
                throw "git status --porcelain failed"
            }
            $sortedStatus = @($statusLines | ForEach-Object { $_.ToString() } | Sort-Object)
            $trackedCount = @($sortedStatus | Where-Object { $_ -notmatch '^\?\?' }).Count
            $untrackedCount = @($sortedStatus | Where-Object { $_ -match '^\?\?' }).Count
            $statusBytes = [System.Text.Encoding]::UTF8.GetBytes(($sortedStatus -join "`n"))
            $sha256 = [System.Security.Cryptography.SHA256]::Create()
            try {
                $statusSha256 = [System.BitConverter]::ToString($sha256.ComputeHash($statusBytes)).Replace("-", "").ToLowerInvariant()
            }
            finally {
                $sha256.Dispose()
            }

            [pscustomobject]@{
                Available = $true
                Head = $head
                Branch = $branch
                DiffStat = $diffStat
                TrackedCount = $trackedCount
                UntrackedCount = $untrackedCount
                StatusSha256 = $statusSha256
                Error = ""
            }
        }
        catch {
            [pscustomobject]@{
                Available = $false
                Error = $_.Exception.Message
            }
        }
    } -ArgumentList $RepositoryRoot

    try {
        $completed = Wait-Job -Job $job -Timeout $TimeoutSec
        if ($null -eq $completed) {
            Stop-Job -Job $job
            return [pscustomobject]@{
                Available = $false
                Error = "timed out after ${TimeoutSec}s"
            }
        }
        $received = @(Receive-Job -Job $job)
        if ($received.Count -eq 0) {
            return [pscustomobject]@{
                Available = $false
                Error = "fingerprint job produced no result"
            }
        }
        return $received[$received.Count - 1]
    }
    finally {
        Remove-Job -Job $job -Force -ErrorAction SilentlyContinue
    }
}

function Assert-NightlySnapshotPath {
    param(
        [Parameter(Mandatory = $true)]
        [string]$SnapshotRoot,
        [Parameter(Mandatory = $true)]
        [string]$SnapshotPath
    )

    $rootFull = [System.IO.Path]::GetFullPath($SnapshotRoot).TrimEnd('\', '/')
    $pathFull = [System.IO.Path]::GetFullPath($SnapshotPath).TrimEnd('\', '/')
    $expected = [System.IO.Path]::GetFullPath((Join-Path $rootFull "snapshot")).TrimEnd('\', '/')
    if (-not $pathFull.Equals($expected, [System.StringComparison]::OrdinalIgnoreCase)) {
        throw "Refusing unsafe nightly snapshot path: $pathFull"
    }
    return $pathFull
}

function Invoke-NightlyGitCommand {
    param(
        [Parameter(Mandatory = $true)]
        [string]$RepositoryRoot,
        [Parameter(Mandatory = $true)]
        [string[]]$Arguments,
        [switch]$SuppressStderr
    )

    $previousErrorActionPreference = $ErrorActionPreference
    try {
        # Windows PowerShell promotes redirected native stderr (including benign
        # Git warnings) to ErrorRecord objects under Stop. Preserve the output
        # and judge the command exclusively by its native exit code.
        $ErrorActionPreference = "Continue"
        if ($SuppressStderr) {
            $output = @(& git -C $RepositoryRoot @Arguments 2>$null)
        }
        else {
            $output = @(& git -C $RepositoryRoot @Arguments 2>&1)
        }
        $exitCode = $LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = $previousErrorActionPreference
    }

    return [pscustomobject]@{
        Output = $output
        ExitCode = $exitCode
    }
}

function Assert-NightlySnapshotPhysicalPath {
    param([string]$Path)
    $current = [IO.Path]::GetFullPath($Path)
    while ($current) {
        if ((Test-Path -LiteralPath $current) -and
            ((Get-Item -LiteralPath $current -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
            throw "Nightly snapshot physical path contains a reparse point: $current"
        }
        $parent = Split-Path $current -Parent
        if ($parent -eq $current) { break }
        $current = $parent
    }
}

function Resolve-NightlyCacheSourceProject {
    param([string]$DefaultProjectPath, [string]$CacheSourceProjectPath,
        [string]$SnapshotRoot, [string]$SnapshotStorageRoot)
    $source = $DefaultProjectPath
    if (-not [string]::IsNullOrWhiteSpace($CacheSourceProjectPath)) {
        $source = [IO.Path]::GetFullPath($CacheSourceProjectPath).TrimEnd('\', '/')
        Assert-NightlySnapshotPhysicalPath -Path $source
        Assert-NightlySnapshotPhysicalPath -Path (Join-Path $source '.godot\imported')
        if (-not (Test-Path -LiteralPath (Join-Path $source 'project.godot') -PathType Leaf) -or
            -not (Test-Path -LiteralPath (Join-Path $source '.godot\imported') -PathType Container)) {
            throw 'Explicit cache donor must be a Godot project with an existing imported cache'
        }
    }
    $source = [IO.Path]::GetFullPath($source).TrimEnd('\', '/')
    foreach ($destination in @($SnapshotRoot, $SnapshotStorageRoot)) {
        $destination = [IO.Path]::GetFullPath($destination).TrimEnd('\', '/')
        if ($source.Equals($destination, [StringComparison]::OrdinalIgnoreCase) -or
            $source.StartsWith($destination + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase) -or
            $destination.StartsWith($source + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) {
            throw 'Cache donor must be outside nightly snapshot cleanup roots'
        }
    }
    return $source
}

function Reset-NightlySnapshot {
    param(
        [Parameter(Mandatory = $true)]
        [string]$RepositoryRoot,
        [Parameter(Mandatory = $true)]
        [string]$Head,
        [Parameter(Mandatory = $true)]
        [string]$SnapshotRoot,
        [Parameter(Mandatory = $true)]
        [string]$SnapshotBackingPath,
        [Parameter(Mandatory = $true)]
        [string]$CacheBackingPath,
        [long]$EstimatedCheckoutBytes = 0,
        [string]$SourceImportedPath = '',
        [double]$ReserveGiB = 0
    )

    Assert-NightlySnapshotPhysicalPath -Path $SnapshotRoot
    Assert-NightlySnapshotPhysicalPath -Path $SnapshotBackingPath
    Assert-NightlySnapshotPhysicalPath -Path $CacheBackingPath
    New-Item -ItemType Directory -Force -Path $SnapshotRoot | Out-Null
    $snapshotPath = Assert-NightlySnapshotPath `
        -SnapshotRoot $SnapshotRoot `
        -SnapshotPath (Join-Path $SnapshotRoot "snapshot")
    $snapshotRootFull = [System.IO.Path]::GetFullPath($SnapshotRoot).TrimEnd('\', '/')
    $snapshotBackingFull = [System.IO.Path]::GetFullPath($SnapshotBackingPath).TrimEnd('\', '/')
    $cacheBackingFull = [System.IO.Path]::GetFullPath($CacheBackingPath).TrimEnd('\', '/')
    $repositoryFull = [System.IO.Path]::GetFullPath($RepositoryRoot).TrimEnd('\', '/')
    if ($snapshotPath.Equals($repositoryFull, [StringComparison]::OrdinalIgnoreCase) -or
        $snapshotPath.StartsWith($repositoryFull + [IO.Path]::DirectorySeparatorChar,
            [StringComparison]::OrdinalIgnoreCase)) {
        throw "Nightly logical snapshot path must be outside the source repository"
    }
    $storageRootFull = Split-Path $snapshotBackingFull -Parent
    # Only direct snapshot* children of the configured storage root belong to
    # this cleanup owner. The fixed cache backing is never a worktree target.
    $isStorageSnapshot = {
        param([string]$Path)
        $full = [System.IO.Path]::GetFullPath($Path).TrimEnd('\', '/')
        $leaf = Split-Path $full -Leaf
        (Split-Path $full -Parent).Equals($storageRootFull, [StringComparison]::OrdinalIgnoreCase) -and
            ($leaf -like "snapshot*" -and $leaf -ne "snapshot.godot-cache") -and
            -not $full.Equals($repositoryFull, [StringComparison]::OrdinalIgnoreCase)
    }
    if (-not (& $isStorageSnapshot $snapshotBackingFull)) {
        throw "Unexpected nightly snapshot backing name"
    }
    foreach ($backing in @($snapshotBackingFull, $cacheBackingFull)) {
        if ($backing.Equals($snapshotRootFull, [StringComparison]::OrdinalIgnoreCase) -or
            $backing.Equals($repositoryFull, [StringComparison]::OrdinalIgnoreCase) -or
            $backing.StartsWith(
            $snapshotRootFull + [System.IO.Path]::DirectorySeparatorChar,
            [System.StringComparison]::OrdinalIgnoreCase
        ) -or $backing.StartsWith(
            $repositoryFull + [System.IO.Path]::DirectorySeparatorChar,
            [System.StringComparison]::OrdinalIgnoreCase
        )) {
            throw "Nightly backing paths must be outside the snapshot root and source repository"
        }
    }
    if ($cacheBackingFull.Equals($snapshotBackingFull, [StringComparison]::OrdinalIgnoreCase) -or
        $cacheBackingFull.StartsWith(
        $snapshotBackingFull + [System.IO.Path]::DirectorySeparatorChar,
        [System.StringComparison]::OrdinalIgnoreCase
    ) -or $snapshotBackingFull.StartsWith(
        $cacheBackingFull + [System.IO.Path]::DirectorySeparatorChar,
        [System.StringComparison]::OrdinalIgnoreCase
    )) {
        throw "Nightly snapshot and cache backing paths must not contain each other"
    }
    New-Item -ItemType Directory -Force -Path (Split-Path $snapshotBackingFull -Parent) | Out-Null

    $logicalSnapshotIsJunction = $false
    $activeSnapshotBackingFull = $snapshotBackingFull
    if (Test-Path -LiteralPath $snapshotPath) {
        $logicalSnapshotItem = Get-Item -LiteralPath $snapshotPath -Force
        $logicalSnapshotIsJunction = (
            ($logicalSnapshotItem.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0
        )
        if ($logicalSnapshotIsJunction) {
            $logicalTarget = @($logicalSnapshotItem.Target)[0]
            if ([string]::IsNullOrWhiteSpace($logicalTarget)) {
                throw "Nightly snapshot junction has no target"
            }
            $activeSnapshotBackingFull = [System.IO.Path]::GetFullPath($logicalTarget).TrimEnd('\', '/')
            if (-not (& $isStorageSnapshot $activeSnapshotBackingFull)) {
                throw "Nightly snapshot junction target is outside its storage root"
            }
        }
    }
    if ($activeSnapshotBackingFull.StartsWith(
        $snapshotRootFull + [System.IO.Path]::DirectorySeparatorChar,
        [System.StringComparison]::OrdinalIgnoreCase
    ) -or $activeSnapshotBackingFull.StartsWith(
        $repositoryFull + [System.IO.Path]::DirectorySeparatorChar,
        [System.StringComparison]::OrdinalIgnoreCase
    )) {
        throw "Active nightly snapshot backing is not isolated"
    }

    $listResult = Invoke-NightlyGitCommand `
        -RepositoryRoot $RepositoryRoot `
        -Arguments @("worktree", "list", "--porcelain") `
        -SuppressStderr
    if ($listResult.ExitCode -ne 0) {
        throw "git worktree list failed with exit code $($listResult.ExitCode)"
    }
    $registeredPaths = @($listResult.Output |
        Where-Object { $_ -like 'worktree *' } |
        ForEach-Object { $_.Substring(9).Trim() })
    $registeredMatches = @($registeredPaths | Where-Object {
        try {
            $registeredFull = [System.IO.Path]::GetFullPath($_).TrimEnd('\', '/')
            $registeredFull.Equals($snapshotPath, [System.StringComparison]::OrdinalIgnoreCase) -or
                (& $isStorageSnapshot $registeredFull)
        }
        catch {
            $false
        }
    })
    $activeRegistered = @($registeredMatches | Where-Object {
        [IO.Path]::GetFullPath($_).TrimEnd('\', '/').Equals(
            $activeSnapshotBackingFull, [StringComparison]::OrdinalIgnoreCase)
    }).Count -gt 0
    if ($logicalSnapshotIsJunction -and
        -not $activeSnapshotBackingFull.Equals(
            $snapshotBackingFull,
            [System.StringComparison]::OrdinalIgnoreCase
        ) -and -not $activeRegistered) {
        if ((Split-Path $activeSnapshotBackingFull -Leaf) -eq "snapshot") {
            throw "Unregistered nightly snapshot storage requires manual inspection"
        }
        Write-NightlyLog "WARN snapshot-unregistered: $activeSnapshotBackingFull"
    }

    Assert-NightlySnapshotPhysicalPath -Path (Join-Path $activeSnapshotBackingFull "godot")
    $activeSnapshotCachePath = Join-Path $activeSnapshotBackingFull "godot\.godot"
    $snapshotCachePath = Join-Path $snapshotBackingFull "godot\.godot"
    $legacyCachePath = Join-Path $snapshotPath "godot\.godot"
    $cacheCandidates = @()
    $possibleCaches = @($activeSnapshotCachePath, (Join-Path $activeSnapshotBackingFull ".godot"))
    if (-not $logicalSnapshotIsJunction) {
        $possibleCaches += @($legacyCachePath, (Join-Path $snapshotPath ".godot"))
    }
    foreach ($candidate in @($possibleCaches | Select-Object -Unique)) {
        if (Test-Path -LiteralPath $candidate -PathType Container) {
            $item = Get-Item -LiteralPath $candidate -Force
            # Do not follow a link until its exact target has been validated.
            if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0 -or
                @(Get-ChildItem -LiteralPath $candidate -Force | Select-Object -First 1).Count -gt 0) {
                $cacheCandidates += $candidate
            }
        }
    }
    if ($cacheCandidates.Count -gt 1) {
        throw "Multiple nightly snapshot caches require manual inspection"
    }

    $cacheState = "cold"
    $stopwatch = [System.Diagnostics.Stopwatch]::StartNew()
    $previousErrorActionPreference = $ErrorActionPreference
    $ErrorActionPreference = "Stop"

    if ($cacheCandidates.Count -eq 1) {
        $cacheSourcePath = $cacheCandidates[0]
        $cacheItem = Get-Item -LiteralPath $cacheSourcePath -Force
        if (($cacheItem.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) {
            $linkTarget = @($cacheItem.Target)[0]
            if ([string]::IsNullOrWhiteSpace($linkTarget) -or
                -not [System.IO.Path]::GetFullPath($linkTarget).TrimEnd('\', '/').Equals(
                    $cacheBackingFull,
                    [System.StringComparison]::OrdinalIgnoreCase
                )) {
                throw "Nightly snapshot cache junction targets an unexpected path"
            }
            [System.IO.Directory]::Delete($cacheSourcePath, $false)
            $cacheState = "retained"
        }
        else {
            if (Test-Path -LiteralPath $cacheBackingFull) {
                if (@(Get-ChildItem -LiteralPath $cacheBackingFull -Force | Select-Object -First 1).Count -gt 0) {
                    throw "Both nightly cache source and non-empty cache backing exist"
                }
                Remove-Item -LiteralPath $cacheBackingFull -Force
            }
            Move-Item -LiteralPath $cacheSourcePath -Destination $cacheBackingFull
            $cacheState = if (-not $cacheSourcePath.Equals(
                $activeSnapshotCachePath,
                [System.StringComparison]::OrdinalIgnoreCase
            )) {
                "migrated"
            }
            else {
                "retained"
            }
        }
    }
    elseif (Test-Path -LiteralPath $cacheBackingFull -PathType Container) {
        $cacheState = "retained"
    }

    try {
        if ($logicalSnapshotIsJunction) {
            [System.IO.Directory]::Delete($snapshotPath, $false)
        }

        $legacyBackingFull = Join-Path $storageRootFull "snapshot"
        foreach ($legacyPath in @($snapshotPath, $legacyBackingFull)) {
            $legacyRegistered = @($registeredMatches | Where-Object {
                [IO.Path]::GetFullPath($_).TrimEnd('\', '/').Equals(
                    $legacyPath, [StringComparison]::OrdinalIgnoreCase)
            }).Count -gt 0
            if ((Test-Path -LiteralPath $legacyPath) -and -not $legacyRegistered) {
                throw "Unregistered nightly snapshot storage requires manual inspection"
            }
        }

        foreach ($registeredSnapshotPath in $registeredMatches) {
            $removeResult = Invoke-NightlyGitCommand `
                -RepositoryRoot $RepositoryRoot `
                -Arguments @("worktree", "remove", "--force", "--", $registeredSnapshotPath)
            $removeResult.Output | ForEach-Object { Write-NightlyLog $_.ToString() }
            if ($removeResult.ExitCode -ne 0) {
                Write-NightlyLog "WARN snapshot-stale: $registeredSnapshotPath exit=$($removeResult.ExitCode)"
            }
        }

        $residuals = @(Get-ChildItem -LiteralPath $storageRootFull -Directory -Filter "snapshot_*" -Force |
            Where-Object { & $isStorageSnapshot $_.FullName } |
            Sort-Object LastWriteTime, Name)
        foreach ($residual in $residuals) {
            Write-NightlyLog "WARN snapshot-residual: $($residual.FullName)"
        }
        # Keep at most three leftovers when the filesystem permits removal.
        # Never follow a junction or recursively delete outside this owner root.
        foreach ($residual in @($residuals | Select-Object -First ([Math]::Max(0, $residuals.Count - 3)))) {
            $residualFull = [IO.Path]::GetFullPath($residual.FullName).TrimEnd('\', '/')
            if (-not (& $isStorageSnapshot $residualFull) -or
                ($residual.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
                Write-NightlyLog "WARN snapshot-residual-delete: $residualFull skipped=unsafe-path"
                continue
            }
            try {
                Remove-Item -LiteralPath $residualFull -Recurse -Force -ErrorAction Stop
                Write-NightlyLog "WARN snapshot-residual-delete: $residualFull result=removed"
            }
            catch {
                Write-NightlyLog "WARN snapshot-residual-delete: $residualFull result=failed error=$($_.Exception.Message)"
            }
        }
        $pruneResult = Invoke-NightlyGitCommand -RepositoryRoot $RepositoryRoot -Arguments @("worktree", "prune")
        $pruneResult.Output | ForEach-Object { Write-NightlyLog $_.ToString() }
        if ($pruneResult.ExitCode -ne 0) {
            Write-NightlyLog "WARN snapshot-prune: exit=$($pruneResult.ExitCode)"
        }

        if ($EstimatedCheckoutBytes -gt 0) {
            $cacheBudget = Get-AgentCacheCopyEstimate -SourceImportedRoot $SourceImportedPath `
                -RetainedImportedRoot (Join-Path $cacheBackingFull 'imported')
            $allocationBudget = Assert-AgentStorageBudget -Destination $snapshotBackingFull `
                -EstimatedBytes ($EstimatedCheckoutBytes + $cacheBudget.EstimatedAdditionalBytes) -ReserveGiB $ReserveGiB
            Write-NightlyLog ("Storage allocation after cleanup: " + ($allocationBudget | ConvertTo-Json -Compress))
            Write-NightlyLog ("Storage cache allocation: " + ($cacheBudget | ConvertTo-Json -Compress))
        }
        $addResult = Invoke-NightlyGitCommand `
            -RepositoryRoot $RepositoryRoot `
            -Arguments @("-c", "core.sparseCheckout=false", "worktree", "add", "--detach", "--", $snapshotBackingFull, $Head)
        # A sparse source checkout must still produce the full committed suite.
        $addResult.Output | ForEach-Object { Write-NightlyLog $_.ToString() }
        if ($addResult.ExitCode -ne 0) {
            throw "git worktree add failed with exit code $($addResult.ExitCode)"
        }

        New-Item -ItemType Directory -Force -Path (Split-Path $snapshotCachePath -Parent) | Out-Null
        if (Test-Path -LiteralPath $cacheBackingFull -PathType Container) {
            Move-Item -LiteralPath $cacheBackingFull -Destination $snapshotCachePath
        }
        else {
            New-Item -ItemType Directory -Force -Path $snapshotCachePath | Out-Null
        }
        New-Item `
            -ItemType Junction `
            -Path $snapshotPath `
            -Target $snapshotBackingFull | Out-Null
    }
    catch {
        throw
    }
    finally {
        $ErrorActionPreference = $previousErrorActionPreference
        $stopwatch.Stop()
    }

    return [pscustomobject]@{
        Path = $snapshotPath
        StoragePath = $snapshotBackingFull
        Head = $Head
        CacheState = $cacheState
        CachePath = $snapshotCachePath
        PrepareElapsedSec = [int][Math]::Ceiling($stopwatch.Elapsed.TotalSeconds)
    }
}

if ([string]::IsNullOrWhiteSpace($LogDir)) {
    $LogDir = Join-Path $env:LOCALAPPDATA "LingpiaNightlySmoke"
}
New-Item -ItemType Directory -Force -Path $LogDir | Out-Null
$LogDir = (Resolve-Path -LiteralPath $LogDir).Path

$stamp = [DateTime]::Now.ToString("yyyyMMdd_HHmmss")
$logPath = Join-Path $LogDir ("nightly_smoke_{0}.log" -f $stamp)
$started = Get-Date
$lastResultPath = Join-Path $LogDir "LAST_RESULT.txt"
$lastAbortedPath = Join-Path $LogDir "LAST_ABORTED.txt"
$lastSuccessPath = Join-Path $LogDir "LAST_SUCCESS.txt"
$headForSummary = "pending"
$stage = "start"
$exportDetail = ""
$code = 1
$result = "FAIL"

if (Test-Path -LiteralPath $lastResultPath -PathType Leaf) {
    $previousSummary = (Get-Content -LiteralPath $lastResultPath -Raw).Trim()
    $abortedSummary = ConvertTo-NightlyAbortedSummary -Summary $previousSummary
    if ($null -ne $abortedSummary) {
        Set-Content -LiteralPath $lastAbortedPath -Value $abortedSummary -Encoding UTF8
    }
}

function Set-NightlyIncompleteCheckpoint {
    param([Parameter(Mandatory = $true)][string]$CheckpointStage)

    $elapsed = [int]((Get-Date) - $started).TotalSeconds
    $summary = New-NightlySmokeSummary `
        -Timestamp $started `
        -Result "INCOMPLETE" `
        -Stage $CheckpointStage `
        -ExitCode "pending" `
        -ElapsedSec $elapsed `
        -Source $Source `
        -Head $headForSummary `
        -LogPath $logPath
    Set-Content -LiteralPath $lastResultPath -Value $summary -Encoding UTF8
}

Set-NightlyIncompleteCheckpoint -CheckpointStage $stage

function Invoke-Sub {
    param([string]$Name, [scriptblock]$Body)
    Write-NightlyLog ""
    Write-NightlyLog ("--- {0} ---" -f $Name)
    $prev = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        & $Body *>&1 | ForEach-Object {
            Write-NightlyLog $_.ToString()
            Write-Output $_
        }
        Write-NightlyLog ("--- {0}: PASS ---" -f $Name)
        return 0
    }
    catch {
        Write-NightlyLog ("--- {0}: FAIL ({1}) ---" -f $Name, $_.Exception.Message)
        return 1
    }
    finally {
        $ErrorActionPreference = $prev
    }
}

try {
    "=== Godot nightly smoke (load + smokes): $stamp ===" | Set-Content -LiteralPath $logPath -Encoding UTF8
    Write-NightlyLog ("Started: {0}" -f $started.ToString("o"))
    Write-NightlyLog ("Source: source={0}" -f $Source)
    Write-NightlyLog ("LogDir: {0}" -f $LogDir)

    $liveProjectPath = (Resolve-Path (Join-Path $tools "..")).Path
    $previousErrorActionPreference = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        $repoRootLines = @(& git -C $liveProjectPath rev-parse --show-toplevel 2>$null)
        if ($LASTEXITCODE -ne 0 -or $repoRootLines.Count -eq 0) {
            throw "Unable to resolve repository root for nightly smoke"
        }
        $repositoryRoot = $repoRootLines[0].ToString().Trim()
        $headLines = @(& git -C $repositoryRoot rev-parse HEAD 2>$null)
        if ($LASTEXITCODE -ne 0 -or $headLines.Count -eq 0) {
            throw "Unable to resolve HEAD for nightly smoke"
        }
        $headForSummary = $headLines[0].ToString().Trim()
    }
    finally {
        $ErrorActionPreference = $previousErrorActionPreference
    }

    # Reject an incomplete committed suite before creating/copying a snapshot.
    $stage = "smoke-inventory"
    Set-NightlyIncompleteCheckpoint -CheckpointStage $stage
    $inventoryResult = Invoke-Sub "committed focused smoke inventory" {
        & (Join-Path $tools "verify_focused_smoke_inventory.ps1") `
            -RepoRoot $repositoryRoot -Treeish $headForSummary
    }
    if ((Get-NightlyStepExitCode -StepOutput @($inventoryResult)) -ne 0) {
        throw "Committed focused smoke inventory failed"
    }

    $stage = "storage-lifecycle"
    Set-NightlyIncompleteCheckpoint -CheckpointStage $stage
    foreach ($storageCheck in @(
        'godot/tools/tests/verify_nightly_snapshot_unique_backing.ps1',
        'tools/verify_storage_cleanup.ps1',
        'tools/verify_agent_storage_budget.ps1'
    )) {
        $storageResult = Invoke-Sub $storageCheck {
            & (Join-Path $repositoryRoot $storageCheck)
        }
        if ((Get-NightlyStepExitCode -StepOutput @($storageResult)) -ne 0) {
            throw "Storage lifecycle regression failed: $storageCheck"
        }
    }

    $stage = "fingerprint"
    Set-NightlyIncompleteCheckpoint -CheckpointStage $stage
    $fingerprint = Get-NightlySourceFingerprint `
        -RepositoryRoot $repositoryRoot `
        -TimeoutSec $FingerprintTimeoutSec
    if ($fingerprint.Available) {
        Write-NightlyLog ("Fingerprint: head={0} branch={1} diff_stat={2} tracked={3} untracked={4} status_sha256={5}" -f `
            $fingerprint.Head,
            $fingerprint.Branch,
            $fingerprint.DiffStat,
            $fingerprint.TrackedCount,
            $fingerprint.UntrackedCount,
            $fingerprint.StatusSha256)
    }
    else {
        Write-NightlyLog ("Fingerprint: fingerprint=unavailable reason={0}" -f $fingerprint.Error)
    }

    $runProjectPath = $liveProjectPath
    $runTools = $tools
    if ($Source -eq "snapshot") {
        $stage = "snapshot"
        Set-NightlyIncompleteCheckpoint -CheckpointStage $stage
        if ([string]::IsNullOrWhiteSpace($SnapshotRoot)) {
            if ([string]::IsNullOrWhiteSpace($env:LOCALAPPDATA)) {
                throw "LOCALAPPDATA is unavailable for nightly snapshot"
            }
            $SnapshotRoot = Join-Path $env:LOCALAPPDATA "LingpiaNightlySmoke"
        }
        if ([string]::IsNullOrWhiteSpace($SnapshotStorageRoot)) {
            $SnapshotStorageRoot = Join-Path `
                ([System.IO.Path]::GetPathRoot($repositoryRoot)) `
                "LingpiaNightlySmoke"
        }
        $snapshotBackingPath = Join-Path $snapshotStorageRoot ("snapshot_" + $stamp)
        $cacheBackingPath = Join-Path $snapshotStorageRoot "snapshot.godot-cache"
        $cacheSourceProject = Resolve-NightlyCacheSourceProject -DefaultProjectPath $liveProjectPath `
            -CacheSourceProjectPath $CacheSourceProjectPath -SnapshotRoot $SnapshotRoot -SnapshotStorageRoot $SnapshotStorageRoot
        Write-NightlyLog "Snapshot cache source: $cacheSourceProject"
        $checkoutEstimate = Get-AgentCheckoutEstimate -RepositoryRoot $repositoryRoot -Head $headForSummary
        $importedPath = Join-Path $cacheSourceProject '.godot\imported'
        [long]$cacheEstimate = 0
        if (Test-Path -LiteralPath $importedPath) {
            foreach ($artifact in @(Get-ChildItem -LiteralPath $importedPath -File)) {
                $cacheEstimate += [long]([Math]::Ceiling($artifact.Length / 131072.0) * 131072)
            }
        }
        $hasRetainedCache = (Test-Path -LiteralPath (Join-Path $snapshotRoot 'snapshot\godot\.godot') -PathType Container) -or
            (Test-Path -LiteralPath $cacheBackingPath -PathType Container)
        if (-not $hasRetainedCache) {
            $budget = Assert-AgentStorageBudget -Destination $snapshotBackingPath `
                -EstimatedBytes ($checkoutEstimate + $cacheEstimate) -ReserveGiB $SnapshotReserveGiB
            Write-NightlyLog ("Storage preflight: " + ($budget | ConvertTo-Json -Compress))
        }
        else {
            Write-NightlyLog 'Storage preflight: retained cache; fresh allocation budget enforced after cleanup and before checkout'
        }
        Write-NightlyLog ("Storage before: " + (Get-AgentStorageSample | ConvertTo-Json -Compress -Depth 4))
        $snapshot = Reset-NightlySnapshot `
            -RepositoryRoot $repositoryRoot `
            -Head $headForSummary `
            -SnapshotRoot $snapshotRoot `
            -SnapshotBackingPath $snapshotBackingPath `
            -CacheBackingPath $cacheBackingPath `
            -EstimatedCheckoutBytes $checkoutEstimate -SourceImportedPath $importedPath -ReserveGiB $SnapshotReserveGiB
        $runProjectPath = Join-Path $snapshot.Path "godot"
        $runTools = Join-Path $runProjectPath "tools"
        Write-NightlyLog ("Snapshot: path={0} head={1} storage_backing={2} reimport_cache={3} cache_path={4} prepare_elapsed={5}s" -f `
            $snapshot.Path,
            $snapshot.Head,
            $snapshot.StoragePath,
            $snapshot.CacheState,
            $snapshot.CachePath,
            $snapshot.PrepareElapsedSec)
        $stage = "snapshot-cache"
        Set-NightlyIncompleteCheckpoint -CheckpointStage $stage
        $cacheSync = Sync-NightlySnapshotImportedCache `
            -SourceProjectPath $cacheSourceProject `
            -SnapshotProjectPath $runProjectPath
        Write-NightlyLog ("Snapshot cache: scanned={0} compatible={1} copied={2} invalidated={3} reimport_seed_elapsed={4}s skipped={5} copied_bytes={6} skipped_bytes={7} invalidated_bytes={8}" -f `
            $cacheSync.ScannedImports,
            $cacheSync.CompatibleImports,
            $cacheSync.CopiedArtifacts,
            $cacheSync.InvalidatedArtifacts,
            $cacheSync.ElapsedSec,
            $cacheSync.SkippedArtifacts,
            $cacheSync.CopiedBytes,
            $cacheSync.SkippedBytes,
            $cacheSync.InvalidatedBytes)
        Write-NightlyLog ("Storage after: " + (Get-AgentStorageSample | ConvertTo-Json -Compress -Depth 4))
    }
    else {
        Write-NightlyLog ("Live: path={0}" -f $runProjectPath)
    }

    . (Join-Path $tools "resolve_godot_exe.ps1")
    $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
    Write-NightlyLog ("Godot: {0}" -f $godot)
    Write-NightlyLog ("Smoke subset count: {0}" -f $SmokeSubset.Count)
    Write-NightlyLog ("Per-test timeout: {0}s" -f $PerTestTimeoutSec)

    $stage = "export"
    Set-NightlyIncompleteCheckpoint -CheckpointStage $stage
    if ($Source -ne "snapshot") {
        $exportGate = New-ReleaseExportResult -Status BLOCKED -Reason 'snapshot_required_for_release_export' `
            -ElapsedSec 0 -OutputDir $LogDir
    }
    else {
        $exportRecords = @(Invoke-ReleaseExportGate -ProjectPath $runProjectPath -GodotExe $godot `
            -OutputRoot (Join-Path $SnapshotStorageRoot 'release_exports') `
            -BudgetSec $ExportBudgetSec -TemplateRoot $ExportTemplateRoot 6>&1)
        $exportGate = $exportRecords[-1]
        foreach ($record in @($exportRecords | Select-Object -SkipLast 1)) {
            Write-NightlyLog $record.ToString()
        }
    }
    $exportDetail = Format-ReleaseExportResult -GateResult $exportGate
    Write-NightlyLog $exportDetail
    $exportOutcome = Get-NightlyExportOutcome -GateResult $exportGate
    if ($exportOutcome.ExitCode -ne 0) {
        $result = $exportOutcome.Result
        throw "Release export gate did not pass: $($exportGate.Reason)"
    }

    $stage = "symbol-integrity"
    Set-NightlyIncompleteCheckpoint -CheckpointStage $stage
    $symbolIntegrityResult = Invoke-Sub "committed symbol integrity gate (-Full)" {
        & (Join-Path $runTools "verify_committed_symbol_integrity.ps1") `
            -GodotExe $godot `
            -RepoRoot $repositoryRoot `
            -Treeish $headForSummary `
            -Full
    }
    $symbolIntegrityCode = Get-NightlyStepExitCode -StepOutput @($symbolIntegrityResult)
    if ($symbolIntegrityCode -ne 0) {
        throw "Committed symbol integrity full gate failed with exit code $symbolIntegrityCode"
    }

    $stage = "frame-cost-p1"
    Set-NightlyIncompleteCheckpoint -CheckpointStage $stage
    $p1Result = Invoke-Sub "frame cost P1 numeric counterproofs" {
        & py -3 (Join-Path $runTools "tests\test_frame_cost_p1.py")
        if ($LASTEXITCODE -ne 0) { throw "P1 numeric counterproofs failed" }
    }
    $p1Code = Get-NightlyStepExitCode -StepOutput @($p1Result)
    . (Join-Path $runTools 'nightly_frame_cost_p1.ps1')
    if ($p1Code -eq 0) {
        $p1Measurement = Invoke-NightlyFrameCostP1 -ProjectPath $runProjectPath -GodotExe $godot `
            -EvidenceRoot (Join-Path $LogDir 'frame_cost_p1')
        $p1Code = $p1Measurement.ExitCode
        Write-NightlyLog ("P1 exit={0} reason={1} evidence={2}" -f $p1Code, $p1Measurement.Reason, $p1Measurement.EvidenceRoot)
    }
    if ($p1Code -eq 2) {
        Set-NightlyIncompleteCheckpoint -CheckpointStage 'frame-cost-p1-blocked'
    }

    $stage = "load"
    Set-NightlyIncompleteCheckpoint -CheckpointStage $stage
    $loadResult = Invoke-Sub "headless load check" {
        & (Join-Path $runTools "run_headless_load_check.ps1") `
            -GodotExe $godot `
            -ProjectPath $runProjectPath
    }
    $loadCode = Get-NightlyStepExitCode -StepOutput @($loadResult)
    if ($loadCode -ne 0) {
        $code = 1
        $result = "FAIL"
    }
    else {
        $stage = "smoke"
        Set-NightlyIncompleteCheckpoint -CheckpointStage $stage
        $smokeLabel = if ($SmokeSubset.Count -gt 0) {
            "smoke subset ($($SmokeSubset.Count))"
        }
        else {
            "full smoke suite (all *_smoke.gd)"
        }
        $smokeResult = Invoke-Sub $smokeLabel {
            $smokeArgs = @{
                GodotExe = $godot
                ProjectPath = $runProjectPath
                PerTestTimeoutSec = $PerTestTimeoutSec
            }
            if ($SmokeSubset.Count -gt 0) {
                $smokeArgs.Tests = $SmokeSubset
            }
            & (Join-Path $runTools "run_smoke_tests.ps1") @smokeArgs
        }
        $smokeCode = Get-NightlyStepExitCode -StepOutput @($smokeResult)
        $code = Get-NightlyCombinedExitCode `
            -LoadOutput @($loadResult) `
            -SmokeOutput @($smokeResult)
        if ($smokeCode -eq 0 -and $code -eq 0) {
            $result = "PASS"
            $stage = "complete"
        }
        else {
            $result = "FAIL"
            $stage = "smoke"
        }
    }
    $p1Outcome = Complete-NightlyFrameCostP1 -P1Code $p1Code -RemainingCode $code
    $code = $p1Outcome.ExitCode
    $result = $p1Outcome.Result
    $stage = $p1Outcome.Stage
}
catch {
    $code = 1
    if ($result -ne "BLOCKED") { $result = "FAIL" }
    if (Test-Path -LiteralPath $logPath -PathType Leaf) {
        Write-NightlyLog ("--- nightly runner: FAIL ({0}) ---" -f $_.Exception.Message)
    }
}
finally {
    $elapsed = [int]((Get-Date) - $started).TotalSeconds
    $summary = New-NightlySmokeSummary `
        -Timestamp $started `
        -Result $result `
        -Stage $stage `
        -ExitCode $code.ToString() `
        -ElapsedSec $elapsed `
        -Source $Source `
        -Head $headForSummary `
        -LogPath $logPath `
        -Detail $exportDetail

    if (Test-Path -LiteralPath $logPath -PathType Leaf) {
        Write-NightlyLog ""
        Write-NightlyLog ("=== {0} ===" -f $summary)
    }
    Set-Content -LiteralPath $lastResultPath -Value $summary -Encoding UTF8
    if (Test-NightlyShouldWriteSuccess -Summary $summary) {
        Set-Content -LiteralPath $lastSuccessPath -Value $summary -Encoding UTF8
    }

    # Count-based prune (keep newest $KeepLast run logs).
    Get-ChildItem -LiteralPath $LogDir -Filter "nightly_smoke_*.log" -ErrorAction SilentlyContinue |
        Sort-Object LastWriteTime -Descending |
        Select-Object -Skip $KeepLast |
        Remove-Item -Force -ErrorAction SilentlyContinue
}

exit $code
