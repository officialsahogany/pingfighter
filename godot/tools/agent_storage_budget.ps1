function Get-AgentStorageBudget {
    param([long]$AvailableBytes, [long]$EstimatedBytes, [long]$ReserveBytes)
    if ($AvailableBytes -lt 0 -or $EstimatedBytes -lt 0 -or $ReserveBytes -lt 0) { throw 'Storage budget values must be nonnegative' }
    [pscustomobject]@{AvailableBytes=$AvailableBytes;EstimatedBytes=$EstimatedBytes;ReserveBytes=$ReserveBytes;
        RemainingBytes=($AvailableBytes-$EstimatedBytes);Allowed=($AvailableBytes-$EstimatedBytes -ge $ReserveBytes)}
}

function Get-AgentStorageSample {
    $drives = @{}
    foreach ($letter in @('C:\', 'D:\')) {
        if (Test-Path -LiteralPath $letter) { $drives[$letter] = [IO.DriveInfo]::new($letter).AvailableFreeSpace }
    }
    $pagefile = Get-Item -LiteralPath 'C:\pagefile.sys' -Force -ErrorAction SilentlyContinue
    if ($drives.ContainsKey('C:\') -and $drives['C:\'] -lt 30GB) { Write-Warning 'C: free space is below 30 GiB; distinguish pagefile growth from task files.' }
    [pscustomobject]@{utc=[datetime]::UtcNow.ToString('o');free_bytes=$drives;pagefile_length_bytes=$(if ($pagefile) { $pagefile.Length } else { $null })}
}

function Get-AgentCheckoutEstimate {
    param([string]$RepositoryRoot, [string]$Head='HEAD', [long]$AllocationUnit=131072)
    $bytes = & py -3 (Join-Path $PSScriptRoot 'estimate_agent_checkout.py') --repository $RepositoryRoot --head $Head --allocation-unit $AllocationUnit
    if ($LASTEXITCODE -ne 0) { throw 'Cannot estimate checkout payloads' }
    return [long]$bytes
}

function Get-AgentCacheCopyEstimate {
    param([string]$SourceImportedRoot, [string]$RetainedImportedRoot = '', [long]$AllocationUnit = 131072)
    if ($AllocationUnit -le 0) { throw 'Cache allocation unit must be positive' }
    [long]$growth = 0
    [long]$staging = 0
    $retainedCount = 0
    $sourceCount = 0
    if (Test-Path -LiteralPath $SourceImportedRoot -PathType Container) {
        foreach ($source in Get-ChildItem -LiteralPath $SourceImportedRoot -File) {
            if (($source.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) { throw 'Linked source cache artifact cannot be budgeted' }
            [long]$sourceBytes = [Math]::Ceiling($source.Length / [double]$AllocationUnit) * $AllocationUnit
            [long]$retainedBytes = 0
            if (-not [string]::IsNullOrWhiteSpace($RetainedImportedRoot)) {
                $target = Join-Path $RetainedImportedRoot $source.Name
                if (Test-Path -LiteralPath $target -PathType Leaf) {
                    $item = Get-Item -LiteralPath $target
                    if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) { throw 'Linked retained cache artifact cannot be budgeted' }
                    $retainedBytes = [long]([Math]::Ceiling($item.Length / [double]$AllocationUnit) * $AllocationUnit)
                    # Even same-size corruption can require replacement. Copies
                    # are sequential, so reserve one largest staging artifact.
                    $staging = [Math]::Max($staging, $sourceBytes)
                    $retainedCount += 1
                }
            }
            $growth += [Math]::Max(0, $sourceBytes - $retainedBytes)
            $sourceCount += 1
        }
    }
    [pscustomobject]@{EstimatedAdditionalBytes=($growth+$staging);GrowthBytes=$growth;ReplacementStagingBytes=$staging;
        SourceArtifacts=$sourceCount;RetainedArtifacts=$retainedCount}
}

function Assert-AgentStorageBudget {
    param([string]$Destination, [long]$EstimatedBytes, [double]$ReserveGiB=80)
    $drive = [IO.DriveInfo]::new([IO.Path]::GetPathRoot([IO.Path]::GetFullPath($Destination)))
    $budget = Get-AgentStorageBudget -AvailableBytes $drive.AvailableFreeSpace -EstimatedBytes $EstimatedBytes -ReserveBytes ([long]($ReserveGiB * 1GB))
    if (-not $budget.Allowed) { throw "Insufficient storage for new copy: estimated=$EstimatedBytes remaining=$($budget.RemainingBytes) reserve=$($budget.ReserveBytes)" }
    return $budget
}
