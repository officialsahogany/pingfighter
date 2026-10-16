#requires -Version 5.1
# Seals the entry loading budget decisions (entry_loading_budget_core.ps1)
# without Godot: medians, contention classes, headroom warnings, verdicts,
# budget file validation, history keys, the verdict line and the Win32
# window counters. docs/entry_loading_budget.md owns the policy.
$ErrorActionPreference = "Stop"

. (Join-Path $PSScriptRoot "..\entry_loading_budget_core.ps1")

function Assert-EntryLoadingEqual {
    param([string]$Label, $Expected, $Actual)
    if ($Expected -ne $Actual) {
        throw "$Label expected '$Expected', got '$Actual'"
    }
}

function New-EntryLoadingTestBudget {
    param($Cpu = $null, $Read = $null, $Wall = $null, $BaseCpu = $null, $BaseRead = $null, $BaseWall = $null)
    return [pscustomobject]@{
        schema = 1
        noise_margin = [pscustomobject]@{ read_mib = 0.05; quiet_cpu_seconds = 0.15; quiet_wall_seconds = 0.2 }
        baseline = [pscustomobject]@{ read_mib = $BaseRead; quiet_cpu_seconds = $BaseCpu; quiet_wall_seconds = $BaseWall }
        budgets = [pscustomobject]@{ read_mib = $Read; quiet_cpu_seconds = $Cpu; quiet_wall_seconds = $Wall }
    }
}

function New-EntryLoadingTestLeg {
    param([bool]$Ok = $true, $Cpu = 20.0, $Read = 800.0, $Wall = 40.0, [string]$Contention = 'quiet')
    return [pscustomobject]@{ ok = $Ok; cpu_seconds = $Cpu; main_cpu_seconds = $Cpu * 0.6; worker_cpu_seconds = $Cpu * 0.4
        read_mib = $Read; wall_seconds = $Wall; step_work_seconds = 10.0; contention = $Contention }
}

# Medians ignore nulls and NaN.
Assert-EntryLoadingEqual 'odd median' 2.0 (Get-EntryLoadingMedian @(3, 1, 2))
Assert-EntryLoadingEqual 'even median' 2.5 (Get-EntryLoadingMedian @(4, 1, 3, 2))
Assert-EntryLoadingEqual 'empty median' $null (Get-EntryLoadingMedian @())
Assert-EntryLoadingEqual 'null-skipping median' 5.0 (Get-EntryLoadingMedian @($null, 5, [double]::NaN))
Write-Host "entry loading median: ok"

Assert-EntryLoadingEqual 'quiet boundary' 'quiet' (Get-EntryLoadingContentionClass -OtherCpuCores 1.6 -OtherIoMibPerSec 2)
Assert-EntryLoadingEqual 'cpu contended boundary' 'contended' (Get-EntryLoadingContentionClass -OtherCpuCores 1.6001 -OtherIoMibPerSec 2)
Assert-EntryLoadingEqual 'io contended' 'contended' (Get-EntryLoadingContentionClass -OtherCpuCores 0.8 -OtherIoMibPerSec 50)
Assert-EntryLoadingEqual 'unknown' 'unknown' (Get-EntryLoadingContentionClass -OtherCpuCores $null -OtherIoMibPerSec 2)
Assert-EntryLoadingEqual '32 CPUs old 7.5 percent was quiet' $true ((2.4 / 32 * 100) -le 10)
Assert-EntryLoadingEqual '32 CPUs 2.4 cores is contended' 'contended' (Get-EntryLoadingContentionClass -OtherCpuCores 2.4 -OtherIoMibPerSec 2)
Write-Host "entry loading contention class: ok"

