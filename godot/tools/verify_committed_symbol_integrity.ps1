[CmdletBinding()]
param(
    [string]$GodotExe = "",
    [string]$RepoRoot = ([IO.Path]::GetFullPath((Join-Path $PSScriptRoot "..\.."))),
    [string]$Treeish = "HEAD",
    [string]$BaseTreeish = "",
    [switch]$Full,
    [int]$ChunkSize = 450,
    [int]$BulkThreshold = 50,
    [string]$BaselinePath = "godot/tools/committed_symbol_integrity_baseline.txt",
    [string]$BaselineOverride = "",
    [string]$BaselineCandidateOutput = "",
    [switch]$ReportOnly
)

$ErrorActionPreference = "Stop"

if ($ChunkSize -le 0) {
    throw "ChunkSize must be greater than zero."
}
if ($BulkThreshold -le 0) {
    throw "BulkThreshold must be greater than zero."
}

$repoRootFull = [IO.Path]::GetFullPath($RepoRoot).TrimEnd('\', '/')
if (-not (Test-Path -LiteralPath (Join-Path $repoRootFull ".git"))) {
    throw "RepoRoot is not a Git worktree: $repoRootFull"
}
$safeRepoRoot = $repoRootFull.Replace('\', '/')
$ignoredSafeDirectoryWarning = "^warning: safe\.directory '%\(prefix\)"

function Invoke-RepositoryGit {
    param(
        [Parameter(Mandatory = $true)]
        [string[]]$Arguments,
        [int[]]$AllowedExitCodes = @(0)
    )

    $previousErrorActionPreference = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        $output = @(& git -c "safe.directory=$safeRepoRoot" -C $repoRootFull @Arguments 2>&1)
        $exitCode = $LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = $previousErrorActionPreference
    }
    $cleanOutput = @($output | ForEach-Object { $_.ToString() } | Where-Object {
        $_ -notmatch $ignoredSafeDirectoryWarning
    })
    if ($AllowedExitCodes -notcontains $exitCode) {
        $detail = ($cleanOutput | Out-String).Trim()
        throw "git $($Arguments -join ' ') failed with exit code $exitCode`n$detail"
    }
    return $cleanOutput
}

function Expand-RepositoryArchive {
    param(
        [string]$Commit,
        [string[]]$Entries,
        [string]$ArchivePath,
        [string]$Destination
    )

    # Windows limits the entire native command line, not individual filenames.
    # Keep the exact selected paths and fixed tree while exporting bounded parts.
    $limit = 16000
    $fixedCost = 2 * ($safeRepoRoot.Length + $ArchivePath.Length + $Commit.Length) + 512
    $batches = [Collections.Generic.List[object]]::new()
    $batch = [Collections.Generic.List[string]]::new()
    $cost = $fixedCost
    foreach ($entry in @($Entries | Sort-Object -Unique)) {
        $entryCost = 2 * $entry.Length + 4
        if ($fixedCost + $entryCost -gt $limit) {
            throw "Archive path exceeds the native command budget: $entry"
        }
        if ($batch.Count -gt 0 -and $cost + $entryCost -gt $limit) {
            $batches.Add($batch.ToArray())
            $batch = [Collections.Generic.List[string]]::new()
            $cost = $fixedCost
        }
        $batch.Add($entry)
        $cost += $entryCost
    }
    if ($batch.Count -gt 0) { $batches.Add($batch.ToArray()) }
    if ($batches.Count -eq 0) { throw 'Cannot archive an empty selected tree.' }
    for ($batchIndex = 0; $batchIndex -lt $batches.Count; $batchIndex++) {
        $partPath = "$ArchivePath.$batchIndex.zip"
        Invoke-RepositoryGit -Arguments (@("archive", "--format=zip", "--output=$partPath", $Commit, "--") + [string[]]$batches[$batchIndex]) | Out-Null
        Expand-Archive -LiteralPath $partPath -DestinationPath $Destination -Force
    }
    Write-Host "Committed symbol archive: batches=$($batches.Count) paths=$($Entries.Count)"
}

function Resolve-Commit {
    param([Parameter(Mandatory = $true)][string]$Value)

    $resolved = @(Invoke-RepositoryGit -Arguments @("rev-parse", "--verify", "${Value}^{commit}"))
    if ($resolved.Count -ne 1) {
        throw "Could not resolve one commit for '$Value'."
    }
    return $resolved[0].Trim()
}

function Try-Resolve-Commit {
    param([Parameter(Mandatory = $true)][string]$Value)

    try {
        return Resolve-Commit -Value $Value
    }
    catch {
        return ""
    }
}

function Get-DefaultBaseCommit {
    param([Parameter(Mandatory = $true)][string]$TargetCommit)

    if (-not [string]::IsNullOrWhiteSpace($env:COMMITTED_SYMBOL_BASE_SHA)) {
        $environmentBase = Try-Resolve-Commit -Value $env:COMMITTED_SYMBOL_BASE_SHA
        if (-not [string]::IsNullOrWhiteSpace($environmentBase)) {
            return $environmentBase
        }
    }

    $upstream = Try-Resolve-Commit -Value "@{upstream}"
    if (-not [string]::IsNullOrWhiteSpace($upstream) -and $upstream -ne $TargetCommit) {
        return $upstream
    }

    return Try-Resolve-Commit -Value "${TargetCommit}^"
}

function Get-RepoPath {
    param(
        [Parameter(Mandatory = $true)][string]$ProjectRoot,
        [Parameter(Mandatory = $true)][string]$AbsolutePath
    )

    $projectRootFull = [IO.Path]::GetFullPath($ProjectRoot).TrimEnd('\', '/')
    $absoluteFull = [IO.Path]::GetFullPath($AbsolutePath)
    if (-not $absoluteFull.StartsWith($projectRootFull + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) {
        throw "Path is outside the snapshot project: $absoluteFull"
    }
    $relative = $absoluteFull.Substring($projectRootFull.Length + 1).Replace('\', '/')
    return "godot/$relative"
}

function Get-ResPath {
    param(
        [Parameter(Mandatory = $true)][string]$ProjectRoot,
        [Parameter(Mandatory = $true)][string]$AbsolutePath
    )

    $repoPath = Get-RepoPath -ProjectRoot $ProjectRoot -AbsolutePath $AbsolutePath
    return "res://$($repoPath.Substring(6))"
}

function Get-AutoloadDefinitions {
    param([Parameter(Mandatory = $true)][string]$ProjectText)

    $definitions = [Collections.Generic.List[object]]::new()
    $inAutoloadSection = $false
    $lineNumber = 0
    foreach ($line in ($ProjectText -split "`r?`n")) {
        $lineNumber += 1
        $trimmed = $line.Trim()
        if ($trimmed -match '^\[(?<section>[^\]]+)\]$') {
            $inAutoloadSection = $Matches.section.Equals("autoload", [StringComparison]::OrdinalIgnoreCase)
            continue
        }
        if (-not $inAutoloadSection -or $trimmed.StartsWith(";", [StringComparison]::Ordinal) -or $trimmed.StartsWith("#", [StringComparison]::Ordinal)) {
            continue
        }
        if ($trimmed -match '^(?<name>[A-Za-z_][A-Za-z0-9_]*)\s*=\s*["'']\*?res://(?<path>[^"'']+?\.gd)["'']') {
            $definitions.Add([PSCustomObject]@{
                Name = $Matches.name
                RepoPath = "godot/$($Matches.path)"
                ResPath = "res://$($Matches.path)"
                Line = $lineNumber
            })
        }
    }
    return $definitions.ToArray()
}

function New-IntegrityDiagnostic {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][int]$Line,
        [Parameter(Mandatory = $true)][string]$Kind,
        [Parameter(Mandatory = $true)][string]$Symbol,
        [Parameter(Mandatory = $true)][string]$Message
    )

    $normalizedSymbol = $Symbol.Trim()
    if ($normalizedSymbol.EndsWith("()", [StringComparison]::Ordinal)) {
        $normalizedSymbol = $normalizedSymbol.Substring(0, $normalizedSymbol.Length - 2)
    }
    return [PSCustomObject]@{
        Path = $Path.Replace('\', '/')
        Line = $Line
        Kind = $Kind
        Symbol = $normalizedSymbol
        Message = $Message.Trim()
        BaselineEntry = "$($Path.Replace('\', '/'))|$Line|$Kind|$normalizedSymbol"
        MatchKey = "$($Path.Replace('\', '/'))|$Kind|$normalizedSymbol"
    }
}

function ConvertFrom-GodotDiagnostics {
    param([Parameter(Mandatory = $true)][AllowEmptyCollection()][AllowEmptyString()][string[]]$Output)

    $result = [Collections.Generic.List[object]]::new()
    for ($index = 0; $index -lt $Output.Count; $index++) {
        $line = $Output[$index]
        $kind = ""
        $symbol = ""

        if ($line -match 'Cannot find member "(?<symbol>[^"]+)"') {
            $kind = "member"
            $symbol = $Matches.symbol
        }
        elseif ($line -match 'Static function "(?<symbol>[^"]+)" not found') {
            $kind = "static_function"
            $symbol = $Matches.symbol
        }
        elseif ($line -match 'Identifier "(?<symbol>[^"]+)" not declared') {
            $kind = "identifier"
            $symbol = $Matches.symbol
        }
        elseif ($line -match "Nonexistent function '(?<symbol>[^']+)'") {
            $kind = "function"
            $symbol = $Matches.symbol
        }
        elseif ($line -match "Invalid call(?: to function)? '(?<symbol>[^']+)'.*Expected [0-9]+ argument") {
            $kind = "argument_count"
            $symbol = $Matches.symbol
        }
        elseif ($line -match '(?:Too few|Too many) arguments for "(?<symbol>[^"]+)" call') {
            $kind = "argument_count"
            $symbol = $Matches.symbol
        }
        else {
            continue
        }

        $locationPath = "godot/<unknown>"
        $locationLine = 0
        $searchEnd = [Math]::Min($Output.Count - 1, $index + 5)
        for ($locationIndex = $index + 1; $locationIndex -le $searchEnd; $locationIndex++) {
            $locationText = $Output[$locationIndex]
            if ($locationText -match '\(res://(?<path>[^:()]+):(?<line>[0-9]+)\)') {
                $locationPath = "godot/$($Matches.path)"
                $locationLine = [int]$Matches.line
                break
            }
            if ($locationText -match 'at:\s+res://(?<path>[^:]+):(?<line>[0-9]+)') {
                $locationPath = "godot/$($Matches.path)"
                $locationLine = [int]$Matches.line
                break
            }
        }
        $result.Add((New-IntegrityDiagnostic -Path $locationPath -Line $locationLine -Kind $kind -Symbol $symbol -Message $line))
    }
    return $result.ToArray()
}

function Get-MissingScriptReferenceDiagnostics {
    param(
        [Parameter(Mandatory = $true)][string]$SnapshotProject,
        [Parameter(Mandatory = $true)][Collections.Generic.HashSet[string]]$TreeFiles,
        [Parameter(Mandatory = $true)][AllowEmptyCollection()][System.IO.FileInfo[]]$ScannedScripts,
        [Parameter(Mandatory = $true)][AllowEmptyCollection()][object[]]$AutoloadDefinitions
    )

    $result = [Collections.Generic.List[object]]::new()
    $seen = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    $scriptReferencePattern = '(?:preload|load)\(\s*["'']res://(?<path>[^"'']+?\.gd)["'']\s*\)'
    foreach ($scriptFile in $ScannedScripts) {
        $repoPath = Get-RepoPath -ProjectRoot $SnapshotProject -AbsolutePath $scriptFile.FullName
        $lines = [IO.File]::ReadAllLines($scriptFile.FullName)
        for ($lineIndex = 0; $lineIndex -lt $lines.Count; $lineIndex++) {
            if ($lines[$lineIndex].TrimStart().StartsWith("#", [StringComparison]::Ordinal)) {
                continue
            }
            foreach ($match in [regex]::Matches($lines[$lineIndex], $scriptReferencePattern)) {
                $resPath = "res://$($match.Groups['path'].Value)"
                $targetPath = "godot/$($match.Groups['path'].Value)"
                $seenKey = "$repoPath|$($lineIndex + 1)|$resPath"
                if (-not $TreeFiles.Contains($targetPath) -and $seen.Add($seenKey)) {
                    $result.Add((New-IntegrityDiagnostic -Path $repoPath -Line ($lineIndex + 1) -Kind "missing_script" -Symbol $resPath -Message "Literal script dependency is not committed in the target tree."))
                }
            }
        }
    }

    foreach ($definition in $AutoloadDefinitions) {
        if (-not $TreeFiles.Contains($definition.RepoPath)) {
            $seenKey = "godot/project.godot|$($definition.Line)|$($definition.ResPath)"
            if ($seen.Add($seenKey)) {
                $result.Add((New-IntegrityDiagnostic -Path "godot/project.godot" -Line $definition.Line -Kind "missing_script" -Symbol $definition.ResPath -Message "Autoload script dependency is not committed in the target tree."))
            }
        }
    }
    return $result.ToArray()
}

function Get-SidecarDiagnostics {
    param(
        [Parameter(Mandatory = $true)][string]$SnapshotProject,
        [Parameter(Mandatory = $true)][Collections.Generic.HashSet[string]]$TreeFiles,
        [Parameter(Mandatory = $true)][AllowEmptyCollection()][System.IO.FileInfo[]]$ScannedScripts,
        [Parameter(Mandatory = $true)][AllowEmptyCollection()][Collections.Generic.HashSet[string]]$ChangedPaths,
        [switch]$ScanFullTree
    )

    $result = [Collections.Generic.List[object]]::new()
    $seenSidecars = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    $importPattern = 'res://(?<path>[^"''\s]+?\.(?:png|jpe?g|webp|svg|wav|ogg|mp3|ttf|otf|glb|gltf))'

    foreach ($scriptFile in $ScannedScripts) {
        $repoPath = Get-RepoPath -ProjectRoot $SnapshotProject -AbsolutePath $scriptFile.FullName
        $lines = [IO.File]::ReadAllLines($scriptFile.FullName)
        for ($lineIndex = 0; $lineIndex -lt $lines.Count; $lineIndex++) {
            foreach ($match in [regex]::Matches($lines[$lineIndex], $importPattern)) {
                $assetPath = "godot/$($match.Groups['path'].Value)"
                $sidecarPath = "$assetPath.import"
                if ($TreeFiles.Contains($assetPath) -and -not $TreeFiles.Contains($sidecarPath) -and $seenSidecars.Add($sidecarPath)) {
                    $result.Add((New-IntegrityDiagnostic -Path $repoPath -Line ($lineIndex + 1) -Kind "import_sidecar" -Symbol $sidecarPath -Message "Tracked resource is missing its committed .import sidecar."))
                }
            }
        }
    }

    $metadataFiles = @(Get-ChildItem -LiteralPath $SnapshotProject -Recurse -File | Where-Object {
        $_.Extension -eq ".tscn" -or $_.Extension -eq ".tres"
    })
    foreach ($metadataFile in $metadataFiles) {
        $metadataRepoPath = Get-RepoPath -ProjectRoot $SnapshotProject -AbsolutePath $metadataFile.FullName
        $lines = [IO.File]::ReadAllLines($metadataFile.FullName)
        for ($lineIndex = 0; $lineIndex -lt $lines.Count; $lineIndex++) {
            $lineText = $lines[$lineIndex]
            if ($lineText -notmatch 'uid="(?<uid>uid://[^"]+)".*path="res://(?<path>[^"]+)"') {
                continue
            }
            $declaredUid = $Matches.uid
            $targetPath = "godot/$($Matches.path)"
            if (-not $ScanFullTree -and -not $ChangedPaths.Contains($metadataRepoPath) -and -not $ChangedPaths.Contains($targetPath)) {
                continue
            }
            if ($targetPath.EndsWith(".gd", [StringComparison]::OrdinalIgnoreCase)) {
                if (-not $TreeFiles.Contains($targetPath)) {
                    if ($seenSidecars.Add("$metadataRepoPath#$targetPath#missing")) {
                        $result.Add((New-IntegrityDiagnostic -Path $metadataRepoPath -Line ($lineIndex + 1) -Kind "missing_script" -Symbol "res://$($Matches.path)" -Message "UID-backed script reference target is not committed."))
                    }
                    continue
                }
                $uidPath = "$targetPath.uid"
                if (-not $TreeFiles.Contains($uidPath)) {
                    if ($seenSidecars.Add($uidPath)) {
                        $result.Add((New-IntegrityDiagnostic -Path $metadataRepoPath -Line ($lineIndex + 1) -Kind "uid_sidecar" -Symbol $uidPath -Message "UID-backed script reference is missing its committed .uid sidecar."))
                    }
                    continue
                }
                $uidAbsolute = Join-Path (Split-Path -Parent $SnapshotProject) $uidPath
                if (Test-Path -LiteralPath $uidAbsolute -PathType Leaf) {
                    $actualUid = [IO.File]::ReadAllText($uidAbsolute).Trim()
                    if ($actualUid -ne $declaredUid -and $seenSidecars.Add("$uidPath#mismatch")) {
                        $result.Add((New-IntegrityDiagnostic -Path $metadataRepoPath -Line ($lineIndex + 1) -Kind "uid_mismatch" -Symbol $uidPath -Message "Scene UID '$declaredUid' does not match the committed sidecar UID '$actualUid'."))
                    }
                }
            }
            else {
                $extension = [IO.Path]::GetExtension($targetPath).ToLowerInvariant()
                if ($extension -in @(".png", ".jpg", ".jpeg", ".webp", ".svg", ".wav", ".ogg", ".mp3", ".ttf", ".otf", ".glb", ".gltf")) {
                    $importPath = "$targetPath.import"
                    if ($TreeFiles.Contains($targetPath) -and -not $TreeFiles.Contains($importPath) -and $seenSidecars.Add($importPath)) {
                        $result.Add((New-IntegrityDiagnostic -Path $metadataRepoPath -Line ($lineIndex + 1) -Kind "import_sidecar" -Symbol $importPath -Message "UID-backed resource is missing its committed .import sidecar."))
                    }
                }
            }
        }
    }
    return $result.ToArray()
}

function Get-BaselineEntries {
    param(
        [Parameter(Mandatory = $true)][string]$Commit,
        [Parameter(Mandatory = $true)][Collections.Generic.HashSet[string]]$TreeFiles
    )

    $lines = @()
    if (-not [string]::IsNullOrWhiteSpace($BaselineOverride)) {
        $overrideFull = [IO.Path]::GetFullPath($BaselineOverride)
        if (-not (Test-Path -LiteralPath $overrideFull -PathType Leaf)) {
            throw "BaselineOverride does not exist: $overrideFull"
        }
        $lines = [IO.File]::ReadAllLines($overrideFull)
    }
    elseif ($TreeFiles.Contains($BaselinePath.Replace('\', '/'))) {
        $lines = @(Invoke-RepositoryGit -Arguments @("show", "${Commit}:$($BaselinePath.Replace('\', '/'))"))
    }

    $exactEntries = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    $entriesByStableKey = @{}
    foreach ($line in $lines) {
        $value = $line.Trim()
        if ([string]::IsNullOrWhiteSpace($value) -or $value.StartsWith("#", [StringComparison]::Ordinal)) {
            continue
        }
        if (-not $exactEntries.Add($value)) {
            throw "Duplicate symbol-integrity baseline entry: $value"
        }
        $parts = @($value.Split('|'))
        if ($parts.Count -ne 4 -or $parts[1] -notmatch '^[0-9]+$') {
            throw "Invalid symbol-integrity baseline entry (expected path|line|kind|symbol): $value"
        }
        # Keep the authored line for review output, but do not turn harmless line
        # movement into a new hard failure. A path/kind/symbol match is reported
        # as DRIFT so the ledger can be refreshed without blocking the owner fix.
        $stableKey = "$($parts[0])|$($parts[2])|$($parts[3])"
        if (-not $entriesByStableKey.ContainsKey($stableKey)) {
            $entriesByStableKey[$stableKey] = [Collections.Generic.List[string]]::new()
        }
        $entriesByStableKey[$stableKey].Add($value)
    }
    return [PSCustomObject]@{
        Exact = $exactEntries
        ByStableKey = $entriesByStableKey
    }
}

function Write-BulkLandingWarnings {
    param(
        [Parameter(Mandatory = $true)][AllowEmptyString()][string]$BaseCommit,
        [Parameter(Mandatory = $true)][string]$TargetCommit
    )

    if ([string]::IsNullOrWhiteSpace($BaseCommit)) {
        return 0
    }
    $warnings = 0
    $commits = @(Invoke-RepositoryGit -Arguments @("rev-list", "--reverse", "$BaseCommit..$TargetCommit"))
    foreach ($commitValue in $commits) {
        $commit = $commitValue.Trim()
        if ([string]::IsNullOrWhiteSpace($commit)) {
            continue
        }
        $subject = (@(Invoke-RepositoryGit -Arguments @("show", "-s", "--format=%s", $commit)) -join "").Trim()
        $message = (@(Invoke-RepositoryGit -Arguments @("show", "-s", "--format=%B", $commit)) -join "`n").Trim()
        $changedFiles = @(Invoke-RepositoryGit -Arguments @(
            "diff-tree", "-m", "--root", "--no-commit-id", "--name-only", "-r", "--diff-filter=ACMRT", $commit, "--", "godot/scripts", "godot/tests"
        ) | Sort-Object -Unique)
        if ($changedFiles.Count -gt $BulkThreshold -and $message -notmatch '\[bulk-landing\]') {
            $warnings += 1
            Write-Warning ("[bulk-landing] review required: commit {0} touches {1} files in godot/scripts or godot/tests (threshold {2}); subject: {3}" -f $commit.Substring(0, 12), $changedFiles.Count, $BulkThreshold, $subject)
        }
    }
    return $warnings
}

$targetCommit = Resolve-Commit -Value $Treeish
$baseCommit = ""
if (-not [string]::IsNullOrWhiteSpace($BaseTreeish)) {
    $baseCommit = Resolve-Commit -Value $BaseTreeish
}
else {
    $baseCommit = Get-DefaultBaseCommit -TargetCommit $targetCommit
}

$treeFileLines = @(Invoke-RepositoryGit -Arguments @("ls-tree", "-r", "--name-only", $targetCommit, "--", "godot"))
$treeFiles = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
foreach ($treeFile in $treeFileLines) {
    if (-not [string]::IsNullOrWhiteSpace($treeFile)) {
        [void]$treeFiles.Add($treeFile.Replace('\', '/'))
    }
}
if (-not $treeFiles.Contains("godot/project.godot")) {
    throw "Target commit does not contain godot/project.godot: $targetCommit"
}

$changedPaths = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
if (-not [string]::IsNullOrWhiteSpace($baseCommit)) {
    $changedLines = @(Invoke-RepositoryGit -Arguments @(
        "diff", "--name-only", "--diff-filter=ACDMRT", "$baseCommit..$targetCommit", "--", "godot"
    ))
    foreach ($changedLine in $changedLines) {
        if (-not [string]::IsNullOrWhiteSpace($changedLine)) {
            [void]$changedPaths.Add($changedLine.Replace('\', '/'))
        }
    }
}

$blobCache = @{}
function Get-TreeBlobText {
    param([Parameter(Mandatory = $true)][string]$RepoPath)

    if (-not $blobCache.ContainsKey($RepoPath)) {
        $blobCache[$RepoPath] = (@(Invoke-RepositoryGit -Arguments @("show", "${targetCommit}:$RepoPath")) -join "`n")
    }
    return [string]$blobCache[$RepoPath]
}

$projectText = Get-TreeBlobText -RepoPath "godot/project.godot"
$autoloadDefinitions = @(Get-AutoloadDefinitions -ProjectText $projectText)
$autoloadScriptRepoPaths = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
foreach ($definition in $autoloadDefinitions) {
    if ($treeFiles.Contains($definition.RepoPath)) {
        [void]$autoloadScriptRepoPaths.Add($definition.RepoPath)
    }
}

$allScriptRepoPaths = @($treeFileLines | Where-Object {
    $_.EndsWith(".gd", [StringComparison]::OrdinalIgnoreCase) -and
    ($_.StartsWith("godot/scripts/", [StringComparison]::Ordinal) -or
     $_.StartsWith("godot/tests/", [StringComparison]::Ordinal) -or
     $_.StartsWith("godot/tools/", [StringComparison]::Ordinal))
} | Sort-Object)
$selectedScriptRepoPaths = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
$selectedMetadataRepoPaths = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
foreach ($changedMetadataPath in @($changedPaths | Where-Object {
    ($_.EndsWith(".tscn", [StringComparison]::OrdinalIgnoreCase) -or
     $_.EndsWith(".tres", [StringComparison]::OrdinalIgnoreCase)) -and
    $treeFiles.Contains($_)
})) {
    [void]$selectedMetadataRepoPaths.Add($changedMetadataPath)
}
if ($Full -or [string]::IsNullOrWhiteSpace($baseCommit)) {
    foreach ($scriptPath in $allScriptRepoPaths) {
        [void]$selectedScriptRepoPaths.Add($scriptPath)
    }
}
else {
    $changedScriptPaths = @($changedPaths | Where-Object {
        $_.EndsWith(".gd", [StringComparison]::OrdinalIgnoreCase) -and
        ($_.StartsWith("godot/scripts/", [StringComparison]::Ordinal) -or
         $_.StartsWith("godot/tests/", [StringComparison]::Ordinal) -or
         $_.StartsWith("godot/tools/", [StringComparison]::Ordinal))
    } | Sort-Object)
    foreach ($changedScript in $changedScriptPaths) {
        if ($treeFiles.Contains($changedScript)) {
            [void]$selectedScriptRepoPaths.Add($changedScript)
        }
        $resPath = "res://$($changedScript.Substring(6))"
        $preloaders = @(Invoke-RepositoryGit -Arguments @(
            "grep", "-l", "-F", $resPath, $targetCommit, "--", "godot/scripts", "godot/tests", "godot/tools"
        ) -AllowedExitCodes @(0, 1))
        foreach ($preloader in $preloaders) {
            $normalizedPreloader = $preloader
            $commitPrefix = "${targetCommit}:"
            if ($normalizedPreloader.StartsWith($commitPrefix, [StringComparison]::Ordinal)) {
                $normalizedPreloader = $normalizedPreloader.Substring($commitPrefix.Length)
            }
            $literalLoadPattern = '(?:preload|load)\(\s*["'']' + [regex]::Escape($resPath) + '["'']\s*\)'
            $preloaderContent = (@(Invoke-RepositoryGit -Arguments @("show", "${targetCommit}:$normalizedPreloader")) -join "`n")
            if ($treeFiles.Contains($normalizedPreloader) -and $preloaderContent -match $literalLoadPattern) {
                [void]$selectedScriptRepoPaths.Add($normalizedPreloader)
            }
        }
        $metadataConsumers = @(Invoke-RepositoryGit -Arguments @(
            "grep", "-l", "-F", $resPath, $targetCommit, "--",
            ":(glob)godot/**/*.tscn", ":(glob)godot/**/*.tres"
        ) -AllowedExitCodes @(0, 1))
        foreach ($metadataConsumer in $metadataConsumers) {
            $normalizedMetadata = $metadataConsumer
            $commitPrefix = "${targetCommit}:"
            if ($normalizedMetadata.StartsWith($commitPrefix, [StringComparison]::Ordinal)) {
                $normalizedMetadata = $normalizedMetadata.Substring($commitPrefix.Length)
            }
            if ($treeFiles.Contains($normalizedMetadata) -and
                ($normalizedMetadata.EndsWith(".tscn", [StringComparison]::OrdinalIgnoreCase) -or
                 $normalizedMetadata.EndsWith(".tres", [StringComparison]::OrdinalIgnoreCase))) {
                [void]$selectedMetadataRepoPaths.Add($normalizedMetadata)
            }
        }
    }

    # Autoload consumers refer to singleton names rather than preload paths.
    # When an autoload owner (or its registration) changes, select those
    # consumers explicitly so incremental CI cannot miss an owner/consumer split.
    $autoloadRegistrationChanged = $changedPaths.Contains("godot/project.godot")
    foreach ($definition in $autoloadDefinitions) {
        if (-not $autoloadRegistrationChanged -and $changedScriptPaths -notcontains $definition.RepoPath) {
            continue
        }
        $consumerLines = @(Invoke-RepositoryGit -Arguments @(
            "grep", "-l", "-w", "-e", $definition.Name, $targetCommit, "--", "godot/scripts", "godot/tests", "godot/tools"
        ) -AllowedExitCodes @(0, 1))
        foreach ($consumerLine in $consumerLines) {
            $normalizedConsumer = $consumerLine
            $commitPrefix = "${targetCommit}:"
            if ($normalizedConsumer.StartsWith($commitPrefix, [StringComparison]::Ordinal)) {
                $normalizedConsumer = $normalizedConsumer.Substring($commitPrefix.Length)
            }
            if ($treeFiles.Contains($normalizedConsumer) -and $normalizedConsumer.EndsWith(".gd", [StringComparison]::OrdinalIgnoreCase)) {
                [void]$selectedScriptRepoPaths.Add($normalizedConsumer)
            }
        }
    }
}

$materializedScriptRepoPaths = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
foreach ($selectedPath in $selectedScriptRepoPaths) {
    [void]$materializedScriptRepoPaths.Add($selectedPath)
}
foreach ($autoloadPath in $autoloadScriptRepoPaths) {
    [void]$materializedScriptRepoPaths.Add($autoloadPath)
}
[void]$materializedScriptRepoPaths.Add("godot/tools/gd_warning_scan.gd")
Write-Verbose "Selected $($selectedScriptRepoPaths.Count) primary scripts before dependency closure."

if (-not $Full -and $materializedScriptRepoPaths.Count -gt 0) {
    $classLines = @(Invoke-RepositoryGit -Arguments @(
        "grep", "-n", "-E", "^[[:space:]]*class_name[[:space:]]+[A-Za-z_][A-Za-z0-9_]*", $targetCommit,
        "--", "godot/scripts", "godot/tests", "godot/tools"
    ) -AllowedExitCodes @(0, 1))
    foreach ($classLine in $classLines) {
        $normalizedClassLine = $classLine
        $commitPrefix = "${targetCommit}:"
        if ($normalizedClassLine.StartsWith($commitPrefix, [StringComparison]::Ordinal)) {
            $normalizedClassLine = $normalizedClassLine.Substring($commitPrefix.Length)
        }
        if ($normalizedClassLine -match '^(?<path>.+?\.gd):[0-9]+:.*class_name\s+(?<name>[A-Za-z_][A-Za-z0-9_]*)') {
            [void]$materializedScriptRepoPaths.Add($Matches.path)
        }
    }
    Write-Verbose "Materialized $($materializedScriptRepoPaths.Count) scripts after adding class_name owners."

    $expanded = $true
    $closurePass = 0
    while ($expanded) {
        $closurePass += 1
        $expanded = $false
        Write-Verbose "Dependency closure pass $closurePass starts with $($materializedScriptRepoPaths.Count) scripts."
        foreach ($scriptPath in @($materializedScriptRepoPaths)) {
            if (-not $treeFiles.Contains($scriptPath)) {
                continue
            }
            $content = Get-TreeBlobText -RepoPath $scriptPath
            foreach ($reference in [regex]::Matches($content, '(?:preload|load)\(\s*["'']res://(?<path>[^"'']+?\.gd)["'']\s*\)')) {
                $dependencyPath = "godot/$($reference.Groups['path'].Value)"
                if ($treeFiles.Contains($dependencyPath) -and $materializedScriptRepoPaths.Add($dependencyPath)) {
                    $expanded = $true
                }
            }
        }
    }
}
Write-Verbose "Dependency closure completed with $($materializedScriptRepoPaths.Count) scripts."

$bulkWarningCount = Write-BulkLandingWarnings -BaseCommit $baseCommit -TargetCommit $targetCommit
Write-Verbose "Bulk landing scan completed with $bulkWarningCount warnings."
$sidecarRelevantChange = @($changedPaths | Where-Object {
    $_.EndsWith(".tscn", [StringComparison]::OrdinalIgnoreCase) -or
    $_.EndsWith(".tres", [StringComparison]::OrdinalIgnoreCase) -or
    $_.EndsWith(".uid", [StringComparison]::OrdinalIgnoreCase) -or
    $_.EndsWith(".import", [StringComparison]::OrdinalIgnoreCase) -or
    [IO.Path]::GetExtension($_).ToLowerInvariant() -in @(".png", ".jpg", ".jpeg", ".webp", ".svg", ".wav", ".ogg", ".mp3", ".ttf", ".otf", ".glb", ".gltf")
}).Count -gt 0 -or $selectedMetadataRepoPaths.Count -gt 0
if (-not $Full -and -not [string]::IsNullOrWhiteSpace($baseCommit) -and
    $selectedScriptRepoPaths.Count -eq 0 -and -not $sidecarRelevantChange) {
    Write-Host ("Committed symbol integrity: tree={0} mode=incremental scripts=0/{1} materialized=0 autoloads={2} base={3}" -f $targetCommit.Substring(0, 12), $allScriptRepoPaths.Count, $autoloadScriptRepoPaths.Count, $baseCommit.Substring(0, 12))
    Write-Host ("Committed symbol integrity summary: diagnostics=0 parse=0 sidecar=0 affected_files=0 allowed=0 drift=0 new=0 bulk_warnings={0}" -f $bulkWarningCount)
    Write-Host "Committed symbol integrity gate passed."
    return
}
$tempBase = [IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\', '/')
$tempRoot = Join-Path $tempBase ("bosspong-committed-symbol-integrity-{0}-{1}" -f $PID, [Guid]::NewGuid().ToString("N"))
$snapshotRoot = Join-Path $tempRoot "tree"
$snapshotProject = Join-Path $snapshotRoot "godot"
$archivePath = Join-Path $tempRoot "tree.zip"
$validationPriorityContext = $null

try {
    New-Item -ItemType Directory -Path $snapshotRoot -Force | Out-Null
    $archiveEntries = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    [void]$archiveEntries.Add("godot/project.godot")
    if ($Full -or [string]::IsNullOrWhiteSpace($baseCommit)) {
        foreach ($candidate in @("godot/scripts", "godot/tests", "godot/tools", "godot/addons", "godot/scenes")) {
            if (@($treeFileLines | Where-Object { $_.StartsWith("$candidate/", [StringComparison]::Ordinal) }).Count -gt 0) {
                [void]$archiveEntries.Add($candidate)
            }
        }
        foreach ($metadataPath in $treeFileLines) {
            if ($metadataPath.EndsWith(".tscn", [StringComparison]::OrdinalIgnoreCase) -or
                $metadataPath.EndsWith(".tres", [StringComparison]::OrdinalIgnoreCase)) {
                [void]$archiveEntries.Add($metadataPath)
            }
        }
    }
    else {
        foreach ($scriptPath in $materializedScriptRepoPaths) {
            if ($treeFiles.Contains($scriptPath)) {
                [void]$archiveEntries.Add($scriptPath)
            }
            if ($treeFiles.Contains("$scriptPath.uid")) {
                [void]$archiveEntries.Add("$scriptPath.uid")
            }
        }
        foreach ($metadataPath in $selectedMetadataRepoPaths) {
            [void]$archiveEntries.Add($metadataPath)
        }
    }
    Expand-RepositoryArchive -Commit $targetCommit -Entries @($archiveEntries) -ArchivePath $archivePath -Destination $snapshotRoot

    $scannerPath = Join-Path $snapshotProject "tools\gd_warning_scan.gd"
    if (-not (Test-Path -LiteralPath $scannerPath -PathType Leaf)) {
        throw "Target commit does not contain godot/tools/gd_warning_scan.gd."
    }

    $existingScanRoots = @((Join-Path $snapshotProject "scripts"), (Join-Path $snapshotProject "tests"), (Join-Path $snapshotProject "tools") | Where-Object { Test-Path -LiteralPath $_ -PathType Container })
    $materializedScripts = @(Get-ChildItem -LiteralPath $existingScanRoots -Recurse -File -Filter "*.gd" | Sort-Object FullName)
    $selectedPaths = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    foreach ($selectedRepoPath in $selectedScriptRepoPaths) {
        [void]$selectedPaths.Add("res://$($selectedRepoPath.Substring(6))")
    }

    $selectedScripts = @($materializedScripts | Where-Object {
        $selectedPaths.Contains((Get-ResPath -ProjectRoot $snapshotProject -AbsolutePath $_.FullName))
    })
    $modeName = if ($Full) { "full" } elseif ([string]::IsNullOrWhiteSpace($baseCommit)) { "full-fallback" } else { "incremental" }
    Write-Host ("Committed symbol integrity: tree={0} mode={1} scripts={2}/{3} materialized={4} autoloads={5} base={6}" -f $targetCommit.Substring(0, 12), $modeName, $selectedScripts.Count, $allScriptRepoPaths.Count, $materializedScripts.Count, $autoloadScriptRepoPaths.Count, $(if ($baseCommit) { $baseCommit.Substring(0, 12) } else { "none" }))

    $allScanOutput = [Collections.Generic.List[string]]::new()
    if ($selectedScripts.Count -gt 0) {
        $includeListPath = Join-Path $snapshotProject ".committed_symbol_scan_paths.txt"
        [IO.File]::WriteAllLines($includeListPath, @($selectedPaths | Sort-Object), [Text.UTF8Encoding]::new($false))

        . (Join-Path $PSScriptRoot "assert_no_interactive_godot_game.ps1")
        . (Join-Path $PSScriptRoot "resolve_godot_exe.ps1")
        $liveProjectPath = Join-Path $repoRootFull "godot"
        Write-Host ("Committed symbol integrity guard: live_project={0} snapshot_project={1} allow_during_play=true" -f $liveProjectPath, $snapshotProject)
        $validationPriorityContext = Assert-NoInteractiveGodotGame -ProjectPath $liveProjectPath -OperationName "Committed-tree symbol integrity scan" -AllowDuringPlay
        $godotPath = Resolve-GodotConsolePath -GodotExe $GodotExe
        $scanLogDir = Join-Path $snapshotProject ".godot\codex_logs"
        New-Item -ItemType Directory -Path $scanLogDir -Force | Out-Null

        $bootstrapLog = Join-Path $scanLogDir ("committed_symbol_bootstrap_{0}_{1}.log" -f $PID, [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff"))
        $previousErrorActionPreference = $ErrorActionPreference
        $ErrorActionPreference = "Continue"
        try {
            $null = & $godotPath --headless --editor --path $snapshotProject --log-file $bootstrapLog --quit-after 2 2>&1
            $bootstrapExit = $LASTEXITCODE
        }
        finally {
            $ErrorActionPreference = $previousErrorActionPreference
        }
        if ($bootstrapExit -ne 0) {
            Write-Warning "Godot class-cache bootstrap exited $bootstrapExit; continuing with the committed-tree parser."
        }

        $startIndex = 0
        do {
            $scanLog = Join-Path $scanLogDir ("committed_symbol_scan_{0}_{1}_{2}.log" -f $PID, $startIndex, [DateTime]::UtcNow.ToString("yyyyMMddHHmmssfff"))
            $scanArgs = @(
                "--headless", "--path", $snapshotProject, "--log-file", $scanLog,
                "--script", "res://tools/gd_warning_scan.gd", "--",
                "--include-list=res://.committed_symbol_scan_paths.txt",
                "--start-index=$startIndex", "--max-count=$ChunkSize"
            )
            $previousErrorActionPreference = $ErrorActionPreference
            $ErrorActionPreference = "Continue"
            try {
                $chunkOutput = @(& $godotPath @scanArgs 2>&1 | ForEach-Object { $_.ToString() })
                $chunkExit = $LASTEXITCODE
            }
            finally {
                $ErrorActionPreference = $previousErrorActionPreference
            }
            foreach ($outputLine in $chunkOutput) {
                $allScanOutput.Add($outputLine)
            }
            if ($chunkExit -ne 0) {
                throw "Committed-tree Godot parser exited $chunkExit at chunk start $startIndex."
            }
            if (-not ($chunkOutput -contains "gd_warning_scan: done")) {
                throw "Committed-tree Godot parser did not emit its terminal marker at chunk start $startIndex."
            }
            $reportedScriptCounts = @($chunkOutput | ForEach-Object {
                if ($_ -match '^gd_warning_scan: scanning (?<count>[0-9]+) scripts$') {
                    [int]$Matches.count
                }
            })
            if ($reportedScriptCounts.Count -eq 0) {
                throw "Committed-tree Godot parser did not report the script count at chunk start $startIndex."
            }
            foreach ($reportedScriptCount in $reportedScriptCounts) {
                if ($reportedScriptCount -ne $selectedScripts.Count) {
                    throw "Committed-tree Godot parser script-count mismatch at chunk start ${startIndex}: expected $($selectedScripts.Count), reported $reportedScriptCount."
                }
            }
            $startIndex += $ChunkSize
        } while ($startIndex -lt $selectedScripts.Count)
    }

    $diagnosticsByEntry = [ordered]@{}
    foreach ($diagnostic in @(ConvertFrom-GodotDiagnostics -Output $allScanOutput.ToArray())) {
        if (-not $diagnosticsByEntry.Contains($diagnostic.BaselineEntry)) {
            $diagnosticsByEntry[$diagnostic.BaselineEntry] = $diagnostic
        }
    }
    foreach ($diagnostic in @(Get-MissingScriptReferenceDiagnostics -SnapshotProject $snapshotProject -TreeFiles $treeFiles -ScannedScripts $selectedScripts -AutoloadDefinitions $autoloadDefinitions)) {
        if (-not $diagnosticsByEntry.Contains($diagnostic.BaselineEntry)) {
            $diagnosticsByEntry[$diagnostic.BaselineEntry] = $diagnostic
        }
    }
    foreach ($diagnostic in @(Get-SidecarDiagnostics -SnapshotProject $snapshotProject -TreeFiles $treeFiles -ScannedScripts $selectedScripts -ChangedPaths $changedPaths -ScanFullTree:$Full)) {
        if (-not $diagnosticsByEntry.Contains($diagnostic.BaselineEntry)) {
            $diagnosticsByEntry[$diagnostic.BaselineEntry] = $diagnostic
        }
    }

    $baselineEntries = Get-BaselineEntries -Commit $targetCommit -TreeFiles $treeFiles
    $newDiagnostics = [Collections.Generic.List[object]]::new()
    $allowedEntriesSeen = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    $driftDiagnostics = [Collections.Generic.List[object]]::new()
    foreach ($diagnostic in @($diagnosticsByEntry.Values | Sort-Object Path, Line, Kind, Symbol)) {
        $prefix = "NEW"
        if ($baselineEntries.Exact.Contains($diagnostic.BaselineEntry)) {
            $prefix = "ALLOWED"
            [void]$allowedEntriesSeen.Add($diagnostic.BaselineEntry)
        }
        elseif ($baselineEntries.ByStableKey.ContainsKey($diagnostic.MatchKey)) {
            $matchingEntries = @($baselineEntries.ByStableKey[$diagnostic.MatchKey])
            $expectedEntry = @($matchingEntries | Where-Object { -not $allowedEntriesSeen.Contains($_) } | Select-Object -First 1)
            if ($expectedEntry.Count -gt 0) {
                $prefix = "DRIFT"
                [void]$allowedEntriesSeen.Add($expectedEntry[0])
                $driftDiagnostics.Add([PSCustomObject]@{
                    Expected = $expectedEntry[0]
                    Observed = $diagnostic.BaselineEntry
                })
            }
            else {
                # A baseline entry may drift once, but it must not become a
                # wildcard for additional calls to the same missing symbol.
                $newDiagnostics.Add($diagnostic)
            }
        }
        else {
            $newDiagnostics.Add($diagnostic)
        }
        Write-Host ("{0} {1}:{2} [{3}] {4} -- {5}" -f $prefix, $diagnostic.Path, $diagnostic.Line, $diagnostic.Kind, $diagnostic.Symbol, $diagnostic.Message)
        if ($prefix -eq "NEW") {
            Write-Host ("BASELINE_ENTRY {0}" -f $diagnostic.BaselineEntry)
        }
    }

    foreach ($drift in $driftDiagnostics) {
        Write-Warning ("Baseline line drift: expected '{0}', observed '{1}'. Refresh the ledger after owner review." -f $drift.Expected, $drift.Observed)
    }

    $staleBaseline = @()
    if ($Full -or [string]::IsNullOrWhiteSpace($baseCommit)) {
        $staleBaseline = @($baselineEntries.Exact | Where-Object { -not $allowedEntriesSeen.Contains($_) } | Sort-Object)
    }
    if ($staleBaseline.Count -gt 0) {
        Write-Warning "$($staleBaseline.Count) baseline entries were not observed in this scan; prune them when their owner repair lands."
    }
    $affectedFiles = @($diagnosticsByEntry.Values | Select-Object -ExpandProperty Path -Unique).Count
    $parseCount = @($diagnosticsByEntry.Values | Where-Object { $_.Kind -notmatch 'sidecar' -and $_.Kind -ne 'uid_mismatch' }).Count
    $sidecarCount = $diagnosticsByEntry.Count - $parseCount
    if (-not [string]::IsNullOrWhiteSpace($BaselineCandidateOutput)) {
        $candidateOutputFull = [IO.Path]::GetFullPath($BaselineCandidateOutput)
        $candidateParent = Split-Path -Parent $candidateOutputFull
        if (-not (Test-Path -LiteralPath $candidateParent -PathType Container)) {
            throw "BaselineCandidateOutput parent does not exist: $candidateParent"
        }
        [IO.File]::WriteAllLines($candidateOutputFull, @($diagnosticsByEntry.Keys | Sort-Object), [Text.UTF8Encoding]::new($false))
        Write-Host "Wrote baseline candidate: $candidateOutputFull"
    }
    Write-Host ("Committed symbol integrity summary: diagnostics={0} parse={1} sidecar={2} affected_files={3} allowed={4} drift={5} new={6} bulk_warnings={7}" -f $diagnosticsByEntry.Count, $parseCount, $sidecarCount, $affectedFiles, $allowedEntriesSeen.Count, $driftDiagnostics.Count, $newDiagnostics.Count, $bulkWarningCount)

    if ($newDiagnostics.Count -gt 0 -and -not $ReportOnly) {
        throw "Committed symbol integrity gate rejected $($newDiagnostics.Count) new violation(s)."
    }
    if ($ReportOnly) {
        Write-Host "Committed symbol integrity report-only scan completed."
    }
    else {
        Write-Host "Committed symbol integrity gate passed."
    }
}
finally {
    if ($null -ne $validationPriorityContext) {
        Restore-GodotValidationPriority -Context $validationPriorityContext
    }
    if (Test-Path -LiteralPath $tempRoot) {
        $tempRootFull = [IO.Path]::GetFullPath($tempRoot)
        $expectedPrefix = $tempBase + [IO.Path]::DirectorySeparatorChar + "bosspong-committed-symbol-integrity-"
        if (-not $tempRootFull.StartsWith($expectedPrefix, [StringComparison]::OrdinalIgnoreCase)) {
            throw "Refusing to clean unexpected symbol-integrity temp path: $tempRootFull"
        }
        Remove-Item -LiteralPath $tempRootFull -Recurse -Force
    }
}
