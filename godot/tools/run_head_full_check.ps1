#requires -Version 5.1
<#
.SYNOPSIS
    HEAD full check: the whole *_smoke.gd suite against a persistent HEAD mirror,
    started by condition (HEAD moved, game not being played) instead of by clock.

.DESCRIPTION
    Replaces the 03:00 nightly snapshot pipeline (user decision 2026-09-28: drop
    the night/day split). The nightly runner rebuilt a HEAD snapshot on every run
    (24,512 files, ~57 min on the exFAT USB disk) and SHA256-compared the import
    cache file by file (~30 files/min), so from 2026-09-08 to 2026-09-28 it never
    reached its test stage.

    This runner keeps ONE dedicated HEAD mirror (a linked git worktree owned by
    this script and marked by OWNER.txt beside it). Each run:
      1. moves the mirror to the current HEAD; only changed files are rewritten
      2. copies missing import artifacts from the live project's cache, only for
         .import files equal to the live ones (line endings ignored); nothing is
         hashed here -- step 3 lets Godot validate source/artifact md5s
      3. runs `--headless --import` in the mirror, which reimports only stale or
         missing assets (the mirror has its own .godot, never the editor's)
      4. runs the committed headless load check and the full smoke suite with
         the mirror's committed tools
      5. runs the committed symbol integrity gate (-Full); its failure is
         reported without hiding the smoke verdict

    Results use the nightly summary line format in LAST_RESULT.txt (LogDir),
    every finished run is appended to HEAD_CHECK_HISTORY.txt, and the failing
    smoke set is diffed against the previous verdict (NEW_RED / RECOVERED).

    -IfNeeded (the scheduled task calls it every 30 minutes) starts a run only
    when HEAD moved since the last verdict and the measurement lane is free, and
    waits while the game is being played unless the last verdict is older than
    -MaxAgeHours.

    The live checkout is never modified: no index, HEAD, file or cache write
    happens there. Only the owned mirror is checked out and cleaned of stale
    import state.

.PARAMETER IfNeeded
    Decide first and exit quietly when no run is needed.

.PARAMETER DryRun
    With -IfNeeded: log the decision only. Without it: log the cache seed plan
    for the mirror as it is now. Nothing is changed in either case.

.PARAMETER MirrorPath
    Dedicated mirror worktree. Default: <repository drive>\LingpiaHeadCheck\head.
    The script refuses to touch it unless <parent>\OWNER.txt names this
    repository, git lists it as a worktree of this repository, and it is
    outside the live checkout.

.PARAMETER LogDir
    Result folder. Default: %LOCALAPPDATA%\LingpiaNightlySmoke, the nightly
    LAST_RESULT.txt location, kept so existing readers keep working.
#>
[CmdletBinding()]
param(
    [switch]$IfNeeded,
    [switch]$DryRun,
    [string]$GodotExe = "",
    [string]$MirrorPath = "",
    [string]$LogDir = "",
    [ValidateRange(1, 3650)]
    [int]$KeepLast = 60,
    [ValidateRange(1, 720)]
    [double]$MaxAgeHours = 24,
    [ValidateRange(0.1, 48)]
    [double]$RetryAfterHours = 2,
    [ValidateRange(1, 10000)]
    [double]$MinFreeGiB = 25,
    [ValidateRange(60, 86400)]
    [int]$ImportTimeoutSec = 14400,
    [switch]$SkipSymbolIntegrity,
    [string[]]$SmokeSubset = @()
)

$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "nightly_smoke_result_policy.ps1")

$script:HeadCheckLogWriter = $null

function Open-HeadCheckLog {
    param([Parameter(Mandatory = $true)][string]$Path)
    $stream = [IO.FileStream]::new($Path, [IO.FileMode]::Append, [IO.FileAccess]::Write, [IO.FileShare]::Read)
    $writer = [IO.StreamWriter]::new($stream, [Text.UTF8Encoding]::new($false))
    $writer.AutoFlush = $true
    $script:HeadCheckLogWriter = $writer
}

function Close-HeadCheckLog {
    if ($null -ne $script:HeadCheckLogWriter) {
        $script:HeadCheckLogWriter.Dispose()
        $script:HeadCheckLogWriter = $null
    }
}

function Write-HeadCheckLog {
    param([AllowEmptyString()][string]$Message)
    if ($null -ne $script:HeadCheckLogWriter) {
        $script:HeadCheckLogWriter.WriteLine($Message)
    }
    Write-Host $Message
}

function Get-HeadCheckFullPath {
    param([Parameter(Mandatory = $true)][string]$Path)
    return [IO.Path]::GetFullPath($Path).TrimEnd('\', '/')
}

function Test-HeadCheckPathInside {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][string]$Root
    )
    $pathFull = Get-HeadCheckFullPath $Path
    $rootFull = Get-HeadCheckFullPath $Root
    return $pathFull.Equals($rootFull, [StringComparison]::OrdinalIgnoreCase) -or
        $pathFull.StartsWith($rootFull + '\', [StringComparison]::OrdinalIgnoreCase)
}

function ConvertTo-HeadCheckArgument {
    param([AllowEmptyString()][string]$Value)
    if ($Value -eq '') { return '""' }
    if ($Value -notmatch '[\s"]') { return $Value }
    return '"' + ($Value -replace '(\\*)"', '$1$1\"' -replace '(\\+)$', '$1$1') + '"'
}

function Invoke-HeadCheckGit {
    # Git through a raw process: UTF-8 decoding for non-ASCII paths and a real
    # exit code, without PowerShell 5.1 turning stderr into error records.
    param(
        [Parameter(Mandatory = $true)][string]$Root,
        [Parameter(Mandatory = $true)][string[]]$Arguments
    )
    $allArguments = @('-C', $Root) + $Arguments
    $startInfo = [Diagnostics.ProcessStartInfo]::new()
    $startInfo.FileName = 'git'
    $startInfo.Arguments = (@($allArguments | ForEach-Object { ConvertTo-HeadCheckArgument $_ }) -join ' ')
    $startInfo.UseShellExecute = $false
    $startInfo.RedirectStandardOutput = $true
    $startInfo.RedirectStandardError = $true
    $startInfo.StandardOutputEncoding = [Text.UTF8Encoding]::new($false)
    $startInfo.StandardErrorEncoding = [Text.UTF8Encoding]::new($false)
    $startInfo.CreateNoWindow = $true
    $process = [Diagnostics.Process]::Start($startInfo)
    try {
        $stderrTask = $process.StandardError.ReadToEndAsync()
        $stdout = $process.StandardOutput.ReadToEnd()
        $process.WaitForExit()
        $stderr = $stderrTask.Result
        $exitCode = $process.ExitCode
    }
    finally {
        $process.Dispose()
    }
    $lines = @(($stdout -split "`n") | ForEach-Object { $_.TrimEnd("`r") } | Where-Object { $_ -ne '' })
    $errorLines = @(($stderr -split "`n") | ForEach-Object { $_.TrimEnd("`r") } | Where-Object { $_ -ne '' })
    return [pscustomobject]@{
        StdOut = $stdout
        Lines = $lines
        ErrorLines = $errorLines
        ExitCode = $exitCode
    }
}

