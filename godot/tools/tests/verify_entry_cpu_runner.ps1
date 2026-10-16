# Production runner/handshake test with a sleeping native fixture, NOT a Godot performance run.
$ErrorActionPreference='Stop'
$root=Join-Path $env:TEMP ('cpu32_runner_'+[guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($root)
$fixture=Join-Path $root 'Godot_cpu32_fixture.exe'
Add-Type -OutputAssembly $fixture -OutputType ConsoleApplication -TypeDefinition @'
using System;
using System.IO;
using System.Threading;
public class Cpu32EntryFixture {
    public static void Main(string[] args) {
        if(args.Length == 2 && args[0] == "--play-fixture") {
            File.WriteAllText(args[1], "ready");
            Thread.Sleep(90000);
            return;
        }
        string root=Environment.GetEnvironmentVariable("STUTTER_G_PROBE_OUTPUT");
        foreach(string mark in new[]{"confirm","warmup"}) {
            File.WriteAllText(Path.Combine(root,mark+".marker"),"fixture");
            var until=DateTime.UtcNow.AddSeconds(20);
            while(!File.Exists(Path.Combine(root,mark+".ack"))) { if(DateTime.UtcNow>until) Environment.Exit(4); Thread.Sleep(5); }
            Thread.Sleep(250);
        }
        File.WriteAllText(Path.Combine(root,"loading.json"), "{\"reason\":\"boot_warmup_finished\",\"poll_selection_to_warmup_ms\":250,\"frame_count\":2,\"boot_diagnostics\":{\"empty_work_frames\":0,\"marker_ack_confirm\":true,\"marker_ack_warmup\":true,\"substeps\":{}}}");
        Console.WriteLine("floor1_identity map_seed=460283828 opening_variant=podo");
        Console.WriteLine("stutter_g_loading_probe: ok");
    }
}
'@
$runner=Join-Path $PSScriptRoot '../run_entry_loading_budget.ps1'
$count=[Environment]::ProcessorCount
$explicit=if($count -ge 32){'0x10000'}else{'0x1'}
$calls=@{n=0}
foreach($mask in @('inherit',$explicit,'0x0')) {
    $out=Join-Path $root $mask
    & $runner -GodotExe $fixture -ProjectPath $root -OutputRoot $out -HistoryPath (Join-Path $root 'history.jsonl') -Legs 1 -KeepRuns 0 -MeasureCpuSet $mask -MeasurementGuard { param([int[]]$EngineIds=@()) $calls.n++ } | Out-Null
    $code=$LASTEXITCODE
    $row=[IO.File]::ReadAllText((Join-Path $out 'leg1/leg.json')) | ConvertFrom-Json
    if($mask -eq '0x0') {
        if($code -ne 3 -or $row.ok -or $row.applied_affinity) { throw 'Invalid mask failed to reject before launch' }
    } else {
        if($code -ne 0 -or -not $row.ok -or $null -eq $row.other_cpu_cores -or $row.cpu_set.status -ne 'observed') { throw ('Runner CPU fixture failed: '+($row | ConvertTo-Json -Depth 5 -Compress)) }
        if($mask -eq 'inherit' -and $row.applied_affinity -ne $row.launcher_parent_affinity) { throw 'Inherited runner affinity differs' }
        if($mask -ne 'inherit' -and $row.applied_affinity -ne $mask) { throw 'Explicit runner affinity differs' }
        if($row.logical_processors -ne $count) { throw 'Runner logical count differs' }
    }
}
if($calls.n -lt 5) { throw 'Nested runner guard did not run' }
# A sleeping process with an interactive Godot name exercises real process
# discovery and the production runner. It does not launch a game or CPU load.
$player=$null
try {
    $ready=Join-Path $root 'play_ready'
    $psi=[Diagnostics.ProcessStartInfo]::new($fixture, ('--play-fixture "{0}"' -f $ready))
    $psi.UseShellExecute=$false; $psi.CreateNoWindow=$true
    $player=[Diagnostics.Process]::Start($psi)
    $player.PriorityClass='BelowNormal'
    $deadline=[DateTime]::UtcNow.AddSeconds(10)
    while(-not (Test-Path $ready)) {
        if($player.HasExited -or [DateTime]::UtcNow -gt $deadline) { throw 'Play fixture did not become ready' }
        Start-Sleep -Milliseconds 25
    }
    foreach($mask in @('inherit','0xFFFF')) {
        $out=Join-Path $root ('playing_'+$mask)
        & $runner -GodotExe $fixture -ProjectPath $root -OutputRoot $out -HistoryPath (Join-Path $root 'history.jsonl') -Legs 1 -KeepRuns 0 -MeasureCpuSet $mask | Out-Null
        $code=$LASTEXITCODE
        $row=[IO.File]::ReadAllText((Join-Path $out 'leg1/leg.json')) | ConvertFrom-Json
        if($mask -eq 'inherit') {
            if($code -ne 0 -or -not $row.ok -or $row.applied_affinity -ne $row.launcher_parent_affinity) {
                throw ('R1 inherit while playing failed: '+($row | ConvertTo-Json -Depth 5 -Compress))
            }
        } elseif($code -ne 3 -or $row.ok -or $row.applied_affinity -or $row.reason -notmatch 'playing') {
            throw 'R1 explicit low mask while playing did not reject before launch'
        }
        if(-not $row.playing_at_launch -or $row.play_process_ids -notcontains $player.Id) { throw 'Play fixture state was not recorded' }
    }
} finally {
    if($player -and -not $player.HasExited) { $player.Kill(); $player.WaitForExit() }
    if($player) { $player.Dispose() }
}
Write-Output ('CPU32_RUNNER_FIXTURE_EVIDENCE '+$root)
Write-Output 'ENTRY_CPU_RUNNER_TESTS exit=0 native_fixture_only=true'
