$ErrorActionPreference = 'Stop'
$verifier = Join-Path $PSScriptRoot '..\verify_focused_smoke_inventory.ps1'
$fixtureParent = [IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\', '/')
$fixtureRoot = Join-Path $fixtureParent ("bosspong-smoke-inventory-{0}-{1}" -f $PID, [guid]::NewGuid().ToString('N'))
$utf8 = [Text.UTF8Encoding]::new($false)
$allowlistPath = 'godot/tools/focused_smoke_inventory_allowlist.txt'
$script:legCount = 0

function Write-InventoryFixture {
    param([string]$Path, [string]$Text)
    $absolute = Join-Path $fixtureRoot $Path
    New-Item -ItemType Directory -Force -Path (Split-Path $absolute -Parent) | Out-Null
    [IO.File]::WriteAllText($absolute, $Text, $utf8)
}

function Invoke-FixtureGit {
    param([string[]]$Arguments)
    $previous = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $output = @(& git -c "safe.directory=$($fixtureRoot.Replace('\', '/'))" -C $fixtureRoot @Arguments 2>&1)
        $code = $LASTEXITCODE
    }
    finally { $ErrorActionPreference = $previous }
    if ($code -ne 0) { throw "Inventory fixture git failed: $($output -join '`n')" }
    return @($output | ForEach-Object { $_.ToString() })
}

function Write-InventoryLists {
    param([string[]]$CiTests, [string[]]$PrePushTests)
    $ci = "env:`n  FOCUSED_SMOKE_TESTS: >-`n" + (($CiTests | ForEach-Object { "    $_" }) -join "`n") + "`n"
    $hook = '$focusedSmoke = @(' + "`n" + (($PrePushTests | ForEach-Object { '    "' + $_ + '",' }) -join "`n") + "`n)`n"
    Write-InventoryFixture '.github/workflows/godot-ci.yml' $ci
    Write-InventoryFixture 'godot/tools/run_pre_push_checks.ps1' $hook
    Invoke-FixtureGit @('add', '--', '.github/workflows/godot-ci.yml', 'godot/tools/run_pre_push_checks.ps1') | Out-Null
}

function Assert-InventoryLeg {
    param([string]$Name, [string]$Treeish, [bool]$ShouldPass, [string]$Expected,
        [string[]]$RequiredText = @())
    $failed = $false
    $message = ''
    $records = [Collections.Generic.List[string]]::new()
    try {
        & $verifier -RepoRoot $fixtureRoot -Treeish $Treeish 6>&1 | ForEach-Object {
            $records.Add($_.ToString())
            Write-Host $_.ToString()
        }
    }
    catch { $failed = $true; $message = $_.Exception.Message }
    if ($failed -eq $ShouldPass -or ($Expected -and -not $message.Contains($Expected))) {
        throw "Inventory leg '$Name' failed its expectation: $message"
    }
    $output = $records -join "`n"
    foreach ($required in $RequiredText) {
        if (-not $output.Contains($required)) { throw "Inventory leg '$Name' missing output: $required" }
    }
    $script:legCount += 1
    Write-Host "SMOKE_INVENTORY_LEG $Name $(if ($ShouldPass) { 'PASS' } else { 'EXPECTED_RED' })"
}

function Write-InventoryAllowlist {
    param([string]$Text)
    Write-InventoryFixture $allowlistPath $Text
    Invoke-FixtureGit @('add', '--', $allowlistPath) | Out-Null
}