Assert-EntryLoadingEqual 'half headroom' 107.5 (Get-EntryLoadingWarnThreshold -Budget 115 -Baseline 100)
Assert-EntryLoadingEqual 'no baseline' 90.0 (Get-EntryLoadingWarnThreshold -Budget 100 -Baseline $null)
Assert-EntryLoadingEqual 'baseline above budget falls back' 90.0 (Get-EntryLoadingWarnThreshold -Budget 100 -Baseline 120)
Assert-EntryLoadingEqual 'no budget' $null (Get-EntryLoadingWarnThreshold -Budget $null -Baseline 100)
Assert-EntryLoadingEqual 'red' 'RED' (Get-EntryLoadingMetricVerdict -Value 120 -Budget 115 -WarnThreshold 107.5)
Assert-EntryLoadingEqual 'warn' 'WARN' (Get-EntryLoadingMetricVerdict -Value 110 -Budget 115 -WarnThreshold 107.5)
Assert-EntryLoadingEqual 'green' 'GREEN' (Get-EntryLoadingMetricVerdict -Value 105 -Budget 115 -WarnThreshold 107.5)
Assert-EntryLoadingEqual 'at budget is not red' 'WARN' (Get-EntryLoadingMetricVerdict -Value 115 -Budget 115 -WarnThreshold 107.5)
Assert-EntryLoadingEqual 'na' 'NA' (Get-EntryLoadingMetricVerdict -Value $null -Budget 115 -WarnThreshold 107.5)
Assert-EntryLoadingEqual 'unbudgeted' 'UNBUDGETED' (Get-EntryLoadingMetricVerdict -Value 100 -Budget $null -WarnThreshold $null)
Write-Host "entry loading metric verdict: ok"

$legs = @(
    (New-EntryLoadingTestLeg -Cpu 20 -Read 800),
    (New-EntryLoadingTestLeg -Cpu 21 -Read 800),
    (New-EntryLoadingTestLeg -Cpu 22 -Read 801)
)
$unbudgeted = Get-EntryLoadingSummary -Legs $legs -Budget (New-EntryLoadingTestBudget) -RequiredLegs 2
Assert-EntryLoadingEqual 'unbudgeted verdict' 'UNBUDGETED' $unbudgeted.verdict
Assert-EntryLoadingEqual 'suggested quiet cpu rounds up to 0.1s' 24.2 $unbudgeted.suggested_budgets.quiet_cpu_seconds
Assert-EntryLoadingEqual 'suggested read rounds up to 1 MiB' 840.0 $unbudgeted.suggested_budgets.read_mib
Assert-EntryLoadingEqual 'suggested quiet wall' 48.0 $unbudgeted.suggested_budgets.quiet_wall_seconds

$budgeted = New-EntryLoadingTestBudget -Cpu 23 -Read 840 -BaseCpu 20 -BaseRead 800
$green = Get-EntryLoadingSummary -Legs $legs -Budget $budgeted -RequiredLegs 2
Assert-EntryLoadingEqual 'green verdict' 'GREEN' $green.verdict
Assert-EntryLoadingEqual 'green quiet cpu median' 21.0 $green.values.quiet_cpu_seconds
Assert-EntryLoadingEqual 'report-only worker cpu median' 8.4 ([Math]::Round($green.values.worker_cpu_seconds, 6))
Assert-EntryLoadingEqual 'unbudgeted quiet wall stays neutral' 'UNBUDGETED' $green.verdicts.quiet_wall_seconds

$redLegs = @((New-EntryLoadingTestLeg -Cpu 25), (New-EntryLoadingTestLeg -Cpu 26), (New-EntryLoadingTestLeg -Cpu 24))
Assert-EntryLoadingEqual 'red verdict' 'RED' (Get-EntryLoadingSummary -Legs $redLegs -Budget $budgeted -RequiredLegs 2).verdict

# Contended CPU is report-only: a 4x CPU swing under other sessions' load must
# neither turn RED nor be judged; read bytes still are.
$contended = @((New-EntryLoadingTestLeg -Cpu 90 -Contention 'contended'), (New-EntryLoadingTestLeg -Cpu 95 -Contention 'contended'),
    (New-EntryLoadingTestLeg -Cpu 99 -Contention 'contended'))
