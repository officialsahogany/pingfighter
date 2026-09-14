"""Offline artifact seals and in-memory negative controls for NR-ART-1."""
import argparse
from hashlib import sha256
import json
from pathlib import Path
import subprocess
import sys

import numpy as np
from PIL import Image

from build_candidates import (CELL, CLOUD_PALETTE, CLOUD_WIDTH, CLOUD_HEIGHT,
                              CLOUD_X, MASTER_NAME, SOURCE_NAME, SPECS, ROOT,
                              bbox, protection, composite, cell_from_sheet)
from style_seals import assess, components, inner_boundary, counterproof as style_counterproof


def read(path):
    return np.array(Image.open(path).convert('RGBA'))


def masks(original):
    info = protection(original)
    return info['old_cloud'], info['character'], info['foot'], info['center_y']


def changed(a, b, mask):
    return int((np.any(a != b, axis=2) & mask).sum())


def profile_peaks(mask, upper=True, omit_saddle=False):
    """Count plateau extrema of the actual alpha y profile, in source pixels.

    Height is measured upward for crowns, downward for base lobes. Flat caps
    count once. Require a >=3px cap and >=1px drop on both sides to exclude
    1-2px occlusion nicks. The low x=[72,90) saddle is not a new crown.
    No interpolation, donor substitution or silhouette smoothing is used.
    """
    left, _, right, bottom = bbox(mask)
    y = np.indices(mask.shape)[0]
    profile = (bottom-np.where(mask, y, mask.shape[0]).min(0) if upper
               else np.where(mask, y, -1).max(0))
    peaks, start = [], left
    for end in range(left+1, right+1):
        if end == right or profile[end] != profile[start]:
            if (start > left and end < right and end-start >= 3
                    and profile[start] > max(profile[start-1], profile[end])
                    and not (omit_saddle and start < 90 and end > 72)):
                peaks.append({'x0': int(start), 'x1': int(end),
                              'height': int(profile[start])})
            start = end
    return peaks, profile[left:right].astype(int).tolist()


def mutate(name, candidate, original):
    result = candidate.copy()
    cell = result[:160, :160]
    old = original[:160, :160]
    _, character, foot, center = masks(old)
    if name == 'grid':
        return result[:-1]
    if name == 'character':
        y, x = np.argwhere(character & (np.indices(character.shape)[0] < 80))[0]
        cell[y, x] = (253, 246, 218, 255)
    elif name == 'foot':
        y, x = np.argwhere(foot)[0]
        cell[y, x] = (253, 246, 218, 255)
    elif name == 'center':
        cell[center-1, 80] = (27, 30, 62, 255)
    elif name == 'height':
        cell[96:100, 32:128] = old[96:100, 32:128]
    elif name == 'width':
        cell[118:120, 124:126] = (253, 246, 218, 255)
    elif name == 'upper_peaks':
        # A flat cloud bar is deliberately invalid. Keep actual rider pixels.
        cell[(np.indices(character.shape)[0] >= 90) & ~character] = 0
        bar = np.zeros_like(character)
        bar[116:130, 36:124] = True
        cell[bar & ~character] = (253, 246, 218, 255)
    elif name == 'bottom':
        cell[130, 50] = (253, 246, 218, 255)
    elif name == 'margin':
        cell[120, 2] = (253, 246, 218, 255)
    elif name == 'palette':
        cell[116, 40] = (1, 200, 250, 255)
    elif name == 'temporal':
        # Same allowed palette and alpha: only the common cloud form changes.
        result[116, 160+40] = (253, 246, 218, 255) if tuple(result[116, 200]) != (253, 246, 218, 255) else (206, 167, 101, 255)
    elif name == 'final_outline':
        # Two visible cuts, away from every character/foot occlusion.
        cuts = np.zeros((160,160), bool)
        cuts[90:,56:58] = True
        cuts &= np.all(cell == CLOUD_PALETTE[3], axis=2) & ~character
        cell[cuts] = (247, 228, 193, 255)
    elif name == 'final_thickness':
        # Navy body pixel directly behind the original top rim.
        cell[97, 56] = (27, 30, 62, 255)
    elif name == 'final_shadow':
        cell[114, 52] = (206, 167, 101, 255)
    else:
        raise ValueError(name)
    return result