try {
    New-Item -ItemType Directory -Path $fixtureRoot | Out-Null
    Invoke-FixtureGit @('init', '--quiet') | Out-Null
    Invoke-FixtureGit @('config', 'core.autocrlf', 'false') | Out-Null
    $first = 'res://tests/first_smoke.gd'
    $second = 'res://tests/second_smoke.gd'
    Write-InventoryLists @($first) @($first)
    Write-InventoryFixture 'godot/tests/first_smoke.gd' "extends SceneTree`n"
    Invoke-FixtureGit @('add', '--', 'godot/tests/first_smoke.gd') | Out-Null
    $completeTree = @(Invoke-FixtureGit @('write-tree'))[0]
    Assert-InventoryLeg 'complete-tree' $completeTree $true ''

    # Both lists agree and the missing test exists locally. The target Git tree
    # still lacks it: this is the production failure the old lockstep check missed.
    Write-InventoryLists @($first, $second) @($first, $second)
    Write-InventoryFixture 'godot/tests/second_smoke.gd' "extends SceneTree`n"
    $missingTree = @(Invoke-FixtureGit @('write-tree'))[0]
    Assert-InventoryLeg 'untracked-test-cannot-conceal-missing' $missingTree $false 'missing=1' @(
        'NEW godot/tests/second_smoke.gd [missing_smoke]', 'allowed=0 new=1')

    $knownDebt = 'godot/tests/second_smoke.gd|fixture-owner-batch|Land the production owner and test together, then remove this entry.'
    # An untracked local allowlist must not soften an immutable tree's verdict.
    Write-InventoryFixture $allowlistPath $knownDebt
    Assert-InventoryLeg 'untracked-allowlist-cannot-hide-new-debt' $missingTree $false 'new=1'
    Write-InventoryAllowlist $knownDebt
    $allowedTree = @(Invoke-FixtureGit @('write-tree'))[0]
    Assert-InventoryLeg 'known-missing-allowed' $allowedTree $true '' @(
        'ALLOWED godot/tests/second_smoke.gd [missing_smoke] owner_batch=fixture-owner-batch',
        'missing=1 allowed=1 new=0 stale=0')
    Write-InventoryFixture $allowlistPath '# dirty local file must be ignored'
    Assert-InventoryLeg 'immutable-tree-ignores-dirty-allowlist' $allowedTree $true '' @('allowed=1 new=0 stale=0')

    $third = 'res://tests/third_smoke.gd'
    Write-InventoryLists @($first, $second, $third) @($first, $second, $third)
    $newDebtTree = @(Invoke-FixtureGit @('write-tree'))[0]
    Assert-InventoryLeg 'new-missing-outside-allowlist' $newDebtTree $false 'new=1' @(
        'ALLOWED godot/tests/second_smoke.gd', 'NEW godot/tests/third_smoke.gd', 'missing=2 allowed=1 new=1')
    Write-InventoryLists @($first) @($first)
    $deletedReferenceTree = @(Invoke-FixtureGit @('write-tree'))[0]
    Assert-InventoryLeg 'deleting-references-cannot-hide-debt' $deletedReferenceTree $false 'stale=1' @(
        'STALE godot/tests/second_smoke.gd [unregistered_smoke]')
    Write-InventoryLists @($first, $second) @($first, $second)

    Invoke-FixtureGit @('add', '--', 'godot/tests/second_smoke.gd') | Out-Null
    $restoredStaleTree = @(Invoke-FixtureGit @('write-tree'))[0]
    Assert-InventoryLeg 'restored-test-must-leave-allowlist' $restoredStaleTree $false 'stale=1' @(
        'STALE godot/tests/second_smoke.gd [restored_smoke]', 'missing=0 allowed=0 new=0 stale=1')
    Write-InventoryAllowlist '# No remaining missing tests.'
    $repairedTree = @(Invoke-FixtureGit @('write-tree'))[0]
    Assert-InventoryLeg 'restored-test-and-pruned-allowlist' $repairedTree $true '' @('missing=0 allowed=0 new=0 stale=0')
    # The removed exception must not authorize a future regression of that path.
    Invoke-FixtureGit @('rm', '--cached', '--', 'godot/tests/second_smoke.gd') | Out-Null
    $reintroducedTree = @(Invoke-FixtureGit @('write-tree'))[0]
    Assert-InventoryLeg 'reintroduced-missing-is-new-after-prune' $reintroducedTree $false 'new=1' @(
        'NEW godot/tests/second_smoke.gd [missing_smoke]')
    Invoke-FixtureGit @('add', '--', 'godot/tests/second_smoke.gd') | Out-Null

    foreach ($invalid in @(
        @{Name='missing-owner';Text='godot/tests/second_smoke.gd||restore production'},
        @{Name='missing-reentry-condition';Text='godot/tests/second_smoke.gd|fixture-owner|'},
        @{Name='wildcard-entry';Text='godot/tests/*_smoke.gd|fixture-owner|restore production'},
        @{Name='path-traversal';Text='godot/tests/../second_smoke.gd|fixture-owner|restore production'}
    )) {
        Write-InventoryAllowlist $invalid.Text
        $invalidTree = @(Invoke-FixtureGit @('write-tree'))[0]
        Assert-InventoryLeg $invalid.Name $invalidTree $false 'Invalid smoke inventory allowlist entry'
    }
    Write-InventoryAllowlist ($knownDebt + "`n" + $knownDebt.Replace('fixture-owner-batch', 'another-owner'))
    $duplicateDebtTree = @(Invoke-FixtureGit @('write-tree'))[0]
    Assert-InventoryLeg 'duplicate-allowlist-path' $duplicateDebtTree $false 'Duplicate smoke inventory allowlist path'
    Write-InventoryAllowlist '# No remaining missing tests.'

    Write-InventoryLists @($first, $second) @($first)
    $mismatchTree = @(Invoke-FixtureGit @('write-tree'))[0]
    Assert-InventoryLeg 'list-mismatch' $mismatchTree $false 'errors=1'
    # Dirty manifests must not alter a previously selected tree's verdict.
    Assert-InventoryLeg 'immutable-tree-ignores-dirty-manifests' $repairedTree $true ''

    Write-InventoryLists @($first, $first) @($first)
    $duplicateTree = @(Invoke-FixtureGit @('write-tree'))[0]
    Assert-InventoryLeg 'duplicate-entry' $duplicateTree $false 'errors=1'
    Write-InventoryLists @() @()
    $emptyTree = @(Invoke-FixtureGit @('write-tree'))[0]
    Assert-InventoryLeg 'empty-inventory' $emptyTree $false 'must contain explicit'
    Write-Host "Focused smoke inventory regression: ok ($script:legCount cases)"
}
finally {
    $resolved = [IO.Path]::GetFullPath($fixtureRoot).TrimEnd('\', '/')
    if (-not $resolved.StartsWith($fixtureParent + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase) -or
        -not ([IO.Path]::GetFileName($resolved).StartsWith('bosspong-smoke-inventory-', [StringComparison]::Ordinal))) {
        throw "Refusing to remove an unexpected inventory fixture path: $resolved"
    }
    if (Test-Path -LiteralPath $resolved) { Remove-Item -LiteralPath $resolved -Recurse -Force }
}
