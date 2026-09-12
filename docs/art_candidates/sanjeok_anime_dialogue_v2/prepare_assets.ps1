param(
    [string]$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '../../..')).Path,
    [string]$SourceRoot = $PSScriptRoot,
    [string]$Variant = 'anime_imagegen_v2',
    [int]$OutputHeight = 1152
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
# Offline chroma-key cleanup only. The artwork and both poses are imagegen output.
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.Drawing.Drawing2D;
using System.Runtime.InteropServices;
public static class SanjeokMatte {
    public static void Prepare(string input, string output, bool shadow, int height) {
        using (var raw = new Bitmap(input))
        using (var rgba = new Bitmap(raw.Width, raw.Height, PixelFormat.Format32bppArgb)) {
            using (var g = Graphics.FromImage(rgba)) { g.DrawImageUnscaled(raw, 0, 0); }
            var bounds = new Rectangle(0, 0, rgba.Width, rgba.Height);
            var data = rgba.LockBits(bounds, ImageLockMode.ReadWrite, PixelFormat.Format32bppArgb);
            var pixels = new byte[data.Stride * data.Height];
            Marshal.Copy(data.Scan0, pixels, 0, pixels.Length);
            for (int i = 0; i < pixels.Length; i += 4) {
                double b = pixels[i], g = pixels[i+1], r = pixels[i+2];
                // Warm ochre/brown artwork has no blue highlights either; include
                // blue-biased antialias remnants of the generator's magenta matte.
                double spill = Math.Max(0, b-g);
                double a = 1.0;
                if (spill > 150) a = 0;
                else if (spill > 10) {
                    // The subject has no magenta. Estimate coverage from key spill,
                    // then remove key RGB before resampling the straight-alpha PNG.
                    a = Math.Max(0, 1.0 - spill / 255.0);
                    r = Math.Max(0, Math.Min(255, (r - (1-a)*255)/a));
                    b = Math.Max(0, Math.Min(255, (b - (1-a)*255)/a));
                    g = Math.Min(255, g/a);
                }
                pixels[i] = (byte)(shadow ? 20 : b);
                pixels[i+1] = (byte)(shadow ? 20 : g);
                pixels[i+2] = (byte)(shadow ? 20 : r);
                pixels[i+3] = (byte)Math.Round(a*255);
            }
            Marshal.Copy(pixels, 0, data.Scan0, pixels.Length);
            rgba.UnlockBits(data);
            using (var result = new Bitmap(768, height, PixelFormat.Format32bppArgb)) {
                using (var g = Graphics.FromImage(result)) {
                    g.CompositingMode = CompositingMode.SourceCopy;
                    g.InterpolationMode = InterpolationMode.HighQualityBicubic;
                    g.PixelOffsetMode = PixelOffsetMode.HighQuality;
                    using (var attr = new ImageAttributes()) {
                        attr.SetWrapMode(WrapMode.TileFlipXY);
                        g.DrawImage(rgba, new Rectangle(0,0,768,height), 0,0,rgba.Width,rgba.Height,GraphicsUnit.Pixel,attr);
                    }
                }
                result.Save(output, ImageFormat.Png);
            }
        }
    }
}
'@
$target = Join-Path $RepoRoot 'godot/assets/sprites/tower/noncombat/sanjeok_npc'
foreach ($pose in @('closed_sleeve', 'sleeve_raised', 'shadow')) {
    $sourcePose = if ($pose -eq 'shadow') { 'closed_sleeve' } else { $pose }
    $source = Join-Path $SourceRoot "source/${sourcePose}_magenta.png"
    $output = Join-Path $target "sanjeok_portrait_${pose}_${Variant}.png"
    [SanjeokMatte]::Prepare($source, $output, ($pose -eq 'shadow'), $OutputHeight)
    Write-Host "Prepared $pose 768x$OutputHeight RGBA: $output"
}
