param(
    [string]$Variant = 'anime_imagegen_v2',
    [int]$ExpectedHeight = 1152,
    [string]$ReportDirectory = $PSScriptRoot
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;
public static class SanjeokPixels {
    public static string Check(string folder, string variant, int height) {
        byte[] closed = null;
        string report = "";
        foreach (string pose in new [] {"closed_sleeve", "sleeve_raised", "shadow"}) {
            using (var image = new Bitmap(System.IO.Path.Combine(folder, "sanjeok_portrait_"+pose+"_"+variant+".png"))) {
                if (image.Width != 768 || image.Height != height) throw new Exception("Unexpected size");
                var d = image.LockBits(new Rectangle(0,0,image.Width,image.Height), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
                var p = new byte[d.Stride*d.Height]; Marshal.Copy(d.Scan0,p,0,p.Length); image.UnlockBits(d);
                int transparent=0, opaque=0, partial=0, spill=0, mismatch=0;
                for (int i=0; i<p.Length; i+=4) {
                    if (p[i+3]==0) transparent++; else if(p[i+3]==255) opaque++; else partial++;
                    if(p[i+3]>128 && p[i]>p[i+1]+24 && p[i+2]>p[i+1]+24) spill++;
                    if(pose=="shadow" && closed[i+3]!=p[i+3]) mismatch++;
                }
                if(pose=="closed_sleeve") closed=p;
                if(transparent<image.Width*height/5 || opaque<image.Width*height/3 || spill!=0 || mismatch!=0) throw new Exception("Alpha/spill failure: "+pose);
                report += pose+": 768x"+height+" transparent="+transparent+" opaque="+opaque+" partial="+partial+" magenta_spill="+spill+" shadow_alpha_mismatch="+mismatch+Environment.NewLine;
            }
        }
        return report+"sanjeok_asset_pixels: ok";
    }
}
'@
$repo = (Resolve-Path (Join-Path $PSScriptRoot '../../../..')).Path
$result = [SanjeokPixels]::Check((Join-Path $repo 'godot/assets/sprites/tower/noncombat/sanjeok_npc'), $Variant, $ExpectedHeight)
$result | Tee-Object -FilePath (Join-Path $ReportDirectory 'asset_pixels.txt')
