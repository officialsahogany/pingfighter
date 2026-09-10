"""Export imagegen-authored MI-B v2 art; no procedural art generation.

Matte extraction, layout fitting, tonal calibration and QA only. V1 is read-only.
Cream palette is the base/hue; local fiber lightness may extend its RGB endpoints.
"""
from pathlib import Path
import hashlib
import json

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter

SRC = Path(__file__).resolve().parent
ROOT = SRC.parents[1]
OUT = ROOT / 'candidate/mi_b_v2'
QA = ROOT / 'qa/mi_b_v2'
SIZE = (1920, 1080)
LUMA = np.array([0.2126, 0.7152, 0.0722])


def smoothstep(value):
    value = np.clip(value, 0, 1)
    return value * value * (3 - 2 * value)


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def stats(alpha):
    return {'mean': float(alpha.mean() / 255), 'max': float(alpha.max() / 255)}


def ink_issues(im):
    if im.mode != 'RGBA':
        return ['requires_real_RGBA']
    if im.size != SIZE:
        return ['wrong_size']
    a = np.asarray(im)
    errors = []
    if np.any(a[:811, :, 3]):
        errors.append('reserved_region_intrusion')
    if a[:, :, 3].max() > 89:
        errors.append('global_alpha_cap')
    if a[940:, :, 3].max() > 30:
        errors.append('lower_alpha_max')
    if a[940:, :, 3].mean() / 255 > 0.06:
        errors.append('lower_alpha_mean')
    if not np.all(a[:, :, :3] == 50):
        errors.append('pigment_not_323232')
    if np.count_nonzero(a[811:840, :, 3]) == 0:
        errors.append('missing_upper_mist')
    if a[840:940, :, 3].max() < 51:
        errors.append('mountains_erased')
    return errors


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    QA.mkdir(parents=True, exist_ok=True)
    raw_paper = Image.open(SRC / 'paper_fine_imagegen.png').convert('RGB').resize(SIZE, Image.Resampling.LANCZOS)
    raw_luma = np.asarray(raw_paper, dtype=float) @ LUMA
    # Preserve the generated directional fibers. Remove broad uneven lighting;
    # calibrate fine local deviations, with bounded neutral ivory lightness.
    detail = raw_luma - gaussian_filter(raw_luma, 12)
    negative_gain = 10.5 / abs(np.percentile(detail, 1))
    positive_gain = 8.5 / np.percentile(detail, 99)
    detail = np.where(detail < 0, detail * negative_gain, detail * positive_gain)
    detail = np.clip(detail, -14, 10)
    title_mask = np.zeros((1080, 1920), dtype=float)
    title_mask[58:285, 688:1233] = 1
    quiet_title = 1 - 0.65 * gaussian_filter(title_mask, 22)
    detail *= quiet_title
    base = np.array([245., 240., 229.])
    paper_rgb = np.rint(base + detail[:, :, None]).astype(np.uint8)
    paper = Image.fromarray(paper_rgb)

    # Original generated asymmetrical mountains: source crop is declared,
    # never inferred from aspect ratio. White matte has <=2 levels of noise.
    ink_source = Image.open(SRC / 'ink_white_matte_imagegen.png').convert('RGB')
    mountain_crop = (0, 595, 1672, 941)
    band = ink_source.crop(mountain_crop).resize((1920, 200), Image.Resampling.LANCZOS)
    optical = np.clip(252.0 - np.asarray(band, dtype=float) @ LUMA, 0, None)
    density = optical / optical.max()
    mountains = np.zeros((1080, 1920), dtype=float)
    mountains[840:1040] = density * (89 / 255)

    # A separately imagegen-authored mist veil joins the landscape at y811+.
    # Both generated art sources fold into ONE exported distant-ink layer.
    mist_source = Image.open(SRC / 'mist_white_matte_imagegen.png').convert('RGB')
    mist_crop = (0, 290, 1672, 700)
    mist_band = mist_source.crop(mist_crop).resize((1920, 100), Image.Resampling.LANCZOS)
    mist_optical = np.clip(252.0 - np.asarray(mist_band, dtype=float) @ LUMA, 0, None)
    mist_density = (mist_optical / mist_optical.max()) ** 0.55
    edge = smoothstep(np.arange(100) / 10) * smoothstep((99 - np.arange(100)) / 16)
    mist = np.zeros((1080, 1920), dtype=float)
    mist[811:911] = mist_density * edge[:, None] * (20 / 255)

    # White lower mist is represented by returning to the actual paper below,
    # not adding opaque white paint. Continuous transmittance preserves ridges
    # and generated lower wash structure, with no horizontal clipping seam.
    yy = np.arange(1080, dtype=float)
    lower_transmittance = 1 - 0.66 * smoothstep((yy - 907) / 33)
    mountain_fogged = mountains * lower_transmittance[:, None]
    final_alpha = 1 - (1 - mountain_fogged) * (1 - mist)
    alpha = np.rint(np.minimum(final_alpha, 89 / 255) * 255).astype(np.uint8)
    ink_rgb = np.full((1080, 1920, 4), 50, dtype=np.uint8)
    ink_rgb[:, :, 3] = alpha
    ink = Image.fromarray(ink_rgb)
    assert not ink_issues(ink), ink_issues(ink)
    composite = Image.alpha_composite(paper.convert('RGBA'), ink).convert('RGB')
    assert np.array_equal(np.asarray(composite)[:811], paper_rgb[:811])
    assets = {'plate_paper_1920x1080.png': paper,
              'plate_distant_ink_1920x1080.png': ink,
              'plate_composite_preview_1920x1080.png': composite}
    for name, im in assets.items():
        im.save(OUT / name)
    # Keep inspectable processing components in QA, not extra deliverable layers.
    Image.fromarray(np.rint(mist * 255).astype(np.uint8)).save(QA / 'upper_mist_alpha.png')
    Image.fromarray(np.rint(mountains * 255).astype(np.uint8)).save(QA / 'mountains_before_lower_fog_alpha.png')
    Image.fromarray(alpha).save(QA / 'final_ink_alpha.png')
    flat = Image.new('RGBA', SIZE, '#F5F0E5')
    Image.alpha_composite(flat, ink).convert('RGB').save(QA / 'ink_on_flat_cream.png')
    guides = composite.copy()
    d = ImageDraw.Draw(guides)
    for box, label in [((688,58,1232,284),'TITLE: alpha 0'), ((0,480,1919,810),'CENTRAL: alpha 0'),
                       ((0,940,1919,1079),'LOWER: mean <= .06 / max <= .12'),
                       ((530,956,1390,1030),'BUTTON STACK')]:
        d.rectangle(box, outline='#557784', width=2)
        d.text((box[0]+8,box[1]+6), label, fill='#557784')
    guides.save(QA / 'safe_regions_1920x1080.png')
    old_paper = Image.open(ROOT / 'candidate/plate_paper_1920x1080.png')
    old_comp = Image.open(ROOT / 'candidate/plate_composite_preview_1920x1080.png')
    detail_sheet = Image.new('RGB', (1536, 800), '#25282C')
    d = ImageDraw.Draw(detail_sheet)
    for i, im in enumerate([old_paper, paper]):
        d.text((i*768+16,12), ['V1 PAPER: 2x nearest detail','V2 PAPER: 2x nearest detail'][i], fill='white')
        detail_sheet.paste(im.crop((900,450,1284,834)).resize((768,768), Image.Resampling.NEAREST), (i*768,32))
    detail_sheet.save(QA / 'paper_fibers_before_after_2x.png')
    landscape_sheet = Image.new('RGB', (1920, 606), '#25282C')
    d = ImageDraw.Draw(landscape_sheet)
    for i, im in enumerate([old_comp, composite]):
        d.text((16,i*303+7), ['V1: lower landscape at 1:1', 'V2: lower landscape at 1:1'][i], fill='white')
        landscape_sheet.paste(im.crop((0,811,1920,1080)), (0,i*303+30))
    landscape_sheet.save(QA / 'landscape_before_after_1x.png')

    # QA-only assembled preview: no cloud or title is baked into any of the
    # three deliverables. Width1000 is a provisional handoff proposal only.
    motif = Image.open(ROOT / 'candidate/ink_cloud_motif_alpha_2048.png').convert('RGBA')
    motif = motif.crop((343,777,1686,1398)).resize((1000,462), Image.Resampling.LANCZOS)
    title_path = ROOT.parents[2] / 'godot/assets/ui/main_menu/main_menu_hwangyeokjeon_title_lockup_a.png'
    title = Image.open(title_path).convert('RGBA')
    mockup = composite.convert('RGBA')
    mockup.alpha_composite(motif, (460,348))
    mockup.alpha_composite(title)
    mockup.convert('RGB').save(QA / 'static_title_motif1000_QA_ONLY_1920x1080.png')
    layers = Image.new('RGB', (1920,400), '#25282C')
    d = ImageDraw.Draw(layers)
    for i, (label, im) in enumerate([('PAPER RGB',paper), ('DISTANT INK ON CREAM', Image.alpha_composite(flat,ink)), ('COMPOSITE RGB',composite)]):
        d.text((i*640+16,12),label,fill='white')
        layers.paste(im.resize((640,360),Image.Resampling.LANCZOS),(i*640,40))
    layers.save(QA / 'three_layer_contact_sheet.png')

    # Detection counterproofs operate on copies, never on candidate files.
    negatives = {}
    for name, kind in [('central_intrusion','reserved_region_intrusion'), ('bottom_spike','lower_alpha_max'),
                       ('bottom_mean','lower_alpha_mean'), ('missing_bridge','missing_upper_mist'),
                       ('erased_ridges','mountains_erased')]:
        bad = ink_rgb.copy()
        if name == 'central_intrusion': bad[810,960,3] = 1
        elif name == 'bottom_spike': bad[956,960,3] = 31
        elif name == 'bottom_mean': bad[940:,:,3] = 20
        elif name == 'missing_bridge': bad[811:840,:,3] = 0
        elif name == 'erased_ridges': bad[840:940,:,3] = 0
        issues = ink_issues(Image.fromarray(bad))
        assert kind in issues, (name, issues)
        negatives[name] = issues
    negatives['baked_checkerboard'] = ink_issues(Image.open(SRC / 'ink_rejected_checkerboard.png'))
    assert 'requires_real_RGBA' in negatives['baked_checkerboard']
    old_ink = np.asarray(Image.open(ROOT / 'candidate/plate_distant_ink_1920x1080.png'))[:,:,3]
    residual = paper_rgb @ LUMA - base @ LUMA
    # Dominant texture direction is measured, not inferred from the prompt.
    gy, gx = np.gradient(gaussian_filter(residual, 1.0))
    tensor = np.array([[np.mean(gx*gx), np.mean(gx*gy)], [np.mean(gx*gy), np.mean(gy*gy)]])
    eigval, eigvec = np.linalg.eigh(tensor)
    direction = eigvec[:,0]
    fiber_angle = float(np.degrees(np.arctan2(direction[1],direction[0])) % 180)
    ridge_counts = (alpha[840:940] >= 26).sum(0)
    mountain_mass = mountain_fogged[840:940].sum(0)
    gold_mask = (paper_rgb[:,:,0].astype(int)-paper_rgb[:,:,1] >= 20) & (paper_rgb[:,:,1].astype(int)-paper_rgb[:,:,2] >= 30)
    metrics = {
        'status':'candidate pixel checks PASS; composition review required; no runtime promotion',
        'paper_palette_interpretation':'cream base #F5F0E5; same hue/chroma, fiber luminance extends RGB endpoints; no user reply at export',
        'paper_rgb_min':paper_rgb.min((0,1)).tolist(), 'paper_rgb_max':paper_rgb.max((0,1)).tolist(),
        'paper_rgb_mean':paper_rgb.mean((0,1)).tolist(),
        'paper_fiber_luma_delta_range': [float(residual.min()),float(residual.max())],
        'paper_fiber_luma_delta_percentiles_1_50_99':np.percentile(residual,[1,50,99]).tolist(),
        'paper_fiber_angle_screen_degrees':fiber_angle,
        'paper_gradient_anisotropy_ratio':float(eigval[1]/eigval[0]),
        'paper_title_luma_std':float((paper_rgb[58:285,688:1233] @ LUMA).std()),
        'gold_candidate_pixels_defined_rgb_RG20_GB30':int(gold_mask.sum()),
        'ink_rgb':[50,50,50], 'ink_alpha_levels':int(np.unique(alpha).size),
        'ink_alpha_global':stats(alpha), 'ink_alpha_bbox_exclusive':list(ink.getbbox()),
        'ink_alpha_y940_inclusive':stats(alpha[940:]),
        'ink_alpha_button_y956_1030_inclusive':stats(alpha[956:1031]),
        'ink_alpha_button_rect_x530_1390':stats(alpha[956:1031,530:1391]),
        'v1_ink_alpha_y940_inclusive':stats(old_ink[940:]),
        'v1_ink_alpha_button_y956_1030_inclusive':stats(old_ink[956:1031]),
        'ink_title_nonzero_alpha':int(np.count_nonzero(alpha[58:285,688:1233])),
        'ink_central_nonzero_alpha':int(np.count_nonzero(alpha[480:811])),
        'upper_mist_alpha_max':float(mist.max()),
        'upper_mist_core_pixels_alpha_003_008':int(((mist>=.03)&(mist<=.08)).sum()),
        'bridge_rows':{str(y):stats(alpha[y:y+1]) for y in [810,811,812,816,820,825,830,835,839,840,939,940,941]},
        'mountain_left_half_mass_fraction':float(mountain_mass[:960].sum()/mountain_mass.sum()),
        'mountain_ridge_weighted_center_x':float((mountain_mass*np.arange(1920)).sum()/mountain_mass.sum()),
        'ridge_pixels_alpha_ge_01_by_thirds':[int(v.sum()) for v in np.array_split(ridge_counts,3)],
        'mountain_source_crop_exclusive':list(mountain_crop),'mountain_export_origin':[0,840],'mountain_export_size':[1920,200],
        'mist_source_crop_exclusive':list(mist_crop),'mist_export_origin':[0,811],'mist_export_size':[1920,100],
        'lower_fog_transmittance_y907_940':[1.0,0.34],
        'negative_counterproofs':negatives,
        'assets':{name:{'mode':im.mode,'size':list(im.size),'sha256':sha(OUT/name)} for name,im in assets.items()},
        'source_sha256':{p.name:sha(p) for p in SRC.glob('*.png')},
        'preserved_mi_a_sha256':sha(ROOT/'candidate/ink_cloud_motif_alpha_2048.png'),
    }
    (QA / 'metrics.json').write_text(json.dumps(metrics,indent=2)+'\n',encoding='utf-8')
    print(json.dumps(metrics,indent=2))
    print('MI-B v2 candidate export / pixel checks: PASS')
    print('MI-B v2 counterproofs: EXPECTED RED detected (6/6)')


if __name__ == '__main__':
    main()