def inspect(counterproof=None, preflight=False):
    failures, rows = [], []
    master = read(ROOT/'source'/MASTER_NAME)
    master_style = assess(master)
    failures.extend('master:'+f for f in master_style['failures'])
    patch = read(ROOT/'source/v1_idle_first_frame_reference.png')[112:122,74:88]
    motif = (patch[:, :, None, :] == CLOUD_PALETTE[1:3]).all(3).any(2)
    spiral_diff = changed(patch, master[16:26,38:52], motif)
    if spiral_diff or int(motif.sum()) != 92:
        failures.append('master:spiral')
    contract = json.loads((ROOT/'candidate_contract.json').read_text(encoding='utf-8'))
    raw_source = ROOT/'source'/SOURCE_NAME
    if sha256(raw_source.read_bytes()).hexdigest() != contract['source']['raw_sha256']:
        failures.append('source_hash')
    if sha256((ROOT/'source'/MASTER_NAME).read_bytes()).hexdigest() != contract['source']['master_sha256']:
        failures.append('master_hash')
    master_peaks, master_upper = profile_peaks(master[:, :, 3] > 0)
    master_roots, master_lower = profile_peaks(master[:, :, 3] > 0, upper=False)
    if not 3 <= len(master_peaks) <= 4:
        failures.append('master:upper_peaks')
    if not 2 <= len(master_roots) <= 3:
        failures.append('master:lower_lobes')
    for record, spec in zip(contract['sheets'], SPECS, strict=True):
        motion, version, cols, rcount, frames, candidate_name = spec
        original_path = ROOT/record['reference']
        original = read(original_path)
        if sha256(original_path.read_bytes()).hexdigest() != record['reference_sha256']:
            failures.append(motion+':reference_hash')
        candidate = read(ROOT/candidate_name)
        if not counterproof and sha256((ROOT/candidate_name).read_bytes()).hexdigest() != record['candidate_sha256']:
            failures.append(motion+':candidate_hash')
        if record['grid'] != [cols, rcount, frames] or record['cell'] != [CELL, CELL] or len(record['frames']) != frames:
            failures.append(motion+':grid_contract')
        if counterproof and motion == 'idle':
            candidate = mutate(counterproof, candidate, original)
        if candidate.shape != (rcount*160, cols*160, 4) or original.shape != candidate.shape:
            failures.append(motion+':grid')
            continue
        original_palette = set(map(tuple, original.reshape(-1, 4)))
        palette_new = set(map(tuple, candidate.reshape(-1, 4))) - original_palette
        if palette_new:
            failures.append(motion+':palette')
        if set(np.unique(candidate[:, :, 3])) - {0, 255}:
            failures.append(motion+':alpha')
        layers = read(ROOT/f'qa/{motion}_cloud_layer.png')
        if layers.shape != candidate.shape:
            failures.append(motion+':layer_grid')
            continue
        for frame in range(frames):
            y, x = frame//cols*160, frame%cols*160
            old = original[y:y+160, x:x+160]
            new = candidate[y:y+160, x:x+160]
            layer = layers[y:y+160, x:x+160]
            old_cloud, char, foot, center = masks(old)
            prefix = f'{motion}[{frame}]:'
            bottom = int(np.where(old[:, :, 3] > 0)[0].max())
            if preflight:
                new, layer, _, _ = composite(old, master, motion, frame)
            # Actual output segmentation: old non-cloud opaque pixels are
            # excluded; the retained cloud fill and newly drawn pixels count.
            visible_cloud = (new[:, :, 3] > 0) & ~char
            cloud_box = bbox(visible_cloud)
            if cloud_box is None:
                failures.append(prefix+'cloud_missing')
                continue
            width, height = cloud_box[2]-cloud_box[0], cloud_box[3]-cloud_box[1]
            if not 34 <= height <= 40:
                failures.append(prefix+'height')
            if not 84 <= width <= 88:
                failures.append(prefix+'width')
            upper_peaks, upper_profile = profile_peaks(visible_cloud, omit_saddle=True)
            if len(upper_peaks) < 3:
                failures.append(prefix+'upper_peaks')
            if cloud_box[3]-1 != bottom:
                failures.append(prefix+'bottom')
            central_rows = np.where(visible_cloud[:, 80])[0]
            if not len(central_rows) or int(central_rows.min()) != center:
                failures.append(prefix+'center')
            body_diff = changed(old, new, char)
            foot_diff = changed(old, new, foot)
            if body_diff:
                failures.append(prefix+'character')
            if foot_diff:
                failures.append(prefix+'foot')
            sole_y = int(np.where(foot)[0].max()) + 1
            retained_foot = foot & np.all(old == new, axis=2)
            final_sole_y = int(np.where(retained_foot)[0].max()) + 1 if retained_foot.any() else -1
            if final_sole_y != sole_y:
                failures.append(prefix+'sole_contact')
            body_box = bbox(new[:, :, 3] > 0)
            margins = [body_box[0], body_box[1], 160-body_box[2], 160-body_box[3]]
            if min(margins) < 4:
                failures.append(prefix+'margin')
            # Require one identical donor under only the declared translation.
            lx, ly = record['frames'][frame]['cloud_position']
            if not np.array_equal(layer[ly:ly+CLOUD_HEIGHT, lx:lx+CLOUD_WIDTH], master) or np.count_nonzero(layer[:, :, 3]) != np.count_nonzero(master[:, :, 3]):
                failures.append(prefix+'donor_consistency')
            if abs(lx-CLOUD_X) > (3 if motion.startswith('attack') else 0) or ly != bottom+1-CLOUD_HEIGHT:
                failures.append(prefix+'motion')
            allowed = ~char
            expected = old.copy()
            expected[old_cloud] = 0
            paint = allowed & (layer[:, :, 3] > 0)
            expected[paint] = layer[paint]
            temporal_diff = changed(expected, new, allowed)
            if temporal_diff:
                failures.append(prefix+'temporal')
            # First judge the actual stored, unoccluded donor layer.
            layer_style = assess(layer)
            failures.extend(prefix+'layer_'+f for f in layer_style['failures'])
            # Final-PNG proof uses REAL visible output pixels. Restore only
            # donor pixels hidden behind byte-identical original rider pixels.
            # Never bridge a missing rim elsewhere, or count rider navy as rim.
            reconstructed = new.copy()
            reconstructed[char] = 0
            genuine_occlusion = char & np.all(old == new, axis=2)
            reconstructed[genuine_occlusion] = layer[genuine_occlusion]
            final_style = assess(reconstructed)
            failures.extend(prefix+'final_'+f for f in final_style['failures'])
            rim = np.all(layer == CLOUD_PALETTE[3], axis=2)
            peak_heights = []
            for xa, xb in ((40, 58), (106, 124)):
                occupied = np.where(visible_cloud[:, xa:xb])[0]
                peak_heights.append(center-int(occupied.min()) if len(occupied) else -1)
            if not all(6 <= rise <= 10 for rise in peak_heights):
                failures.append(prefix+'side_peaks')
            rows.append({'motion': motion, 'frame': frame, 'cloud_bbox_xyxy': cloud_box,
                         'cloud_height': height, 'cloud_width': width, 'bottom_y': bottom,
                         'center_top_y': center, 'character_mask_diff_pixels': body_diff,
                         'foot_pixel_diff': foot_diff, 'cloud_over_character_pixels': body_diff,
                         'sole_contact_y': sole_y, 'final_sole_contact_y': final_sole_y,
                         'protected_character_pixels': int(char.sum()),
                         'protected_foot_pixels': int(foot.sum()),
                         'reclassified_old_cloud_pixels': int(old_cloud.sum()),
                         'layer_style': layer_style['metrics'],
                         'final_mask_aware_style': final_style['metrics'],
                         'occluded_rim_pixels': int((rim & genuine_occlusion).sum()),
                         'template_diff_pixels_outside_protection': temporal_diff,
                         'cell_margins_ltrb': margins, 'side_peaks_above_center': peak_heights,
                         'upper_peak_count': len(upper_peaks), 'upper_peak_plateaus': upper_peaks,
                         'upper_height_profile': upper_profile})
    return {'status': 'RED' if failures else 'GREEN', 'counterproof': counterproof,
            'preflight_only': preflight, 'failures': failures,
            'master_style': master_style, 'v1_spiral_pixel_count': int(motif.sum()),
            'v1_spiral_diff': spiral_diff,
            'master_upper_peaks': master_peaks, 'master_lower_lobes': master_roots,
            'master_upper_height_profile': master_upper, 'master_lower_y_profile': master_lower,
            'profile_rule': 'native alpha y extrema; plateau >=3px; >=1px drop both sides; fixed center saddle excluded from crown count',
            'frames': rows}