function Get-HeadCheckPlayingProcesses {
    # Same rule as assert_no_interactive_godot_game.ps1 (HEAD): a Godot process
    # for this project that is neither --headless nor --editor is a play session.
    # Kept local so a mid-edit copy of the shared guard cannot break the trigger.
    param([Parameter(Mandatory = $true)][string]$ProjectPath)
    $target = Get-HeadCheckFullPath $ProjectPath
    foreach ($process in @(Get-CimInstance Win32_Process -Filter "Name LIKE 'Godot%'" -ErrorAction SilentlyContinue)) {
        $commandLine = [string]$process.CommandLine
        if ([string]::IsNullOrWhiteSpace($commandLine)) { continue }
        if ($commandLine -match '(?i)(?:^|\s)--(?:headless|editor)(?:\s|$)') { continue }
        $pathMatch = [regex]::Match($commandLine, '(?i)(?:^|\s)--path(?:=|\s+)(?:"([^"]+)"|(\S+))')
        if (-not $pathMatch.Success) { continue }
        $pathValue = $pathMatch.Groups[1].Value
        if ([string]::IsNullOrWhiteSpace($pathValue)) { $pathValue = $pathMatch.Groups[2].Value }
        try { $candidate = Get-HeadCheckFullPath $pathValue } catch { continue }
        if ($candidate.Equals($target, [StringComparison]::OrdinalIgnoreCase)) { $process }
    }
}

function Get-HeadCheckLaneState {
    # Mirrors Get-MeasurementLaneFlagPath / Assert-MeasurementLaneFree (HEAD):
    # a flag younger than four hours means an exclusive measurement is running.
    $flagPath = if ($env:PINGFIGHTER_MEASUREMENT_LANE_FLAG) {
        $env:PINGFIGHTER_MEASUREMENT_LANE_FLAG
    }
    else {
        'D:\tmp\stutter_audit_0902\LANE_BUSY.flag'
    }
    if (-not (Test-Path -LiteralPath $flagPath -PathType Leaf)) {
        return [pscustomobject]@{ Busy = $false; Flag = $flagPath }
    }
    $ageHours = ((Get-Date) - (Get-Item -LiteralPath $flagPath).LastWriteTime).TotalHours
    return [pscustomobject]@{ Busy = ($ageHours -le 4); Flag = $flagPath }
}

function ConvertFrom-HeadCheckUtc {
    param([AllowEmptyString()][AllowNull()][string]$Value)
    if ([string]::IsNullOrWhiteSpace($Value)) { return $null }
    try {
        return [datetime]::Parse(
            $Value,
            [Globalization.CultureInfo]::InvariantCulture,
            [Globalization.DateTimeStyles]::RoundtripKind).ToUniversalTime()
    }
    catch {
        return $null
    }
}

function Read-HeadCheckState {
    param([Parameter(Mandatory = $true)][string]$Path)
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return $null }
    try {
        return (Get-Content -LiteralPath $Path -Raw -Encoding UTF8 | ConvertFrom-Json)
    }
    catch {
        return $null
    }
}

function Write-HeadCheckState {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][hashtable]$Values
    )
    $merged = [ordered]@{}
    $current = Read-HeadCheckState -Path $Path
    if ($null -ne $current) {
        foreach ($property in $current.PSObject.Properties) { $merged[$property.Name] = $property.Value }
    }
    foreach ($key in $Values.Keys) { $merged[$key] = $Values[$key] }
    $temporary = "$Path.tmp"
    ($merged | ConvertTo-Json) | Set-Content -LiteralPath $temporary -Encoding UTF8
    Move-Item -LiteralPath $temporary -Destination $Path -Force
}

function Get-HeadCheckDecision {
    # Pure decision used by -IfNeeded. State fields are ISO-8601 UTC strings.
    param(
        [Parameter(Mandatory = $true)][string]$CurrentHead,
        [AllowNull()]$State,
        [bool]$Playing,
        [bool]$LaneBusy,
        [Parameter(Mandatory = $true)][datetime]$NowUtc,
        [double]$MaxAgeHours = 24,
        [double]$RetryAfterHours = 2
    )
    $verdictHead = ''
    $verdictEnd = $null
    $attemptHead = ''
    $attemptStart = $null
    if ($null -ne $State) {
        $verdictHead = [string]$State.last_verdict_head
        $verdictEnd = ConvertFrom-HeadCheckUtc ([string]$State.last_verdict_end)
        $attemptHead = [string]$State.last_attempt_head
        $attemptStart = ConvertFrom-HeadCheckUtc ([string]$State.last_attempt_start)
    }
    if ($verdictHead -eq $CurrentHead) {
        return [pscustomobject]@{ Run = $false; Reason = 'head-unchanged' }
    }
    if ($attemptHead -eq $CurrentHead -and $null -ne $attemptStart -and
        ($NowUtc - $attemptStart).TotalHours -lt $RetryAfterHours) {
        return [pscustomobject]@{ Run = $false; Reason = 'retry-backoff' }
    }
    if ($LaneBusy) {
        return [pscustomobject]@{ Run = $false; Reason = 'measurement-lane-busy' }
    }
    $verdictAgeHours = [double]::PositiveInfinity
    if ($null -ne $verdictEnd) { $verdictAgeHours = ($NowUtc - $verdictEnd).TotalHours }
    if ($Playing -and $verdictAgeHours -lt $MaxAgeHours) {
        return [pscustomobject]@{ Run = $false; Reason = 'playing' }
    }
    if ($Playing) {
        return [pscustomobject]@{ Run = $true; Reason = 'stale-during-play' }
    }
    return [pscustomobject]@{ Run = $true; Reason = 'head-moved' }
}

function Enter-HeadCheckLock {
    # An exclusively opened file is released by the OS when the owner dies, so
    # a killed run never leaves a stale lock behind.
    param([Parameter(Mandatory = $true)][string]$Path)
    try {
        $stream = [IO.FileStream]::new($Path, [IO.FileMode]::OpenOrCreate, [IO.FileAccess]::ReadWrite, [IO.FileShare]::None)
    }
    catch {
        # PowerShell wraps the .NET sharing violation in MethodInvocationException.
        $inner = $_.Exception
        while ($null -ne $inner -and -not ($inner -is [IO.IOException])) { $inner = $inner.InnerException }
        if ($null -ne $inner) { return $null }
        throw
    }
    $stream.SetLength(0)
    $owner = "pid={0} start={1}`r`n" -f $PID, [datetime]::UtcNow.ToString('o')
    $bytes = [Text.Encoding]::ASCII.GetBytes($owner)
    $stream.Write($bytes, 0, $bytes.Length)
    $stream.Flush()
    return $stream
}

