param(
    [string]$Source = (Join-Path $PSScriptRoot '../docs/art_candidates/sanjeok_stockade_map_v1/floor_source.png'),
    [string]$Destination = (Join-Path $PSScriptRoot '../godot/assets/sprites/tower/combat/sanjeok/map/sanjeok_stockade_floor_v1.png')
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$sourceImage = [Drawing.Bitmap]::FromFile((Resolve-Path -LiteralPath $Source).Path)
$outputImage = [Drawing.Bitmap]::new(760, 750, [Drawing.Imaging.PixelFormat]::Format32bppArgb)
$graphics = [Drawing.Graphics]::FromImage($outputImage)
try {
    # Offline size preparation only: centered crop, no stretch or painted edits.
    $cropWidth = [Math]::Min($sourceImage.Width, $sourceImage.Height * 760.0 / 750.0)
    $cropHeight = $cropWidth * 750.0 / 760.0
    $sourceRect = [Drawing.RectangleF]::new(($sourceImage.Width - $cropWidth) / 2, ($sourceImage.Height - $cropHeight) / 2, $cropWidth, $cropHeight)
    $graphics.InterpolationMode = [Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $graphics.PixelOffsetMode = [Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $graphics.DrawImage($sourceImage, [Drawing.RectangleF]::new(0, 0, 760, 750), $sourceRect, [Drawing.GraphicsUnit]::Pixel)
    $outputImage.Save([IO.Path]::GetFullPath($Destination), [Drawing.Imaging.ImageFormat]::Png)
    Write-Host "sanjeok_floor_prepare: ok size=760x750 source_crop=$sourceRect"
} finally {
    $graphics.Dispose()
    $outputImage.Dispose()
    $sourceImage.Dispose()
}
