param([string]$BudgetPolicyPath = '')
$ErrorActionPreference = 'Stop'
if ([string]::IsNullOrWhiteSpace($BudgetPolicyPath)) { $BudgetPolicyPath = Join-Path $PSScriptRoot '..\godot\tools\agent_storage_budget.ps1' }
. $BudgetPolicyPath
$exact = Get-AgentStorageBudget -AvailableBytes 100GB -EstimatedBytes 20GB -ReserveBytes 80GB
$short = Get-AgentStorageBudget -AvailableBytes 100GB -EstimatedBytes (20GB + 1) -ReserveBytes 80GB
if (-not $exact.Allowed -or $exact.RemainingBytes -ne 80GB -or $short.Allowed) { throw 'Storage reserve boundary failed' }
$rejected = $false
try { Get-AgentStorageBudget -AvailableBytes 100 -EstimatedBytes -1 -ReserveBytes 0 | Out-Null }
catch { $rejected = $true }
if (-not $rejected) { throw 'Negative storage estimate accepted' }
$cacheFixture = Join-Path $env:TEMP ('storage-cache-budget-' + [guid]::NewGuid().ToString('N'))
$cacheSource = Join-Path $cacheFixture 'source'
$retained = Join-Path $cacheFixture 'retained'
New-Item -ItemType Directory -Force -Path $cacheSource, $retained | Out-Null
foreach ($name in @('a.ctex', 'b.ctex')) {
    [IO.File]::WriteAllBytes((Join-Path $cacheSource $name), [byte[]](1,2,3,4))
    [IO.File]::WriteAllBytes((Join-Path $retained $name), [byte[]](9,8,7,6))
}
$cold = Get-AgentCacheCopyEstimate -SourceImportedRoot $cacheSource
$warm = Get-AgentCacheCopyEstimate -SourceImportedRoot $cacheSource -RetainedImportedRoot $retained
if ($cold.EstimatedAdditionalBytes -ne 256KB -or $warm.GrowthBytes -ne 0 -or $warm.ReplacementStagingBytes -ne 128KB) { throw 'Cold/warm cache allocation bounds failed' }
$warmBudget = Get-AgentStorageBudget -AvailableBytes (80GB + 1MB + 128KB) -EstimatedBytes (1MB + $warm.EstimatedAdditionalBytes) -ReserveBytes 80GB
if (-not $warmBudget.Allowed) { throw 'Retained cache was charged as a new full copy' }
[IO.File]::WriteAllBytes((Join-Path $cacheSource 'a.ctex'), [byte[]]::new(256KB + 1))
$growth = Get-AgentCacheCopyEstimate -SourceImportedRoot $cacheSource -RetainedImportedRoot $retained
if ($growth.GrowthBytes -ne 256KB -or $growth.ReplacementStagingBytes -ne 384KB) { throw 'Growing replacement lacks growth/staging reserve' }
Write-Output 'cache allocation budget: ok (cold, retained, same-size replacement, growing replacement)'
$root = Join-Path $env:TEMP ('storage-lifecycle-fixture-' + [guid]::NewGuid().ToString('N'))
$repo = Join-Path $root 'repo'
$target = Join-Path $root 'candidate'
$registry = Join-Path $root 'registry'
New-Item -ItemType Directory -Path $repo | Out-Null
Set-Content -LiteralPath (Join-Path $repo 'fixture.txt') -Value 'fixture'
New-Item -ItemType Directory -Force -Path (Join-Path $repo 'godot\tools') | Out-Null
Copy-Item -LiteralPath (Join-Path $PSScriptRoot '..\godot\tools\agent_storage_budget.ps1') -Destination (Join-Path $repo 'godot\tools\agent_storage_budget.ps1')
Copy-Item -LiteralPath (Join-Path $PSScriptRoot '..\godot\tools\estimate_agent_checkout.py') -Destination (Join-Path $repo 'godot\tools\estimate_agent_checkout.py')
$pointerPath = Join-Path $repo 'large-lfs.bin'
$pointer = "version https://git-lfs.github.com/spec/v1`noid sha256:$('0' * 64)`nsize 2147483648`n"
[IO.File]::WriteAllText($pointerPath, $pointer, [Text.UTF8Encoding]::new($false))
& git -C $repo init --quiet
& git -C $repo add -- fixture.txt large-lfs.bin godot/tools/agent_storage_budget.ps1 godot/tools/estimate_agent_checkout.py
& git -C $repo -c user.name=Fixture -c user.email=fixture@example.invalid -c core.hooksPath=NUL commit --quiet -m Fixture
if ($LASTEXITCODE -ne 0) { throw 'Lifecycle fixture initialization failed' }
# The payload is absent locally, so only the committed LFS pointer proves size.
Remove-Item -LiteralPath $pointerPath
$estimate = Get-AgentCheckoutEstimate -RepositoryRoot $repo
if ($estimate -lt 2.4GB -or $estimate -gt 3GB) { throw 'LFS payload size was not included in checkout estimate' }
[IO.File]::WriteAllText($pointerPath, $pointer, [Text.UTF8Encoding]::new($false))
$manager = Join-Path $PSScriptRoot 'agent_worktree_lifecycle.ps1'
$fixtureOwnerTools = Join-Path $repo 'tools'
New-Item -ItemType Directory -Force -Path $fixtureOwnerTools | Out-Null
Copy-Item -LiteralPath $manager -Destination $fixtureOwnerTools
$rejected = $false
try { & (Join-Path $fixtureOwnerTools 'agent_worktree_lifecycle.ps1') -Action PreviewCreate -WorktreePath $target -Owner fixture -ReserveGiB 0 -RegistryRoot $registry }
catch { $rejected = $_.Exception.Message -match 'Planned import cache must be declared' }
if (-not $rejected -or (Test-Path $target)) { throw 'Undeclared import cache was budgeted as zero' }
& (Join-Path $fixtureOwnerTools 'agent_worktree_lifecycle.ps1') -Action PreviewCreate -WorktreePath $target -Owner fixture -ReserveGiB 0 -RegistryRoot $registry -NoPlannedCache
if (Test-Path $target) { throw 'Default repository preview created a worktree' }
# The cache term must move the budget, not merely be accepted as an argument.
$withoutCache = & $manager -Action PreviewCreate -RepositoryRoot $repo -WorktreePath $target -Owner fixture -ReserveGiB 0 -RegistryRoot $registry -NoPlannedCache | ConvertFrom-Json
$withCache = & $manager -Action PreviewCreate -RepositoryRoot $repo -WorktreePath $target -Owner fixture -ReserveGiB 0 -RegistryRoot $registry -PlannedCacheImportedRoot $cacheSource | ConvertFrom-Json
if ($withCache.EstimatedBytes -le $withoutCache.EstimatedBytes) { throw 'Planned import cache was not charged to the budget' }
$rejected = $false
try { & $manager -Action PreviewCreate -RepositoryRoot $repo -WorktreePath $target -Owner fixture -ReserveGiB 0 -RegistryRoot $registry -PlannedCacheImportedRoot (Join-Path $root 'absent-cache') }
catch { $rejected = $_.Exception.Message -match 'Planned cache source root does not exist' }
if (-not $rejected) { throw 'Missing cache source root was silently treated as empty' }
$rejected = $false
try { & $manager -Action Create -RepositoryRoot $repo -WorktreePath $target -Owner fixture -Branch candidate -ReserveGiB 10000 -RegistryRoot $registry -NoPlannedCache }
catch { $rejected = $_.Exception.Message -match 'Insufficient storage' }
if (-not $rejected -or (Test-Path $target)) { throw 'Storage deficit did not stop before worktree creation' }
& $manager -Action Create -RepositoryRoot $repo -WorktreePath $target -Owner fixture -Branch candidate -ReserveGiB 0 -RegistryRoot $registry -NoPlannedCache
& $manager -Action PreviewCreate -RepositoryRoot $repo -WorktreePath $target -Owner fixture -RegistryRoot $registry
$rejected = $false
try { & $manager -Action Record -RepositoryRoot $repo -WorktreePath $target -Owner stranger -RegistryRoot $registry }
catch { $rejected = $_.Exception.Message -match 'another owner' }
if (-not $rejected) { throw 'Foreign owner changed lifecycle record' }
$rejected = $false
try { & $manager -Action Record -RepositoryRoot $repo -WorktreePath $target -Owner fixture -State archived -RegistryRoot $registry }
catch { $rejected = $_.Exception.Message -match 'requires evidence' }
if (-not $rejected) { throw 'Final lifecycle state accepted without evidence' }
& $manager -Action Record -RepositoryRoot $repo -WorktreePath $target -Owner fixture -State archived -Evidence 'fixture disposition' -RegistryRoot $registry
$remover = Join-Path $PSScriptRoot 'remove_completed_agent_worktree.ps1'
Copy-Item -LiteralPath $remover -Destination $fixtureOwnerTools
$evidence = Join-Path $root 'completion.txt'
Set-Content -LiteralPath $evidence -Value 'Fixture contains no unique patch; preserve candidate branch.'
$head = & git -C $target rev-parse HEAD
$rejected = $false
try { & (Join-Path $fixtureOwnerTools 'remove_completed_agent_worktree.ps1') -WorktreePath $target -ExpectedHead $head -CompletionEvidence $evidence -ArchiveRoot (Join-Path $root 'archive') -Apply }
catch { $rejected = $_.Exception.Message -match 'Recent worktree activity' }
if (-not $rejected -or -not (Test-Path $target)) { throw 'Recent worktree was not preserved' }
Set-Content -LiteralPath (Join-Path $target 'unique.txt') -Value 'unique patch'
& git -C $target add -- unique.txt
& git -C $target -c user.name=Fixture -c user.email=fixture@example.invalid -c core.hooksPath=NUL commit --quiet -m Candidate
$head = & git -C $target rev-parse HEAD
$rejected = $false
try { & $remover -RepositoryRoot $repo -WorktreePath $target -ExpectedHead $head -CompletionEvidence $evidence -ArchiveRoot (Join-Path $root 'archive') -MinimumAgeMinutes 0 -Apply }
catch { $rejected = $_.Exception.Message -match 'not all present in main' }
if (-not $rejected -or -not (Test-Path $target)) { throw 'Unlanded worktree was not preserved' }
Copy-Item -LiteralPath (Join-Path $target 'unique.txt') -Destination (Join-Path $repo 'unique.txt')
& git -C $repo add -- unique.txt
& git -C $repo -c user.name=Fixture -c user.email=fixture@example.invalid -c core.hooksPath=NUL commit --quiet -m 'Equivalent landing'
Set-Content -LiteralPath (Join-Path $target 'dirty.txt') -Value 'preserve'
$rejected = $false
try { & $remover -RepositoryRoot $repo -WorktreePath $target -ExpectedHead $head -CompletionEvidence $evidence -ArchiveRoot (Join-Path $root 'archive') -MinimumAgeMinutes 0 -Apply }
catch { $rejected = $_.Exception.Message -match 'Uncommitted/untracked' }
if (-not $rejected -or -not (Test-Path $target)) { throw 'Dirty worktree was not preserved' }
Remove-Item -LiteralPath (Join-Path $target 'dirty.txt')
& $remover -RepositoryRoot $repo -WorktreePath $target -ExpectedHead $head -CompletionEvidence $evidence -ArchiveRoot (Join-Path $root 'archive') -MinimumAgeMinutes 0 -Apply
if (Test-Path $target) { throw 'Completed fixture worktree was not removed' }
& git -C $repo rev-parse refs/heads/candidate | Out-Null
if ($LASTEXITCODE -ne 0) { throw 'Cleanup removed candidate branch' }
Write-Output 'agent storage budget: ok (exact boundary, one-byte deficit RED, negative input)'
Write-Output "agent worktree lifecycle: ok (undeclared-cache RED, cache charged, absent-cache-root RED, deficit/create/reuse/owner/disposition) root=$root"
