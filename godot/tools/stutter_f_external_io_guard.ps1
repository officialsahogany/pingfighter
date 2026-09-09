# Logical process IO includes filter pipes as well as disk IO. This detects the
# observed bulk Git/LFS workload; it does not claim to identify every disk user.
$script:stutterFNativeIoSource=Join-Path $PSScriptRoot 'stutter_f_native_io.cs'
$script:stutterFNativeIoInitialized=$false
function Initialize-StutterFNativeIo {
    # The compiled type is immutable for this PowerShell process. Check its
    # source once per script load, not through filesystem IO on every sample.
    if($script:stutterFNativeIoInitialized){return}
    $hash=(Get-FileHash -LiteralPath $script:stutterFNativeIoSource -Algorithm SHA256).Hash
    if('StutterF.NativeIo' -as [type]){
        if([StutterF.NativeIoBuild]::SourceHash -ne $hash){throw 'Native IO source changed; use a fresh PowerShell process'}
    }else{
        $code=[IO.File]::ReadAllText($script:stutterFNativeIoSource)
        $code+="`nnamespace StutterF { public static class NativeIoBuild { public const string SourceHash = `"$hash`"; } }"
        Add-Type -TypeDefinition $code -Language CSharp -ErrorAction Stop
    }
    $script:stutterFNativeIoInitialized=$true
}

function Get-StutterFNativeIoRows {
    param([int]$RemainingMilliseconds)
    [StutterF.NativeIo]::Sample($RemainingMilliseconds)
}

function Get-StutterFExternalIoSample {
    param([AllowEmptyCollection()][object[]]$ProcessRows)
    $watch=[Diagnostics.Stopwatch]::StartNew()
    $sample=[ordered]@{utc=[DateTime]::UtcNow.ToString('o');threshold_bytes_sec=33554432L;processes=@();error=$null;query_msec=0.0;backend='native_process_io';query_budget_msec=3000;observed_processes=@();query_phase='initialization';initialization_msec=0.0;native_msec=0.0}
    $nativeStarted=$null
    try {
        if(-not $PSBoundParameters.ContainsKey('ProcessRows')){
            Initialize-StutterFNativeIo
            $sample.initialization_msec=$watch.Elapsed.TotalMilliseconds
            $sample.backend_sha256=[StutterF.NativeIoBuild]::SourceHash
            $sample.query_phase='native_sample'
            $nativeStarted=$watch.Elapsed.TotalMilliseconds
            $ProcessRows=@(Get-StutterFNativeIoRows -RemainingMilliseconds ([int][Math]::Floor(3000-$watch.Elapsed.TotalMilliseconds)))
            $sample.native_msec=$watch.Elapsed.TotalMilliseconds-$nativeStarted
        }else{
            $sample.backend='injected_process_rows'
        }
        $sample.query_phase='classification'
        foreach($row in $ProcessRows){
            if([string]$row.Name -match '^git(?:-lfs)?(?:#\d+)?$' -and [long]$row.IDProcess -gt 0){
                $rate=[double]$row.IODataBytesPersec
                if($rate -lt 0 -or [double]::IsNaN($rate) -or [double]::IsInfinity($rate)){throw 'Invalid native IO byte rate'}
                $sample.observed_processes+=@{pid=[long]$row.IDProcess;name=[string]$row.Name;io_bytes_sec=$rate;read_delta=$row.ReadDelta;write_delta=$row.WriteDelta;interval_seconds=$row.IntervalSeconds;creation_filetime=$row.CreationFileTime}
                if($rate -ge $sample.threshold_bytes_sec){
                    $sample.processes+=@{pid=[long]$row.IDProcess;name=[string]$row.Name;io_bytes_sec=$rate}
                }
            }
        }
        $sample.query_phase='complete'
    } catch {
        $sample.error=$_.Exception.Message
        if($sample.query_phase -eq 'initialization'){$sample.initialization_msec=$watch.Elapsed.TotalMilliseconds}
        if($sample.query_phase -eq 'native_sample' -and $null -ne $nativeStarted){$sample.native_msec=$watch.Elapsed.TotalMilliseconds-$nativeStarted}
    }
    $sample.query_msec=$watch.Elapsed.TotalMilliseconds
    if($sample.query_msec -ge 3000){$sample.error='Native IO query exceeded 3000ms'}
    return [pscustomobject]$sample
}

function Test-StutterFExternalIoClear {
    param([Parameter(Mandatory=$true)]$Sample)
    return [string]::IsNullOrEmpty([string]$Sample.error) -and @($Sample.processes).Count -eq 0
}
