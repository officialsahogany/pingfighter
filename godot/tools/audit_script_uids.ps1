[CmdletBinding()]
param(
    [string]$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path,
    [switch]$Apply,
    [string]$OutputDirectory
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

function Convert-ToRepoPath {
    param(
        [Parameter(Mandatory = $true)][string]$Root,
        [Parameter(Mandatory = $true)][string]$FullPath
    )

    $normalized = [System.IO.Path]::GetFullPath($FullPath)
    $prefix = $Root + [System.IO.Path]::DirectorySeparatorChar
    if (-not $normalized.StartsWith($prefix, [System.StringComparison]::OrdinalIgnoreCase)) {
        throw "Path is outside repository root: $normalized"
    }
    return $normalized.Substring($prefix.Length).Replace("\", "/")
}

function Write-Utf8NoBom {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][AllowEmptyString()][string]$Content
    )

    $encoding = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($Path, $Content, $encoding)
}

function Join-Lines {
    param([object[]]$Lines)

    if ($null -eq $Lines -or $Lines.Count -eq 0) {
        return ""
    }
    return (($Lines | ForEach-Object { [string]$_ }) -join "`n") + "`n"
}

function Convert-ToTsvField {
    param([AllowNull()][object]$Value)

    if ($null -eq $Value) {
        return ""
    }
    return ([string]$Value).Replace("`t", " ").Replace("`r", " ").Replace("`n", " ")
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
    return @($output)
}

function Get-UidValue {
    param([Parameter(Mandatory = $true)][string]$Path)

    $text = [System.IO.File]::ReadAllText($Path).Trim()
    $match = [regex]::Match($text, "^uid://[a-z0-9]+$")
    if (-not $match.Success) {
        return $null
    }
    return $match.Value
}

function Get-ImportUidValue {
    param([Parameter(Mandatory = $true)][string]$Path)

    $text = [System.IO.File]::ReadAllText($Path)
    $match = [regex]::Match(
        $text,
        '(?m)^\s*uid\s*=\s*"(?<uid>uid://[a-z0-9]+)"\s*$'
    )
    if (-not $match.Success) {
        return $null
    }
    return $match.Groups["uid"].Value
}

function Get-ProjectFiles {
    param(
        [Parameter(Mandatory = $true)][string]$ProjectRoot,
        [Parameter(Mandatory = $true)][string]$Glob
    )

    $arguments = @(
        "--files",
        "--hidden",
        "--color", "never",
        "--glob", "!**/.godot/**",
        "--glob", $Glob,
        "--", $ProjectRoot
    )
    $previousErrorActionPreference = $ErrorActionPreference
    try {
        $ErrorActionPreference = "Continue"
        $paths = & rg @arguments 2>$null
        $exitCode = $LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = $previousErrorActionPreference
    }
    if ($exitCode -eq 1) {
        return @()
    }
    if ($exitCode -ne 0) {
        throw "rg file inventory failed ($exitCode): $Glob"
    }
    return @($paths | ForEach-Object { Get-Item -LiteralPath $_ })
}

function Get-ResourceReferenceCount {
    param(
        [Parameter(Mandatory = $true)][string]$GodotRoot,
        [Parameter(Mandatory = $true)][string]$ResourcePath
    )

    $needle = "res://$ResourcePath"
    $arguments = @(
        "--no-heading",
        "--no-filename",
        "--color", "never",
        "--fixed-strings",
        "--only-matching",
        "--glob", "!**/.godot/**",
        "--glob", "*.gd",
        "--glob", "*.gdshader",
        "--glob", "*.tscn",
        "--glob", "*.tres",
        "--glob", "*.godot",
        "--glob", "*.cfg",
        "--", $needle, $GodotRoot
    )
    $previousErrorActionPreference = $ErrorActionPreference
    try {
        $ErrorActionPreference = "Continue"
        $matches = & rg @arguments 2>$null
        $exitCode = $LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = $previousErrorActionPreference
    }
    if ($exitCode -eq 1) {
        return 0
    }
    if ($exitCode -ne 0) {
        throw "rg reference scan failed ($exitCode): $needle"
    }
    return @($matches).Count
}

