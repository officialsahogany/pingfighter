$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '../measurement_cpu.ps1')
function Check($Condition, $Name) { if (-not $Condition) { throw "CPU test failed: $Name" } }
function Reject([scriptblock]$Body, $Name) { $rejected = $false; try { & $Body | Out-Null } catch { $rejected = $true }; Check $rejected $Name }
Initialize-MeasurementCpu
$game=[pscustomobject]@{Name='Godot_console.exe';CommandLine='--path D:\main\bosspong\godot';ExecutablePath='E:\Godot.exe'}
Check (Test-MeasurementPlayRow $game) 'interactive Godot player detection'
$game.CommandLine='--headless --path E:\candidate\godot'
Check (-not (Test-MeasurementPlayRow $game)) 'headless is not player'
$game.CommandLine='"--headless" "--path" "E:\candidate\godot"'
Check (-not (Test-MeasurementPlayRow $game)) 'quoted headless runner arguments are not player'
$game.CommandLine='--editor'
Check (-not (Test-MeasurementPlayRow $game)) 'editor is not player'
$game.Name='7k2.exe'; $game.ExecutablePath='F:\sk2kor-distribution\game.exe'
Check (Test-MeasurementPlayRow $game 'AboveNormal') 'SK2 AboveNormal player detection'
Check (-not (Test-MeasurementPlayRow $game 'BelowNormal')) 'SK2 QA is not player'
Check ((Resolve-MeasureCpuMask -ParentMask 4294967295 -LogicalProcessors 32) -eq 4294967295) 'inherit default'
Check ((Resolve-MeasureCpuMask -MeasureCpuSet '0xFFFF0000' -ParentMask 4294967295 -LogicalProcessors 32 -Playing $true) -eq 4294901760) 'upper CCD allowed'
Reject { Resolve-MeasureCpuMask -MeasureCpuSet '0x10001' -ParentMask 4294967295 -LogicalProcessors 32 -Playing $true } 'low CCD playing refusal'
Check ((Resolve-MeasureCpuMask -ParentMask 4294967295 -LogicalProcessors 32 -Playing $true) -eq 4294967295) 'inherit while playing preserves parent mask'
Reject { Resolve-MeasureCpuMask -MeasureCpuSet '0xFFFF' -ParentMask 4294967295 -LogicalProcessors 32 -Playing $true } 'explicit low CCD playing refusal'
foreach ($mask in @('0x0','0x100000000','0xZZ','32')) { Reject { Resolve-MeasureCpuMask -MeasureCpuSet $mask -ParentMask 4294967295 -LogicalProcessors 32 } "invalid $mask" }
$before = [pscustomobject]@{tick=0; busy=@(0L,0L,0L,0L); logical_processors=4; mask=[uint64]3; parent_mask=[uint64]15; parent_id=1; process_id=2; process_started_ticks=3; cpu_seconds=0}
$after = [pscustomobject]@{tick=2*[Diagnostics.Stopwatch]::Frequency; busy=@(20000000L,10000000L,20000000L,20000000L); logical_processors=4; mask=[uint64]3; parent_mask=[uint64]15; parent_id=1; process_id=2; process_started_ticks=3; cpu_seconds=1}
$split = Get-MeasurementCpuSplit $before $after
Check ($split.other_cpu_inside_cores -eq 1 -and $split.other_cpu_outside_cores -eq 2) 'separate CPU sets subtract target only inside'
Check ($split.target_affinity -eq '0x3' -and $split.parent_affinity -eq '0xF') 'mask reporting'
$after.mask = 1
Check ((Get-MeasurementCpuSplit $before $after).status -eq 'unobserved') 'mask drift unknown'
$after.mask = 3; $after.process_started_ticks = 4
Check ((Get-MeasurementCpuSplit $before $after).status -eq 'unobserved') 'PID reuse unknown'
# The actual setter must reject a process we did not spawn.
Reject { Set-MeasurementOwnedAffinity -Process (Get-Process -Id $PID) -ExpectedParentId $PID -Mask 1 -MeasureCpuSet '0x1' } 'foreign process refused'
$myParent=(Get-CimInstance Win32_Process -Filter ('ProcessId='+$PID)).ParentProcessId
Reject { Set-MeasurementOwnedAffinity -Process (Get-Process -Id $PID) -ExpectedParentId $myParent -Mask 1 -MeasureCpuSet '0x1' } 'correct foreign parent does not grant ownership'
$child = $null
try {
    $psi = [Diagnostics.ProcessStartInfo]::new('powershell.exe', '-NoProfile -Command "Start-Sleep -Seconds 30"')
    $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true
    $child = [Diagnostics.Process]::Start($psi)
    $parentMask = [MeasurementCpuNative]::Mask($PID)
    $got = Set-MeasurementOwnedAffinity -Process $child -ExpectedParentId $PID -Mask $parentMask -MeasureCpuSet 'inherit'
    Check ($got -eq ('0x{0:X}' -f $parentMask)) 'real child inherits parent without setter'
    $a = Get-MeasurementCpuPoint -ProcessId $child.Id
    Start-Sleep -Milliseconds 250
    $b = Get-MeasurementCpuPoint -ProcessId $child.Id
    $real = Get-MeasurementCpuSplit $a $b
    Check ($real.status -eq 'observed' -and $real.logical_processors -eq [MeasurementCpuNative]::Count()) 'native locale-independent counters'
    Check ($real.parent_affinity -eq $got -and $real.target_affinity -eq $got) 'real parent/child masks'
    Write-Output ('CPU_NATIVE_SAMPLE ' + ($real | ConvertTo-Json -Compress))
    [void]$child.ProcessorAffinity # cache the inherited mask on this object
    $single=[uint64]1
    if ([MeasurementCpuNative]::Count() -ge 32) { $single=[uint64]65536 }
    while (($parentMask -band $single) -eq 0) { $single=$single -shl 1; if (-not $single) { throw 'No test CPU available' } }
    $explicit='0x{0:X}' -f $single
    Check ((Set-MeasurementOwnedAffinity -Process $child -ExpectedParentId $PID -Mask $single -MeasureCpuSet $explicit) -eq $explicit) 'real explicit mask applies only to owned child'
    Check ([MeasurementCpuNative]::Mask($PID) -eq $parentMask) 'parent affinity unchanged'
    Check (Test-MeasurementEngineMask -Process $child -Mask $single) 'live engine check reads the refreshed mask'
    Reject { Test-MeasurementEngineMask -Process $child -Mask $parentMask } 'live engine mask drift is still detected'
} finally { if ($child -and -not $child.HasExited) { $child.Kill(); $child.WaitForExit() }; if ($child) { $child.Dispose() } }
# An engine that exits between the runner's loop test and the per-second
# mask read ends the check instead of failing the leg (2026-10-16 race).
$short = $null
try {
    $psi = [Diagnostics.ProcessStartInfo]::new('cmd.exe', '/c exit 0')
    $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true
    $short = [Diagnostics.Process]::Start($psi)
    $short.WaitForExit()
    Check (-not (Test-MeasurementEngineMask -Process $short -Mask ([MeasurementCpuNative]::Mask($PID)))) 'exited engine ends the mask check'
    # The held handle keeps the PID from being reused, so this reverse leg is
    # deterministic: the old per-PID read fails once the engine has exited.
    Reject { [MeasurementCpuNative]::Mask($short.Id) } 'per-PID read after exit fails (the guarded race)'
} finally { if ($short) { $short.Dispose() } }
Write-Output 'MEASUREMENT_CPU_TESTS exit=0'
