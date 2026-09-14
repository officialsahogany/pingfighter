"""Historical 401a091 preflight under the now-superseded protection rules.

Current rev3 uses finish_rev3_master.py, build_candidates.py, seal_candidates.py.
"""
import io
import json
import subprocess
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

from build_candidates import (ROOT, CREAM, CLOUD_PALETTE, on_background,
                              cream_component, bbox)
from style_seals import cloud_style_metrics, inner_boundary, components


def composite(original, donor, motion, frame):
    """Frozen obsolete mask, ONLY to reproduce the historical contradiction."""
    cream = cream_component(original)
    center = int(np.where(cream[:,80])[0].min())
    character = (original[:,:,3] > 0) & ~(original[:,:,None,:] == CLOUD_PALETTE).all(3).any(2)
    rider = (original[:,:,3] > 0) & ~cream
    foot, saddle = np.zeros((160,160),bool), np.zeros((160,160),bool)
    foot[center-2:center+4,58:104] = True
    saddle[90:center+4,72:90] = True
    protected = character | rider | foot | saddle
    layer, candidate = np.zeros_like(original), original.copy()
    y = int(np.where(original[:,:,3] > 0)[0].max())-33
    layer[y:y+34,36:124] = donor
    candidate[cream & ~protected] = 0
    paint = (layer[:,:,3] > 0) & ~protected
    candidate[paint] = layer[paint]
    return candidate, layer, {'protected': protected, 'rider': rider,
                              'character': character, 'foot': foot}, [36,y]


def main():
    original = np.array(Image.open(ROOT/'source/v1_idle_first_frame_reference.png').convert('RGBA'))
    baseline = subprocess.check_output(['git', 'show', '920a704da:docs/art_candidates/smasher_pixel_cloud_v2/hanmiryang_pixel_idle_v2_4x2_160.png'])
    previous = np.array(Image.open(io.BytesIO(baseline)).convert('RGBA'))[:160, :160]
    donor = np.array(Image.open(ROOT/'source/cloud_rev3b_snap_preview.png').convert('RGBA'))
    # Copy only the v1 motif's original middle/shadow pixels, with no resizing
    # or recoloring. Its light cream background is not part of the curl.
    patch = original[112:122, 74:88].copy()
    motif = (patch[:, :, None, :] == CREAM[1:]).all(3).any(2)
    dest = donor[16:26, 38:52]
    dest[motif] = patch[motif]
    Image.fromarray(donor).save(ROOT/'source/cloud_rev3b_with_v1_spiral_preflight.png')
    candidate, layer, info, _ = composite(original, donor, 'idle', 0)
    Image.fromarray(candidate).save(ROOT/'qa/rev3_preflight_idle_frame.png')
    compare = Image.new('RGB', (1920, 680), (35, 39, 51))
    draw = ImageDraw.Draw(compare)
    for i, (name, cell) in enumerate([
            ('v1 approved style', original), ('rev2 rejected 920a704da', previous),
            ('rev3 image-source PREFLIGHT / not sealed', candidate)]):
        compare.paste(on_background(cell), (i*640, 32))
        draw.text((i*640+12, 10), name, fill='white')
    compare.save(ROOT/'qa/v1_rev2_rev3_preflight_compare_4x.png')
    local = candidate[96:130, 36:124]
    planned_rim = np.all(layer == CLOUD_PALETTE[3], axis=2)
    new_rim = planned_rim & np.all(candidate == CLOUD_PALETTE[3], axis=2) & ~info['rider']
    overwritten_rim = planned_rim & info['protected'] & ~np.all(candidate == CLOUD_PALETTE[3], axis=2)
    # Show the exact immutable contact contradiction without changing a pixel.
    detail = on_background(original[100:112, 72:90], 20)
    d = ImageDraw.Draw(detail)
    d.rectangle((8*20, 5*20, 9*20-1, 7*20-1), outline=(255, 80, 80), width=2)
    detail.save(ROOT/'qa/rev3_protected_center_contact_20x.png')
    report = {
        'status': 'PREFLIGHT_ONLY_NOT_A_FINAL_CANDIDATE',
        'source_master_style': cloud_style_metrics(donor),
        'literal_final_crop_style': cloud_style_metrics(local),
        'literal_crop_note': 'Includes original rider pixels; NOT used as a cloud-only connectedness seal.',
        'new_cloud_outline_after_unchanged_protection': {
            '8_connected_components': len(components(new_rim)),
            'pixel_count': int(new_rim.sum()),
            'definition': 'planned navy cloud rim, still navy in output, excluding original opaque rider/legacy-outline pixels',
            'planned_rim_overwritten_by_protection': int(overwritten_rim.sum()),
            'overwritten_in_foot_band': int((overwritten_rim & info['foot']).sum()),
            'overwritten_in_required_character_mask': int((overwritten_rim & info['character']).sum()),
        },
        'source_swirl_xyxy': [74,112,88,122],
        'swirl_destination_in_master_xy': [38,16],
        'swirl_exact_copied_pixels': int(motif.sum()),
        'swirl_pixel_diff': int(np.any(dest[motif] != patch[motif], axis=1).sum()),
        'character_diff': int(np.any(original != candidate, axis=2)[info['character']].sum()),
        'foot_band_diff': int(np.any(original != candidate, axis=2)[info['foot']].sum()),
        'protection_conflict': {
            'source_pixel_80_105': original[105,80].tolist(),
            'source_pixel_80_106': original[106,80].tolist(),
            'both_pixels_in_immutable_foot_band': bool(info['foot'][105,80] and info['foot'][106,80]),
            'explanation': 'The visible center cloud surface is protected cream at y106 with protected transparency above it. A navy exterior pixel here conflicts with all-RGBA foot-band diff=0.',
            'legacy_cloud_outline_54_100': original[100,54].tolist(),
            'legacy_outline_also_in_required_character_mask': bool(info['character'][100,54]),
        },
        'candidate_sheet_replacements': 0,
        'runtime_file_changes': 0,
    }
    (ROOT/'qa/rev3_preflight_report.json').write_text(json.dumps(report, indent=2)+'\n', encoding='utf-8')
    print(json.dumps(report, indent=2))


if __name__ == '__main__':
    main()