function Assert-HeadMirrorOwnership {
    param(
        [Parameter(Mandatory = $true)][string]$RepoRoot,
        [Parameter(Mandatory = $true)][string]$Mirror,
        [Parameter(Mandatory = $true)][string]$MarkerPath,
        [Parameter(Mandatory = $true)][string]$ExpectedMarker
    )
    if ((Test-HeadCheckPathInside -Path $Mirror -Root $RepoRoot) -or
        (Test-HeadCheckPathInside -Path $RepoRoot -Root $Mirror)) {
        throw "Refusing mirror inside the live checkout (or the reverse): $Mirror"
    }
    if (-not (Test-Path -LiteralPath $MarkerPath -PathType Leaf)) {
        throw "Mirror owner marker is missing: $MarkerPath"
    }
    $marker = (Get-Content -LiteralPath $MarkerPath -Raw).Trim()
    if ($marker -ne $ExpectedMarker) {
        throw "Mirror owner marker does not name this repository: $MarkerPath"
    }
    $list = Invoke-HeadCheckGit -Root $RepoRoot -Arguments @('worktree', 'list', '--porcelain')
    if ($list.ExitCode -ne 0) { throw "git worktree list failed with exit code $($list.ExitCode)" }
    $registered = @($list.Lines | Where-Object { $_ -like 'worktree *' } | ForEach-Object {
        Get-HeadCheckFullPath $_.Substring(9).Trim()
    })
    if (@($registered | Where-Object { $_.Equals($Mirror, [StringComparison]::OrdinalIgnoreCase) }).Count -ne 1) {
        throw "Mirror is not a registered worktree of this repository: $Mirror"
    }
    $common = Invoke-HeadCheckGit -Root $Mirror -Arguments @('rev-parse', '--git-common-dir')
    if ($common.ExitCode -ne 0 -or $common.Lines.Count -eq 0) { throw "Mirror git common dir is unavailable" }
    $commonPath = $common.Lines[0].Trim()
    if (-not [IO.Path]::IsPathRooted($commonPath)) { $commonPath = Join-Path $Mirror $commonPath }
    $expectedCommon = Join-Path $RepoRoot '.git'
    if (-not (Get-HeadCheckFullPath $commonPath).Equals((Get-HeadCheckFullPath $expectedCommon), [StringComparison]::OrdinalIgnoreCase)) {
        throw "Mirror belongs to another repository: $commonPath"
    }
}

function New-HeadMirror {
    param(
        [Parameter(Mandatory = $true)][string]$RepoRoot,
        [Parameter(Mandatory = $true)][string]$Mirror,
        [Parameter(Mandatory = $true)][string]$Head,
        [Parameter(Mandatory = $true)][string]$MarkerPath,
        [Parameter(Mandatory = $true)][string]$ExpectedMarker
    )
    if (Test-Path -LiteralPath $Mirror) {
        throw "Mirror path exists but is not an owned mirror: $Mirror"
    }
    New-Item -ItemType Directory -Force -Path (Split-Path $Mirror -Parent) | Out-Null
    Write-HeadCheckLog "Mirror: creating worktree $Mirror at $Head (first run only)"
    $add = Invoke-HeadCheckGit -Root $RepoRoot -Arguments @(
        '-c', 'core.sparseCheckout=false', 'worktree', 'add', '--detach', '--', $Mirror, $Head)
    $add.ErrorLines | Where-Object { $_ -notmatch '^(Updating files|Filtering content):' } | ForEach-Object { Write-HeadCheckLog $_ }
    if ($add.ExitCode -ne 0) { throw "git worktree add failed with exit code $($add.ExitCode)" }
    Set-Content -LiteralPath $MarkerPath -Value $ExpectedMarker -Encoding ASCII
}

function Update-HeadMirror {
    param(
        [Parameter(Mandatory = $true)][string]$Mirror,
        [Parameter(Mandatory = $true)][string]$Head
    )
    $gitDir = Invoke-HeadCheckGit -Root $Mirror -Arguments @('rev-parse', '--absolute-git-dir')
    if ($gitDir.ExitCode -ne 0 -or $gitDir.Lines.Count -eq 0) { throw "Mirror git dir is unavailable" }
    $indexLock = Join-Path $gitDir.Lines[0].Trim() 'index.lock'
    if (Test-Path -LiteralPath $indexLock -PathType Leaf) {
        # Only this runner uses the mirror and it holds the runner lock, so a
        # leftover index.lock comes from a killed run.
        Write-HeadCheckLog "WARN mirror-index-lock: removing leftover $indexLock"
        Remove-Item -LiteralPath $indexLock -Force
    }
    $checkout = Invoke-HeadCheckGit -Root $Mirror -Arguments @(
        '-c', 'core.sparseCheckout=false', 'checkout', '--detach', '--force', '--no-progress', $Head)
    $checkout.ErrorLines | Where-Object { $_ -notmatch '^\s' } | ForEach-Object { Write-HeadCheckLog $_ }
    if ($checkout.ExitCode -ne 0) { throw "Mirror checkout failed with exit code $($checkout.ExitCode)" }
    $actual = Invoke-HeadCheckGit -Root $Mirror -Arguments @('rev-parse', 'HEAD')
    if ($actual.ExitCode -ne 0 -or $actual.Lines.Count -eq 0 -or $actual.Lines[0].Trim() -ne $Head) {
        throw "Mirror HEAD does not match $Head after checkout"
    }
    $status = Invoke-HeadCheckGit -Root $Mirror -Arguments @('status', '--porcelain', '--untracked-files=no')
    if ($status.ExitCode -ne 0) { throw "Mirror status failed with exit code $($status.ExitCode)" }
    Write-HeadCheckLog ("Mirror: head={0} modified_tracked={1}" -f $Head, $status.Lines.Count)
    $status.Lines | Select-Object -First 10 | ForEach-Object { Write-HeadCheckLog "  $_" }
}

function Get-HeadCheckImportText {
    param([Parameter(Mandatory = $true)][string]$Path)
    return [IO.File]::ReadAllText($Path, [Text.Encoding]::UTF8).Replace("`r`n", "`n")
}