$contendedSummary = Get-EntryLoadingSummary -Legs $contended -Budget $budgeted -RequiredLegs 2
Assert-EntryLoadingEqual 'contended verdict judged on read only' 'GREEN' $contendedSummary.verdict
Assert-EntryLoadingEqual 'contended quiet cpu is NA' 'NA' $contendedSummary.verdicts.quiet_cpu_seconds
Assert-EntryLoadingEqual 'contended cpu still reported' 95.0 $contendedSummary.values.cpu_seconds
$contendedRead = @((New-EntryLoadingTestLeg -Read 900 -Contention 'contended'), (New-EntryLoadingTestLeg -Read 901 -Contention 'contended'))
Assert-EntryLoadingEqual 'read is judged under contention' 'RED' (Get-EntryLoadingSummary -Legs $contendedRead -Budget $budgeted -RequiredLegs 2).verdict

$warnLegs = @((New-EntryLoadingTestLeg -Read 825), (New-EntryLoadingTestLeg -Read 826), (New-EntryLoadingTestLeg -Read 824))
$warn = Get-EntryLoadingSummary -Legs $warnLegs -Budget $budgeted -RequiredLegs 2
Assert-EntryLoadingEqual 'warn verdict' 'WARN' $warn.verdict
Assert-EntryLoadingEqual 'warn metric' 'WARN' $warn.verdicts.read_mib

$failedLegs = @((New-EntryLoadingTestLeg), (New-EntryLoadingTestLeg -Ok $false), (New-EntryLoadingTestLeg -Ok $false))
Assert-EntryLoadingEqual 'incomplete verdict' 'INCOMPLETE' (Get-EntryLoadingSummary -Legs $failedLegs -Budget $budgeted -RequiredLegs 2).verdict

$quietLegs = @(
    (New-EntryLoadingTestLeg -Wall 30 -Cpu 18 -Contention 'quiet'),
    (New-EntryLoadingTestLeg -Wall 34 -Cpu 22 -Contention 'quiet'),
    (New-EntryLoadingTestLeg -Wall 90 -Cpu 60 -Contention 'contended')
)
$quietSummary = Get-EntryLoadingSummary -Legs $quietLegs -Budget $budgeted
Assert-EntryLoadingEqual 'quiet wall uses quiet legs only' 32.0 $quietSummary.values.quiet_wall_seconds
Assert-EntryLoadingEqual 'quiet cpu uses quiet legs only' 20.0 $quietSummary.values.quiet_cpu_seconds
$oneQuiet = @((New-EntryLoadingTestLeg -Wall 30 -Contention 'quiet'), (New-EntryLoadingTestLeg -Wall 90 -Contention 'contended'),
    (New-EntryLoadingTestLeg -Wall 95 -Contention 'unknown'))
$oneQuietSummary = Get-EntryLoadingSummary -Legs $oneQuiet -Budget $budgeted
Assert-EntryLoadingEqual 'one quiet leg is not enough for wall' $null $oneQuietSummary.values.quiet_wall_seconds
Assert-EntryLoadingEqual 'one quiet leg is not enough for cpu' $null $oneQuietSummary.values.quiet_cpu_seconds

$ratchet = Get-EntryLoadingSummary -Legs $legs -Budget (New-EntryLoadingTestBudget -Cpu 35 -Read 840 -BaseCpu 30 -BaseRead 800)
Assert-EntryLoadingEqual 'improvement beyond noise is flagged' 'quiet_cpu_seconds' ($ratchet.improved -join ',')
Write-Host "entry loading summary: ok"

