param([string]$RepositoryRoot = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$ffmpeg = (Get-Command ffmpeg -ErrorAction Stop).Source
$utf8 = [Text.UTF8Encoding]::new($false)
$config = [IO.File]::ReadAllText((Join-Path $RepositoryRoot 'godot/scripts/characters/viper_skill_config.gd'))
$displayNameKo = [regex]::Match($config, '(?s)"ricochet_slash":\s*\{.*?"korean":\s*"([^"]+)"').Groups[1].Value
if (-not $displayNameKo) { throw 'Missing canonical Korean skill name' }
$manualSuffix = '" \uBE44\uAE09"' | ConvertFrom-Json
$specs = @(
    @{
        Name='viper_ricochet_slash_skill_orb_imagegen_v2'; Folder='skills'
        Filter='format=rgba,scale=256:256:flags=lanczos'
        Reference='viper_wall_leap_raid_skill_orb_imagegen_v1'
        Resize='1254x1254 RGBA to 256x256 with ffmpeg Lanczos'; Display=$displayNameKo
    },
    @{
        Name='viper_ricochet_slash_manual_icon_imagegen_v2'; Folder='perks'
        Filter='format=rgba,scale=248:248:flags=lanczos,pad=256:256:4:4:color=0x00000000'
        Reference='viper_wall_leap_raid_manual_icon_imagegen_v1'
        Resize='1254x1254 RGBA to 248x248 with ffmpeg Lanczos, centered on transparent 256x256'; Display=($displayNameKo + $manualSuffix)
    }
)
foreach ($spec in $specs) {
    $sourceRelative = 'docs/art_candidates/viper_ricochet_slash/' + $spec.Name + '.png'
    $source = Join-Path $RepositoryRoot $sourceRelative
    $destinationRelative = 'godot/assets/sprites/' + $spec.Folder + '/' + $spec.Name + '.png'
    $destination = Join-Path $RepositoryRoot $destinationRelative
    $sourceHash = (Get-FileHash -LiteralPath $source -Algorithm SHA256).Hash.ToLowerInvariant()
    & $ffmpeg -hide_banner -loglevel error -y -i $source -vf $spec.Filter -frames:v 1 -threads 1 -update 1 $destination
    if ($LASTEXITCODE -ne 0) { throw ('RS1 icon export failed: ' + $spec.Name) }
    $bitmap = [Drawing.Bitmap]::new($destination)
    try {
        if ($bitmap.Width -ne 256 -or $bitmap.Height -ne 256) { throw 'RS1 icon must be 256x256' }
        $corners = @($bitmap.GetPixel(0,0).A, $bitmap.GetPixel(255,0).A, $bitmap.GetPixel(0,255).A, $bitmap.GetPixel(255,255).A)
        if (@($corners | Where-Object { $_ -ne 0 }).Count -gt 0) { throw 'RS1 icon corners must stay transparent' }
        $minX = 256; $minY = 256; $maxX = -1; $maxY = -1
        for ($y = 0; $y -lt 256; $y++) {
            for ($x = 0; $x -lt 256; $x++) {
                if ($bitmap.GetPixel($x,$y).A -gt 0) {
                    $minX = [Math]::Min($minX,$x); $minY = [Math]::Min($minY,$y)
                    $maxX = [Math]::Max($maxX,$x); $maxY = [Math]::Max($maxY,$y)
                }
            }
        }
    } finally { $bitmap.Dispose() }
    $manifest = [ordered]@{
        asset_id=$spec.Name; skill_id='ricochet_slash'; display_name_ko=$spec.Display
        runtime_path=('res://assets/sprites/' + $spec.Folder + '/' + $spec.Name + '.png')
        dimensions=@(256,256)
        source_generation=[ordered]@{
            tool='built-in image_gen'; mode='RS3 reference-guided red blade edit; original accepted alpha mask retained'
            generated_output=$sourceRelative; source_sha256=$sourceHash
            approval='RS3 candidate; control tower visual review pending before landing'
            style_references=@('git-lfs-sha256:' + (Get-FileHash -LiteralPath (Join-Path $RepositoryRoot ('docs/art_candidates/viper_ricochet_slash/' + $spec.Name.Replace('_v2','_v1') + '.png')) -Algorithm SHA256).Hash.ToLowerInvariant())
            prompt_record='docs/art_candidates/viper_ricochet_slash/README.md'
        }
        postprocess=[ordered]@{
            helper='godot/tools/prepare_ricochet_slash_icons.ps1'; tool='ffmpeg Lanczos'
            filter=$spec.Filter; resize=$spec.Resize; alpha='RS3 uses the same accepted source alpha mask; RGB artwork edited by image_gen'
            reference_manifest=('res://assets/sprites/' + $spec.Folder + '/' + $spec.Reference + '_manifest.json')
        }
        qa=[ordered]@{
            rgba=$true; corner_alpha=$corners; alpha_bbox=@($minX,$minY,($maxX+1),($maxY+1))
            sha256=(Get-FileHash -LiteralPath $destination -Algorithm SHA256).Hash.ToLowerInvariant()
            file_size_bytes=(Get-Item -LiteralPath $destination).Length; rendered_sizes=@(96,32)
        }
    }
    if ($spec.Folder -eq 'perks') { $manifest['perk_id'] = 'unlock_ricochet_slash' }
    $manifestPath = Join-Path (Split-Path -Parent $destination) ($spec.Name + '_manifest.json')
    [IO.File]::WriteAllText($manifestPath, (($manifest | ConvertTo-Json -Depth 8) + "`n"), $utf8)
    Write-Output ('RS1_ICON_EXPORTED path={0} size=256x256 sha256={1}' -f $destinationRelative, $manifest.qa.sha256)
}
