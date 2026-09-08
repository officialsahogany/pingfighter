# Logical process IO includes filter pipes as well as disk IO. This detects the
# observed bulk Git/LFS workload; it does not claim to identify every disk user.
function Get-StutterFExternalIoSample {
    param([AllowEmptyCollection()][object[]]$ProcessRows)
    $watch=[Diagnostics.Stopwatch]::StartNew()
    $sample=[ordered]@{utc=[DateTime]::UtcNow.ToString('o');threshold_bytes_sec=33554432L;processes=@();error=$null;query_msec=0.0}
    try {
        if(-not $PSBoundParameters.ContainsKey('ProcessRows')){
            $ProcessRows=@(Get-CimInstance Win32_PerfFormattedData_PerfProc_Process -Filter "Name LIKE 'git%'" -OperationTimeoutSec 3 -ErrorAction Stop)
        }
        foreach($row in $ProcessRows){
            if([string]$row.Name -match '^git(?:-lfs)?(?:#\d+)?$' -and [long]$row.IDProcess -gt 0 -and [long]$row.IODataBytesPersec -ge $sample.threshold_bytes_sec){
                $sample.processes+=@{pid=[long]$row.IDProcess;name=[string]$row.Name;io_bytes_sec=[long]$row.IODataBytesPersec}
            }
        }
    } catch {$sample.error=$_.Exception.Message}
    $sample.query_msec=$watch.Elapsed.TotalMilliseconds
    return [pscustomobject]$sample
}

function Test-StutterFExternalIoClear {
    param([Parameter(Mandatory=$true)]$Sample)
    return [string]::IsNullOrEmpty([string]$Sample.error) -and @($Sample.processes).Count -eq 0
}