$fixtureRoot = Join-Path ([IO.Path]::GetTempPath()) ("entry_loading_budget_verify_" + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $fixtureRoot | Out-Null
try {
    $realBudget = Read-EntryLoadingBudget -Path (Join-Path $PSScriptRoot '..\entry_loading_budget.json')
    Assert-EntryLoadingEqual 'committed budget fixture character' 'smasher' $realBudget.fixture.character
    $badBudgetPath = Join-Path $fixtureRoot 'bad_budget.json'
    $badBudget = [ordered]@{
        schema = 1
        noise_margin = [ordered]@{ read_mib = 0.05; quiet_cpu_seconds = 0.15; quiet_wall_seconds = 0.2 }
        baseline = [ordered]@{ read_mib = $null; quiet_cpu_seconds = 30; quiet_wall_seconds = $null }
        budgets = [ordered]@{ read_mib = $null; quiet_cpu_seconds = 20; quiet_wall_seconds = $null }
    }
    [IO.File]::WriteAllText($badBudgetPath, ($badBudget | ConvertTo-Json -Depth 4))
    $rejected = $false
    try { $null = Read-EntryLoadingBudget -Path $badBudgetPath } catch { $rejected = $_.Exception.Message -like '*exceeds*' }
    Assert-EntryLoadingEqual 'baseline above budget is rejected' $true $rejected
    $badBudget.Remove('baseline')
    [IO.File]::WriteAllText($badBudgetPath, ($badBudget | ConvertTo-Json -Depth 4))
    $rejected = $false
    try { $null = Read-EntryLoadingBudget -Path $badBudgetPath } catch { $rejected = $_.Exception.Message -like '*missing*' }
    Assert-EntryLoadingEqual 'missing baseline section is rejected' $true $rejected
    Write-Host "entry loading budget file: ok"

    $historyPath = Join-Path $fixtureRoot 'history.jsonl'
    $fixture = [ordered]@{ character = 'smasher'; stage = 1; renderer = 'headless'; dwell_seconds = 1 }
    $lines = @(
        ([ordered]@{ schema = 1; source = 'head-lane'; head = 'aaaaaaaaa1'; fixture = $fixture; observer_flags = @(); verdict = 'GREEN'
            values = [ordered]@{ quiet_cpu_seconds = 20.0; read_mib = 800.0 } } | ConvertTo-Json -Depth 5 -Compress),
        ([ordered]@{ schema = 1; source = 'manual'; head = 'ccccccccc3'; fixture = $fixture; observer_flags = @(); verdict = 'GREEN'
            values = [ordered]@{ quiet_cpu_seconds = 99.0; read_mib = 999.0 } } | ConvertTo-Json -Depth 5 -Compress),
        ([ordered]@{ schema = 1; source = 'head-lane'; head = 'bbbbbbbbb2'; fixture = $fixture; observer_flags = @(); verdict = 'INCOMPLETE'
            values = [ordered]@{ quiet_cpu_seconds = $null; read_mib = $null } } | ConvertTo-Json -Depth 5 -Compress),
        'not json'
    )
    [IO.File]::WriteAllLines($historyPath, $lines)
    $current = [pscustomobject]@{ source = 'head-lane'; head = 'ddddddddd4'; fixture = [pscustomobject]$fixture; observer_flags = @() }
    $previous = Get-EntryLoadingPreviousRecord -HistoryPath $historyPath -Record $current
    Assert-EntryLoadingEqual 'previous record skips other sources and incomplete runs' 'aaaaaaaaa1' $previous.head
    $observed = [pscustomobject]@{ source = 'head-lane'; head = 'x'; fixture = [pscustomobject]$fixture; observer_flags = @('battle_perf_log') }
    Assert-EntryLoadingEqual 'observer flags split history' $null (Get-EntryLoadingPreviousRecord -HistoryPath $historyPath -Record $observed)

    $lineRecord = [pscustomobject]@{ source = 'head-lane'; head = 'ddddddddd4'; fixture = [pscustomobject]@{ character = 'smasher'; renderer = 'headless' }; observer_flags = @() }
    $line = Format-EntryLoadingVerdictLine -Summary $green -Record $lineRecord -Previous $previous
    foreach ($fragment in @('ENTRY_LOADING_BUDGET verdict=GREEN ', 'read=800MiB/840MiB(95%)', 'quiet_cpu=21.0s/23.0s(91%)',
            'quiet_wall=40.0s', 'cpu=21.0s(main=12.6s,workers=8.4s)', 'legs=3/3', 'quiet=3',
            'vs=aaaaaaaaa1 read+0.0% quiet_cpu+5.0%', 'head=ddddddddd4')) {
        if (-not $line.Contains($fragment)) { throw "verdict line lacks '$fragment': $line" }
    }
    $warnLine = Format-EntryLoadingVerdictLine -Summary $warn -Record $lineRecord -Previous $null
    if (-not $warnLine.Contains('read=825MiB/840MiB(98%)[WARN]')) { throw "warn line lacks the metric flag: $warnLine" }
    $suggestLine = Format-EntryLoadingVerdictLine -Summary $unbudgeted -Record $lineRecord -Previous $null
    if (-not $suggestLine.Contains('suggest=read<=840MiB,quiet_cpu<=24.2s,quiet_wall<=48.0s')) { throw "unbudgeted line lacks suggestions: $suggestLine" }
    # A pinned tower seed fixes the floor-1 boss; rolled and pinned runs read
    # different boss sheets, so neither may pick the other as its previous run.
    $pinnedFixture = [ordered]@{ character = 'smasher'; stage = 1; renderer = 'headless'; dwell_seconds = 1; tower_map_seed = 460283828; opening_variant = 'podo' }
    $pinned = [pscustomobject]@{ source = 'head-lane'; head = 'eeeeeeeee5'; fixture = [pscustomobject]$pinnedFixture; observer_flags = @() }
    Assert-EntryLoadingEqual 'pinned seed skips rolled history' $null (Get-EntryLoadingPreviousRecord -HistoryPath $historyPath -Record $pinned)
    [IO.File]::AppendAllLines($historyPath, [string[]]@(([ordered]@{ schema = 1; source = 'head-lane'; head = 'fffffffff6'; fixture = $pinnedFixture
        observer_flags = @(); verdict = 'GREEN'; values = [ordered]@{ quiet_cpu_seconds = 20.0; read_mib = 910.0 } } | ConvertTo-Json -Depth 5 -Compress)))
    Assert-EntryLoadingEqual 'same pinned seed compares' 'fffffffff6' (Get-EntryLoadingPreviousRecord -HistoryPath $historyPath -Record $pinned).head
    Assert-EntryLoadingEqual 'rolled run skips pinned history' 'aaaaaaaaa1' (Get-EntryLoadingPreviousRecord -HistoryPath $historyPath -Record $current).head
    $otherSeed = [pscustomobject]@{ source = 'head-lane'; head = 'x'; observer_flags = @()
        fixture = [pscustomobject]@{ character = 'smasher'; stage = 1; renderer = 'headless'; dwell_seconds = 1; tower_map_seed = 14703256; opening_variant = 'dalji' } }
    Assert-EntryLoadingEqual 'another seed splits history' $null (Get-EntryLoadingPreviousRecord -HistoryPath $historyPath -Record $otherSeed)
    $pinnedLine = Format-EntryLoadingVerdictLine -Summary $green -Record $pinned -Previous $null
    if (-not $pinnedLine.Contains('seed=460283828(podo)')) { throw "pinned verdict line lacks the seed: $pinnedLine" }
    if ($line.Contains('seed=')) { throw "rolled verdict line names a seed: $line" }
    Write-Host "entry loading history and verdict line: ok"

    # Run-folder pruning deletes only marked runner folders, never the
    # current run or anything unmarked under the same root.
    $runsRoot = Join-Path $fixtureRoot 'runs'
    $now = Get-Date
    for ($i = 1; $i -le 5; $i++) {
        $run = New-Item -ItemType Directory -Path (Join-Path $runsRoot ("run{0}" -f $i))
        [IO.File]::WriteAllText((Join-Path $run.FullName 'entry_loading_run.marker'), "run$i")
        New-Item -ItemType Directory -Path (Join-Path $run.FullName 'leg1') | Out-Null
        [IO.File]::WriteAllText((Join-Path $run.FullName 'leg1\loading.json'), '{}')
        $run.LastWriteTimeUtc = $now.ToUniversalTime().AddMinutes(-10 * (6 - $i))
    }
    $unmarked = New-Item -ItemType Directory -Path (Join-Path $runsRoot 'someone_elses_folder')
    $unmarked.LastWriteTimeUtc = $now.ToUniversalTime().AddDays(-30)
    $removed = @(Remove-EntryLoadingOldRuns -Root $runsRoot -Keep 2 -Current (Join-Path $runsRoot 'run1'))
    Assert-EntryLoadingEqual 'pruned count' 2 $removed.Count
    $left = @(Get-ChildItem -LiteralPath $runsRoot -Directory | ForEach-Object { $_.Name } | Sort-Object) -join ','
    Assert-EntryLoadingEqual 'pruning keeps newest, current and unmarked folders' 'run1,run4,run5,someone_elses_folder' $left
    Assert-EntryLoadingEqual 'keep 0 removes nothing' 0 @(Remove-EntryLoadingOldRuns -Root $runsRoot -Keep 0).Count
    Write-Host "entry loading run pruning: ok"

    # Read set: only window lines count; an imported source is charged its
    # .import sidecar, the imported file its real bytes; repeats only count loads.
    $project = Join-Path $fixtureRoot 'project'
    New-Item -ItemType Directory -Path (Join-Path $project 'assets') | Out-Null
    New-Item -ItemType Directory -Path (Join-Path $project '.godot\imported') | Out-Null
    [IO.File]::WriteAllBytes((Join-Path $project 'assets\sheet.png'), (New-Object byte[] 5000))
    [IO.File]::WriteAllBytes((Join-Path $project 'assets\sheet.png.import'), (New-Object byte[] 100))
    $ctex = 'sheet.png-0123456789abcdef0123456789abcdef.bptc.ctex'
    [IO.File]::WriteAllBytes((Join-Path $project ".godot\imported\$ctex"), (New-Object byte[] 3000))
    [IO.File]::WriteAllBytes((Join-Path $project 'logic.gd'), (New-Object byte[] 700))
    [IO.File]::WriteAllBytes((Join-Path $project 'menu_only.tscn'), (New-Object byte[] 9999))
    $readLines = @(
        'Loading resource: res://menu_only.tscn',
        'ENTRY_LOADING_WINDOW confirm',
        'Loading resource: res://assets/sheet.png',
        "Loading resource: res://.godot/imported/$ctex",
        'Loading resource: res://logic.gd',
        'some other verbose line',
        'Loading resource: res://logic.gd',
        'Loading resource: res://missing.tres',
        'ENTRY_LOADING_WINDOW warmup',
        'Loading resource: res://menu_only.tscn'
    )
    $readSet = Get-EntryLoadingReadSet -Lines $readLines -ProjectPath $project
    Assert-EntryLoadingEqual 'read set files' 4 $readSet.files
    Assert-EntryLoadingEqual 'read set bytes (100 import + 3000 ctex + 700 gd + 0 missing)' 3800 $readSet.total_bytes
    Assert-EntryLoadingEqual 'largest row is the imported data' 'sheet.png' $readSet.rows[0].label
    Assert-EntryLoadingEqual 'largest row kind' 'ctex' $readSet.rows[0].kind
    Assert-EntryLoadingEqual 'source line charged as import' 'import' (@($readSet.rows | Where-Object { $_.path -eq 'res://assets/sheet.png' })[0].kind)
    Assert-EntryLoadingEqual 'repeat loads counted once' 2 (@($readSet.rows | Where-Object { $_.path -eq 'res://logic.gd' })[0].loads)
    Assert-EntryLoadingEqual 'by kind ctex' 3000 $readSet.by_kind['ctex']
    Assert-EntryLoadingEqual 'no window means no read set' $null (Get-EntryLoadingReadSet -Lines @('Loading resource: res://logic.gd') -ProjectPath $project)
    Write-Host "entry loading read set: ok"
}
finally {
    if (Test-Path -LiteralPath $fixtureRoot) { Remove-Item -LiteralPath $fixtureRoot -Recurse -Force }
}

$substeps = '{"17_stage_runtime_resources.04_perk_overlay.overlay.fusion": {"frames": 3, "calls": 4, "work_usec": 3000000},
  "17_stage_runtime_resources.04_perk_overlay.icon_renderer": {"frames": 2, "calls": 2, "work_usec": 1000000},
  "13_modules_update_runtime": {"frames": 9, "calls": 9, "work_usec": 2500000}}' | ConvertFrom-Json
