"""Package generated AutoSprite motion with the existing peerless fixed-shell owner."""
from pathlib import Path
import argparse
import hashlib
import importlib.util
import json

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent
REPO = ROOT.parents[2]
ACCEPTED = REPO / 'godot/assets/sprites/perks/accepted/feedback28'
OWNER = REPO / 'godot/tools/build_peerless_mugong_internal_motion_sheets.py'


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--cols', type=int, required=True)
    parser.add_argument('--rows', type=int, required=True)
    parser.add_argument('--frames', type=int, required=True)
    args = parser.parse_args()
    assert args.frames == 8 and args.cols * args.rows >= 8
    source_path = ROOT / 'source/samra_mansang_autosprite_raw.png'
    source = Image.open(source_path).convert('RGBA')
    assert source.size == (128 * args.cols, 128 * args.rows), source.size
    anchor_path = ACCEPTED / 'samra_mansang_perk_icon.png'
    anchor = Image.open(anchor_path).convert('RGBA')
    assert anchor.size == (128, 128)
    module_spec = importlib.util.spec_from_file_location('peerless_builder', OWNER)
    owner = importlib.util.module_from_spec(module_spec)
    module_spec.loader.exec_module(owner)
    frames = [source.crop(((i % args.cols) * 128, (i // args.cols) * 128,
                           (i % args.cols + 1) * 128, (i // args.cols + 1) * 128)) for i in range(8)]
    aligned, transform = owner._align_from_frame_zero(frames, anchor)
    result, motion = owner._transfer_internal_motion(anchor, aligned, .54, .76, 1.20, 36., 112.)
    output = ACCEPTED / 'samra_mansang_perk_icon_sheet.png'
    # Paste retains straight alpha and RGB exactly, including frame zero.
    sheet = Image.new('RGBA', (1024, 128))
    for i, frame in enumerate(result):
        sheet.paste(frame, (128 * i, 0))
    sheet.save(output)
    values = [np.array(frame) for frame in result]
    base = np.array(anchor)
    assert np.array_equal(values[0], base), 'Frame zero must equal approved static'
    assert all(np.array_equal(value[:, :, 3], base[:, :, 3]) for value in values)
    assert max(motion['outer_max_rgb_delta']) == 0
    assert max(motion['alpha_max_delta']) == 0
    assert all(value >= 12 for value in motion['inner_changed_pixels_vs_anchor'][1:]), motion
    pixel_hashes = [hashlib.sha256(value.tobytes()).hexdigest() for value in values]
    assert len(set(pixel_hashes)) == 8, 'Eight distinct generated phases required'
    deltas = [owner._frame_delta(result[i], result[(i + 1) % 8]) for i in range(8)]
    assert deltas[-1] <= max(deltas[:-1]) * 2, 'Loop seam exceeds adjacent change envelope'
    for value in values:
        alpha = value[:, :, 3]
        assert not np.any(np.concatenate((alpha[0], alpha[-1], alpha[:, 0], alpha[:, -1])))
    metadata = {
        'runtime_id': 'samra_mansang', 'pipeline': 'AutoSprite temporal delta over fixed approved hanji shell',
        'source_grid': {'columns': args.cols, 'rows': args.rows, 'frames': args.frames, 'cell': [128, 128]},
        'production_grid': {'columns': 8, 'rows': 1, 'frames': 8, 'cell': [128, 128], 'size': [1024, 128]},
        'frame_interval_msec': 250, 'loop_msec': 2000, 'source_sha256': sha(source_path),
        'static_sha256': sha(anchor_path), 'sheet_sha256': sha(output), 'builder_owner_sha256': sha(OWNER),
        'fixed_transform': transform, 'motion': motion, 'frame_pixel_sha256': pixel_hashes,
        'adjacent_and_loop_mean_abs_rgb_delta': deltas, 'runtime_wiring': False,
    }
    (ROOT / 'qa/samra_motion_qa.json').write_text(json.dumps(metadata, indent=2) + '\n', encoding='utf-8')
    # Diagnostic views: no mutation of production PNGs.
    for size in (32, 80, 256):
        preview = []
        for frame in result:
            tile = Image.new('RGBA', (size * 2, size), (22, 29, 42, 255))
            tile.paste((233, 222, 200, 255), (size, 0, size * 2, size))
            scaled = frame.resize((size, size), Image.Resampling.LANCZOS)
            tile.alpha_composite(scaled, (0, 0))
            tile.alpha_composite(scaled, (size, 0))
            preview.append(tile.convert('RGB'))
        preview[0].save(ROOT / f'qa/samra_motion_{size}px.gif', save_all=True, append_images=preview[1:], duration=250, loop=0)
    strip = Image.new('RGBA', (1024, 256), (22, 29, 42, 255))
    strip.paste((233, 222, 200, 255), (0, 128, 1024, 256))
    for i, frame in enumerate(result):
        strip.alpha_composite(frame, (i * 128, 0))
        strip.alpha_composite(frame, (i * 128, 128))
    strip.save(ROOT / 'qa/samra_all_frames.png')
    print('SAMRA_MOTION_QA passed frames=8 size=1024x128 alpha_delta=0 shell_delta=0 frame0=approved_static')
    print(json.dumps({'changed_pixels': motion['inner_changed_pixels_vs_anchor'], 'phase_deltas': deltas}))


if __name__ == '__main__':
    main()
