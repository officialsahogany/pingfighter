# Default is preview. Apply only a reviewed manifest within the explicit project.
param(
    [Parameter(Mandatory = $true)][string]$ProjectPath,
    [Parameter(Mandatory = $true)][string]$Manifest,
    [switch]$Apply
)
$ErrorActionPreference = 'Stop'
$process = [Diagnostics.Process]::GetCurrentProcess()
$priority = $process.PriorityClass
$project = [IO.Path]::GetFullPath($ProjectPath).TrimEnd('\', '/')
$data = Get-Content -LiteralPath $Manifest -Raw -Encoding UTF8 | ConvertFrom-Json
$cache = [IO.Path]::GetFullPath((Join-Path $project '.godot\imported'))
function Assert-PhysicalPath([string]$Path) {
    $current = [IO.Path]::GetFullPath($Path)
    while ($current) {
        if (([IO.File]::GetAttributes($current) -band [IO.FileAttributes]::ReparsePoint) -ne 0) { throw "Reparse point rejected: $current" }
        $parent = [IO.Path]::GetDirectoryName($current)
        if ($parent -eq $current) { break }
        $current = $parent
    }
}
function Assert-NoCacheOwner {
    $owners = @(Get-CimInstance Win32_Process -Filter "Name LIKE 'Godot%'" | Where-Object {
        $_.CommandLine -and $_.CommandLine.Replace('/', '\').IndexOf($project, [StringComparison]::OrdinalIgnoreCase) -ge 0
    })
    if ($owners.Count -gt 0) { throw 'Project has an active Godot process; cache removal deferred' }
}
if ($data.schema -ne 1 -or -not $project.Equals($data.project, [StringComparison]::OrdinalIgnoreCase) -or
    -not $cache.Equals($data.cache, [StringComparison]::OrdinalIgnoreCase)) { throw 'Manifest/project boundary mismatch' }
Assert-PhysicalPath $project
Assert-PhysicalPath $cache
foreach ($file in $data.files) {
    if ([IO.Path]::GetFileName($file.name) -ne $file.name -or $file.name -in @('.', '..') -or
        $file.name.IndexOfAny([IO.Path]::GetInvalidFileNameChars()) -ge 0) { throw 'Invalid cache filename' }
    $exact = [IO.Path]::GetFullPath((Join-Path $cache $file.name))
    if (-not $exact.Equals($file.path, [StringComparison]::OrdinalIgnoreCase) -or (Split-Path $exact -Parent) -ne $cache) { throw 'Candidate escapes cache directory' }
    Assert-PhysicalPath $exact
}
Write-Output ("CACHE_CLEANUP_PREVIEW files={0} bytes={1} apply={2}" -f $data.files.Count, $data.candidate_bytes, $Apply)
if (-not $Apply) { return }
$watcher = $null
$subscriptions = @()
$state = [hashtable]::Synchronized(@{ Changed = $false })
$deleted = [Collections.Generic.List[object]]::new()
$drive = [IO.DriveInfo]::new([IO.Path]::GetPathRoot($project))
$before = $drive.AvailableFreeSpace
try {
    $process.PriorityClass = [Diagnostics.ProcessPriorityClass]::BelowNormal
    Assert-NoCacheOwner
    # Any source/import/code activity cancels the remaining deletion batch.
    $watcher = [IO.FileSystemWatcher]::new($project, '*')
    $watcher.IncludeSubdirectories = $true
    $watcher.InternalBufferSize = 65536
    foreach ($eventName in @('Changed', 'Created', 'Deleted', 'Renamed', 'Error')) {
        $subscriptions += Register-ObjectEvent -InputObject $watcher -EventName $eventName -MessageData $state -Action {
            if ($Event.SourceEventArgs -is [IO.ErrorEventArgs] -or
                $Event.SourceEventArgs.FullPath -notmatch '[\\/]\.godot[\\/]') { $Event.MessageData.Changed = $true }
        }
    }
    $watcher.EnableRaisingEvents = $true
    # 재검증은 삭제 직전의 마지막 관문이라 fail closed 여야 한다. `& py -3` 가 아예
    # 실행되지 못하면(런처 부재·디스크 고갈 등) $LASTEXITCODE 는 직전 성공값 0 을
    # 그대로 들고 있어서 이 관문이 조용히 통과한다. 2026-09-10 나이틀리가 그 상태로
    # 참조가 남은 캐시를 지웠고, 씰이 "새 참조가 캐시를 보호하지 못했다"로 잡았다.
    # 그래서 호출 전에 센티널로 지우고 실행 여부와 종료 코드를 따로 판정한다.
    $global:LASTEXITCODE = $null
    if ($env:STORAGE_CLEANUP_REVALIDATION_LAUNCH_FAILURE_FIXTURE -eq '1') {
        # 역검증 픽스처: 명령이 실행되지 못한 상태를 그대로 재현한다.
    } else {
        & py -3 (Join-Path $PSScriptRoot 'audit_godot_cache.py') --project $project --manifest $Manifest --verify
    }
    if ($null -eq $LASTEXITCODE) { throw 'Reference revalidation did not run' }
    if ($LASTEXITCODE -ne 0) { throw 'Reference revalidation failed' }
    foreach ($file in $data.files) {
        if ($state.Changed) { throw 'Project changed during cleanup; remaining files preserved' }
        if (($deleted.Count % 50) -eq 0) { Assert-NoCacheOwner }
        Assert-PhysicalPath $file.path
        Assert-PhysicalPath $file.recovery.path
        $current = Get-Item -LiteralPath $file.path
        if ($current.Length -ne $file.bytes -or ([DateTime]::UtcNow - $current.LastWriteTimeUtc).TotalMinutes -lt 60 -or
            (Get-FileHash -LiteralPath $file.path -Algorithm SHA256).Hash -ne $file.sha256 -or
            (Get-FileHash -LiteralPath $file.recovery.path -Algorithm SHA256).Hash -ne $file.recovery.sha256) {
            throw "Candidate/recovery changed: $($file.name)"
        }
        if ($state.Changed) { throw 'Project changed while validating file; remaining files preserved' }
        # Exact files only; no recursive removal and no interpretation as shell code.
        Remove-Item -LiteralPath $file.path -Force -ErrorAction Stop
        $deleted.Add([pscustomobject]@{path=$file.path;bytes=$file.bytes;sha256=$file.sha256})
        if (($deleted.Count % 100) -eq 0) { Write-Output "CACHE_CLEANUP_PROGRESS deleted=$($deleted.Count)" }
    }
    Write-Output "CACHE_CLEANUP_COMPLETE deleted=$($deleted.Count)"
}
finally {
    if ($watcher) { $watcher.EnableRaisingEvents = $false; $watcher.Dispose() }
    foreach ($job in $subscriptions) { Unregister-Event -SourceIdentifier $job.Name -ErrorAction SilentlyContinue; Remove-Job -Job $job -Force -ErrorAction SilentlyContinue }
    $process.PriorityClass = $priority
    [pscustomobject]@{project=$project;free_before=$before;free_after=$drive.AvailableFreeSpace;deleted=@($deleted.ToArray());source_changed=$state.Changed} |
        ConvertTo-Json -Depth 5 | Set-Content -LiteralPath ($Manifest + '.result.json') -Encoding UTF8
}