$top = @(Get-EntryLoadingTopSubsteps -Substeps $substeps -Count 2)
Assert-EntryLoadingEqual 'top substep' '17_stage_runtime_resources.04_perk_overlay.overlay.fusion' $top[0].label
Assert-EntryLoadingEqual 'top substep count' 2 $top.Count
$grouped = @(Get-EntryLoadingGroupedSubsteps -Substeps $substeps)
Assert-EntryLoadingEqual 'grouped label' '17_stage_runtime_resources.04_perk_overlay' $grouped[0].group
Assert-EntryLoadingEqual 'grouped work' 4000.0 $grouped[0].work_ms
Write-Host "entry loading substeps: ok"

$frequency = [Diagnostics.Stopwatch]::Frequency
$before = [long[]]@(0, 0, 0, 0, 0, 0, 0, 0, 0, 0)
# 2 s engine CPU, 100 MiB read, 10 s window on 16 CPUs (160 s capacity), 140 s idle:
# 20 s busy of which 2 s are the engine -> 18 / 160 = 11.25% other CPU.
$after = [long[]]@(10000000, 10000000, 104857600, 50, 0, 0, 1400000000, 1000000000, 600000000, (10 * $frequency))
$window = Get-EntryLoadingWindowMetrics -Before $before -After $after -OtherIoBytes (200 * 1MB)
Assert-EntryLoadingEqual 'window cpu' 2.0 $window.cpu_seconds
Assert-EntryLoadingEqual 'window read' 100.0 $window.read_mib
Assert-EntryLoadingEqual 'window seconds' 10.0 $window.window_seconds
Assert-EntryLoadingEqual 'window other cpu' 11.25 $window.other_cpu_pct
Assert-EntryLoadingEqual 'window other cores' 1.8 $window.other_cpu_cores
Assert-EntryLoadingEqual 'logical count recorded' ([Environment]::ProcessorCount) $window.logical_processors
Assert-EntryLoadingEqual 'window other io rate' 20.0 $window.other_io_mib_per_sec
Assert-EntryLoadingEqual 'no thread split without main thread samples' $null $window.main_cpu_seconds
$split = Get-EntryLoadingWindowMetrics -Before $before -After $after -OtherIoBytes 0 -MainThreadBefore100ns 5000000 -MainThreadAfter100ns 17000000
Assert-EntryLoadingEqual 'main thread cpu' 1.2 $split.main_cpu_seconds
Assert-EntryLoadingEqual 'worker cpu' 0.8 ([Math]::Round($split.worker_cpu_seconds, 6))
Write-Host "entry loading window metrics: ok"

