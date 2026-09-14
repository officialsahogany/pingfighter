"""AutoSprite-derived cloud-only candidate compositing; no runtime promotion."""
from collections import deque
from hashlib import sha256
import json
import io
import subprocess
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent
CELL = 160
CLOUD_WIDTH = 88
CLOUD_HEIGHT = 34
CLOUD_X = (CELL-CLOUD_WIDTH)//2
SOURCE_NAME = 'autosprite_cloud_rev3b_raw.png'
MASTER_NAME = 'cloud_master_rev3_88x34.png'
SPECS = [
    ('idle', 1, 4, 2, 8, 'hanmiryang_pixel_idle_v2_4x2_160.png'),
    ('left', 1, 4, 2, 8, 'hanmiryang_pixel_left_v2_4x2_160.png'),
    ('right', 1, 4, 2, 8, 'hanmiryang_pixel_right_v2_4x2_160.png'),
    ('attack_left', 2, 4, 4, 16, 'hanmiryang_pixel_attack_left_cloud_v2_4x4_160.png'),
    ('attack_right', 3, 4, 4, 16, 'hanmiryang_pixel_attack_right_cloud_v2_4x4_160.png'),
]
CREAM = np.array([(253, 246, 218, 255), (247, 228, 193, 255), (206, 167, 101, 255)], dtype=np.uint8)
CLOUD_PALETTE = np.array([*CREAM.tolist(), (27, 30, 62, 255)], dtype=np.uint8)
BG = (35, 39, 51)
ATTACK_DX = {
    'attack_left': [0, 0, 0, -1, -1, -1, -1, -1, 0, 1, 1, 1, 0, 0, 0, 0],
    'attack_right': [0, 0, 0, 0, 0, 1, 1, 0, -1, -1, 0, 0, 0, 0, 0, 0],
}


def digest(path):
    return sha256(path.read_bytes()).hexdigest()


def cream_component(cell):
    eligible = (cell[:, :, None, :] == CREAM).all(3).any(2)
    eligible[:96] = False
    seen = np.zeros((CELL, CELL), dtype=bool)
    components = []
    for sy, sx in np.argwhere(eligible):
        if seen[sy, sx]:
            continue
        todo = deque([(int(sx), int(sy))])
        seen[sy, sx] = True
        points = []
        while todo:
            x, y = todo.popleft()
            points.append((x, y))
            for xx, yy in ((x-1, y), (x+1, y), (x, y-1), (x, y+1)):
                if 0 <= xx < CELL and 0 <= yy < CELL and eligible[yy, xx] and not seen[yy, xx]:
                    seen[yy, xx] = True
                    todo.append((xx, yy))
        components.append(points)
    points = np.array(max(components, key=len))
    mask = np.zeros((CELL, CELL), dtype=bool)
    mask[points[:, 1], points[:, 0]] = True
    return mask


def bbox(mask):
    points = np.argwhere(mask)
    if not len(points):
        return None
    top, left = points.min(0)
    bottom, right = points.max(0) + 1
    return [int(left), int(top), int(right), int(bottom)]


def protection(cell):
    cream = cream_component(cell)
    center_y = int(np.where(cream[:, 80])[0].min())
    bottom_y = int(np.where(cell[:, :, 3] > 0)[0].max())
    contact_y = center_y + 4
    # Reclassify the OLD cloud, including its multicolor dark outline. Color
    # alone is insufficient: the rider shares navy and gold with that cloud.
    # The anatomical envelope below is audited against all 56 source crops.
    # It restricts segmentation; it does NOT protect a rectangular RGBA band.
    cloud_top = bottom_y - 29
    envelope = np.zeros((CELL, CELL), dtype=bool)
    envelope[:cloud_top] = True
    envelope[cloud_top:contact_y, 64:102] = True
    envelope[contact_y-2:contact_y, 62:106] = True
    eligible = (cell[:, :, 3] > 0) & ~cream & envelope
    from style_seals import components
    character = np.zeros_like(eligible)
    for group in components(eligible):
        if any(y < cloud_top for y, x in group):
            yy, xx = np.array(group).T
            character[yy, xx] = True
    # Skin/props above the old cloud remain untouched even when cream-colored.
    character[:cloud_top] = cell[:cloud_top, :, 3] > 0
    foot = character.copy()
    foot[:contact_y-6] = False
    old_cloud = (cell[:, :, 3] > 0) & ~character
    return {'cream': cream, 'old_cloud': old_cloud, 'character': character,
            'foot': foot, 'protected': character,
            'center_y': center_y, 'bottom_y': bottom_y, 'contact_y': contact_y}


def prepare_master():
    from finish_rev3_master import finish
    return finish()


def cell_from_sheet(sheet, frame, cols):
    x, y = frame % cols * CELL, frame // cols * CELL
    return sheet[y:y+CELL, x:x+CELL].copy()


