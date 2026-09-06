"""Offline alpha preparation/measurement for the approved FB23-D imagegen lane.

Sources remain immutable. No files under godot/ are written. This is candidate
preparation, not runtime promotion. Requires Pillow, NumPy and SciPy.
"""
from pathlib import Path
import hashlib
import importlib.util
import json

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[2]
ART = HERE.parent
spec = importlib.util.spec_from_file_location(
    'hud_chroma', REPO / '.claude/skills/sprite-generation/chroma_key.py'
)
chroma = importlib.util.module_from_spec(spec)
spec.loader.exec_module(chroma)
ASSETS = {
    'd2_panel': 'swap', 'd2_card': 'swap', 'd2_selection': 'swap', 'd2_socket': 'swap',
    'd3_nameplate': 'floor', 'd3_seal': 'floor',
    'd3_cloud_1': 'floor', 'd3_cloud_2': 'floor', 'd3_cloud_3': 'floor',
}
PAD = 16


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def safe_bbox(image):
    arr = np.asarray(image)
    mask = arr[:, :, 3] > 16
    ys, xs = np.nonzero(mask)
    if not xs.size:
        raise ValueError('Empty alpha')
    return (int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1)


def checks(image):
    arr = np.asarray(image).astype(np.int16)
    alpha = arr[:, :, 3]
    dominant = np.minimum(arr[:, :, 0], arr[:, :, 2]) - arr[:, :, 1]
    corners = [int(alpha[y, x]) for y, x in [(0, 0), (0, -1), (-1, 0), (-1, -1)]]
    edge = np.concatenate([alpha[0], alpha[-1], alpha[:, 0], alpha[:, -1]])
    return {
        'size': list(image.size), 'alpha_bbox': list(safe_bbox(image)),
        'corners_alpha': corners, 'nontransparent_edge_pixels': int((edge > 0).sum()),
        'residual_magenta_pixels': int(((alpha > 16) & (dominant > 10)).sum()),
        'visible_pixels': int((alpha > 16).sum()),
    }


def main():
    results = {}
    raw_alpha = {}
    for name, group in ASSETS.items():
        folder = ART / ('feedback23_d_' + group)
        source = folder / 'source' / (name + '_imagegen_c01_source.png')
        original = Image.open(source)
        alpha_path = folder / 'source' / (name + '_imagegen_c01_alpha.png')
        native = original.mode == 'RGBA' and original.getextrema()[3][0] < 255
        if native:
            prepared = original.convert('RGBA')
        else:
            # Large pad retains the full source coordinate system for anchors.
            chroma.chroma_key(source, alpha_path, key='magenta', pad=max(original.size))
            prepared = Image.open(alpha_path).convert('RGBA')
        arr = np.array(prepared)
        wide = arr.astype(np.int16)
        dom = np.minimum(wide[:, :, 0], wide[:, :, 2]) - wide[:, :, 1]
        # Magenta is explicitly prohibited inside all nine artworks. The normal
        # border flood cannot reach closed decorative holes; clear only this
        # forbidden chroma residual, preserving gold, jade and cinnabar.
        residual = (arr[:, :, 3] > 0) & (dom > 10)
        residual_count = int(residual.sum())
        arr[residual, 3] = 0
        removed_speck_pixels = 0
        if native:
            labels, count = ndimage.label(arr[:, :, 3] > 16)
            areas = np.bincount(labels.ravel(), minlength=count + 1)
            small_ids = np.flatnonzero((areas > 0) & (areas < 24))
            small_ids = small_ids[small_ids != 0]
            tiny = np.isin(labels, small_ids)
            removed_speck_pixels = int(tiny.sum())
            arr[tiny, 3] = 0
        arr[arr[:, :, 3] == 0, :3] = 0
        prepared = Image.fromarray(arr)
        prepared.save(alpha_path, optimize=True)
        if native:
            # Not an original chroma source: explicitly named review derivative.
            keyed = Image.new('RGBA', prepared.size, (255, 0, 255, 255))
            keyed.alpha_composite(prepared)
            keyed.convert('RGB').save(folder / 'source' / (name + '_chroma_review_derivative.png'))
        bbox = safe_bbox(prepared)
        raw_alpha[name] = prepared
        results[name] = {
            'source': str(source.relative_to(REPO)).replace('\\', '/'),
            'source_sha256': sha(source), 'source_size': list(original.size),
            'source_mode': original.mode, 'native_alpha': native,
            'source_alpha_bbox': list(bbox), 'cleared_residual_chroma': residual_count,
            'removed_native_speck_pixels': removed_speck_pixels,
            'alpha': str(alpha_path.relative_to(REPO)).replace('\\', '/'),
        }
        print('FB23_ALPHA_PREP', name, 'native=' + str(native), 'bbox=' + str(bbox), flush=True)

    for name, prepared in raw_alpha.items():
        bbox = safe_bbox(raw_alpha['d2_card'] if name == 'd2_selection' else prepared)
        # Card and selected overlay share the same source canvas and crop origin.
        if name == 'd2_selection':
            assert prepared.size == raw_alpha['d2_card'].size
        content = prepared.crop(bbox)
        candidate = Image.new('RGBA', (content.width + PAD * 2, content.height + PAD * 2))
        candidate.alpha_composite(content, (PAD, PAD))
        folder = ART / ('feedback23_d_' + ASSETS[name])
        output = folder / 'candidate' / (name + '_imagegen_c01.png')
        candidate.save(output, optimize=True)
        record = results[name]
        record.update(checks(candidate))
        record.update({
            'candidate': str(output.relative_to(REPO)).replace('\\', '/'),
            'candidate_sha256': sha(output),
            'source_crop_rect': [bbox[0], bbox[1], bbox[2] - bbox[0], bbox[3] - bbox[1]],
            'source_to_candidate_offset': [PAD - bbox[0], PAD - bbox[1]],
        })
        assert record['corners_alpha'] == [0, 0, 0, 0], name
        assert record['nontransparent_edge_pixels'] == 0, name
        assert record['residual_magenta_pixels'] == 0, name
        if name == 'd2_socket':
            record['aperture_center_alpha'] = candidate.getpixel((candidate.width // 2, candidate.height // 2))[3]
            assert record['aperture_center_alpha'] == 0
    assert results['d2_card']['size'] == results['d2_selection']['size']
    report = {'status': 'art_candidates_only_not_runtime_approved', 'assets': results}
    (HERE / 'alpha_qa.json').write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding='utf-8')
    # Contact sheets prove light/dark edge readability; each source remains separate.
    font = ImageFont.truetype(str(REPO / 'godot/assets/fonts/NanumSquareB.ttf'), 19)
    for theme, color in [('dark', '#151a1f'), ('light', '#efe3c8')]:
        sheet = Image.new('RGB', (1440, 1080), color)
        draw = ImageDraw.Draw(sheet)
        ink = '#efe3c8' if theme == 'dark' else '#151a1f'
        for i, (name, record) in enumerate(results.items()):
            x, y = (i % 3) * 480, (i // 3) * 360
            draw.text((x + 20, y + 12), name + ' / c01', font=font, fill=ink)
            image = Image.open(REPO / record['candidate']).convert('RGBA')
            image.thumbnail((432, 288), Image.Resampling.LANCZOS)
            sheet.paste(image, (x + (480 - image.width) // 2, y + 50 + (288 - image.height) // 2), image)
        sheet.save(HERE / ('c01_contact_' + theme + '.png'))
    print('FB23_ART_ALPHA_QA_OK assets=9 corners=0 edge=0 magenta=0 card_registration=matched')


if __name__ == '__main__':
    main()
