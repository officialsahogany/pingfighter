"""Offline C1 imagegen preparation only; no runtime asset promotion.

The source pixels are generated, never procedurally repainted. This script only
resizes/crops, normalizes alpha, and converts the generated light matte to alpha.
Run the repository chroma_key.py on the two *_green sources before this script.
"""
from pathlib import Path
import hashlib
import json

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent
OUT = ROOT / 'candidate'
PREFIX = 'forbidden_casket_'


def save(name, im):
    arr = np.array(im.convert('RGBA'))
    arr[:, :, 3][arr[:, :, 3] <= 4] = 0
    arr[:, :, 3][arr[:, :, 3] >= 253] = 255
    arr[arr[:, :, 3] == 0] = 0
    im = Image.fromarray(arr)
    path = OUT / (PREFIX + name + '_imagegen_v1.png')
    im.save(path, optimize=True)
    return im


def fit(im, canvas, extent):
    bbox = im.getchannel('A').getbbox()
    cut = im.crop(bbox)
    ratio = min(extent[0] / cut.width, extent[1] / cut.height)
    size = tuple(round(v * ratio) for v in cut.size)
    cut = cut.resize(size, Image.Resampling.LANCZOS)
    offset = ((canvas[0] - size[0]) // 2, (canvas[1] - size[1]) // 2)
    result = Image.new('RGBA', canvas)
    result.alpha_composite(cut, offset)
    return result, {'source_alpha_bbox': bbox, 'resized_content_size': size,
                    'canvas_offset': offset}


def main():
    OUT.mkdir(exist_ok=True)
    body = Image.open(ROOT / 'source/body_imagegen_original.png').convert('RGBA')
    body = save('body', body.resize((1024, 768), Image.Resampling.LANCZOS))
    body_bbox = body.getchannel('A').getbbox()
    lid, lid_fit = fit(Image.open(ROOT / 'source/lid_alpha_prepared.png'),
                       (1024, 384), (body_bbox[2] - body_bbox[0], 350))
    save('lid', lid)
    box, box_fit = fit(Image.open(ROOT / 'source/item_box_alpha_prepared.png'),
                       (768, 1024), (720, 960))
    save('item_box', box)
    glow_source = Image.open(ROOT / 'source/item_box_glow_imagegen_black.png').convert('RGB')
    rgb = np.array(glow_source.resize((1024, 1024), Image.Resampling.LANCZOS), dtype=np.float32)
    # Exact black matte extraction: max channel becomes opacity. Unpremultiply
    # RGB so compositing over black reconstructs generated light (within 1/255).
    alpha = rgb.max(axis=2)
    alpha[alpha <= 4] = 0
    straight = np.divide(rgb * 255, alpha[:, :, None],
                         out=np.zeros_like(rgb), where=alpha[:, :, None] > 0)
    glow = Image.fromarray(np.dstack((np.clip(straight, 0, 255), alpha)).astype(np.uint8))
    save('item_box_glow', glow)
    transforms = {'body': {'source_size': [1448, 1086], 'target_size': [1024, 768]},
                  'lid': lid_fit, 'item_box': box_fit,
                  'glow': 'max(R,G,B) alpha, <=4 to zero, RGB unpremultiply; final alpha>=253 to255'}
    (ROOT / 'qa/preparation_transforms.json').write_text(
        json.dumps(transforms, indent=2) + '\n', encoding='utf-8')
    metrics = {}
    for path in sorted(OUT.glob('*.png')):
        im = Image.open(path)
        a = np.array(im)[:, :, 3]
        metrics[path.name] = {'size': list(im.size), 'mode': im.mode,
            'alpha_bbox': im.getchannel('A').getbbox(),
            'corner_alpha': [int(a[y, x]) for y, x in [(0,0),(0,-1),(-1,0),(-1,-1)]],
            'alpha_253_254_pixels': int(np.isin(a, [253,254]).sum()),
            'partial_alpha_pixels': int(((a > 0) & (a < 253)).sum()),
            'sha256': hashlib.sha256(path.read_bytes()).hexdigest()}
        print(path.name, json.dumps(metrics[path.name]))
    (ROOT / 'qa/asset_metrics.json').write_text(json.dumps(metrics, indent=2) + '\n', encoding='utf-8')
    print('C1_PREPARE_OK assets=4')


if __name__ == '__main__':
    main()
