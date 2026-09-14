"""Only matte removal, NEAREST grid alignment and palette snapping; no warp."""
import json
from hashlib import sha256
import numpy as np
from PIL import Image
from build_candidates import ROOT, CLOUD_PALETTE, bbox, on_background
from style_seals import assess

SOURCES = [
    ('a', 'autosprite_cloud_rev3_raw.png', 'cloud_rev3_snap_preview.png', 'magenta'),
    ('b', 'autosprite_cloud_rev3b_raw.png', 'cloud_rev3b_snap_preview.png', 'magenta'),
    ('c', 'imagegen_cloud_rev3_raw.png', 'cloud_rev3c_snap_preview.png', 'neutral'),
    ('d', 'imagegen_cloud_rev3b_raw.png', 'cloud_rev3d_snap_preview.png', 'neutral'),
]


def main():
    records = []
    for label, raw_name, output_name, matte in SOURCES:
        raw_path = ROOT/'source'/raw_name
        rgba = np.array(Image.open(raw_path).convert('RGBA'))
        rgb = rgba[:, :, :3].astype(int)
        opaque_input = len(np.unique(rgba[:, :, 3])) == 1
        if not opaque_input:
            keep = rgba[:, :, 3] >= 128
        elif matte == 'magenta':
            keep = ~((rgb[:, :, 0] > 180) & (rgb[:, :, 2] > 160) & (rgb[:, :, 1] < 100))
        else:
            # These imagegen attempts returned a baked neutral checkerboard,
            # despite requested real transparency. Preserve chromatic cream
            # and navy; they are only exploration outputs, never final art.
            keep = ((rgb.max(2)-rgb.min(2) > 28)
                    | ((rgb[:, :, 2] > rgb[:, :, 0]*1.3) & (rgb[:, :, 2] < 120)))
        rgba[:, :, 3] = keep*255
        crop = bbox(keep)
        pixels = np.array(Image.fromarray(rgba).crop(tuple(crop)).resize((88, 34), Image.Resampling.NEAREST))
        delta = pixels[:, :, :3, None].astype(np.int32)-CLOUD_PALETTE[:, :3].T.astype(np.int32)
        indices = (delta**2).sum(2).argmin(2)
        snapped = CLOUD_PALETTE[indices].copy()
        snapped[pixels[:, :, 3] == 0] = 0
        Image.fromarray(snapped).save(ROOT/'source'/output_name)
        preview = 'cloud_rev3'+('' if label == 'a' else label)+'_snap_preview_8x.png'
        on_background(snapped, 8).save(ROOT/'qa'/preview)
        records.append({'attempt': label, 'raw_file': 'source/'+raw_name,
                        'raw_sha256': sha256(raw_path.read_bytes()).hexdigest(),
                        'native_raw_size': [int(rgba.shape[1]), int(rgba.shape[0])],
                        'raw_alpha_was_opaque': opaque_input, 'matte': matte,
                        'crop_xyxy': crop, 'output_file': 'source/'+output_name,
                        'operations': ['matte removal', 'NEAREST 88x34', 'four-color palette snap'],
                        'assessment': assess(snapped)})
    (ROOT/'qa/rev3_source_assessments.json').write_text(json.dumps(records, indent=2)+'\n', encoding='utf-8')
    print('NR_ART_1_REV3_SOURCES: 4 assessed; no final candidate promotion')


if __name__ == '__main__':
    main()
