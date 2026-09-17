param()
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = $PSScriptRoot
$specs = @(
    @{Id='C6-9'; Source='nimbus_manual_v1.png'; Output='smasher_nimbus_ride_manual_icon_imagegen_v1.png'; Size=256; Draw=240; X=8; Y=2},
    @{Id='C7-14'; Source='defeat_skull_v1.png'; Output='scoreboard_defeat_skull_imagegen_v1.png'; Size=512; Draw=478; X=17; Y=24},
    @{Id='D1-2'; Source='samramansang_v1.png'; Output='samramansang_mugong_icon_imagegen_v1.png'; Size=128; Draw=120; X=4; Y=4}
)
function New-Canvas([int]$width, [int]$height) {
    return [Drawing.Bitmap]::new($width, $height, [Drawing.Imaging.PixelFormat]::Format32bppArgb)
}
function Set-Quality($graphics) {
    $graphics.CompositingQuality = [Drawing.Drawing2D.CompositingQuality]::HighQuality
    $graphics.InterpolationMode = [Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $graphics.PixelOffsetMode = [Drawing.Drawing2D.PixelOffsetMode]::HighQuality
}
# Size/padding normalization only: the complete source canvas is retained.
# No chroma-key, repaint, alpha threshold, contour repair, or subject crop.
foreach ($spec in $specs) {
    $source = [Drawing.Bitmap]::new((Join-Path $root ('source/' + $spec.Source)))
    $target = New-Canvas $spec.Size $spec.Size
    $graphics = [Drawing.Graphics]::FromImage($target)
    try {
        Set-Quality $graphics
        $graphics.Clear([Drawing.Color]::Transparent)
        $graphics.DrawImage($source, [Drawing.Rectangle]::new($spec.X, $spec.Y, $spec.Draw, $spec.Draw))
        $target.Save((Join-Path $root ('candidates/' + $spec.Output)), [Drawing.Imaging.ImageFormat]::Png)
    } finally { $graphics.Dispose(); $target.Dispose(); $source.Dispose() }
}
$sheet = New-Canvas 1080 680
$graphics = [Drawing.Graphics]::FromImage($sheet)
$font = [Drawing.Font]::new('Malgun Gothic', 17)
$smallFont = [Drawing.Font]::new('Malgun Gothic', 11)
$white = [Drawing.SolidBrush]::new([Drawing.Color]::FromArgb(244, 234, 216))
$darkBrush = [Drawing.SolidBrush]::new([Drawing.Color]::FromArgb(25, 31, 43))
$lightBrush = [Drawing.SolidBrush]::new([Drawing.Color]::FromArgb(233, 222, 200))
try {
    Set-Quality $graphics
    $graphics.Clear([Drawing.Color]::FromArgb(15, 19, 28))
    $labels = @('C6-9  근두운비행', 'C7-14  패배 엠블럼', 'D1-2  삼라만상')
    for ($i=0; $i -lt $specs.Count; $i++) {
        $spec = $specs[$i]
        $x = 20 + $i * 360
        $graphics.DrawString($labels[$i], $font, $white, $x, 16)
        $graphics.DrawString(('생산 PNG: {0} x {0}' -f $spec.Size), $smallFont, $white, $x, 50)
        $icon = [Drawing.Bitmap]::new((Join-Path $root ('candidates/' + $spec.Output)))
        try {
            $graphics.FillRectangle($darkBrush, $x, 83, 320, 320)
            $graphics.DrawImage($icon, [Drawing.Rectangle]::new($x+10, 93, 300, 300))
            $graphics.DrawString('24 / 32 / 64 px (1:1)', $smallFont, $white, $x, 416)
            foreach ($row in @(0,1)) {
                $y = 448 + 90 * $row
                $graphics.FillRectangle($(if ($row -eq 0) {$darkBrush} else {$lightBrush}), $x, $y, 320, 80)
                $offsets = @(24,100,204)
                $sizes = @(24,32,64)
                for ($j=0; $j -lt 3; $j++) {
                    $size = $sizes[$j]
                    $graphics.DrawImage($icon, [Drawing.Rectangle]::new($x+$offsets[$j], $y+(80-$size)/2, $size, $size))
                }
            }
        } finally { $icon.Dispose() }
    }
    $graphics.DrawString('승인 대기 시안 / 런타임 배선 없음 / 원본 전체를 유지한 크기 정규화', $smallFont, $white, 20, 643)
    $sheet.Save((Join-Path $root 'qa/review_sheet.png'), [Drawing.Imaging.ImageFormat]::Png)
} finally {
    $graphics.Dispose(); $sheet.Dispose(); $font.Dispose(); $smallFont.Dispose()
    $white.Dispose(); $darkBrush.Dispose(); $lightBrush.Dispose()
}
$specs | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath (Join-Path $root 'qa/normalization.json') -Encoding UTF8
Write-Output 'FEEDBACK28_CANDIDATES prepared=3 source_crop=none'