def composite(cell, master, motion, frame):
    info = protection(cell)
    dx = ATTACK_DX.get(motion, [0]*16)[frame]
    x, y = CLOUD_X+dx, info['bottom_y']+1-CLOUD_HEIGHT
    layer = np.zeros_like(cell)
    layer[y:y+CLOUD_HEIGHT, x:x+CLOUD_WIDTH] = master
    candidate = cell.copy()
    candidate[info['old_cloud']] = 0
    use = (layer[:, :, 3] > 0) & ~info['protected']
    candidate[use] = layer[use]
    # Applying the immutable pixels last makes character-over-cloud ordering
    # explicit. Old cloud colors/outline and transparent band pixels are free.
    candidate[info['protected']] = cell[info['protected']]
    return candidate, layer, info, [x, y]


def on_background(rgba, scale=4):
    image = Image.fromarray(rgba).resize((rgba.shape[1]*scale, rgba.shape[0]*scale), Image.Resampling.NEAREST)
    background = Image.new('RGB', image.size, BG)
    background.paste(image, (0, 0), image.getchannel('A'))
    return background


def build():
    master, source_crop = prepare_master()
    records = []
    overview = Image.new('RGB', (1280, 5*680), BG)
    for row, (motion, version, cols, rows, frames, output_name) in enumerate(SPECS):
        source_name = f'hanmiryang_pixel_{motion}_v{version}_{cols}x{rows}_160.png'
        source_path = ROOT/'reference'/source_name
        source = np.array(Image.open(source_path).convert('RGBA'))
        assert source.shape == (rows*CELL, cols*CELL, 4)
        candidate = source.copy()
        layers = np.zeros_like(source)
        masks = np.zeros_like(source)
        positions = []
        gif_frames = []
        for frame in range(frames):
            cell = cell_from_sheet(source, frame, cols)
            result, layer, info, position = composite(cell, master, motion, frame)
            x, y = frame % cols*CELL, frame // cols*CELL
            candidate[y:y+CELL, x:x+CELL] = result
            layers[y:y+CELL, x:x+CELL] = layer
            mask = np.zeros_like(cell)
            mask[info['character']] = (255, 255, 255, 255)
            mask[info['old_cloud']] = (220, 80, 150, 255)
            mask[info['foot']] = (255, 120, 40, 255)
            masks[y:y+CELL, x:x+CELL] = mask
            positions.append({'frame': frame, 'cloud_position': position,
                              'center_y': info['center_y'], 'contact_y': info['contact_y'],
                              'bottom_y': info['bottom_y']})
            gif_frames.append(on_background(np.concatenate((cell, result), axis=1), 3))
            if frame == 0:
                diff = np.any(cell != result, axis=2)
                diff_rgba = np.zeros_like(cell)
                diff_rgba[diff] = (255, 255, 255, 255)
                Image.fromarray(diff_rgba).save(ROOT/f'qa/{motion}_first_frame_diff_mask.png')
                on_background(diff_rgba).save(ROOT/f'qa/{motion}_first_frame_diff_mask_4x.png')
                overview.paste(on_background(cell), (0, row*680+32))
                overview.paste(on_background(result), (640, row*680+32))
                ImageDraw.Draw(overview).text((12, row*680+10), f'{motion}: approved baseline (left) / cloud v2 REV3 candidate (right)', fill='white')
        Image.fromarray(candidate).save(ROOT/output_name)
        on_background(candidate, 2).save(ROOT/f'qa/{motion}_rev3_cells_2x.png')
        Image.fromarray(layers).save(ROOT/f'qa/{motion}_cloud_layer.png')
        Image.fromarray(masks).save(ROOT/f'qa/{motion}_protection_masks.png')
        compare = Image.new('RGB', (cols*CELL*8, rows*CELL*4+32), BG)
        compare.paste(on_background(source), (0, 32))
        compare.paste(on_background(candidate), (cols*CELL*4, 32))
        draw = ImageDraw.Draw(compare)
        draw.text((12, 10), f'{motion} / approved baseline v{version} / {cols}x{rows}, {frames} frames / NEAREST 4x', fill='white')
        draw.text((cols*CELL*4+12, 10), 'cloud v2 REV3 / 88x34 / continuous 1px rim / character pixels preserved', fill='white')
        compare.save(ROOT/f'qa/{motion}_v1_rev3_compare_4x.png')
        gif_frames[0].save(ROOT/f'qa/{motion}_v1_rev3_preview_3x.gif', save_all=True, append_images=gif_frames[1:],
                           duration=200 if motion == 'idle' else 100, loop=0, disposal=2, optimize=False)
        records.append({'motion': motion, 'reference': 'reference/'+source_name,
                        'reference_sha256': digest(source_path), 'candidate': output_name,
                        'candidate_sha256': digest(ROOT/output_name), 'grid': [cols, rows, frames],
                        'cell': [CELL, CELL], 'frames': positions})
    overview.save(ROOT/'qa/first_frames_v1_rev3_overview_4x.png')
    overview.crop((0, 0, 1280, 680)).save(ROOT/'qa/idle_v1_rev3_first_frame_4x.png')
    old_path = 'docs/art_candidates/smasher_pixel_cloud_v2/'+SPECS[0][5]
    rejected = Image.open(io.BytesIO(subprocess.check_output(['git', 'show', '920a704da:'+old_path]))).convert('RGBA')
    triple = Image.new('RGB', (1920, 680), BG)
    triple.paste(overview.crop((0, 32, 640, 672)), (0, 32))
    triple.paste(on_background(np.array(rejected.crop((0, 0, 160, 160)))), (640, 32))
    triple.paste(overview.crop((640, 32, 1280, 672)), (1280, 32))
    labels = ImageDraw.Draw(triple)
    labels.text((12, 10), 'Approved v1 / 1:1 pixels enlarged NEAREST 4x', fill='white')
    labels.text((652, 10), 'Rejected 920a704da / rev2 / broken rim', fill='white')
    labels.text((1292, 10), 'New rev3 / continuous 1px rim / exact v1 spiral', fill='white')
    triple.save(ROOT/'qa/idle_v1_rev2_rev3_compare_4x.png')
    contract = {
        'status': 'art_candidate_rev3_review_pending', 'base_commit': '1101d676428670e80525432977cea2ff3f49aab0',
        'rejected_previous_candidate': '920a704da58846a39fb5e923ae97fc94d38d7506',
        'directive_commit': 'fc286c68575217c57c0bab05f51d9e8e50429d40',
        'source': {'provider': 'AutoSprite MCP', 'tool': 'generate_pose',
                   'pose_id': 'cmu0lq3a2000quqy2s8fi352y',
                   'style_reference_character_id': 'cmu0lm7p0000m5j8n1gec1r42',
                   'generation_provenance': 'rev3_generation_provenance.json',
                   'new_generation_calls_this_finishing_pass': 0,
                   'raw_file': 'source/'+SOURCE_NAME, 'raw_sha256': digest(ROOT/'source'/SOURCE_NAME),
                   'master_file': 'source/'+MASTER_NAME, 'master_size': [CLOUD_WIDTH, CLOUD_HEIGHT],
                   'crop_xyxy': source_crop,
                   'export': 'magenta removal; uniform NEAREST 88x34; v1 four-color snap; authorized 1px rim finishing and central y correction; exact 92px v1 spiral; 1:1 composite; no warp/dither/AA',
                   'finishing_receipt': 'qa/rev3_finish_report.json',
                   'master_sha256': digest(ROOT/'source'/MASTER_NAME)},
        'cloud_palette_rgba': CLOUD_PALETTE.tolist(),
        'protection': {'required': 'actual rider and foot pixels only; cloud-owned old cream and multicolor outline are replaceable even inside the former foot band',
                       'segmentation': 'source cream component plus anatomical cloud/rider separation; see protection() and qa/source_feet_all56_4x.png; skin/props above cloud and disconnected cream boot pixels preserved',
                       'foot': 'actual rider pixels in last 6 rows above contact; no rectangular transparent-pixel guard',
                       'occlusion': 'paint cloud first, restore source rider pixels last; hidden donor rim bridges final outline only under exact preserved rider mask'},
        'seals': {'height': [34, 40], 'width': [84, 88], 'upper_peak_count_min': 3,
                  'upper_peak_rule': 'native alpha y-profile extrema, one per >=3px plateau; >=1px drop on both sides; central saddle excluded',
                  'master_upper_peaks': [3, 4], 'master_lower_lobes': [2, 3], 'side_peak_rise': [6, 10],
                  'bottom_y': 'same as each original frame',
                  'center_top_y': 'same visible cloud top at source x=80',
                  'sole_contact_y': 'same original foot/ankle alpha pixels and contact row',
                  'character_pixel_diff': 0, 'foot_pixel_diff': 0,
                  'outline_8_components_before_composition': 1,
                  'outline_8_components_final_with_character_occlusion': 1,
                  'rim_pixels_beyond_one_pixel_boundary': 0, 'isolated_shadow_pixels': 0,
                  'solid_2x2_outline_blocks': 0,
                  'palette': 'subset of each approved source sheet',
                  'minimum_cell_margin': 4, 'alpha': 'binary 0/255',
                  'temporal': 'one identical cloud donor; only original idle y offsets and attack dx in {-1,0,1}; actual character occludes donor'},
        'runtime_promotion': 'forbidden before control-tower approval; no runtime path/inset/manifest edits',
        'sheets': records,
    }
    (ROOT/'candidate_contract.json').write_text(json.dumps(contract, indent=2)+'\n', encoding='utf-8')
    print('NR_ART_1_BUILD: 5 candidates, 56 frames, 5 full-sheet 4x comparisons, 5 first-frame diff masks; runtime edits=0')


if __name__ == '__main__':
    build()