function Sync-HeadMirrorImportCache {
    # Seeds only what the mirror lacks and only from byte-equal .import files.
    # Godot's own md5 check in the import pass catches a differing source file.
    param(
        [Parameter(Mandatory = $true)][string]$Mirror,
        [Parameter(Mandatory = $true)][string]$RepoRoot,
        [Parameter(Mandatory = $true)][double]$MinFreeGiB,
        [switch]$PlanOnly,
        # Verification fixtures pass the tracked .import list instead of git.
        [string[]]$ImportPaths = $null
    )
    $stopwatch = [Diagnostics.Stopwatch]::StartNew()
    $mirrorImported = Join-Path $Mirror 'godot\.godot\imported'
    $liveImported = Join-Path $RepoRoot 'godot\.godot\imported'
    if ($null -eq $ImportPaths) {
        $listing = Invoke-HeadCheckGit -Root $Mirror -Arguments @('ls-files', '-z', '--', 'godot/*.import')
        if ($listing.ExitCode -ne 0) { throw "Mirror ls-files failed with exit code $($listing.ExitCode)" }
        $ImportPaths = @($listing.StdOut.Split([char]0) | Where-Object { $_ -ne '' })
    }
    $copies = [Collections.Generic.List[object]]::new()
    $plannedTargets = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $present = 0
    $seedable = 0
    $liveDiffers = 0
    $liveMissing = 0
    foreach ($relative in $importPaths) {
        $mirrorImport = Join-Path $Mirror ($relative.Replace('/', '\'))
        if (-not [IO.File]::Exists($mirrorImport)) { continue }
        $mirrorText = Get-HeadCheckImportText -Path $mirrorImport
        $artifacts = @([regex]::Matches($mirrorText, 'res://\.godot/imported/([^"\r\n]+)') |
            ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique)
        if ($artifacts.Count -eq 0) { continue }
        $missing = @($artifacts | Where-Object { -not [IO.File]::Exists((Join-Path $mirrorImported $_)) })
        if ($missing.Count -eq 0) {
            $present += 1
            continue
        }
        $liveImport = Join-Path $RepoRoot ($relative.Replace('/', '\'))
        if (-not [IO.File]::Exists($liveImport)) {
            $liveMissing += 1
            continue
        }
        if ((Get-HeadCheckImportText -Path $liveImport) -ne $mirrorText) {
            $liveDiffers += 1
            continue
        }
        $sources = @($artifacts | ForEach-Object { Join-Path $liveImported $_ })
        if (@($sources | Where-Object { -not [IO.File]::Exists($_) }).Count -gt 0) {
            $liveMissing += 1
            continue
        }
        $seedable += 1
        $names = [Collections.Generic.List[string]]::new()
        foreach ($artifact in $artifacts) {
            $names.Add($artifact)
            $baseMatch = [regex]::Match($artifact, '^(.*-[0-9a-f]{32})\.')
            if ($baseMatch.Success) { $names.Add($baseMatch.Groups[1].Value + '.md5') }
        }
        foreach ($name in $names) {
            $source = Join-Path $liveImported $name
            $target = Join-Path $mirrorImported $name
            if (-not [IO.File]::Exists($source) -or -not $plannedTargets.Add($target)) { continue }
            $copies.Add([pscustomobject]@{ Source = $source; Target = $target; Length = ([IO.FileInfo]$source).Length })
        }
    }
    [long]$plannedBytes = 0
    foreach ($copy in $copies) { $plannedBytes += $copy.Length }
    $driveRoot = [IO.Path]::GetPathRoot($Mirror)
    $freeBytes = [IO.DriveInfo]::new($driveRoot).AvailableFreeSpace
    Write-HeadCheckLog ("Cache plan: imports={0} present={1} seedable={2} live_differs={3} live_missing={4} copy_files={5} copy_gib={6:N2} free_gib={7:N1}" -f `
        $importPaths.Count, $present, $seedable, $liveDiffers, $liveMissing, $copies.Count, ($plannedBytes / 1GB), ($freeBytes / 1GB))
    if ($PlanOnly) {
        return [pscustomobject]@{ Imports = $importPaths.Count; CopiedFiles = 0; CopiedBytes = 0; NeedsImport = ($liveDiffers + $liveMissing) }
    }
    if ($plannedBytes -gt 0 -and ($freeBytes - $plannedBytes) -lt ($MinFreeGiB * 1GB)) {
        throw ("Cache seed would leave less than {0} GiB free on {1}" -f $MinFreeGiB, $driveRoot)
    }
    New-Item -ItemType Directory -Force -Path $mirrorImported | Out-Null
    [long]$copiedBytes = 0
    $copied = 0
    foreach ($copy in $copies) {
        $staged = Join-Path $mirrorImported (".seed-{0}.partial" -f [guid]::NewGuid().ToString('N'))
        try {
            [IO.File]::Copy($copy.Source, $staged, $true)
            if ([IO.File]::Exists($copy.Target)) { [IO.File]::Delete($copy.Target) }
            [IO.File]::Move($staged, $copy.Target)
        }
        finally {
            if ([IO.File]::Exists($staged)) { [IO.File]::Delete($staged) }
        }
        $copied += 1
        $copiedBytes += $copy.Length
        if (($copied % 250) -eq 0) {
            Write-HeadCheckLog ("Cache seed progress: {0}/{1} files {2:N2} GiB" -f $copied, $copies.Count, ($copiedBytes / 1GB))
        }
    }
    $stopwatch.Stop()
    Write-HeadCheckLog ("Cache seed: copied_files={0} copied_gib={1:N2} needs_import={2} elapsed={3}s" -f `
        $copied, ($copiedBytes / 1GB), ($liveDiffers + $liveMissing), [int]$stopwatch.Elapsed.TotalSeconds)
    return [pscustomobject]@{ Imports = $importPaths.Count; CopiedFiles = $copied; CopiedBytes = $copiedBytes; NeedsImport = ($liveDiffers + $liveMissing) }
}

function Stop-HeadCheckProcessTree {
    param([Parameter(Mandatory = $true)][int]$ProcessId)
    $taskKill = Join-Path $env:SystemRoot 'System32\taskkill.exe'
    & $taskKill /PID $ProcessId /T /F *> $null
}

function Invoke-HeadMirrorImport {
    param(
        [Parameter(Mandatory = $true)][string]$Godot,
        [Parameter(Mandatory = $true)][string]$ProjectPath,
        [Parameter(Mandatory = $true)][int]$TimeoutSec,
        [Parameter(Mandatory = $true)][string]$OutputPrefix
    )
    $stdoutPath = "$OutputPrefix.import.stdout.log"
    $stderrPath = "$OutputPrefix.import.stderr.log"
    $godotLogPath = "$OutputPrefix.import.godot.log"
    $arguments = @(
        '--headless',
        '--path', (ConvertTo-HeadCheckArgument $ProjectPath),
        '--import',
        '--log-file', (ConvertTo-HeadCheckArgument $godotLogPath))
    $lane = Get-HeadCheckLaneState
    if ($lane.Busy) { throw "Measurement lane is busy ($($lane.Flag)); import pass not started" }
    $stopwatch = [Diagnostics.Stopwatch]::StartNew()
    $process = Start-Process -FilePath $Godot -ArgumentList $arguments -NoNewWindow -PassThru `
        -RedirectStandardOutput $stdoutPath -RedirectStandardError $stderrPath
    $null = $process.Handle
    $timedOut = -not $process.WaitForExit($TimeoutSec * 1000)
    if ($timedOut) { Stop-HeadCheckProcessTree -ProcessId $process.Id }
    $process.WaitForExit()
    $exitCode = if ($timedOut) { -1 } else { $process.ExitCode }
    $stopwatch.Stop()
    $lines = @()
    foreach ($path in @($stdoutPath, $stderrPath)) {
        if (Test-Path -LiteralPath $path -PathType Leaf) { $lines += @(Get-Content -LiteralPath $path -Encoding UTF8) }
    }
    $errorLines = @($lines | Where-Object { $_ -match '^\s*(ERROR|SCRIPT ERROR|USER ERROR)' })
    Write-HeadCheckLog ("Import pass: exit={0} timed_out={1} lines={2} error_lines={3} elapsed={4}s" -f `
        $exitCode, $timedOut, $lines.Count, $errorLines.Count, [int]$stopwatch.Elapsed.TotalSeconds)
    $errorLines | Select-Object -First 40 | ForEach-Object { Write-HeadCheckLog "  $_" }
    return [pscustomobject]@{ ExitCode = $exitCode; TimedOut = $timedOut; ErrorCount = $errorLines.Count }
}

function Invoke-HeadCheckStep {
    # Same judgment as the nightly Invoke-Sub: a non-native PowerShell error
    # record, a thrown error or a non-zero native exit fails the step.
    param(
        [Parameter(Mandatory = $true)][string]$Name,
        [Parameter(Mandatory = $true)][scriptblock]$Body
    )
    Write-HeadCheckLog ""
    Write-HeadCheckLog ("--- {0} ---" -f $Name)
    $lines = [Collections.Generic.List[string]]::new()
    $previousPreference = $ErrorActionPreference
    $previousNativeExitVariable = Get-Variable -Name LASTEXITCODE -Scope Global -ErrorAction Ignore
    $previousNativeExitCode = if ($null -ne $previousNativeExitVariable) { $previousNativeExitVariable.Value } else { $null }
    $hadPowerShellError = $false
    $exitCode = 1
    $ErrorActionPreference = "Continue"
    $global:LASTEXITCODE = 0
    try {
        & $Body *>&1 | ForEach-Object {
            if ($_ -is [Management.Automation.ErrorRecord] -and
                $_.FullyQualifiedErrorId -notin @('NativeCommandError', 'NativeCommandErrorMessage')) {
                $hadPowerShellError = $true
            }
            $text = $_.ToString()
            $lines.Add($text)
            Write-HeadCheckLog $text
        }
        if ($hadPowerShellError -or $global:LASTEXITCODE -ne 0) {
            Write-HeadCheckLog ("--- {0}: FAIL (powershell_error={1} native_exit={2}) ---" -f $Name, $hadPowerShellError, $global:LASTEXITCODE)
        }
        else {
            Write-HeadCheckLog ("--- {0}: PASS ---" -f $Name)
            $exitCode = 0
        }
    }
    catch {
        $lines.Add($_.Exception.Message)
        Write-HeadCheckLog ("--- {0}: FAIL ({1}) ---" -f $Name, $_.Exception.Message)
    }
    finally {
        if ($null -ne $previousNativeExitVariable) { $global:LASTEXITCODE = $previousNativeExitCode }
        else { Remove-Variable -Name LASTEXITCODE -Scope Global -ErrorAction Ignore }
        $ErrorActionPreference = $previousPreference
    }
    return [pscustomobject]@{ ExitCode = $exitCode; Lines = $lines.ToArray() }
}

function Get-HeadCheckSmokeResult {
    param([AllowEmptyCollection()][string[]]$Lines)
    $result = [ordered]@{ HasSummary = $false; Pass = 0; Fail = 0; Total = 0; Failed = @(); LaneBlocked = 0 }
    foreach ($line in $Lines) {
        $summary = [regex]::Match($line, 'Smoke summary: PASS=(\d+) FAIL=(\d+) TOTAL=(\d+)')
        if ($summary.Success) {
            $result.HasSummary = $true
            $result.Pass = [int]$summary.Groups[1].Value
            $result.Fail = [int]$summary.Groups[2].Value
            $result.Total = [int]$summary.Groups[3].Value
        }
    }
    $result.Failed = @($Lines | ForEach-Object {
        $failed = [regex]::Match($_, '^FAILED: (res://\S+)')
        if ($failed.Success) { $failed.Groups[1].Value }
    } | Sort-Object -Unique)
    $result.LaneBlocked = @($Lines | Where-Object { $_ -match 'measurement lane is busy' }).Count
    return [pscustomobject]$result
}

function Compare-HeadCheckRedSet {
    param(
        [AllowEmptyCollection()][string[]]$Previous,
        [AllowEmptyCollection()][string[]]$Current,
        [AllowEmptyCollection()][string[]]$Existing
    )
    $previousSet = [Collections.Generic.HashSet[string]]::new([string[]]@($Previous), [StringComparer]::Ordinal)
    $currentSet = [Collections.Generic.HashSet[string]]::new([string[]]@($Current), [StringComparer]::Ordinal)
    $existingSet = [Collections.Generic.HashSet[string]]::new([string[]]@($Existing), [StringComparer]::Ordinal)
    $newRed = @($Current | Where-Object { -not $previousSet.Contains($_) } | Sort-Object)
    $recovered = @($Previous | Where-Object { -not $currentSet.Contains($_) -and $existingSet.Contains($_) } | Sort-Object)
    return [pscustomobject]@{ NewRed = $newRed; Recovered = $recovered }
}

function Read-HeadCheckRedBaseline {
    param([Parameter(Mandatory = $true)][string]$Path)
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return $null }
    $lines = @(Get-Content -LiteralPath $Path -Encoding UTF8)
    return [pscustomobject]@{
        Header = @($lines | Where-Object { $_ -like '#*' } | Select-Object -First 1)
        Failed = @($lines | Where-Object { $_ -like 'res://*' })
    }
}

function Add-HeadCheckTriggerLine {
    param([Parameter(Mandatory = $true)][string]$Path, [Parameter(Mandatory = $true)][string]$Line)
    Add-Content -LiteralPath $Path -Value ("{0} {1}" -f (Get-Date).ToString('yyyy-MM-ddTHH:mm:ss'), $Line) -Encoding UTF8
    $all = @(Get-Content -LiteralPath $Path -Encoding UTF8)
    if ($all.Count -gt 2500) {
        $all | Select-Object -Last 2000 | Set-Content -LiteralPath $Path -Encoding UTF8
    }
}

# Library mode: verification scripts dot-source this file for the functions.
if ($MyInvocation.InvocationName -eq '.') { return }

function Invoke-HeadCheckMain {
    $repo = Invoke-HeadCheckGit -Root $PSScriptRoot -Arguments @('rev-parse', '--show-toplevel')
    if ($repo.ExitCode -ne 0 -or $repo.Lines.Count -eq 0) { throw "Unable to resolve the repository root" }
    $repoRoot = Get-HeadCheckFullPath $repo.Lines[0].Trim()
    if ([string]::IsNullOrWhiteSpace($MirrorPath)) {
        $MirrorPath = Join-Path ([IO.Path]::GetPathRoot($repoRoot)) 'LingpiaHeadCheck\head'
    }
    $mirror = Get-HeadCheckFullPath $MirrorPath
    # Also stops the mirror's own committed copy of this script from running.
    if ((Test-HeadCheckPathInside -Path $mirror -Root $repoRoot) -or (Test-HeadCheckPathInside -Path $repoRoot -Root $mirror)) {
        throw "The mirror and the live checkout must not contain each other (repo=$repoRoot mirror=$mirror)"
    }
    $markerPath = Join-Path (Split-Path $mirror -Parent) 'OWNER.txt'
    $expectedMarker = "lingpia-head-check mirror of $repoRoot"
    $liveProject = Join-Path $repoRoot 'godot'
    $mirrorProject = Join-Path $mirror 'godot'
    if ([string]::IsNullOrWhiteSpace($LogDir)) { $LogDir = Join-Path $env:LOCALAPPDATA 'LingpiaNightlySmoke' }
    New-Item -ItemType Directory -Force -Path $LogDir | Out-Null
    $statePath = Join-Path $LogDir 'head_check_state.json'
    $lockPath = Join-Path $LogDir 'head_check.lock'
    $triggerLogPath = Join-Path $LogDir 'head_check_trigger.log'
    $historyPath = Join-Path $LogDir 'HEAD_CHECK_HISTORY.txt'
    $redBaselinePath = Join-Path $LogDir 'HEAD_CHECK_LAST_FAILED.txt'
    $lastResultPath = Join-Path $LogDir 'LAST_RESULT.txt'
    $lastAbortedPath = Join-Path $LogDir 'LAST_ABORTED.txt'
    $lastSuccessPath = Join-Path $LogDir 'LAST_SUCCESS.txt'

    $lock = Enter-HeadCheckLock -Path $lockPath
    if ($null -eq $lock) {
        if ($IfNeeded) {
            Add-HeadCheckTriggerLine -Path $triggerLogPath -Line 'decision=skip reason=running'
            return 0
        }
        throw "Another HEAD check holds $lockPath"
    }
    try {
        $headResult = Invoke-HeadCheckGit -Root $repoRoot -Arguments @('rev-parse', 'HEAD')
        if ($headResult.ExitCode -ne 0 -or $headResult.Lines.Count -eq 0) { throw "Unable to resolve HEAD" }
        $checkHead = $headResult.Lines[0].Trim()
        $state = Read-HeadCheckState -Path $statePath

        if ($IfNeeded) {
            $playing = @(Get-HeadCheckPlayingProcesses -ProjectPath $liveProject)
            $lane = Get-HeadCheckLaneState
            $decision = Get-HeadCheckDecision -CurrentHead $checkHead -State $state -Playing ($playing.Count -gt 0) `
                -LaneBusy $lane.Busy -NowUtc ([datetime]::UtcNow) -MaxAgeHours $MaxAgeHours -RetryAfterHours $RetryAfterHours
            $verb = if ($decision.Run -and -not $DryRun) { 'run' } elseif ($decision.Run) { 'would-run' } else { 'skip' }
            Add-HeadCheckTriggerLine -Path $triggerLogPath -Line ("decision={0} reason={1} head={2} playing={3} lane_busy={4}" -f `
                $verb, $decision.Reason, $checkHead.Substring(0, 12), $playing.Count, $lane.Busy)
            if (-not $decision.Run -or $DryRun) { return 0 }
        }
        elseif ($DryRun) {
            Assert-HeadMirrorOwnership -RepoRoot $repoRoot -Mirror $mirror -MarkerPath $markerPath -ExpectedMarker $expectedMarker
            $null = Sync-HeadMirrorImportCache -Mirror $mirror -RepoRoot $repoRoot -MinFreeGiB $MinFreeGiB -PlanOnly
            return 0
        }
        $runOutput = @(Invoke-HeadCheckRun -RepoRoot $repoRoot -Mirror $mirror -MirrorProject $mirrorProject `
            -MarkerPath $markerPath -ExpectedMarker $expectedMarker -CheckHead $checkHead -LogDirectory $LogDir `
            -StatePath $statePath -HistoryPath $historyPath -RedBaselinePath $redBaselinePath `
            -LastResultPath $lastResultPath -LastAbortedPath $lastAbortedPath -LastSuccessPath $lastSuccessPath)
        return [int]$runOutput[-1]
    }
    finally {
        $lock.Dispose()
    }
}

function Invoke-HeadCheckRun {
    param(
        [string]$RepoRoot, [string]$Mirror, [string]$MirrorProject, [string]$MarkerPath, [string]$ExpectedMarker,
        [string]$CheckHead, [string]$LogDirectory, [string]$StatePath, [string]$HistoryPath, [string]$RedBaselinePath,
        [string]$LastResultPath, [string]$LastAbortedPath, [string]$LastSuccessPath
    )
    $started = Get-Date
    $stamp = $started.ToString('yyyyMMdd_HHmmss')
    $logPath = Join-Path $LogDirectory ("head_check_{0}.log" -f $stamp)
    $outputPrefix = Join-Path $LogDirectory ("head_check_{0}" -f $stamp)
    $isSubset = $SmokeSubset.Count -gt 0

    if (Test-Path -LiteralPath $LastResultPath -PathType Leaf) {
        $aborted = ConvertTo-NightlyAbortedSummary -Summary ((Get-Content -LiteralPath $LastResultPath -Raw).Trim())
        if ($null -ne $aborted) { Set-Content -LiteralPath $LastAbortedPath -Value $aborted -Encoding UTF8 }
    }
    Write-HeadCheckState -Path $StatePath -Values @{
        last_attempt_head = $CheckHead
        last_attempt_start = [datetime]::UtcNow.ToString('o')
        last_attempt_end = ''
        last_attempt_result = 'running'
    }

    $stage = 'start'
    $result = 'FAIL'
    $code = 1
    $verdictRecorded = $false
    $facts = [ordered]@{
        SMOKE_PASS = 'na'; SMOKE_FAIL = 'na'; SMOKE_TOTAL = 'na'; NEW_RED = 'na'; RECOVERED = 'na'
        LOAD = 'na'; INVENTORY = 'na'; SYMBOL = 'na'; IMPORT = 'na'; SEEDED = 'na'
    }
    # Entry loading budget verdict (docs/entry_loading_budget.md); report-only.
    $facts.ENTRY_LOADING = 'na'
    $checkpoint = {
        param([string]$CheckpointStage, [string]$CheckpointResult)
        $elapsedNow = [int]((Get-Date) - $started).TotalSeconds
        $line = New-NightlySmokeSummary -Timestamp $started -Result $CheckpointResult -Stage $CheckpointStage `
            -ExitCode 'pending' -ElapsedSec $elapsedNow -Source 'snapshot' -Head $CheckHead -LogPath $logPath
        $line += ' | CHECK=head-full ' + (($facts.Keys | ForEach-Object { '{0}={1}' -f $_, $facts[$_] }) -join ' ')
        Set-Content -LiteralPath $LastResultPath -Value $line -Encoding UTF8
    }

    $originalPriority = [Diagnostics.Process]::GetCurrentProcess().PriorityClass
    $originalAppData = $env:APPDATA
    Open-HeadCheckLog -Path $logPath
    try {
        try { [Diagnostics.Process]::GetCurrentProcess().PriorityClass = 'BelowNormal' } catch {}
        Write-HeadCheckLog "=== HEAD full check: $stamp ==="
        Write-HeadCheckLog ("Started: {0}" -f $started.ToString('o'))
        Write-HeadCheckLog ("Repository: {0} head={1}" -f $RepoRoot, $CheckHead)
        Write-HeadCheckLog ("Mirror: {0}" -f $Mirror)
        Write-HeadCheckLog ("Priority: {0}" -f [Diagnostics.Process]::GetCurrentProcess().PriorityClass)
        $driveRoot = [IO.Path]::GetPathRoot($Mirror)
        Write-HeadCheckLog ("Storage: {0} free_gib={1:N1}" -f $driveRoot, ([IO.DriveInfo]::new($driveRoot).AvailableFreeSpace / 1GB))

        . (Join-Path $PSScriptRoot 'resolve_godot_exe.ps1')
        if ([string]::IsNullOrWhiteSpace($GodotExe)) { $GodotExe = $env:GODOT_CONSOLE_EXE }
        if ([string]::IsNullOrWhiteSpace($GodotExe)) { $GodotExe = $env:GODOT_EXE }
        $godot = Resolve-GodotConsolePath -GodotExe $GodotExe
        Write-HeadCheckLog ("Godot: {0}" -f $godot)

        $stage = 'mirror'
        & $checkpoint $stage 'INCOMPLETE'
        if (Test-Path -LiteralPath $Mirror) {
            Assert-HeadMirrorOwnership -RepoRoot $RepoRoot -Mirror $Mirror -MarkerPath $MarkerPath -ExpectedMarker $ExpectedMarker
            Update-HeadMirror -Mirror $Mirror -Head $CheckHead
        }
        else {
            New-HeadMirror -RepoRoot $RepoRoot -Mirror $Mirror -Head $CheckHead -MarkerPath $MarkerPath -ExpectedMarker $ExpectedMarker
            Assert-HeadMirrorOwnership -RepoRoot $RepoRoot -Mirror $Mirror -MarkerPath $MarkerPath -ExpectedMarker $ExpectedMarker
        }
        $mirrorTools = Join-Path $MirrorProject 'tools'

        $stage = 'inventory'
        & $checkpoint $stage 'INCOMPLETE'
        $inventory = Invoke-HeadCheckStep -Name 'committed focused smoke inventory' -Body {
            & (Join-Path $mirrorTools 'verify_focused_smoke_inventory.ps1') -RepoRoot $Mirror -Treeish $CheckHead
        }
        $facts.INVENTORY = if ($inventory.ExitCode -eq 0) { 'PASS' } else { 'FAIL' }

        $stage = 'cache-seed'
        & $checkpoint $stage 'INCOMPLETE'
        $seed = Sync-HeadMirrorImportCache -Mirror $Mirror -RepoRoot $RepoRoot -MinFreeGiB $MinFreeGiB
        $facts.SEEDED = $seed.CopiedFiles

        # Godot resolves user:// from APPDATA. The committed smoke child does not
        # isolate it, so give every run a fresh private folder (CI-like empty
        # user data) and never touch the player's saves or editor settings.
        $isolatedAppData = Join-Path (Split-Path $Mirror -Parent) 'appdata'
        if (Test-Path -LiteralPath $isolatedAppData) {
            $isolatedItem = Get-Item -LiteralPath $isolatedAppData -Force
            if (($isolatedItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
                throw "Isolated APPDATA is a reparse point: $isolatedAppData"
            }
            Remove-Item -LiteralPath $isolatedAppData -Recurse -Force
        }
        New-Item -ItemType Directory -Force -Path $isolatedAppData | Out-Null
        $env:APPDATA = $isolatedAppData
        Write-HeadCheckLog ("User data: APPDATA={0} (fresh per run)" -f $isolatedAppData)

        $stage = 'import'
        & $checkpoint $stage 'INCOMPLETE'
        $import = Invoke-HeadMirrorImport -Godot $godot -ProjectPath $MirrorProject -TimeoutSec $ImportTimeoutSec -OutputPrefix $outputPrefix
        $facts.IMPORT = if ($import.ExitCode -eq 0 -and -not $import.TimedOut) { 'PASS' } else { 'FAIL' }

        $stage = 'load'
        & $checkpoint $stage 'INCOMPLETE'
        $load = Invoke-HeadCheckStep -Name 'headless load check' -Body {
            & (Join-Path $mirrorTools 'run_headless_load_check.ps1') -GodotExe $godot -ProjectPath $MirrorProject
        }
        $facts.LOAD = if ($load.ExitCode -eq 0) { 'PASS' } else { 'FAIL' }

        # Entry loading budget: confirm -> boot warmup, headless, 3 legs, before
        # the smoke suite loads the machine. Report-only: a RED budget surfaces
        # as ENTRY_LOADING= and in ENTRY_LOADING_HISTORY.jsonl without changing
        # the smoke verdict. Older mirrors without the runner report SKIP.
        $stage = 'entry-loading'
        & $checkpoint $stage 'INCOMPLETE'
        $entryRunner = Join-Path $mirrorTools 'run_entry_loading_budget.ps1'
        if (Test-Path -LiteralPath $entryRunner -PathType Leaf) {
            $entry = Invoke-HeadCheckStep -Name 'entry loading budget (headless, 3 legs)' -Body {
                & $entryRunner -GodotExe $godot -ProjectPath $MirrorProject -Source 'head-lane' -Head $CheckHead `
                    -OutputRoot (Join-Path (Join-Path $LogDirectory 'entry_loading_runs') $stamp) `
                    -HistoryPath (Join-Path $LogDirectory 'ENTRY_LOADING_HISTORY.jsonl')
            }
            $entryMatch = [regex]::Match(($entry.Lines -join "`n"), '(?m)^ENTRY_LOADING_BUDGET verdict=(\S+)')
            $facts.ENTRY_LOADING = if ($entryMatch.Success) { $entryMatch.Groups[1].Value } else { 'INCOMPLETE' }
        }
        else {
            $facts.ENTRY_LOADING = 'SKIP'
        }

        $stage = 'smoke'
        & $checkpoint $stage 'INCOMPLETE'
        $smokeLabel = if ($isSubset) { "smoke subset ($($SmokeSubset.Count))" } else { 'full smoke suite (all *_smoke.gd)' }
        $smoke = Invoke-HeadCheckStep -Name $smokeLabel -Body {
            if ($isSubset) {
                & (Join-Path $mirrorTools 'run_smoke_tests.ps1') -GodotExe $godot -ProjectPath $MirrorProject -Tests $SmokeSubset
            }
            else {
                & (Join-Path $mirrorTools 'run_smoke_tests.ps1') -GodotExe $godot -ProjectPath $MirrorProject
            }
        }
        $smokeFacts = Get-HeadCheckSmokeResult -Lines $smoke.Lines
        if ($smokeFacts.HasSummary) {
            $facts.SMOKE_PASS = $smokeFacts.Pass
            $facts.SMOKE_FAIL = $smokeFacts.Fail
            $facts.SMOKE_TOTAL = $smokeFacts.Total
            $existing = @(Get-ChildItem -LiteralPath (Join-Path $MirrorProject 'tests') -Filter '*_smoke.gd' |
                ForEach-Object { "res://tests/$($_.Name)" })
            $baseline = Read-HeadCheckRedBaseline -Path $RedBaselinePath
            $redPath = "$outputPrefix.red.txt"
            $redLines = [Collections.Generic.List[string]]::new()
            $redLines.Add("# head=$CheckHead stamp=$stamp pass=$($smokeFacts.Pass) fail=$($smokeFacts.Fail) total=$($smokeFacts.Total)")
            if ($null -ne $baseline -and -not $isSubset) {
                $diff = Compare-HeadCheckRedSet -Previous $baseline.Failed -Current $smokeFacts.Failed -Existing $existing
                $facts.NEW_RED = $diff.NewRed.Count
                $facts.RECOVERED = $diff.Recovered.Count
                $redLines.Add("# compared with: $($baseline.Header)")
                $diff.NewRed | ForEach-Object { $redLines.Add("NEW $_") }
                $diff.Recovered | ForEach-Object { $redLines.Add("RECOVERED $_") }
                Write-HeadCheckLog ("RED diff vs previous verdict: new={0} recovered={1}" -f $diff.NewRed.Count, $diff.Recovered.Count)
                $diff.NewRed | ForEach-Object { Write-HeadCheckLog "  NEW $_" }
                $diff.Recovered | ForEach-Object { Write-HeadCheckLog "  RECOVERED $_" }
            }
            $smokeFacts.Failed | ForEach-Object { $redLines.Add("RED $_") }
            Set-Content -LiteralPath $redPath -Value $redLines -Encoding UTF8
            if (-not $isSubset -and $smokeFacts.LaneBlocked -eq 0) {
                $baselineLines = @("# head=$CheckHead stamp=$stamp total=$($smokeFacts.Total)") + @($smokeFacts.Failed)
                Set-Content -LiteralPath $RedBaselinePath -Value $baselineLines -Encoding UTF8
                Write-HeadCheckState -Path $StatePath -Values @{
                    last_verdict_head = $CheckHead
                    last_verdict_end = [datetime]::UtcNow.ToString('o')
                    last_verdict_result = $(if ($smoke.ExitCode -eq 0 -and $load.ExitCode -eq 0) { 'PASS' } else { 'FAIL' })
                    last_verdict_log = $logPath
                }
                $verdictRecorded = $true
            }
        }
        & $checkpoint 'symbol-integrity' 'INCOMPLETE'

        $symbolCode = 0
        if ($SkipSymbolIntegrity -or $isSubset) {
            $facts.SYMBOL = 'SKIP'
        }
        else {
            $stage = 'symbol-integrity'
            $symbol = Invoke-HeadCheckStep -Name 'committed symbol integrity gate (-Full)' -Body {
                & (Join-Path $mirrorTools 'verify_committed_symbol_integrity.ps1') -GodotExe $godot -RepoRoot $Mirror -Treeish $CheckHead -Full
            }
            $symbolCode = $symbol.ExitCode
            $facts.SYMBOL = if ($symbolCode -eq 0) { 'PASS' } else { 'FAIL' }
        }

        if ($smokeFacts.LaneBlocked -gt 0) {
            $result = 'BLOCKED'; $stage = 'smoke'
        }
        elseif (-not $smokeFacts.HasSummary -or $smoke.ExitCode -ne 0) {
            $result = 'FAIL'; $stage = 'smoke'
        }
        elseif ($load.ExitCode -ne 0) {
            $result = 'FAIL'; $stage = 'load'
        }
        elseif ($facts.IMPORT -ne 'PASS') {
            $result = 'FAIL'; $stage = 'import'
        }
        elseif ($inventory.ExitCode -ne 0) {
            $result = 'FAIL'; $stage = 'inventory'
        }
        elseif ($symbolCode -ne 0) {
            $result = 'FAIL'; $stage = 'symbol-integrity'
        }
        else {
            $result = 'PASS'; $stage = 'complete'
        }
        $code = if ($result -eq 'PASS') { 0 } else { 1 }
    }
    catch {
        $code = 1
        $result = 'FAIL'
        Write-HeadCheckLog ("--- HEAD full check: FAIL at {0} ({1}) ---" -f $stage, $_.Exception.Message)
    }
    finally {
        $elapsed = [int]((Get-Date) - $started).TotalSeconds
        $summary = New-NightlySmokeSummary -Timestamp $started -Result $result -Stage $stage -ExitCode $code.ToString() `
            -ElapsedSec $elapsed -Source 'snapshot' -Head $CheckHead -LogPath $logPath
        $summary += ' | CHECK=head-full ' + (($facts.Keys | ForEach-Object { '{0}={1}' -f $_, $facts[$_] }) -join ' ')
        Write-HeadCheckLog ""
        Write-HeadCheckLog ("=== {0} ===" -f $summary)
        Set-Content -LiteralPath $LastResultPath -Value $summary -Encoding UTF8
        Add-Content -LiteralPath $HistoryPath -Value $summary -Encoding UTF8
        if (Test-NightlyShouldWriteSuccess -Summary $summary) {
            Set-Content -LiteralPath $LastSuccessPath -Value $summary -Encoding UTF8
        }
        Write-HeadCheckState -Path $StatePath -Values @{
            last_attempt_end = [datetime]::UtcNow.ToString('o')
            last_attempt_result = $(if ($verdictRecorded) { $result } else { "no-verdict:$result" })
        }
        Close-HeadCheckLog
        $env:APPDATA = $originalAppData
        try { [Diagnostics.Process]::GetCurrentProcess().PriorityClass = $originalPriority } catch {}
        Get-ChildItem -LiteralPath $LogDirectory -Filter 'head_check_*.log' -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -match '^head_check_\d{8}_\d{6}\.log$' } |
            Sort-Object Name -Descending |
            Select-Object -Skip $KeepLast |
            ForEach-Object {
                $oldStamp = $_.BaseName.Substring('head_check_'.Length)
                Get-ChildItem -LiteralPath $LogDirectory -Filter ("head_check_{0}*" -f $oldStamp) -ErrorAction SilentlyContinue |
                    Remove-Item -Force -ErrorAction SilentlyContinue
            }
    }
    return $code
}

$exitCode = [int](@(Invoke-HeadCheckMain)[-1])
exit $exitCode
