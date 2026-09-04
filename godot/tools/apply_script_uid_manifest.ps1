[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$PathList,
    [string]$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path,
    [string]$SourceRoot,
    [switch]$Apply
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

function Get-NormalizedRoot {
    param([Parameter(Mandatory = $true)][string]$Path)

    return [System.IO.Path]::GetFullPath($Path).TrimEnd(
        [System.IO.Path]::DirectorySeparatorChar,
        [System.IO.Path]::AltDirectorySeparatorChar
    )
}

function Invoke-RepoGit {
    param(
        [Parameter(Mandatory = $true)][string]$Root,
        [Parameter(Mandatory = $true)][string[]]$Arguments,
        [switch]$AllowFailure
    )

    $safeRoot = $Root.Replace("\", "/")
    $previousErrorActionPreference = $ErrorActionPreference
    try {
        $ErrorActionPreference = "Continue"
        $output = & git -c "safe.directory=$safeRoot" -C $Root -c core.quotepath=false @Arguments 2>$null
        $exitCode = $LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = $previousErrorActionPreference
    }
    if (-not $AllowFailure -and $exitCode -ne 0) {
        throw "git failed ($exitCode): git $($Arguments -join ' ')"
    }
    return [pscustomobject]@{
        ExitCode = $exitCode
        Output = @($output)
    }
}

function Get-UidValue {
    param([Parameter(Mandatory = $true)][string]$Path)

    $text = [System.IO.File]::ReadAllText($Path).Trim()
    if ($text -notmatch '^uid://[a-z0-9]+$') {
        throw "Invalid uid sidecar content: $Path"
    }
    return $text
}

$RepoRoot = Get-NormalizedRoot -Path $RepoRoot
if (-not (Test-Path -LiteralPath (Join-Path $RepoRoot "godot\project.godot") -PathType Leaf)) {
    throw "Godot project not found under repository root: $RepoRoot"
}
$PathList = [System.IO.Path]::GetFullPath($PathList)
if (-not (Test-Path -LiteralPath $PathList -PathType Leaf)) {
    throw "Path list not found: $PathList"
}
if (-not [string]::IsNullOrWhiteSpace($SourceRoot)) {
    $SourceRoot = Get-NormalizedRoot -Path $SourceRoot
    if (-not (Test-Path -LiteralPath (Join-Path $SourceRoot "godot\project.godot") -PathType Leaf)) {
        throw "Source Godot project not found: $SourceRoot"
    }
}

$rawPaths = @(
    [System.IO.File]::ReadAllLines($PathList) |
        ForEach-Object { $_.Trim() } |
        Where-Object { -not [string]::IsNullOrWhiteSpace($_) }
)
if ($rawPaths.Count -eq 0) {
    throw "Path list is empty: $PathList"
}

$trackedResult = Invoke-RepoGit -Root $RepoRoot -Arguments @(
    "ls-tree", "-r", "--name-only", "HEAD", "--", "godot"
)
$trackedSet = New-Object "System.Collections.Generic.HashSet[string]" ([System.StringComparer]::Ordinal)
foreach ($trackedPath in $trackedResult.Output) {
    [void]$trackedSet.Add(([string]$trackedPath).Replace("\", "/"))
}

$unique = New-Object "System.Collections.Generic.HashSet[string]" ([System.StringComparer]::Ordinal)
$items = New-Object System.Collections.Generic.List[object]
foreach ($rawPath in $rawPaths) {
    if ([System.IO.Path]::IsPathRooted($rawPath)) {
        throw "Manifest path must be repository-relative: $rawPath"
    }
    if ([System.Management.Automation.WildcardPattern]::ContainsWildcardCharacters($rawPath)) {
        throw "Wildcards are forbidden in manifest paths: $rawPath"
    }
    $path = $rawPath.Replace("\", "/")
    if ($path -match '(^|/)\.godot(/|$)') {
        throw "Paths under .godot are forbidden: $path"
    }
    if ($path -notmatch '^godot/.+\.(gd|gdshader)\.uid$') {
        throw "Only script/shader uid sidecars are allowed: $path"
    }
    if (-not $unique.Add($path)) {
        throw "Duplicate manifest path: $path"
    }

    $sourcePath = $path.Substring(0, $path.Length - 4)
    if (-not $trackedSet.Contains($sourcePath)) {
        throw "Manifest source is not tracked at target HEAD: $sourcePath"
    }
    $targetScript = Join-Path $RepoRoot $sourcePath.Replace("/", "\")
    if (-not (Test-Path -LiteralPath $targetScript -PathType Leaf)) {
        throw "Tracked manifest source is absent in target worktree: $sourcePath"
    }

    $targetUid = Join-Path $RepoRoot $path.Replace("/", "\")
    $copyFrom = $null
    if (-not [string]::IsNullOrWhiteSpace($SourceRoot)) {
        $sourceUid = Join-Path $SourceRoot $path.Replace("/", "\")
        if (-not (Test-Path -LiteralPath $sourceUid -PathType Leaf)) {
            throw "Manifest uid is absent from source root: $path"
        }
        [void](Get-UidValue -Path $sourceUid)
        if (-not (Test-Path -LiteralPath $targetUid -PathType Leaf)) {
            $copyFrom = $sourceUid
        }
        else {
            $sourceHash = (Get-FileHash -LiteralPath $sourceUid -Algorithm SHA256).Hash
            $targetHash = (Get-FileHash -LiteralPath $targetUid -Algorithm SHA256).Hash
            if ($sourceHash -ne $targetHash) {
                throw "Target uid differs from source-root uid: $path"
            }
        }
    }
    elseif (-not (Test-Path -LiteralPath $targetUid -PathType Leaf)) {
        throw "Manifest uid is absent in target; provide -SourceRoot to copy it: $path"
    }

    if (Test-Path -LiteralPath $targetUid -PathType Leaf) {
        [void](Get-UidValue -Path $targetUid)
    }
    $items.Add([pscustomobject]@{
        Path = $path
        TargetUid = $targetUid
        CopyFrom = $copyFrom
        AlreadyTracked = $trackedSet.Contains($path)
    })
}

$copyCount = @($items | Where-Object { $null -ne $_.CopyFrom }).Count
$alreadyTrackedCount = @($items | Where-Object { $_.AlreadyTracked }).Count
$stageCount = $items.Count - $alreadyTrackedCount

if (-not $Apply) {
    Write-Output ("DRY_RUN_OK paths={0} copy={1} stage={2} already_tracked={3} writes=0" -f $items.Count, $copyCount, $stageCount, $alreadyTrackedCount)
    exit 0
}

$copied = 0
foreach ($item in $items) {
    if ($null -ne $item.CopyFrom) {
        $parent = Split-Path -Parent $item.TargetUid
        if (-not (Test-Path -LiteralPath $parent -PathType Container)) {
            throw "Target source directory is unexpectedly absent: $parent"
        }
        [System.IO.File]::Copy($item.CopyFrom, $item.TargetUid, $false)
        $copied += 1
    }
    [void](Get-UidValue -Path $item.TargetUid)
}

$pathsToStage = @($items | Where-Object { -not $_.AlreadyTracked } | ForEach-Object { $_.Path })
$batchSize = 64
for ($offset = 0; $offset -lt $pathsToStage.Count; $offset += $batchSize) {
    $last = [Math]::Min($offset + $batchSize - 1, $pathsToStage.Count - 1)
    $batch = @($pathsToStage[$offset..$last])
    $arguments = @("add", "--") + $batch
    [void](Invoke-RepoGit -Root $RepoRoot -Arguments $arguments)
}

$cachedResult = Invoke-RepoGit -Root $RepoRoot -Arguments @("diff", "--cached", "--name-only", "--")
$cachedSet = New-Object "System.Collections.Generic.HashSet[string]" ([System.StringComparer]::Ordinal)
foreach ($cachedPath in $cachedResult.Output) {
    [void]$cachedSet.Add(([string]$cachedPath).Replace("\", "/"))
}
foreach ($path in $pathsToStage) {
    if (-not $cachedSet.Contains($path)) {
        throw "Exact uid path was not staged: $path"
    }
}

Write-Output ("APPLY_OK paths={0} copied={1} newly_staged={2} already_tracked={3}" -f $items.Count, $copied, $pathsToStage.Count, $alreadyTrackedCount)
