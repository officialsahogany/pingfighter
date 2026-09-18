"""Offline AutoSprite atlas extraction. No motion synthesis or body mirroring."""
from __future__ import annotations
import hashlib
import json
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
CANDIDATE = ROOT / 'docs/art_candidates/stage4_ure'
SOURCE = CANDIDATE / 'source'
OUT = ROOT / 'godot/assets/sprites/stage4/ure'
QA = CANDIDATE / 'qa'

def cells(name):
    stem = name if name.endswith('_v2') else name + '_v1'
    atlas = json.loads((SOURCE / f'{stem}.atlas.json').read_text())
    image = Image.open(SOURCE / f'{stem}.png').convert('RGBA')
    result = []
    for key in sorted(atlas['frames'], key=int):
        e = atlas['frames'][key]
        if e['x'] + e['w'] > image.width or e['y'] + e['h'] > image.height:
            raise ValueError(f'{name}: invalid source atlas')
        frame = image.crop((e['x'], e['y'], e['x'] + e['w'], e['y'] + e['h']))
        pixels = np.array(frame)
        # The provider already supplies alpha. Preserve navy armor and ivory
        # highlights; remove only almost-transparent matte fringe.
        pixels[pixels[:, :, 3] < 32] = 0
        result.append(Image.fromarray(pixels))
    return result

def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def save(name, frames, cols=4):
    size = frames[0].size
    rows = (len(frames) + cols - 1) // cols
    sheet = Image.new('RGBA', (size[0] * cols, size[1] * rows))
    boxes = []
    for i, frame in enumerate(frames):
        a = np.asarray(frame.getchannel('A'))
        if any(np.any(edge) for edge in [a[0], a[-1], a[:, 0], a[:, -1]]):
            raise ValueError(f'{name} {i}: alpha touches border')
        boxes.append(frame.getbbox())
        sheet.alpha_composite(frame, ((i % cols) * size[0], (i // cols) * size[1]))
    path = OUT / f'ure_{name}_autosprite_v1.png'
    sheet.save(path)
    return {'path': 'res://' + path.relative_to(ROOT / 'godot').as_posix(), 'cols': cols, 'rows': rows, 'frames': len(frames), 'cell': size, 'alpha_bboxes': boxes, 'edge_alpha_count': 0, 'sha256': sha(path)}

def preview(name, frames, body=True):
    page = Image.new('RGB', (8 * 156, ((len(frames) + 7) // 8) * 220), '#1b2028')
    draw = ImageDraw.Draw(page)
    for i, frame in enumerate(frames):
        small = frame.resize((132, 176), Image.Resampling.NEAREST) if body else frame.copy()
        if not body:
            small.thumbnail((148, 180), Image.Resampling.NEAREST)
        x, y = (i % 8) * 156, (i // 8) * 220
        page.paste(small, (x + (156 - small.width) // 2, y + 25), small)
        draw.text((x + 4, y + 4), f'{name} {i}', fill='white')
    page.save(QA / f'{name}_all_frames.png')

def main():
    OUT.mkdir(parents=True, exist_ok=True)
    QA.mkdir(parents=True, exist_ok=True)
    source_manifest = json.loads((CANDIDATE / 'source_manifest.json').read_text(encoding='utf8'))
    anchor = cells('walk')
    boxes = [f.getbbox() for f in anchor]
    baseline = max(b[3] for b in boxes)
    scale = 256 / (baseline - min(b[1] for b in boxes))
    outputs = {}
    for motion in ['idle', 'walk_left', 'walk_right', 'attack', 'dash', 'victory', 'defeat', 'stun', 'cast']:
        src = 'walk' if motion.startswith('walk_') else ('defeat_v2' if motion == 'defeat' else motion)
        frames = cells(src)
        indices = [0, 2, 4, 6, 8, 10, 12, 15] if src == 'walk' else ([0, 3, 5, 7, 9, 11, 13, 15] if src == 'defeat_v2' else list(range(8)))
        if len(frames) != (16 if src in ['walk', 'defeat_v2'] else 8):
            raise ValueError(motion)
        converted = []
        for index in indices:
            frame = frames[index]
            resized = frame.resize((round(512 * scale), round(512 * scale)), Image.Resampling.NEAREST)
            dest = Image.new('RGBA', (384, 512))
            dest.alpha_composite(resized, (round(192 - 256 * scale), round(410 - baseline * scale)))
            converted.append(dest)
        outputs[motion] = save(motion, converted)
        outputs[motion].update({'source': source_manifest[src], 'source_sha256': sha(SOURCE / (src + '.png' if src.endswith('_v2') else src + '_v1.png')), 'source_frame_indices': indices, 'shared_fixed_transform': {'scale': scale, 'source_anchor': [256, baseline], 'target_anchor': [192, 410]}, 'direction_policy': 'neutral frontal poses; no body mirroring'})
        preview(motion, converted)
    for name in ['ring', 'lightning']:
        source_name = 'ring_v2' if name == 'ring' else name
        raw = cells(source_name)
        if len(raw) != 16:
            raise ValueError(name)
        crop_box = (72, 152, 440, 352) if name == 'ring' else (32, 0, 448, 512)
        size = (512, 192) if name == 'ring' else (256, 512)
        inner = (480, 176) if name == 'ring' else (240, 496)
        frames = []
        for frame in raw:
            crop = frame.crop(crop_box).resize(inner, Image.Resampling.NEAREST)
            dest = Image.new('RGBA', size)
            dest.alpha_composite(crop, ((size[0]-inner[0])//2, (size[1]-inner[1])//2))
            frames.append(dest)
        outputs[name] = save(name, frames)
        outputs[name].update({'source': source_manifest[source_name], 'source_sha256': sha(SOURCE / (source_name + '.png' if source_name.endswith('_v2') else source_name + '_v1.png')), 'fixed_crop': crop_box})
        preview(name, frames, False)
    portrait = cells('idle')[0].crop((180, 96, 336, 252)).resize((248, 248), Image.Resampling.NEAREST)
    portrait_cell = Image.new('RGBA', (256, 256))
    portrait_cell.alpha_composite(portrait, (4, 4))
    outputs['portrait'] = save('portrait', [portrait_cell], 1)
    outputs['portrait']['source'] = 'idle frame 0 crop [180,96,336,252]'
    preview('portrait', [portrait_cell], False)
    manifest = {'boss_id': 'ure', 'stage': 4, 'generator': 'AutoSprite MCP', 'body_draw_canvas': [132, 176], 'body_height_target_game_units': 88, 'body_size_reference': 'Menhera body class', 'runtime_import': 'VRAM compressed; no mipmaps; maximum atlas area 1024x2048', 'assets': outputs}
    (OUT / 'ure_assets_manifest.json').write_text(json.dumps(manifest, ensure_ascii=False, indent=2)+'\n', encoding='utf8')
    for asset in outputs.values():
        p = ROOT / 'godot' / (asset['path'][6:]+'.import')
        if not p.exists():
            p.write_text('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[deps]\n\nsource_file="'+asset['path']+'"\n\n[params]\n\ncompress/mode=2\ncompress/high_quality=true\nmipmaps/generate=false\nprocess/fix_alpha_border=true\nprocess/premult_alpha=false\nprocess/size_limit=0\n', encoding='utf8')
    print(json.dumps({'assets': len(outputs), 'body_scale': scale, 'edge_alpha_count': 0}))

if __name__ == '__main__':
    main()
