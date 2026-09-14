"""Measure C01 joins and marker clearance in production Vulkan captures."""
import argparse
import json
from pathlib import Path
import numpy as np
from PIL import Image


def luma(rgb):
    return rgb @ np.array([0.2126, 0.7152, 0.0722])


def seam_scores(rgb, geometry):
    body = geometry['dialogue_box_rect']
    scale = body[3] / 393
    top = round(geometry['dialogue_chrome_rect'][1] + 253 * scale)
    bottom = round(geometry['dialogue_chrome_rect'][1] + 574 * scale)
    result = []
    for key in ['panel_mid_rect', 'panel_right_rect']:
        x = round(geometry[key][0])
        strip = luma(rgb[top:bottom, x-3:x+4].astype(float))
        steps = np.mean(np.abs(np.diff(strip, axis=1)), axis=0)
        result.append({'key': key, 'x': x, 'y_range': [top, bottom],
                       'max_column_step': float(steps.max()),
                       'pass': bool(steps.max() <= 12.0)})
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--captures', type=Path, required=True)
    parser.add_argument('--report', type=Path, required=True)
    args = parser.parse_args()
    rows = []
    counterproof = False
    for name in ['sanjeok_chrome_blank_760x750.png', 'sanjeok_chrome_blank_1440x900.png', 'sanjeok_chrome_blank_2020x1246.png', 'sanjeok_chrome_blank_2856x2151.png']:
        rgb = np.array(Image.open(args.captures/name).convert('RGB'))
        geometry = json.loads((args.captures/(name+'.json')).read_text())
        scores = seam_scores(rgb, geometry)
        rows.append({'capture': name, 'seams': scores})
        if name == 'sanjeok_chrome_blank_760x750.png':
            damaged = rgb.copy()
            damaged[:, scores[0]['x']] = 255
            counterproof = not all(s['pass'] for s in seam_scores(damaged, geometry))
    geometry = json.loads((args.captures/'sanjeok_revealed.png.json').read_text())
    revealed = np.array(Image.open(args.captures/'sanjeok_revealed.png').convert('RGB')).astype(int)
    typing = np.array(Image.open(args.captures/'sanjeok_typing.png').convert('RGB')).astype(int)
    sx, sy, sw, sh = geometry['marker_socket_rect']
    x0, y0, x1, y1 = int(sx), int(sy), int(np.ceil(sx+sw)), int(np.ceil(sy+sh))
    a, b = revealed[y0:y1, x0:x1], typing[y0:y1, x0:x1]
    changed = np.max(np.abs(a-b), axis=2) > 18
    gold = (b[:,:,0] > 100) & (b[:,:,1] > 70) & (b[:,:,2] < 90)
    plum_red = (b[:,:,0] > 60) & (b[:,:,0] > b[:,:,1] * 1.5) & (b[:,:,0] > b[:,:,2] * 1.5)
    halo = changed.copy()
    contact_halo = changed.copy()
    for dy in range(-2, 3):
        for dx in range(-2, 3):
            shifted = np.roll(np.roll(changed, dy, axis=0), dx, axis=1)
            if dy > 0: shifted[:dy] = False
            if dy < 0: shifted[dy:] = False
            if dx > 0: shifted[:, :dx] = False
            if dx < 0: shifted[:, dx:] = False
            halo |= shifted
            if abs(dx) <= 1 and abs(dy) <= 1:
                contact_halo |= shifted
    collision = int(np.count_nonzero(halo & gold))
    red_collision = int(np.count_nonzero(contact_halo & plum_red))
    marker = {'changed_pixels': int(changed.sum()), 'two_pixel_halo_gold_collisions': collision,
              'one_pixel_halo_plum_red_collisions': red_collision,
              'pass': bool(changed.sum() >= 70 and collision == 0 and red_collision == 0)}
    result = {'source': 'production fullscreen renderer / Vulkan', 'luma_column_step_limit_8bit': 12,
              'seams': rows, 'one_pixel_gap_counterproof_red': counterproof, 'marker': marker}
    result['pass'] = all(s['pass'] for row in rows for s in row['seams']) and marker['pass'] and counterproof
    args.report.parent.mkdir(parents=True, exist_ok=True)
    args.report.write_text(json.dumps(result, indent=2)+'\n', encoding='utf8')
    print(json.dumps(result, indent=2))
    raise SystemExit(0 if result['pass'] else 1)


if __name__ == '__main__':
    main()
