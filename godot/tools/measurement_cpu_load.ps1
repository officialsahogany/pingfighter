param([Parameter(Mandatory=$true)][string]$Mask, [ValidateRange(1,64)][int]$Threads=16,
    [ValidateRange(1,1200)][int]$Seconds=1200, [Parameter(Mandatory=$true)][string]$ReadyFile,
    [Parameter(Mandatory=$true)][string]$StopFile)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'measurement_cpu.ps1')
Initialize-MeasurementCpu
# Only this worker itself is changed. Parent owns this process and its stop file.
$maskValue=Resolve-MeasureCpuMask -MeasureCpuSet $Mask -ParentMask ([MeasurementCpuNative]::Mask($PID)) -LogicalProcessors ([MeasurementCpuNative]::Count()) -Playing (@(Get-MeasurementPlayProcesses).Count -gt 0)
[MeasurementCpuNative]::SetOwnedMask($PID,$maskValue)
$self=[Diagnostics.Process]::GetCurrentProcess(); $self.PriorityClass='Normal'
if ([MeasurementCpuNative]::Mask($PID) -ne $maskValue -or $self.PriorityClass -ne 'Normal') { throw 'Load affinity/priority verification failed' }
Add-Type -TypeDefinition @'
using System;
using System.IO;
using System.Diagnostics;
using System.Threading;
public static class Cpu32Load {
    static volatile bool stop;
    public static void Run(int count, int seconds, string path, string ready, string metadata) {
        var threads = new Thread[count];
        stop = false;
        try {
            for (int i=0; i<count; i++) {
                threads[i] = new Thread(() => { double x=0.1; while (!stop) { for(int j=0;j<10000;j++) x=Math.Sqrt(x+1.234); } GC.KeepAlive(x); });
                threads[i].IsBackground = true; threads[i].Start();
            }
            File.WriteAllText(ready, metadata);
            var timer=Stopwatch.StartNew();
            while(timer.Elapsed.TotalSeconds < seconds && !File.Exists(path)) Thread.Sleep(25);
        } finally { stop=true; foreach(var thread in threads) if(thread!=null) thread.Join(); }
    }
}
'@
$metadata=@{pid=$PID; mask=('0x{0:X}' -f $maskValue); threads=$Threads; seconds=$Seconds; priority='Normal'} | ConvertTo-Json -Compress
[Cpu32Load]::Run($Threads,$Seconds,$StopFile,$ReadyFile,$metadata)
