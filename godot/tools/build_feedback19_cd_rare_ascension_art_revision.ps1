param(
    [string]$ProjectPath = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path,
    [switch]$Force
)

$ErrorActionPreference = "Stop"

Add-Type -AssemblyName System.Drawing

$frameSize = 128
$frameCount = 8
$alphaThreshold = 8
$minimumAnchorComponentPixels = 32
$rimInnerRadius = 43.5

$candidateDir = Join-Path $ProjectPath "assets\art_candidates\feedback19_cd\rare_ascension"
$specs = @(
    @{
        Id = "core_stabilize"
        Source = "core_stabilize_icon_sheet_candidate_v1.png"
        Destination = "core_stabilize_icon_sheet_candidate_v2.png"
        Mode = "lock_rim"
        CleanAlpha = $false
    },
    @{
        Id = "limit_break"
        Source = "limit_break_icon_sheet_candidate_v1.png"
        Destination = "limit_break_icon_sheet_candidate_v2.png"
        Mode = "lock_rim"
        CleanAlpha = $true
    },
    @{
        Id = "returning_light_step"
        Source = "returning_light_step_icon_sheet_candidate_v1.png"
        Destination = "returning_light_step_icon_sheet_candidate_v2.png"
        Mode = "preserve"
        CleanAlpha = $true
    }
)

function Get-FrameComponents {
    param(
        [System.Drawing.Bitmap]$Bitmap,
        [int]$FrameIndex
    )

    $visited = [bool[,]]::new($frameSize, $frameSize)
    $components = [System.Collections.Generic.List[object]]::new()
    for ($y = 0; $y -lt $frameSize; $y += 1) {
        for ($x = 0; $x -lt $frameSize; $x += 1) {
            if ($visited[$x, $y]) {
                continue
            }
            $visited[$x, $y] = $true
            if ($Bitmap.GetPixel($FrameIndex * $frameSize + $x, $y).A -le $alphaThreshold) {
                continue
            }
            $queue = [System.Collections.Generic.Queue[int]]::new()
            $pixels = [System.Collections.Generic.List[int]]::new()
            $queue.Enqueue($y * $frameSize + $x)
            while ($queue.Count -gt 0) {
                $packed = $queue.Dequeue()
                $pixelX = $packed % $frameSize
                $pixelY = [int][Math]::Floor($packed / $frameSize)
                $pixels.Add($packed)
                for ($offsetY = -1; $offsetY -le 1; $offsetY += 1) {
                    for ($offsetX = -1; $offsetX -le 1; $offsetX += 1) {
                        if ($offsetX -eq 0 -and $offsetY -eq 0) {
                            continue
                        }
                        $nextX = $pixelX + $offsetX
                        $nextY = $pixelY + $offsetY
                        if (
                            $nextX -lt 0 -or $nextX -ge $frameSize `
                            -or $nextY -lt 0 -or $nextY -ge $frameSize `
                            -or $visited[$nextX, $nextY]
                        ) {
                            continue
                        }
                        $visited[$nextX, $nextY] = $true
                        if (
                            $Bitmap.GetPixel(
                                $FrameIndex * $frameSize + $nextX,
                                $nextY
                            ).A -gt $alphaThreshold
                        ) {
                            $queue.Enqueue($nextY * $frameSize + $nextX)
                        }
                    }
                }
            }
            $components.Add($pixels)
        }
    }
    return $components
}

function New-CleanAnchor {
    param([System.Drawing.Bitmap]$Source)

    $anchor = [System.Drawing.Bitmap]::new(
        $frameSize,
        $frameSize,
        [System.Drawing.Imaging.PixelFormat]::Format32bppArgb
    )
    $anchor.SetResolution($Source.HorizontalResolution, $Source.VerticalResolution)
    $components = @(Get-FrameComponents -Bitmap $Source -FrameIndex 0)
    $keptSizes = [System.Collections.Generic.List[int]]::new()
    $removedSizes = [System.Collections.Generic.List[int]]::new()
    foreach ($component in $components) {
        if ($component.Count -lt $minimumAnchorComponentPixels) {
            $removedSizes.Add($component.Count)
            continue
        }
        $keptSizes.Add($component.Count)
        foreach ($packed in $component) {
            $x = $packed % $frameSize
            $y = [int][Math]::Floor($packed / $frameSize)
            $anchor.SetPixel($x, $y, $Source.GetPixel($x, $y))
        }
    }
    return @{
        Bitmap = $anchor
        KeptSizes = @($keptSizes)
        RemovedSizes = @($removedSizes)
    }
}