Initialize-EntryLoadingCounters
$self = [EntryLoadingCounters]::Open($PID)
try {
    if ($self -eq [IntPtr]::Zero) { throw 'OpenProcess failed for the verifier itself' }
    $first = [EntryLoadingCounters]::Snapshot($self)
    $null = [IO.File]::ReadAllBytes((Join-Path $PSScriptRoot '..\entry_loading_budget_core.ps1'))
    $second = [EntryLoadingCounters]::Snapshot($self)
    if ($second[2] -le $first[2]) { throw 'Read transfer counter did not advance after a file read' }
    if ($second[9] -le $first[9]) { throw 'Stopwatch ticks did not advance' }
    $others = [EntryLoadingCounters]::OtherIo([int[]]@($PID))
    if ($others.Count -lt 5) { throw "Other-process I/O map is implausibly small: $($others.Count)" }
    Assert-EntryLoadingEqual 'identical maps have zero delta' 0 ([EntryLoadingCounters]::OtherIoDelta($others, $others))
    $mainThread = [EntryLoadingCounters]::MainThreadId($PID)
    if ($mainThread -eq 0) { throw 'Main thread of the verifier was not found' }
    if ([EntryLoadingCounters]::ThreadCpu100ns($PID, $mainThread) -lt 0) { throw 'Main thread CPU was not readable' }
    Assert-EntryLoadingEqual 'unknown thread id' -1 ([EntryLoadingCounters]::ThreadCpu100ns($PID, -7))
}
finally {
    [EntryLoadingCounters]::Close($self)
}
Write-Host "entry loading win32 counters: ok"

Write-Host "entry loading budget verification: ok"
