#requires -Version 5.1
# Seals run_head_full_check.ps1 without git, Godot or the real mirror: the
# -IfNeeded decision table, the lock, state merging, RED set diffing, smoke
# summary parsing, argument quoting and the import cache seed plan.
$ErrorActionPreference = "Stop"

. (Join-Path $PSScriptRoot "..\run_head_full_check.ps1")

function Assert-HeadCheckEqual {
    param([string]$Label, $Expected, $Actual)
    if ($Expected -ne $Actual) {
        throw "$Label expected '$Expected', got '$Actual'"
    }
}

$headA = 'a' * 40
$headB = 'b' * 40
$nowUtc = [datetime]::Parse('2026-09-28T12:00:00Z', [Globalization.CultureInfo]::InvariantCulture,
    [Globalization.DateTimeStyles]::RoundtripKind).ToUniversalTime()

$cases = @(
    @{ Label = 'first run'; State = $null; Playing = $false; Lane = $false; Run = $true; Reason = 'head-moved' },
    @{ Label = 'first run while playing'; State = $null; Playing = $true; Lane = $false; Run = $true; Reason = 'stale-during-play' },
    @{ Label = 'same head'; State = @{ last_verdict_head = $headA; last_verdict_end = '2026-09-28T11:00:00Z' };
        Playing = $false; Lane = $false; Run = $false; Reason = 'head-unchanged' },
    @{ Label = 'moved while idle'; State = @{ last_verdict_head = $headB; last_verdict_end = '2026-09-28T11:00:00Z' };
        Playing = $false; Lane = $false; Run = $true; Reason = 'head-moved' },
    @{ Label = 'moved while playing, fresh verdict'; State = @{ last_verdict_head = $headB; last_verdict_end = '2026-09-28T02:00:00Z' };
        Playing = $true; Lane = $false; Run = $false; Reason = 'playing' },
    @{ Label = 'moved while playing, stale verdict'; State = @{ last_verdict_head = $headB; last_verdict_end = '2026-09-27T10:00:00Z' };
        Playing = $true; Lane = $false; Run = $true; Reason = 'stale-during-play' },
    @{ Label = 'measurement lane busy'; State = @{ last_verdict_head = $headB; last_verdict_end = '2026-09-28T11:00:00Z' };
        Playing = $false; Lane = $true; Run = $false; Reason = 'measurement-lane-busy' },
    @{ Label = 'recent attempt without verdict'; State = @{ last_verdict_head = $headB; last_verdict_end = '2026-09-27T10:00:00Z';
            last_attempt_head = $headA; last_attempt_start = '2026-09-28T11:30:00Z' };
        Playing = $false; Lane = $false; Run = $false; Reason = 'retry-backoff' },
    @{ Label = 'old attempt without verdict'; State = @{ last_verdict_head = $headB; last_verdict_end = '2026-09-27T10:00:00Z';
            last_attempt_head = $headA; last_attempt_start = '2026-09-28T09:00:00Z' };
        Playing = $false; Lane = $false; Run = $true; Reason = 'head-moved' }
)
foreach ($case in $cases) {
    $caseState = if ($null -eq $case.State) { $null } else { [pscustomobject]$case.State }
    $decision = Get-HeadCheckDecision -CurrentHead $headA -State $caseState -Playing $case.Playing -LaneBusy $case.Lane `
        -NowUtc $nowUtc -MaxAgeHours 24 -RetryAfterHours 2
    Assert-HeadCheckEqual "$($case.Label) run" $case.Run $decision.Run
    Assert-HeadCheckEqual "$($case.Label) reason" $case.Reason $decision.Reason
}
Write-Host "head check decision: ok ($($cases.Count) cases)"

$diff = Compare-HeadCheckRedSet `
    -Previous @('res://tests/a_smoke.gd', 'res://tests/b_smoke.gd', 'res://tests/c_smoke.gd') `
    -Current @('res://tests/b_smoke.gd', 'res://tests/d_smoke.gd') `
    -Existing @('res://tests/a_smoke.gd', 'res://tests/b_smoke.gd', 'res://tests/d_smoke.gd')
Assert-HeadCheckEqual 'new red' 'res://tests/d_smoke.gd' ($diff.NewRed -join ',')
Assert-HeadCheckEqual 'recovered skips deleted tests' 'res://tests/a_smoke.gd' ($diff.Recovered -join ',')
$emptyDiff = Compare-HeadCheckRedSet -Previous @() -Current @() -Existing @()
Assert-HeadCheckEqual 'empty diff' 0 (@($emptyDiff.NewRed).Count + @($emptyDiff.Recovered).Count)
Write-Host "head check red diff: ok"

$parsed = Get-HeadCheckSmokeResult -Lines @(
    '==> res://tests/z_smoke.gd',
    'FAILED: res://tests/z_smoke.gd',
    '  res://tests/z_smoke.gd failed with exit code 1',
    'FAILED: res://tests/a_smoke.gd',
    '  Godot smoke test launch blocked: the exclusive performance measurement lane is busy (flag).',
    'Smoke summary: PASS=5 FAIL=2 TOTAL=7')
Assert-HeadCheckEqual 'summary found' $true $parsed.HasSummary
Assert-HeadCheckEqual 'summary pass' 5 $parsed.Pass
Assert-HeadCheckEqual 'summary fail' 2 $parsed.Fail
Assert-HeadCheckEqual 'summary total' 7 $parsed.Total
Assert-HeadCheckEqual 'failed list sorted' 'res://tests/a_smoke.gd,res://tests/z_smoke.gd' ($parsed.Failed -join ',')
Assert-HeadCheckEqual 'lane blocked count' 1 $parsed.LaneBlocked
$unfinished = Get-HeadCheckSmokeResult -Lines @('Godot tests directory not found')
Assert-HeadCheckEqual 'missing summary is no verdict' $false $unfinished.HasSummary
Write-Host "head check smoke parsing: ok"

Assert-HeadCheckEqual 'plain argument' 'abc' (ConvertTo-HeadCheckArgument 'abc')
Assert-HeadCheckEqual 'spaced argument' '"a b"' (ConvertTo-HeadCheckArgument 'a b')
Assert-HeadCheckEqual 'trailing backslash' '"a b\\"' (ConvertTo-HeadCheckArgument 'a b\')
Assert-HeadCheckEqual 'embedded quote' '"say \"hi\""' (ConvertTo-HeadCheckArgument 'say "hi"')
Assert-HeadCheckEqual 'same path' $true (Test-HeadCheckPathInside -Path 'D:\main\bosspong' -Root 'D:\main\bosspong')
Assert-HeadCheckEqual 'child path' $true (Test-HeadCheckPathInside -Path 'D:\main\bosspong\godot' -Root 'D:\main\bosspong')
Assert-HeadCheckEqual 'sibling prefix' $false (Test-HeadCheckPathInside -Path 'D:\main\bosspong2' -Root 'D:\main\bosspong')
Assert-HeadCheckEqual 'separate root' $false (Test-HeadCheckPathInside -Path 'D:\LingpiaHeadCheck\head' -Root 'D:\main\bosspong')
Write-Host "head check paths and arguments: ok"

$fixtureRoot = Join-Path ([IO.Path]::GetTempPath()) ("head-check-seal-" + [guid]::NewGuid().ToString('N'))
try {
    $lockPath = Join-Path $fixtureRoot 'head_check.lock'
    New-Item -ItemType Directory -Force -Path $fixtureRoot | Out-Null
    $firstLock = Enter-HeadCheckLock -Path $lockPath
    Assert-HeadCheckEqual 'first lock acquired' $true ($null -ne $firstLock)
    $secondLock = Enter-HeadCheckLock -Path $lockPath
    Assert-HeadCheckEqual 'second lock refused' $true ($null -eq $secondLock)
    $firstLock.Dispose()
    $thirdLock = Enter-HeadCheckLock -Path $lockPath
    Assert-HeadCheckEqual 'lock reacquired after release' $true ($null -ne $thirdLock)
    $thirdLock.Dispose()

    $statePath = Join-Path $fixtureRoot 'head_check_state.json'
    Write-HeadCheckState -Path $statePath -Values @{ last_verdict_head = $headA; last_verdict_end = '2026-09-28T11:00:00.0000000Z' }
    Write-HeadCheckState -Path $statePath -Values @{ last_attempt_head = $headB }
    $readState = Read-HeadCheckState -Path $statePath
    Assert-HeadCheckEqual 'state keeps verdict' $headA $readState.last_verdict_head
    Assert-HeadCheckEqual 'state adds attempt' $headB $readState.last_attempt_head
    Write-Host "head check lock and state: ok"

    $mirror = Join-Path $fixtureRoot 'mirror'
    $live = Join-Path $fixtureRoot 'live'
    foreach ($tree in @($mirror, $live)) {
        New-Item -ItemType Directory -Force -Path (Join-Path $tree 'godot\assets') | Out-Null
        New-Item -ItemType Directory -Force -Path (Join-Path $tree 'godot\.godot\imported') | Out-Null
    }
    $hash = '0123456789abcdef0123456789abcdef'
    function New-ImportText {
        param([string]$Name, [string]$Mode)
        $artifact = "res://.godot/imported/$Name-$hash.ctex"
        return "[remap]`n`nimporter=`"texture`"`npath=`"$artifact`"`n`n[deps]`n`ndest_files=[`"$artifact`"]`n`n[params]`n`ncompress/mode=$Mode`n"
    }
    $utf8 = [Text.UTF8Encoding]::new($false)
    # Same settings, different line endings: seeded.
    [IO.File]::WriteAllText((Join-Path $mirror 'godot\assets\same.png.import'), (New-ImportText 'same.png' '0'), $utf8)
    [IO.File]::WriteAllText((Join-Path $live 'godot\assets\same.png.import'), (New-ImportText 'same.png' '0').Replace("`n", "`r`n"), $utf8)
    [IO.File]::WriteAllText((Join-Path $live "godot\.godot\imported\same.png-$hash.ctex"), 'same-artifact', $utf8)
    [IO.File]::WriteAllText((Join-Path $live "godot\.godot\imported\same.png-$hash.md5"), 'same-md5', $utf8)
    # Different import settings in the live tree: left for the Godot import pass.
    [IO.File]::WriteAllText((Join-Path $mirror 'godot\assets\differs.png.import'), (New-ImportText 'differs.png' '0'), $utf8)
    [IO.File]::WriteAllText((Join-Path $live 'godot\assets\differs.png.import'), (New-ImportText 'differs.png' '2'), $utf8)
    [IO.File]::WriteAllText((Join-Path $live "godot\.godot\imported\differs.png-$hash.ctex"), 'wip-artifact', $utf8)
    # Absent from the live tree (sparse or deleted WIP): left for the import pass.
    [IO.File]::WriteAllText((Join-Path $mirror 'godot\assets\missing.png.import'), (New-ImportText 'missing.png' '0'), $utf8)
    # Already present in the mirror: untouched.
    [IO.File]::WriteAllText((Join-Path $mirror 'godot\assets\present.png.import'), (New-ImportText 'present.png' '0'), $utf8)
    [IO.File]::WriteAllText((Join-Path $mirror "godot\.godot\imported\present.png-$hash.ctex"), 'mirror-artifact', $utf8)
    [IO.File]::WriteAllText((Join-Path $live 'godot\assets\present.png.import'), (New-ImportText 'present.png' '0'), $utf8)
    [IO.File]::WriteAllText((Join-Path $live "godot\.godot\imported\present.png-$hash.ctex"), 'live-artifact', $utf8)

    $importList = @('godot/assets/same.png.import', 'godot/assets/differs.png.import',
        'godot/assets/missing.png.import', 'godot/assets/present.png.import')
    $plan = Sync-HeadMirrorImportCache -Mirror $mirror -RepoRoot $live -MinFreeGiB 0.001 -ImportPaths $importList -PlanOnly
    Assert-HeadCheckEqual 'plan copies nothing' 0 $plan.CopiedFiles
    Assert-HeadCheckEqual 'plan leaves mirror untouched' $false (Test-Path -LiteralPath (Join-Path $mirror "godot\.godot\imported\same.png-$hash.ctex"))

    $seed = Sync-HeadMirrorImportCache -Mirror $mirror -RepoRoot $live -MinFreeGiB 0.001 -ImportPaths $importList
    $mirrorImported = Join-Path $mirror 'godot\.godot\imported'
    Assert-HeadCheckEqual 'seed copies artifact and md5' 2 $seed.CopiedFiles
    Assert-HeadCheckEqual 'seed needs import for differing and missing' 2 $seed.NeedsImport
    Assert-HeadCheckEqual 'seeded artifact content' 'same-artifact' ([IO.File]::ReadAllText((Join-Path $mirrorImported "same.png-$hash.ctex")))
    Assert-HeadCheckEqual 'seeded md5 content' 'same-md5' ([IO.File]::ReadAllText((Join-Path $mirrorImported "same.png-$hash.md5")))
    Assert-HeadCheckEqual 'differing settings not seeded' $false (Test-Path -LiteralPath (Join-Path $mirrorImported "differs.png-$hash.ctex"))
    Assert-HeadCheckEqual 'present artifact kept' 'mirror-artifact' ([IO.File]::ReadAllText((Join-Path $mirrorImported "present.png-$hash.ctex")))
    Assert-HeadCheckEqual 'no staged leftovers' 0 @(Get-ChildItem -LiteralPath $mirrorImported -Filter '.seed-*' -Force).Count

    $blocked = $false
    try {
        $null = Sync-HeadMirrorImportCache -Mirror $mirror -RepoRoot $live -MinFreeGiB 1000000 -ImportPaths @('godot/assets/differs.png.import')
    }
    catch {
        $blocked = $_.Exception.Message -like '*less than*free*'
    }
    Assert-HeadCheckEqual 'free space guard only trips when copying' $false $blocked
    Remove-Item -LiteralPath (Join-Path $mirrorImported "same.png-$hash.ctex") -Force
    try {
        $null = Sync-HeadMirrorImportCache -Mirror $mirror -RepoRoot $live -MinFreeGiB 1000000 -ImportPaths @('godot/assets/same.png.import')
    }
    catch {
        $blocked = $_.Exception.Message -like '*less than*free*'
    }
    Assert-HeadCheckEqual 'free space guard refuses a seed that would fill the disk' $true $blocked
    Write-Host "head check cache seed: ok"
}
finally {
    if (Test-Path -LiteralPath $fixtureRoot) {
        Remove-Item -LiteralPath $fixtureRoot -Recurse -Force
    }
}

Write-Host "head full check verification: ok"
