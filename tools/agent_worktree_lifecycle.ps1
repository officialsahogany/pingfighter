param(
    [ValidateSet('PreviewCreate', 'Create', 'Record')][string]$Action = 'PreviewCreate',
    [string]$RepositoryRoot = '',
    [Parameter(Mandatory = $true)][string]$WorktreePath,
    [Parameter(Mandatory = $true)][string]$Owner,
    [string]$Branch,
    [string]$Base = 'HEAD',
    [ValidateRange(0, 10000)][double]$PlannedCacheGiB = 0,
    [string]$PlannedCacheImportedRoot = '',
    [switch]$NoPlannedCache,
    [ValidateRange(0, 10000)][double]$ReserveGiB = 80,
    [ValidateSet('active', 'review_pending', 'landed', 'archived')][string]$State = 'active',
    [string]$Evidence = '',
    [string]$RegistryRoot = 'C:\codex_tmp\agent_storage_registry'
)
$ErrorActionPreference = 'Stop'
if ([string]::IsNullOrWhiteSpace($RepositoryRoot)) { $RepositoryRoot = Split-Path $PSScriptRoot -Parent }
. (Join-Path $RepositoryRoot 'godot\tools\agent_storage_budget.ps1')
$repo = [IO.Path]::GetFullPath($RepositoryRoot).TrimEnd('\', '/')
$target = [IO.Path]::GetFullPath($WorktreePath).TrimEnd('\', '/')
if ($target.Equals($repo, [StringComparison]::OrdinalIgnoreCase)) { throw 'Main checkout is not a disposable worktree' }
$lines = @(& git -C $repo worktree list --porcelain)
if ($LASTEXITCODE -ne 0) { throw 'Cannot read registered worktrees' }
$registered = @($lines | Where-Object { $_ -like 'worktree *' } | ForEach-Object { [IO.Path]::GetFullPath($_.Substring(9)).TrimEnd('\', '/') })
$exists = @($registered | Where-Object { $_.Equals($target, [StringComparison]::OrdinalIgnoreCase) }).Count -eq 1
if (-not $exists) {
    if ($Action -eq 'Record') { throw 'Only registered worktrees can have a lifecycle record' }
    if (Test-Path -LiteralPath $target) { throw 'Unregistered destination exists; preserve it' }
    if ($target.StartsWith($repo + '\', [StringComparison]::OrdinalIgnoreCase)) { throw 'New worktree must be outside the main checkout' }
    $baseHead = & git -C $repo rev-parse "$Base^{commit}"
    if ($LASTEXITCODE -ne 0) { throw 'Cannot resolve worktree base' }
    # A silent zero hid the dominant cost: the per-worktree import cache is the
    # majority of a real candidate tree, so the term must be declared, not defaulted.
    [long]$cacheBytes = 0
    $cacheDeclared = $NoPlannedCache.IsPresent
    if ($PSBoundParameters.ContainsKey('PlannedCacheGiB')) {
        $cacheBytes = [long]($PlannedCacheGiB * 1GB * 1.2)
        $cacheDeclared = $true
    }
    if (-not [string]::IsNullOrWhiteSpace($PlannedCacheImportedRoot)) {
        if (-not (Test-Path -LiteralPath $PlannedCacheImportedRoot -PathType Container)) { throw 'Planned cache source root does not exist' }
        $measured = Get-AgentCacheCopyEstimate -SourceImportedRoot $PlannedCacheImportedRoot
        $cacheBytes = [Math]::Max($cacheBytes, [long]($measured.EstimatedAdditionalBytes * 1.2))
        $cacheDeclared = $true
    }
    if (-not $cacheDeclared) { throw 'Planned import cache must be declared: -PlannedCacheGiB, -PlannedCacheImportedRoot, or -NoPlannedCache' }
    $estimate = Get-AgentCheckoutEstimate -RepositoryRoot $repo -Head $baseHead
    $budget = Assert-AgentStorageBudget -Destination $target -EstimatedBytes ($estimate + $cacheBytes) -ReserveGiB $ReserveGiB
    $budget | ConvertTo-Json -Compress | Write-Output
    if ($Action -eq 'PreviewCreate') { return }
    if ([string]::IsNullOrWhiteSpace($Branch)) { throw 'Create requires an explicit new branch' }
    & git -C $repo worktree add -b $Branch -- $target $baseHead
    if ($LASTEXITCODE -ne 0) { throw 'Worktree creation failed; inspect partial destination before retry' }
}
elseif ($Action -eq 'PreviewCreate') {
    Write-Output "REUSE_REGISTERED_WORKTREE path=$target (no checkout/reset performed)"
    return
}
if ($State -in @('landed', 'archived') -and [string]::IsNullOrWhiteSpace($Evidence)) { throw 'Final disposition requires evidence; age/lock is not completion proof' }
$head = & git -c "safe.directory=$($target.Replace('\','/'))" -C $target rev-parse HEAD
if ($LASTEXITCODE -ne 0) { throw 'Cannot verify worktree HEAD' }
$actualBranch = & git -c "safe.directory=$($target.Replace('\','/'))" -C $target symbolic-ref --quiet --short HEAD
if ($LASTEXITCODE -notin @(0, 1)) { throw 'Cannot verify worktree branch' }
$key = [BitConverter]::ToString([Security.Cryptography.SHA256]::Create().ComputeHash([Text.Encoding]::UTF8.GetBytes($target.ToLowerInvariant()))).Replace('-', '').ToLowerInvariant()
New-Item -ItemType Directory -Force -Path $RegistryRoot | Out-Null
$recordPath = Join-Path $RegistryRoot ($key + '.json')
if (Test-Path -LiteralPath $recordPath) {
    $old = Get-Content -LiteralPath $recordPath -Raw | ConvertFrom-Json
    if ($old.owner -ne $Owner) { throw 'Worktree record belongs to another owner' }
}
[pscustomobject]@{path=$target;owner=$Owner;head=$head;branch=$actualBranch;state=$State;evidence=$Evidence;
    planned_cache_gib=$PlannedCacheGiB;planned_cache_bytes=$cacheBytes;updated_utc=[datetime]::UtcNow.ToString('o');storage=(Get-AgentStorageSample)} |
    ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $recordPath -Encoding UTF8
Write-Output "WORKTREE_LIFECYCLE_RECORDED path=$recordPath state=$State"