function Clear-DetachedAlphaArtifacts {
    param([System.Drawing.Bitmap]$Bitmap)

    $changedPixels = 0
    for ($frame = 0; $frame -lt $frameCount; $frame += 1) {
        $components = @(Get-FrameComponents -Bitmap $Bitmap -FrameIndex $frame)
        if ($components.Count -eq 0) {
            throw "Frame $($frame + 1) has no visible component after alpha cleanup."
        }
        $largest = $components | Sort-Object Count -Descending | Select-Object -First 1
        for ($y = 0; $y -lt $frameSize; $y += 1) {
            for ($x = 0; $x -lt $frameSize; $x += 1) {
                $sheetX = $frame * $frameSize + $x
                $pixel = $Bitmap.GetPixel($sheetX, $y)
                if ($pixel.A -gt 0 -and $pixel.A -le $alphaThreshold) {
                    $Bitmap.SetPixel($sheetX, $y, [System.Drawing.Color]::Transparent)
                    $changedPixels += 1
                }
            }
        }
        foreach ($component in $components) {
            if ([object]::ReferenceEquals($component, $largest)) {
                continue
            }
            foreach ($packed in $component) {
                $x = $packed % $frameSize
                $y = [int][Math]::Floor($packed / $frameSize)
                $Bitmap.SetPixel(
                    $frame * $frameSize + $x,
                    $y,
                    [System.Drawing.Color]::Transparent
                )
                $changedPixels += 1
            }
        }
    }
    return $changedPixels
}

function Write-RevisedSheet {
    param(
        [hashtable]$Spec,
        [string]$SourcePath,
        [string]$DestinationPath
    )

    if ((Test-Path -LiteralPath $DestinationPath -PathType Leaf) -and -not $Force) {
        throw "Revision already exists; pass -Force to rebuild: $DestinationPath"
    }
    $source = [System.Drawing.Bitmap]::FromFile($SourcePath)
    try {
        if ($source.Width -ne $frameSize * $frameCount -or $source.Height -ne $frameSize) {
            throw "Unexpected source dimensions: $SourcePath ($($source.Width)x$($source.Height))"
        }
        $anchorResult = New-CleanAnchor -Source $source
        $anchor = $anchorResult.Bitmap
        try {
            $output = [System.Drawing.Bitmap]::new(
                $source.Width,
                $source.Height,
                [System.Drawing.Imaging.PixelFormat]::Format32bppArgb
            )
            try {
                $output.SetResolution($source.HorizontalResolution, $source.VerticalResolution)
                $changedPixels = 0
                for ($frame = 0; $frame -lt $frameCount; $frame += 1) {
                    for ($y = 0; $y -lt $frameSize; $y += 1) {
                        for ($x = 0; $x -lt $frameSize; $x += 1) {
                            $sourceColor = $source.GetPixel($frame * $frameSize + $x, $y)
                            $anchorColor = $anchor.GetPixel($x, $y)
                            $deltaX = $x - (($frameSize - 1) / 2.0)
                            $deltaY = $y - (($frameSize - 1) / 2.0)
                            $radius = [Math]::Sqrt($deltaX * $deltaX + $deltaY * $deltaY)
                            if ($Spec.Mode -eq "lock_rim" -and $radius -ge $rimInnerRadius) {
                                $targetColor = $anchorColor
                            }
                            else {
                                $targetColor = $sourceColor
                            }
                            if ($targetColor.ToArgb() -ne $sourceColor.ToArgb()) {
                                $changedPixels += 1
                            }
                            $output.SetPixel($frame * $frameSize + $x, $y, $targetColor)
                        }
                    }
                }
                if ($Spec.CleanAlpha) {
                    $changedPixels += Clear-DetachedAlphaArtifacts -Bitmap $output
                }
                $output.Save($DestinationPath, [System.Drawing.Imaging.ImageFormat]::Png)
            }
            finally {
                $output.Dispose()
            }
        }
        finally {
            $anchor.Dispose()
        }
        $sha = (Get-FileHash -LiteralPath $DestinationPath -Algorithm SHA256).Hash.ToLowerInvariant()
        Write-Host (
            "{0}: mode={1} changed_pixels={2} kept_anchor_components={3} removed_anchor_components={4} sha256={5}" -f `
            $Spec.Id,
            $Spec.Mode,
            $changedPixels,
            (($anchorResult.KeptSizes | Sort-Object -Descending) -join ","),
            (($anchorResult.RemovedSizes | Sort-Object -Descending) -join ","),
            $sha
        )
    }
    finally {
        $source.Dispose()
    }
}

foreach ($spec in $specs) {
    $sourcePath = Join-Path $candidateDir $spec.Source
    $destinationPath = Join-Path $candidateDir $spec.Destination
    if (-not (Test-Path -LiteralPath $sourcePath -PathType Leaf)) {
        throw "Missing accepted v1 source: $sourcePath"
    }
    Write-RevisedSheet -Spec $spec -SourcePath $sourcePath -DestinationPath $destinationPath
}

Write-Host "feedback19_cd_rare_ascension_art_revision: ok"
