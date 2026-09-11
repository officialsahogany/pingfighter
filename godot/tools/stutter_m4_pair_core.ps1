# The CLI owns acquisition/release. This core holds one token across both legs.
. (Join-Path $PSScriptRoot 'stutter_f_external_io_guard.ps1')

function Get-M4PairModes {
    param([ValidateRange(1,3)][int]$Pair)
    if($Pair -eq 2){return @('AFTER','BEFORE')}
    return @('BEFORE','AFTER')
}

function Set-M4ModeAudited {
    param([ValidateSet('BEFORE','AFTER')][string]$Mode)
    Initialize-StutterFNativeIo
    $process=[Diagnostics.Process]::GetCurrentProcess()
    $handle=$process.Handle
    # Compile/initialize and open the handle before the switch interval.
    $watch=[Diagnostics.Stopwatch]::StartNew()
    $before=[StutterF.NativeIo]::ReadCounters($handle)
    [Environment]::SetEnvironmentVariable('STUTTER_M4_BASELINE', $(if($Mode -eq 'BEFORE'){'1'}else{'0'}), 'Process')
    $after=[StutterF.NativeIo]::ReadCounters($handle)
    $watch.Stop()
    $read=[long]($after.ReadBytes-$before.ReadBytes)
    $write=[long]($after.WriteBytes-$before.WriteBytes)
    $rate=($read+$write)/[Math]::Max(0.000000001,$watch.Elapsed.TotalSeconds)
    return [ordered]@{mode=$Mode;baseline=$env:STUTTER_M4_BASELINE;read_bytes=$read;write_bytes=$write;
        elapsed_seconds=$watch.Elapsed.TotalSeconds;logical_bytes_sec=$rate;at_or_above_32mib_sec=($rate -ge 33554432);
        scope='driver process logical IO during environment-only switch; receipt writes excluded';utc=[DateTime]::UtcNow.ToString('o')}
}

function Invoke-M4PairCore {
    param([ValidateRange(1,3)][int]$Pair, [Parameter(Mandatory=$true)][scriptblock]$RunLeg,
        [Parameter(Mandatory=$true)][scriptblock]$RecordSwitch)
    $saved=$env:STUTTER_M4_BASELINE
    try {
        $position=0
        foreach($mode in (Get-M4PairModes -Pair $Pair)){
            $position++
            $audit=Set-M4ModeAudited -Mode $mode
            & $RecordSwitch $position $audit
            & $RunLeg $position $mode
        }
    } finally { $env:STUTTER_M4_BASELINE=$saved }
}
