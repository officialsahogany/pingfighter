[CmdletBinding()]
param(
    [string]$RepoRoot = '',
    [string]$Treeish = 'HEAD',
    [string]$AllowlistPath = 'godot/tools/focused_smoke_inventory_allowlist.txt',
    # Explicit pre-landing review only. Normal callers read the selected tree.
    [string]$AllowlistOverride = ''
)

$ErrorActionPreference = 'Stop'
if ([string]::IsNullOrWhiteSpace($RepoRoot)) {
    $RepoRoot = Join-Path $PSScriptRoot '..\..'
}
$repositoryPath = [IO.Path]::GetFullPath($RepoRoot)

function Invoke-InventoryGit {
    param([string[]]$Arguments)

    $previousPreference = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $output = @(& git -c "safe.directory=$($repositoryPath.Replace('\', '/'))" -C $repositoryPath @Arguments 2>&1)
        $code = $LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = $previousPreference
    }
    if ($code -ne 0) {
        throw "Smoke inventory could not read the target Git tree: $($output -join '`n')"
    }
    return @($output | ForEach-Object { $_.ToString() })
}

# Resolve once. Read BOTH manifests and test existence from this immutable tree;
# local untracked files must never conceal a missing committed test.
$treeLines = @(Invoke-InventoryGit -Arguments @('rev-parse', '--verify', "${Treeish}^{tree}"))
if ($treeLines.Count -ne 1 -or $treeLines[0] -notmatch '^[0-9a-f]{40,64}$') {
    throw 'Smoke inventory did not resolve exactly one Git tree.'
}
$tree = $treeLines[0]
$treeFiles = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
foreach ($path in @(Invoke-InventoryGit -Arguments @('ls-tree', '-r', '--name-only', $tree))) {
    [void]$treeFiles.Add($path)
}
$allowlistLines = @()
if (-not [string]::IsNullOrWhiteSpace($AllowlistOverride)) {
    $overrideFull = [IO.Path]::GetFullPath($AllowlistOverride)
    $allowlistLines = [IO.File]::ReadAllLines($overrideFull)
    Write-Host "SMOKE_INVENTORY_ALLOWLIST source=override path=$overrideFull"
}
elseif ($treeFiles.Contains($AllowlistPath.Replace('\', '/'))) {
    $allowlistLines = @(Invoke-InventoryGit -Arguments @('show', "${tree}:$($AllowlistPath.Replace('\', '/'))"))
}
$allowlist = [Collections.Generic.Dictionary[string, object]]::new([StringComparer]::Ordinal)
foreach ($line in $allowlistLines) {
    $value = $line.Trim()
    if (-not $value -or $value.StartsWith('#', [StringComparison]::Ordinal)) { continue }
    $parts = @($value.Split('|') | ForEach-Object { $_.Trim() })
    if ($parts.Count -ne 3 -or $parts[0] -cnotmatch '^godot/tests/(?:[A-Za-z0-9_-]+/)*[A-Za-z0-9_-]+_smoke\.gd$' -or
        [string]::IsNullOrWhiteSpace($parts[1]) -or [string]::IsNullOrWhiteSpace($parts[2])) {
        throw "Invalid smoke inventory allowlist entry (expected exact repo_path|owner_batch|reentry_condition): $value"
    }
    if ($allowlist.ContainsKey($parts[0])) { throw "Duplicate smoke inventory allowlist path: $($parts[0])" }
    $allowlist.Add($parts[0], [pscustomobject]@{OwnerBatch=$parts[1];ReentryCondition=$parts[2]})
}
$ciPath = '.github/workflows/godot-ci.yml'
$prePushPath = 'godot/tools/run_pre_push_checks.ps1'
foreach ($manifestPath in @($ciPath, $prePushPath)) {
    if (-not $treeFiles.Contains($manifestPath)) {
        throw "Smoke inventory manifest is absent from the target tree: $manifestPath"
    }
}
$ciText = (Invoke-InventoryGit -Arguments @('show', "${tree}:$ciPath")) -join "`n"
$prePushText = (Invoke-InventoryGit -Arguments @('show', "${tree}:$prePushPath")) -join "`n"
$ciBlock = [regex]::Match($ciText + "`n", '(?m)^  FOCUSED_SMOKE_TESTS:[ \t]*>-?\r?\n(?<body>(?: {4}[^\r\n]*\r?\n)+)')
$prePushBlock = [regex]::Match($prePushText, '(?ms)^\$focusedSmoke[ \t]*=[ \t]*@\([ \t]*\r?\n(?<body>.*?)^\)')
if (-not $ciBlock.Success -or -not $prePushBlock.Success) {
    throw 'Smoke inventory must contain explicit CI and pre-push focused lists.'
}
$pathPattern = 'res://tests/[^\s"'']+_smoke\.gd'
$ciTests = @([regex]::Matches($ciBlock.Groups['body'].Value, $pathPattern) | ForEach-Object { $_.Value })
$prePushTests = @([regex]::Matches($prePushBlock.Groups['body'].Value, $pathPattern) | ForEach-Object { $_.Value })
if ($ciTests.Count -eq 0 -or $prePushTests.Count -eq 0) {
    throw 'Smoke inventory must not be empty.'
}
$failures = [Collections.Generic.List[string]]::new()
foreach ($entry in @(@{ Name = 'CI'; Tests = $ciTests }, @{ Name = 'pre-push'; Tests = $prePushTests })) {
    foreach ($duplicate in @($entry.Tests | Group-Object | Where-Object Count -gt 1)) {
        $failures.Add("duplicate $($entry.Name) test: $($duplicate.Name)")
    }
}
$ciSet = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
$prePushSet = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
foreach ($path in $ciTests) { [void]$ciSet.Add($path) }
foreach ($path in $prePushTests) { [void]$prePushSet.Add($path) }
foreach ($path in $ciSet) {
    if (-not $prePushSet.Contains($path)) { $failures.Add("CI-only test: $path") }
}
foreach ($path in $prePushSet) {
    if (-not $ciSet.Contains($path)) { $failures.Add("pre-push-only test: $path") }
}
$allTests = @(@($ciSet) + @($prePushSet) | Sort-Object -Unique)
$missingCount = 0
$allowedCount = 0
$newCount = 0
$staleCount = 0
foreach ($path in $allTests) {
    $repoPath = 'godot/' + $path.Substring('res://'.Length)
    if (-not $treeFiles.Contains($repoPath)) {
        $missingCount += 1
        if ($allowlist.ContainsKey($repoPath)) {
            $allowedCount += 1
            $debt = $allowlist[$repoPath]
            Write-Host "ALLOWED $repoPath [missing_smoke] owner_batch=$($debt.OwnerBatch) reentry=$($debt.ReentryCondition)"
        }
        else {
            $newCount += 1
            Write-Host "NEW $repoPath [missing_smoke]"
            $failures.Add("test absent from target tree: $repoPath")
        }
    }
}
foreach ($repoPath in @($allowlist.Keys | Sort-Object)) {
    $resPath = 'res://' + $repoPath.Substring('godot/'.Length)
    if ($treeFiles.Contains($repoPath)) {
        $staleCount += 1
        Write-Host "STALE $repoPath [restored_smoke]"
        $failures.Add("restored test must be removed from allowlist: $repoPath")
    }
    elseif (-not $ciSet.Contains($resPath) -or -not $prePushSet.Contains($resPath)) {
        $staleCount += 1
        Write-Host "STALE $repoPath [unregistered_smoke]"
        $failures.Add("allowlisted test must remain registered in both focused lists: $repoPath")
    }
}
Write-Host "Focused smoke inventory summary: tree=$tree tests=$($allTests.Count) missing=$missingCount allowed=$allowedCount new=$newCount stale=$staleCount errors=$($failures.Count)"
foreach ($failure in $failures) { Write-Host "SMOKE_INVENTORY_ERROR $failure" }
if ($failures.Count -gt 0) {
    throw "Focused smoke inventory failed: tree=$tree tests=$($allTests.Count) missing=$missingCount allowed=$allowedCount new=$newCount stale=$staleCount errors=$($failures.Count)"
}
Write-Host "Focused smoke inventory: ok tree=$tree tests=$($ciSet.Count) missing=$missingCount allowed=$allowedCount new=0 stale=0"
