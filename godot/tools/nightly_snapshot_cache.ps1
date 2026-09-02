function Get-NightlyFileSha256 {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path
    )

    return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash
}

function Get-NightlyDeclaredImportArtifacts {
    param(
        [Parameter(Mandatory = $true)]
        [string]$ImportPath
    )

    $contents = Get-Content -LiteralPath $ImportPath -Raw -Encoding UTF8
    return @([regex]::Matches($contents, 'res://\.godot/imported/[^"\r\n]+') |
        ForEach-Object {
            $_.Value.Substring('res://.godot/imported/'.Length).Replace('/', '\')
        } |
        Sort-Object -Unique)
}

function Test-NightlyImportSourceMatch {
    param(
        [Parameter(Mandatory = $true)]
        [string]$SnapshotImportPath,
        [Parameter(Mandatory = $true)]
        [string]$SourceImportPath
    )

    if (-not (Test-Path -LiteralPath $SourceImportPath -PathType Leaf)) {
        return $false
    }
    $snapshotImport = Get-Item -LiteralPath $SnapshotImportPath
    $sourceImport = Get-Item -LiteralPath $SourceImportPath
    if ($snapshotImport.Length -ne $sourceImport.Length -or
        (Get-NightlyFileSha256 -Path $SnapshotImportPath) -ne
            (Get-NightlyFileSha256 -Path $SourceImportPath)) {
        return $false
    }

    $snapshotAssetPath = $SnapshotImportPath.Substring(0, $SnapshotImportPath.Length - 7)
    $sourceAssetPath = $SourceImportPath.Substring(0, $SourceImportPath.Length - 7)
    if (-not (Test-Path -LiteralPath $snapshotAssetPath -PathType Leaf) -or
        -not (Test-Path -LiteralPath $sourceAssetPath -PathType Leaf)) {
        return $false
    }
    $snapshotAsset = Get-Item -LiteralPath $snapshotAssetPath
    $sourceAsset = Get-Item -LiteralPath $sourceAssetPath
    if ($snapshotAsset.Length -ne $sourceAsset.Length) {
        return $false
    }
    return (Get-NightlyFileSha256 -Path $snapshotAssetPath) -eq
        (Get-NightlyFileSha256 -Path $sourceAssetPath)
}

function Sync-NightlySnapshotImportedCache {
    param(
        [Parameter(Mandatory = $true)]
        [string]$SourceProjectPath,
        [Parameter(Mandatory = $true)]
        [string]$SnapshotProjectPath
    )

    $sourceProjectFull = [System.IO.Path]::GetFullPath($SourceProjectPath).TrimEnd('\', '/')
    $snapshotProjectFull = [System.IO.Path]::GetFullPath($SnapshotProjectPath).TrimEnd('\', '/')
    if ($sourceProjectFull.Equals($snapshotProjectFull, [System.StringComparison]::OrdinalIgnoreCase)) {
        throw "Nightly snapshot cache source and target must differ"
    }
    $sourceImportedRoot = [System.IO.Path]::GetFullPath(
        (Join-Path $sourceProjectFull ".godot\imported")
    ).TrimEnd('\', '/')
    $snapshotImportedRoot = [System.IO.Path]::GetFullPath(
        (Join-Path $snapshotProjectFull ".godot\imported")
    ).TrimEnd('\', '/')
    New-Item -ItemType Directory -Force -Path $snapshotImportedRoot | Out-Null

    $stopwatch = [System.Diagnostics.Stopwatch]::StartNew()
    $compatibleImports = 0
    $copiedArtifacts = 0
    $invalidatedArtifacts = 0
    $visitedArtifacts = [System.Collections.Generic.HashSet[string]]::new(
        [System.StringComparer]::OrdinalIgnoreCase
    )
    $snapshotGodotPrefix = [System.IO.Path]::GetFullPath(
        (Join-Path $snapshotProjectFull ".godot")
    ).TrimEnd('\', '/') + [System.IO.Path]::DirectorySeparatorChar
    $snapshotImports = @(Get-ChildItem `
        -LiteralPath $snapshotProjectFull `
        -Recurse `
        -Filter "*.import" `
        -File |
        Where-Object {
            -not $_.FullName.StartsWith(
                $snapshotGodotPrefix,
                [System.StringComparison]::OrdinalIgnoreCase
            )
        })

    foreach ($snapshotImport in $snapshotImports) {
        $relativeImport = $snapshotImport.FullName.Substring($snapshotProjectFull.Length).TrimStart('\', '/')
        $sourceImportPath = Join-Path $sourceProjectFull $relativeImport
        $isCompatible = Test-NightlyImportSourceMatch `
            -SnapshotImportPath $snapshotImport.FullName `
            -SourceImportPath $sourceImportPath
        if ($isCompatible) {
            $compatibleImports += 1
        }

        foreach ($relativeArtifact in @(Get-NightlyDeclaredImportArtifacts -ImportPath $snapshotImport.FullName)) {
            if (-not $visitedArtifacts.Add($relativeArtifact)) {
                continue
            }
            $targetArtifactPath = [System.IO.Path]::GetFullPath(
                (Join-Path $snapshotImportedRoot $relativeArtifact)
            )
            if (-not $targetArtifactPath.StartsWith(
                $snapshotImportedRoot + [System.IO.Path]::DirectorySeparatorChar,
                [System.StringComparison]::OrdinalIgnoreCase
            )) {
                throw "Snapshot import artifact escapes its cache root: $relativeArtifact"
            }

            if ($isCompatible) {
                $sourceArtifactPath = [System.IO.Path]::GetFullPath(
                    (Join-Path $sourceImportedRoot $relativeArtifact)
                )
                if ($sourceArtifactPath.StartsWith(
                    $sourceImportedRoot + [System.IO.Path]::DirectorySeparatorChar,
                    [System.StringComparison]::OrdinalIgnoreCase
                ) -and (Test-Path -LiteralPath $sourceArtifactPath -PathType Leaf)) {
                    $targetParent = Split-Path $targetArtifactPath -Parent
                    New-Item -ItemType Directory -Force -Path $targetParent | Out-Null
                    Copy-Item -LiteralPath $sourceArtifactPath -Destination $targetArtifactPath -Force
                    $copiedArtifacts += 1
                }
            }
            elseif (Test-Path -LiteralPath $targetArtifactPath -PathType Leaf) {
                Remove-Item -LiteralPath $targetArtifactPath -Force
                $invalidatedArtifacts += 1
            }
        }
    }
    $stopwatch.Stop()

    return [pscustomobject]@{
        ScannedImports = $snapshotImports.Count
        CompatibleImports = $compatibleImports
        CopiedArtifacts = $copiedArtifacts
        InvalidatedArtifacts = $invalidatedArtifacts
        ElapsedSec = [int][Math]::Ceiling($stopwatch.Elapsed.TotalSeconds)
    }
}
