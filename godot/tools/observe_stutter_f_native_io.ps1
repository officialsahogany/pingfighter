param(
    [Parameter(Mandatory=$true)][string]$OutputDirectory,
    [ValidateRange(2100,86400)][int]$DurationSeconds=2105
)
$ErrorActionPreference='Stop'
$caller=[Diagnostics.Process]::GetCurrentProcess()
$oldPriority=$caller.PriorityClass
$writer=$null
try {
    $caller.PriorityClass='BelowNormal'
    if($caller.PriorityClass -ne 'BelowNormal'){throw 'BelowNormal priority required'}
    . (Join-Path $PSScriptRoot 'stutter_f_external_io_guard.ps1')
    New-Item -ItemType Directory -Path $OutputDirectory -Force | Out-Null
    $stamp=Get-Date -Format 'yyyyMMdd_HHmmss'
    $prefix=Join-Path $OutputDirectory "native_${PID}_$stamp"
    $writer=[IO.StreamWriter]::new("$prefix.jsonl",$false,[Text.UTF8Encoding]::new($false))
    $writer.AutoFlush=$true
    $start=[DateTime]::UtcNow
    $watch=[Diagnostics.Stopwatch]::StartNew()
    $count=0; $errors=0; $busy=0; $maximum=0.0
    $sourceHash=(Get-FileHash -LiteralPath (Join-Path $PSScriptRoot 'stutter_f_native_io.cs') -Algorithm SHA256).Hash
    $guardHash=(Get-FileHash -LiteralPath (Join-Path $PSScriptRoot 'stutter_f_external_io_guard.ps1') -Algorithm SHA256).Hash
    Write-Output "N1_NATIVE_START pid=$PID utc=$($start.ToString('o')) duration_seconds=$DurationSeconds source_sha256=$sourceHash guard_sha256=$guardHash raw=$prefix.jsonl"
    while($watch.Elapsed.TotalSeconds -lt $DurationSeconds){
        $sample=Get-StutterFExternalIoSample
        $count++
        if(-not [string]::IsNullOrEmpty([string]$sample.error)){$errors++}
        if(@($sample.processes).Count -gt 0){$busy++}
        $maximum=[Math]::Max($maximum,$sample.query_msec)
        $row=[ordered]@{sequence=$count;elapsed_seconds=$watch.Elapsed.TotalSeconds;gate_clear=(Test-StutterFExternalIoClear $sample);sample=$sample}
        $writer.WriteLine(($row | ConvertTo-Json -Depth 8 -Compress))
        if($count -eq 1 -or $count%25 -eq 0 -or $sample.error){
            Write-Output "N1_NATIVE_SAMPLE n=$count elapsed=$([Math]::Round($watch.Elapsed.TotalSeconds,1)) query_msec=$([Math]::Round($sample.query_msec,1)) errors=$errors busy_samples=$busy"
        }
        Start-Sleep -Milliseconds 1000
    }
    $endSourceHash=(Get-FileHash -LiteralPath (Join-Path $PSScriptRoot 'stutter_f_native_io.cs') -Algorithm SHA256).Hash
    $endGuardHash=(Get-FileHash -LiteralPath (Join-Path $PSScriptRoot 'stutter_f_external_io_guard.ps1') -Algorithm SHA256).Hash
    $receipt=[ordered]@{started_utc=$start.ToString('o');ended_utc=[DateTime]::UtcNow.ToString('o');elapsed_seconds=$watch.Elapsed.TotalSeconds;samples=$count;query_failures=$errors;busy_samples=$busy;maximum_query_msec=$maximum;source_sha256=$sourceHash;guard_sha256=$guardHash;source_unchanged=($sourceHash -eq $endSourceHash -and $guardHash -eq $endGuardHash);priority=[string]$caller.PriorityClass;raw="$prefix.jsonl"}
    $receipt | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath "$prefix.receipt.json" -Encoding UTF8
    if($errors -gt 0){throw "N1 native observation failed: $errors query failures; all samples retained"}
    if(-not $receipt.source_unchanged){throw 'N1 observation source changed; run is not an acceptance receipt'}
    Write-Output "N1_NATIVE_OBSERVATION: ok samples=$count elapsed_seconds=$($watch.Elapsed.TotalSeconds) max_query_msec=$maximum receipt=$prefix.receipt.json"
} finally {
    if($writer){$writer.Dispose()}
    $caller.PriorityClass=$oldPriority
}
