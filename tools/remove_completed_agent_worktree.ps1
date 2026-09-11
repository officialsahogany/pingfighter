param(
    [string]$RepositoryRoot = '',
    [Parameter(Mandatory = $true)][string]$WorktreePath,
    [Parameter(Mandatory = $true)][string]$ExpectedHead,
    [Parameter(Mandatory = $true)][string]$CompletionEvidence,
    [Parameter(Mandatory = $true)][string]$ArchiveRoot,
    [ValidateRange(0, 100000)][int]$MinimumAgeMinutes = 60,
    [switch]$Apply
)
$ErrorActionPreference = 'Stop'
if ([string]::IsNullOrWhiteSpace($RepositoryRoot)) { $RepositoryRoot = Split-Path $PSScriptRoot -Parent }
$target = [IO.Path]::GetFullPath($WorktreePath).TrimEnd('\', '/')
$repo = [IO.Path]::GetFullPath($RepositoryRoot).TrimEnd('\', '/')
$archive = [IO.Path]::GetFullPath($ArchiveRoot).TrimEnd('\', '/')
if ($target -eq $repo -or $repo.StartsWith($target + '\', [StringComparison]::OrdinalIgnoreCase) -or
    $archive -eq $target -or $archive.StartsWith($target + '\', [StringComparison]::OrdinalIgnoreCase)) { throw 'Unsafe worktree/archive boundary' }
if (-not (Test-Path -LiteralPath $CompletionEvidence -PathType Leaf)) { throw 'Completion evidence must exist' }
function Assert-WorktreePhysicalPath([string]$Path) {
    $current = [IO.Path]::GetFullPath($Path)
    while ($current) {
        try {
            if (([IO.File]::GetAttributes($current) -band [IO.FileAttributes]::ReparsePoint) -ne 0) { throw "Reparse point rejected: $current" }
        }
        catch [IO.FileNotFoundException] { }
        catch [IO.DirectoryNotFoundException] { }
        $current = [IO.Path]::GetDirectoryName($current)
    }
}
Assert-WorktreePhysicalPath $target
Assert-WorktreePhysicalPath $archive
function Read-WorktreeGit([string[]]$Arguments) {
    $result = @(& git --no-optional-locks -c "safe.directory=$($target.Replace('\','/'))" -c core.quotepath=false -c core.fsmonitor=false -c core.untrackedCache=false -C $target @Arguments)
    if ($LASTEXITCODE -ne 0) { throw "Worktree Git query failed: $($Arguments[0])" }
    return $result
}
function Assert-CompletedWorktree {
    if ((Read-WorktreeGit @('rev-parse','HEAD')) -ne $ExpectedHead) { throw 'Worktree HEAD changed' }
    if (@(Read-WorktreeGit @('status','--porcelain=v1','--untracked-files=all')).Count -ne 0) { throw 'Uncommitted/untracked work must be preserved' }
    $equivalence = @(& git -C $repo cherry HEAD $ExpectedHead)
    if ($LASTEXITCODE -ne 0 -or @($equivalence | Where-Object { $_ -like '+ *' }).Count -gt 0) { throw 'Candidate patches are not all present in main' }
    $refs = @(& git -C $repo for-each-ref "--contains=$ExpectedHead" '--format=%(refname)')
    if ($LASTEXITCODE -ne 0 -or $refs.Count -eq 0) { throw 'No ref retains worktree HEAD' }
    $owners = @(Get-CimInstance Win32_Process -Filter "Name LIKE 'Godot%'" | Where-Object { $_.CommandLine -and $_.CommandLine.Replace('/','\').IndexOf($target,[StringComparison]::OrdinalIgnoreCase) -ge 0 })
    if ($owners.Count) { throw 'Active Godot process owns worktree' }
    $pending = [Collections.Generic.Stack[string]]::new()
    $pending.Push($target)
    while ($pending.Count) {
        foreach ($entry in [IO.Directory]::EnumerateFileSystemEntries($pending.Pop())) {
            $attributes = [IO.File]::GetAttributes($entry)
            if (($attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) { throw 'Linked entry requires manual review' }
            if (($attributes -band [IO.FileAttributes]::Directory) -ne 0) { $pending.Push($entry); continue }
            if ([IO.Path]::GetFileName($entry) -eq '.git') { continue }
            if (([datetime]::UtcNow - [IO.File]::GetLastWriteTimeUtc($entry)).TotalMinutes -lt $MinimumAgeMinutes) { throw 'Recent worktree activity; preserve it' }
        }
    }
    return $refs
}
$listing = @(& git -C $repo worktree list --porcelain)
if ($LASTEXITCODE -ne 0) { throw 'Cannot read worktree registration' }
$block = (($listing -join "`n") -split "`n`n" | Where-Object { ($_ -split "`n")[0] -like 'worktree *' -and ($_ -split "`n")[0].Substring(9).Replace('/','\') -eq $target })
if (@($block).Count -ne 1) { throw 'Exact worktree registration not found' }
$lockLine = @($block -split "`n" | Where-Object { $_ -like 'locked*' })
$refs = @(Assert-CompletedWorktree)
$ignored = @(Read-WorktreeGit @('ls-files','--others','--ignored','--exclude-standard'))
Write-Output "COMPLETED_WORKTREE_PREVIEW path=$target retained_refs=$($refs.Count) ignored_files=$($ignored.Count) apply=$Apply"
if (-not $Apply) { return }
if (Test-Path -LiteralPath $archive) { throw 'Archive destination must be new' }
New-Item -ItemType Directory -Force -Path $archive | Out-Null
$copied = @()
foreach ($relative in $ignored) {
    if ($relative -match '(^|/)\.godot/(imported|shader_cache)/') { continue }
    $source = [IO.Path]::GetFullPath((Join-Path $target $relative))
    $destination = [IO.Path]::GetFullPath((Join-Path $archive $relative))
    if (-not $source.StartsWith($target+'\',[StringComparison]::OrdinalIgnoreCase) -or
        -not $destination.StartsWith($archive+'\',[StringComparison]::OrdinalIgnoreCase)) { throw 'Archive path escapes root' }
    New-Item -ItemType Directory -Force -Path (Split-Path $destination -Parent) | Out-Null
    Copy-Item -LiteralPath $source -Destination $destination -ErrorAction Stop
    $hash = (Get-FileHash -LiteralPath $source -Algorithm SHA256).Hash
    if ((Get-FileHash -LiteralPath $destination -Algorithm SHA256).Hash -ne $hash) { throw 'Archive hash mismatch' }
    $copied += [pscustomobject]@{relative=$relative;sha256=$hash}
}
$refs = @(Assert-CompletedWorktree)
$receipt = [ordered]@{path=$target;head=$ExpectedHead;retained_refs=$refs;completion_evidence=$CompletionEvidence;original_lock=$lockLine;archived_files=$copied;removed=$false}
$receipt | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $archive 'receipt.json') -Encoding UTF8
if ($lockLine.Count) {
    & git -C $repo worktree unlock -- $target
    if ($LASTEXITCODE -ne 0) { throw 'Cannot unlock verified completed worktree' }
}
& git -C $repo worktree remove -- $target
if ($LASTEXITCODE -ne 0) {
    if ($lockLine.Count) { & git -C $repo worktree lock --reason ($lockLine[0] -replace '^locked\s*','') -- $target }
    throw 'Git worktree removal failed; no forced deletion attempted'
}
if (Test-Path -LiteralPath $target) { throw 'Worktree directory remains after removal' }
foreach ($ref in $refs) {
    & git -C $repo merge-base --is-ancestor $ExpectedHead $ref
    if ($LASTEXITCODE -ne 0) { throw 'Retained ref no longer protects the worktree HEAD' }
}
$receipt.removed = $true
$receipt | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $archive 'receipt.json') -Encoding UTF8
Write-Output "COMPLETED_WORKTREE_REMOVED path=$target branch_refs_preserved=$($refs.Count)"