def negative_suite():
    expected = {'grid': ':grid', 'character': ':character', 'foot': ':foot',
                'center': ':center', 'height': ':height', 'width': ':width',
                'upper_peaks': ':upper_peaks', 'bottom': ':bottom',
                'margin': ':margin', 'palette': ':palette', 'temporal': ':temporal',
                'final_outline': ':final_outline_8_connected_components',
                'final_thickness': ':final_rim_pixels_beyond_one_pixel_boundary',
                'final_shadow': ':final_isolated_shadow_pixels'}
    receipts = []
    for mutant, leg in expected.items():
        run = subprocess.run([sys.executable, __file__, '--counterproof', mutant], capture_output=True, text=True)
        (ROOT/f'qa/counterproof_{mutant}.log').write_text(run.stdout+run.stderr, encoding='utf-8')
        receipt = json.loads((ROOT/f'qa/counterproof_{mutant}.json').read_text(encoding='utf-8'))
        detected = run.returncode == 2 and any(f.endswith(leg) for f in receipt['failures'])
        receipts.append({'mutation': mutant, 'expected_leg': leg, 'exit': run.returncode, 'expected_failure_detected': detected})
        print(f'NR_ART_1_NEGATIVE: {mutant} exit={run.returncode} expected_leg={leg} detected={detected}')
    (ROOT/'qa/negative_suite.json').write_text(json.dumps(receipts, indent=2)+'\n', encoding='utf-8')
    return 0 if all(r['expected_failure_detected'] for r in receipts) else 2


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--counterproof')
    parser.add_argument('--preflight', action='store_true')
    parser.add_argument('--negative-suite', action='store_true')
    args = parser.parse_args()
    if args.negative_suite:
        raise SystemExit(negative_suite())
    result = inspect(args.counterproof, args.preflight)
    result['inspected_frame_count'] = len(result['frames'])
    if args.counterproof:
        # Every available frame was checked; keep detailed mutation targets
        # instead of repeating all 56 unmodified y profiles in every receipt.
        result['frames'] = [r for r in result['frames'] if r['motion'] == 'idle' and r['frame'] < 2]
    output = f'counterproof_{args.counterproof}.json' if args.counterproof else ('preflight_final.json' if args.preflight else 'seal_report.json')
    (ROOT/'qa'/output).write_text(json.dumps(result, indent=2)+'\n', encoding='utf-8')
    print(f"NR_ART_1_SEAL: {result['status']} frames={result['inspected_frame_count']} failures={len(result['failures'])} counterproof={args.counterproof or 'none'}")
    for failure in result['failures'][:15]:
        print(failure)
    raise SystemExit(2 if result['failures'] else 0)