function Get-GenerationEvidence {
    param(
        [Parameter(Mandatory = $true)][string]$Root,
        [Parameter(Mandatory = $true)][string]$MetadataPath,
        [Parameter(Mandatory = $true)][System.IO.FileInfo]$File,
        [Parameter(Mandatory = $true)][bool]$Tracked,
        [Parameter(Mandatory = $true)][hashtable]$FirstAddDates
    )

    if ($Tracked -and $FirstAddDates.ContainsKey($MetadataPath)) {
        return [pscustomobject]@{
            Timestamp = [string]$FirstAddDates[$MetadataPath]
            Basis = "git_first_add"
        }
    }

    return [pscustomobject]@{
        Timestamp = $File.CreationTimeUtc.ToString("o")
        Basis = "filesystem_creation"
    }
}

function Get-FirstAddDates {
    param(
        [Parameter(Mandatory = $true)][string]$Root,
        [Parameter(Mandatory = $true)][AllowEmptyCollection()][string[]]$MetadataPaths
    )

    $result = @{}
    if ($MetadataPaths.Count -eq 0) {
        return $result
    }
    $arguments = @(
        "log", "--reverse", "--diff-filter=A", "--format=@@DATE:%aI",
        "--name-only", "HEAD", "--"
    ) + $MetadataPaths
    $lines = Invoke-RepoGit -Root $Root -Arguments $arguments
    $currentDate = $null
    foreach ($lineValue in $lines) {
        $line = [string]$lineValue
        if ($line.StartsWith("@@DATE:", [System.StringComparison]::Ordinal)) {
            $currentDate = $line.Substring("@@DATE:".Length)
            continue
        }
        if ([string]::IsNullOrWhiteSpace($line) -or $null -eq $currentDate) {
            continue
        }
        $path = $line.Replace("\", "/")
        if (-not $result.ContainsKey($path)) {
            $result[$path] = $currentDate
        }
    }
    return $result
}

$RepoRoot = Get-NormalizedRoot -Path $RepoRoot
$godotRoot = Join-Path $RepoRoot "godot"
if (-not (Test-Path -LiteralPath (Join-Path $godotRoot "project.godot") -PathType Leaf)) {
    throw "Godot project not found under repository root: $RepoRoot"
}

if ($Apply -and [string]::IsNullOrWhiteSpace($OutputDirectory)) {
    throw "-OutputDirectory is required with -Apply."
}
if (-not $Apply -and -not [string]::IsNullOrWhiteSpace($OutputDirectory)) {
    throw "-OutputDirectory writes files and therefore requires -Apply."
}

$trackedPaths = Invoke-RepoGit -Root $RepoRoot -Arguments @("ls-files", "--", "godot")
$headPaths = Invoke-RepoGit -Root $RepoRoot -Arguments @(
    "ls-tree", "-r", "--name-only", "HEAD", "--", "godot"
)
$untrackedPaths = Invoke-RepoGit -Root $RepoRoot -Arguments @(
    "ls-files", "--others", "--exclude-standard", "--", "godot"
)
$trackedSet = New-Object "System.Collections.Generic.HashSet[string]" ([System.StringComparer]::Ordinal)
$headSet = New-Object "System.Collections.Generic.HashSet[string]" ([System.StringComparer]::Ordinal)
$untrackedSet = New-Object "System.Collections.Generic.HashSet[string]" ([System.StringComparer]::Ordinal)
foreach ($path in $trackedPaths) {
    [void]$trackedSet.Add(([string]$path).Replace("\", "/"))
}
foreach ($path in $headPaths) {
    [void]$headSet.Add(([string]$path).Replace("\", "/"))
}
foreach ($path in $untrackedPaths) {
    [void]$untrackedSet.Add(([string]$path).Replace("\", "/"))
}

$headScripts = New-Object "System.Collections.Generic.HashSet[string]" ([System.StringComparer]::Ordinal)
foreach ($path in $headSet) {
    if ($path.EndsWith(".gd", [System.StringComparison]::Ordinal) -or
        $path.EndsWith(".gdshader", [System.StringComparison]::Ordinal)) {
        [void]$headScripts.Add($path)
    }
}

$uidFiles = @(Get-ProjectFiles -ProjectRoot $godotRoot -Glob "*.uid" | Sort-Object FullName)

$categoryA = New-Object System.Collections.Generic.List[object]
$categoryB = New-Object System.Collections.Generic.List[object]
$categoryD = New-Object System.Collections.Generic.List[object]
$headUidIndexDeleted = New-Object System.Collections.Generic.List[object]
foreach ($file in $uidFiles) {
    $uidPath = Convert-ToRepoPath -Root $RepoRoot -FullPath $file.FullName
    $sourcePath = $uidPath.Substring(0, $uidPath.Length - 4)
    $sourceFullPath = Join-Path $RepoRoot $sourcePath.Replace("/", "\")

    if (-not (Test-Path -LiteralPath $sourceFullPath -PathType Leaf)) {
        $categoryD.Add([pscustomobject]@{
            UidPath = $uidPath
            ExpectedSourcePath = $sourcePath
            UidTracked = $trackedSet.Contains($uidPath)
        })
        continue
    }

    if (-not $untrackedSet.Contains($uidPath)) {
        continue
    }
    if ($headSet.Contains($uidPath)) {
        $headUidIndexDeleted.Add([pscustomobject]@{
            UidPath = $uidPath
            SourcePath = $sourcePath
            Disposition = "EXCLUDE_HEAD_TRACKED_INDEX_DELETED"
        })
    }
    elseif ($headScripts.Contains($sourcePath)) {
        $categoryA.Add([pscustomobject]@{
            UidPath = $uidPath
            SourcePath = $sourcePath
            UidValid = ($null -ne (Get-UidValue -Path $file.FullName))
        })
    }
    elseif ($untrackedSet.Contains($sourcePath)) {
        $categoryB.Add([pscustomobject]@{
            UidPath = $uidPath
            SourcePath = $sourcePath
        })
    }
}

$categoryAApplicable = @($categoryA | Where-Object { $_.UidValid })
$categoryAInvalid = @($categoryA | Where-Object { -not $_.UidValid })

$declarations = New-Object System.Collections.Generic.List[object]
foreach ($file in $uidFiles) {
    $value = Get-UidValue -Path $file.FullName
    if ($null -eq $value) {
        continue
    }
    $metadataPath = Convert-ToRepoPath -Root $RepoRoot -FullPath $file.FullName
    $declarations.Add([pscustomobject]@{
        Uid = $value
        MetadataPath = $metadataPath
        ResourcePath = $metadataPath.Substring(0, $metadataPath.Length - 4)
        Kind = "uid_sidecar"
        File = $file
        Tracked = $headSet.Contains($metadataPath)
    })
}

$importFiles = @(Get-ProjectFiles -ProjectRoot $godotRoot -Glob "*.import" | Sort-Object FullName)
foreach ($file in $importFiles) {
    $value = Get-ImportUidValue -Path $file.FullName
    if ($null -eq $value) {
        continue
    }
    $metadataPath = Convert-ToRepoPath -Root $RepoRoot -FullPath $file.FullName
    $declarations.Add([pscustomobject]@{
        Uid = $value
        MetadataPath = $metadataPath
        ResourcePath = $metadataPath.Substring(0, $metadataPath.Length - 7)
        Kind = "import_sidecar"
        File = $file
        Tracked = $headSet.Contains($metadataPath)
    })
}

$duplicateGroups = @(
    $declarations |
        Group-Object Uid |
        Where-Object { $_.Count -gt 1 } |
        Sort-Object Name
)
$duplicateRows = New-Object System.Collections.Generic.List[object]
$duplicatePairCount = 0
$trackedDuplicatePaths = @(
    $duplicateGroups |
        ForEach-Object { $_.Group } |
        Where-Object { $_.Tracked } |
        Select-Object -ExpandProperty MetadataPath -Unique
)
$firstAddDates = Get-FirstAddDates -Root $RepoRoot -MetadataPaths $trackedDuplicatePaths
foreach ($group in $duplicateGroups) {
    $duplicatePairCount += [int](($group.Count * ($group.Count - 1)) / 2)
    $ranked = New-Object System.Collections.Generic.List[object]
    foreach ($entry in $group.Group) {
        $generationArguments = @{
            Root = $RepoRoot
            MetadataPath = $entry.MetadataPath
            File = $entry.File
            Tracked = $entry.Tracked
            FirstAddDates = $firstAddDates
        }
        $generation = Get-GenerationEvidence @generationArguments
        $referenceArguments = @{
            GodotRoot = $godotRoot
            ResourcePath = $entry.ResourcePath.Substring("godot/".Length)
        }
        $referenceCount = Get-ResourceReferenceCount @referenceArguments
        $ranked.Add([pscustomobject]@{
            Uid = $entry.Uid
            MetadataPath = $entry.MetadataPath
            ResourcePath = $entry.ResourcePath
            Kind = $entry.Kind
            Tracked = $entry.Tracked
            ReferenceCount = $referenceCount
            GeneratedOrFirstSeenUtc = $generation.Timestamp
            TimestampBasis = $generation.Basis
            ModifiedUtc = $entry.File.LastWriteTimeUtc.ToString("o")
        })
    }

    $sortProperties = @(
        @{ Expression = { [int]$_.Tracked }; Descending = $true }
        @{ Expression = { $_.ReferenceCount }; Descending = $true }
        @{ Expression = { [datetimeoffset]$_.GeneratedOrFirstSeenUtc }; Ascending = $true }
        @{ Expression = { $_.MetadataPath }; Ascending = $true }
    )
    $ordered = @($ranked | Sort-Object -Property $sortProperties)
    $keeper = $ordered[0]
    foreach ($entry in $ordered) {
        $decision = if ($entry.MetadataPath -eq $keeper.MetadataPath) { "KEEP" } else { "REGENERATE" }
        if ($entry.MetadataPath -eq $keeper.MetadataPath) {
            $rationale = "keeper: tracked status, then reference count, then oldest generation evidence, then lexical path"
        }
        elseif ($entry.Tracked -ne $keeper.Tracked) {
            $rationale = "regenerate: untracked metadata loses to tracked keeper"
        }
        elseif ($entry.ReferenceCount -ne $keeper.ReferenceCount) {
            $rationale = "regenerate: fewer resource-path references than keeper"
        }
        elseif ($entry.GeneratedOrFirstSeenUtc -ne $keeper.GeneratedOrFirstSeenUtc) {
            $rationale = "regenerate: newer generation evidence than keeper"
        }
        else {
            $rationale = "regenerate: deterministic lexical tie-break"
        }

        $duplicateRows.Add([pscustomobject]@{
            Uid = $entry.Uid
            Decision = $decision
            MetadataPath = $entry.MetadataPath
            ResourcePath = $entry.ResourcePath
            Kind = $entry.Kind
            Tracked = $entry.Tracked
            ReferenceCount = $entry.ReferenceCount
            GeneratedOrFirstSeenUtc = $entry.GeneratedOrFirstSeenUtc
            TimestampBasis = $entry.TimestampBasis
            ModifiedUtc = $entry.ModifiedUtc
            KeeperMetadataPath = $keeper.MetadataPath
            Rationale = $rationale
        })
    }
}

$head = @(Invoke-RepoGit -Root $RepoRoot -Arguments @("rev-parse", "HEAD"))[0]
$summary = [ordered]@{
    schema_version = 1
    repository = $RepoRoot.Replace("\", "/")
    head = $head
    generated_at_utc = [datetime]::UtcNow.ToString("o")
    counts = [ordered]@{
        a_tracked_script_untracked_uid = $categoryA.Count
        a_apply_paths = $categoryAApplicable.Count
        a_invalid_uid_requires_regeneration = $categoryAInvalid.Count
        excluded_head_tracked_uid_index_deleted = $headUidIndexDeleted.Count
        b_untracked_script_untracked_uid = $categoryB.Count
        c_duplicate_uid_groups = $duplicateGroups.Count
        c_duplicate_metadata_files = $duplicateRows.Count
        c_duplicate_pairs = $duplicatePairCount
        d_orphan_uid_sidecars = $categoryD.Count
    }
    duplicate_decision_order = @(
        "tracked metadata first",
        "higher exact res:// resource-path reference count",
        "older generation or first-add evidence",
        "lexical metadata path tie-break"
    )
}

Write-Output "AUDIT_SCRIPT_UIDS head=$head"
Write-Output ("COUNTS A={0} A_APPLY={1} A_INVALID={2} B={3} C_GROUPS={4} C_FILES={5} C_PAIRS={6} D={7} HEAD_UID_INDEX_DELETED={8}" -f $categoryA.Count, $categoryAApplicable.Count, $categoryAInvalid.Count, $categoryB.Count, $duplicateGroups.Count, $duplicateRows.Count, $duplicatePairCount, $categoryD.Count, $headUidIndexDeleted.Count)
Write-Output "[A] tracked script + untracked uid"
$categoryA | Sort-Object UidPath | ForEach-Object {
    $disposition = if ($_.UidValid) { "APPLY" } else { "REGENERATE_INVALID_UID" }
    Write-Output ("{0}`t{1}" -f $disposition, $_.UidPath)
}
Write-Output "[B] untracked script + untracked uid (do not apply)"
$categoryB | Sort-Object UidPath | ForEach-Object { Write-Output ("{0}`t{1}" -f $_.UidPath, $_.SourcePath) }
Write-Output "[C] duplicate uid decisions"
$duplicateRows | ForEach-Object {
    Write-Output ("{0}`t{1}`t{2}`trefs={3}`ttime={4}`tkeeper={5}" -f $_.Uid, $_.Decision, $_.MetadataPath, $_.ReferenceCount, $_.GeneratedOrFirstSeenUtc, $_.KeeperMetadataPath)
}
Write-Output "[D] uid sidecar without source"
$categoryD | Sort-Object UidPath | ForEach-Object { Write-Output ("{0}`t{1}" -f $_.UidPath, $_.ExpectedSourcePath) }
Write-Output "[EXCLUDED] uid exists in HEAD but is index-deleted and reappeared"
$headUidIndexDeleted | Sort-Object UidPath | ForEach-Object { Write-Output ("{0}`t{1}" -f $_.Disposition, $_.UidPath) }

if ($Apply) {
    $outputRoot = Get-NormalizedRoot -Path $OutputDirectory
    if ($outputRoot -match '(?i)(^|[\\/])\.godot([\\/]|$)') {
        throw "Refusing to write audit output under .godot: $outputRoot"
    }
    [System.IO.Directory]::CreateDirectory($outputRoot) | Out-Null

    $aLines = @($categoryAApplicable | Sort-Object UidPath | ForEach-Object { $_.UidPath })
    Write-Utf8NoBom -Path (Join-Path $outputRoot "a_tracked_script_untracked_uid_paths.txt") -Content (Join-Lines -Lines $aLines)

    $invalidLines = @("uid_path`tsource_path`tdisposition")
    $invalidLines += @($categoryAInvalid | Sort-Object UidPath | ForEach-Object {
        "$(Convert-ToTsvField $_.UidPath)`t$(Convert-ToTsvField $_.SourcePath)`tREGENERATE_INVALID_UID"
    })
    Write-Utf8NoBom -Path (Join-Path $outputRoot "a_invalid_uid_requires_regeneration.tsv") -Content (Join-Lines -Lines $invalidLines)

    $excludedLines = @("uid_path`tsource_path`tdisposition")
    $excludedLines += @($headUidIndexDeleted | Sort-Object UidPath | ForEach-Object {
        "$(Convert-ToTsvField $_.UidPath)`t$(Convert-ToTsvField $_.SourcePath)`t$($_.Disposition)"
    })
    Write-Utf8NoBom -Path (Join-Path $outputRoot "excluded_head_tracked_uid_index_deleted.tsv") -Content (Join-Lines -Lines $excludedLines)

    $bLines = @("uid_path`tsource_path")
    $bLines += @($categoryB | Sort-Object UidPath | ForEach-Object {
        "$(Convert-ToTsvField $_.UidPath)`t$(Convert-ToTsvField $_.SourcePath)"
    })
    Write-Utf8NoBom -Path (Join-Path $outputRoot "b_untracked_script_and_uid.tsv") -Content (Join-Lines -Lines $bLines)

    $cLines = @(
        "uid`tdecision`tmetadata_path`tresource_path`tkind`ttracked`treference_count`tgenerated_or_first_seen_utc`ttimestamp_basis`tmodified_utc`tkeeper_metadata_path`trationale"
    )
    $cLines += @($duplicateRows | ForEach-Object {
        $fields = @(
            $_.Uid, $_.Decision, $_.MetadataPath, $_.ResourcePath, $_.Kind,
            $_.Tracked, $_.ReferenceCount, $_.GeneratedOrFirstSeenUtc,
            $_.TimestampBasis, $_.ModifiedUtc, $_.KeeperMetadataPath, $_.Rationale
        ) | ForEach-Object { Convert-ToTsvField $_ }
        $fields -join "`t"
    })
    Write-Utf8NoBom -Path (Join-Path $outputRoot "c_duplicate_uid_decisions.tsv") -Content (Join-Lines -Lines $cLines)

    $dLines = @("uid_path`texpected_source_path`tuid_tracked")
    $dLines += @($categoryD | Sort-Object UidPath | ForEach-Object {
        "$(Convert-ToTsvField $_.UidPath)`t$(Convert-ToTsvField $_.ExpectedSourcePath)`t$($_.UidTracked)"
    })
    Write-Utf8NoBom -Path (Join-Path $outputRoot "d_orphan_uid_sidecars.tsv") -Content (Join-Lines -Lines $dLines)

    $json = $summary | ConvertTo-Json -Depth 5
    Write-Utf8NoBom -Path (Join-Path $outputRoot "audit_summary.json") -Content ($json + "`n")
    Write-Output "AUDIT_OUTPUT_OK directory=$($outputRoot.Replace('\', '/')) files=7"
}
else {
    Write-Output "READ_ONLY_OK no_files_written=true"
}
