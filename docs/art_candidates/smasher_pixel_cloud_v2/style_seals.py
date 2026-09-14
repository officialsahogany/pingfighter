"""Native-pixel checks for the rev3 continuous rim and flat cream bands."""
from collections import deque
import argparse
import json
from pathlib import Path
import numpy as np
from PIL import Image


def components(mask, diagonal=True):
    remaining = set(map(tuple, np.argwhere(mask)))
    groups = []
    steps = [(dy, dx) for dy in (-1, 0, 1) for dx in (-1, 0, 1)
             if (dx or dy) and (diagonal or not (dx and dy))]
    while remaining:
        point = remaining.pop()
        todo, group = deque([point]), [point]
        while todo:
            y, x = todo.popleft()
            for dy, dx in steps:
                neighbour = (y+dy, x+dx)
                if neighbour in remaining:
                    remaining.remove(neighbour)
                    todo.append(neighbour)
                    group.append(neighbour)
        groups.append(group)
    return groups


def inner_boundary(alpha):
    padded = np.pad(alpha, 1)
    inside = (padded[1:-1, :-2] & padded[1:-1, 2:]
              & padded[:-2, 1:-1] & padded[2:, 1:-1])
    return alpha & ~inside


def cloud_style_metrics(rgba, outline_rgba=(27, 30, 62, 255)):
    alpha = rgba[:, :, 3] > 0
    rim = np.all(rgba == outline_rgba, axis=2)
    shadow = np.all(rgba == (206, 167, 101, 255), axis=2)
    boundary = inner_boundary(alpha)
    shade_components = components(shadow)
    isolated = [group[0] for group in shade_components if len(group) == 1]
    return {
        'outline_color_mismatch_pixels': int((boundary & ~rim).sum()),
        'outline_8_connected_components': len(components(rim)),
        'unoutlined_boundary_pixels': int((boundary & ~rim).sum()),
        'rim_pixels_beyond_one_pixel_boundary': int((rim & ~boundary).sum()),
        'solid_2x2_outline_blocks': int((rim[:-1,:-1] & rim[1:,:-1]
                                        & rim[:-1,1:] & rim[1:,1:]).sum()),
        'isolated_shadow_pixels': len(isolated),
        'isolated_shadow_yx': [[int(y), int(x)] for y, x in isolated],
        'shadow_component_sizes': sorted([len(g) for g in shade_components], reverse=True),
        'alpha_component_count': len(components(alpha)),
    }


def assess(rgba, outline_rgba=(27, 30, 62, 255)):
    metrics = cloud_style_metrics(rgba, outline_rgba)
    failures = []
    for field, expected in [('outline_color_mismatch_pixels', 0),
                            ('outline_8_connected_components', 1),
                            ('unoutlined_boundary_pixels', 0),
                            ('rim_pixels_beyond_one_pixel_boundary', 0),
                            ('solid_2x2_outline_blocks', 0),
                            ('isolated_shadow_pixels', 0)]:
        if metrics[field] != expected:
            failures.append(field)
    return {'status': 'RED' if failures else 'GREEN', 'failures': failures, 'metrics': metrics}


def counterproof(rgba, name):
    result = rgba.copy()
    if name == 'outline':
        # Break the top and bottom rim without cutting the body silhouette.
        stripe = np.zeros(result.shape[:2], dtype=bool)
        stripe[:, 40:46] = True
        stripe &= np.all(result == (27, 30, 62, 255), axis=2)
        result[stripe] = (247, 228, 193, 255)
    elif name == 'shadow':
        body = np.all(result == (247, 228, 193, 255), axis=2)
        for y, x in np.argwhere(body):
            if y > 0 and x > 0 and body[y-1:y+2, x-1:x+2].shape == (3, 3) and body[y-1:y+2, x-1:x+2].all():
                result[y, x] = (206, 167, 101, 255)
                break
        else:
            raise AssertionError('No empty body patch for isolated-dot counterproof')
    elif name == 'thickness':
        boundary = inner_boundary(result[:, :, 3] > 0)
        for y, x in np.argwhere((result[:, :, 3] > 0) & ~boundary):
            if boundary[max(0,y-1):y+2, max(0,x-1):x+2].any():
                result[y, x] = (27, 30, 62, 255)
                break
    return result


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('image', type=Path)
    parser.add_argument('--report', type=Path)
    parser.add_argument('--counterproof', choices=['outline', 'shadow', 'thickness'])
    args = parser.parse_args()
    rgba = np.array(Image.open(args.image).convert('RGBA'))
    if args.counterproof:
        rgba = counterproof(rgba, args.counterproof)
    result = assess(rgba)
    result['counterproof'] = args.counterproof
    payload = json.dumps(result, indent=2)+'\n'
    if args.report:
        args.report.write_text(payload, encoding='utf-8')
    print(payload, end='')
    print('NR_ART_1_REV3_STYLE:', result['status'])
    raise SystemExit(2 if result['failures'] else 0)
