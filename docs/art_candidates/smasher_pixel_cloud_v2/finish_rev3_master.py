"""Authorized native-pixel finishing of the selected AutoSprite rev3b donor.

No silhouette warp or newly generated art: retain the sampled donor, repair its
one-pixel central anchor, thin its existing rim, then paste the original spiral.
"""
import json
from pathlib import Path
import numpy as np
from PIL import Image
from style_seals import assess, inner_boundary

ROOT = Path(__file__).resolve().parent
PALETTE = np.array([(253,246,218,255), (247,228,193,255),
                    (206,167,101,255), (27,30,62,255)], dtype=np.uint8)


def finish():
    original = np.array(Image.open(ROOT/'source/cloud_rev3b_snap_preview.png').convert('RGBA'))
    result = original.copy()
    # The sampled saddle is y=11; the source foot-platform anchor requires 10.
    # Extend only these ten saddle pixels, leaving all four crowns/base lobes.
    result[10, 39:49] = PALETTE[0]
    alpha = result[:, :, 3] > 0
    boundary = inner_boundary(alpha)
    rim = np.all(result == PALETTE[3], axis=2)
    excess = rim & ~boundary
    # Propagate the adjacent pre-existing flat band into the surplus rim.
    # Original fill coordinates are frozen, so traversal cannot spread a dot.
    fill_yx = np.argwhere(alpha & ~rim)
    fill_rgba = result[alpha & ~rim].copy()
    for y, x in np.argwhere(excess):
        distance = np.abs(fill_yx - (y, x)).sum(1)
        result[y, x] = fill_rgba[distance.argmin()]
    result[boundary] = PALETTE[3]
    first = np.array(Image.open(ROOT/'source/v1_idle_first_frame_reference.png').convert('RGBA'))
    patch = first[112:122, 74:88]
    motif = (patch[:, :, None, :] == PALETTE[1:3]).all(3).any(2)
    result[16:26, 38:52][motif] = patch[motif]
    assert int(motif.sum()) == 92
    assert np.array_equal(result[16:26, 38:52][motif], patch[motif])
    report = assess(result)
    report.update({'input': 'source/cloud_rev3b_snap_preview.png',
                   'output': 'source/cloud_master_rev3_88x34.png',
                   'surplus_rim_pixels_recolored': int(excess.sum()),
                   'saddle_alpha_pixels_added': 10,
                   'spiral_source_xyxy': [74,112,88,122],
                   'spiral_destination_xyxy': [38,16,52,26],
                   'spiral_pixel_count': 92, 'spiral_diff': 0})
    (ROOT/'qa/rev3_finish_report.json').write_text(json.dumps(report, indent=2)+'\n', encoding='utf-8')
    Image.fromarray(result).save(ROOT/'source/cloud_master_rev3_88x34.png')
    preview = Image.fromarray(result).resize((704,272), Image.Resampling.NEAREST)
    background = Image.new('RGB', preview.size, (35,39,51))
    background.paste(preview, (0,0), preview.getchannel('A'))
    background.save(ROOT/'qa/cloud_master_rev3_8x.png')
    print('NR_ART_1_REV3_FINISH:', report['status'], report['metrics'])
    if report['failures']:
        raise SystemExit(2)
    return result, [73,355,951,688]


if __name__ == '__main__':
    finish()
