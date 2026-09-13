"""Offline art review only. Does not import Godot or modify runtime resources.

Run from anywhere: py -3 <this file> [--negative-leg]
Requires Pillow and numpy. Chroma removal uses the repository canonical helper.
Coordinates are [x, y, width, height]; alpha_bbox uses exclusive [x0,y0,x1,y1].
"""
from __future__ import annotations

import argparse
import hashlib
import importlib.util
import json
import subprocess
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageOps

ROOT = Path(__file__).resolve().parents[1]
REPO = ROOT.parents[2]
SOURCE, CANDIDATE, QA, REF = [ROOT / x for x in ('source', 'candidate', 'qa', 'references')]
BASE = 'fb049ab2b46fb6c29c9d021d1f89510e139233c0'
REFERENCE_SHA = '1914b613dab41511cb2702a7790abd98ea1b1cb0d60313951e2fb39046140432'
BODY = (125, 207, 1771, 393)
CUTS = (812, 1176)
SOCKET = (614, 459, 95, 115)  # right-cap coordinates
NAME_WINDOW = (162, 35, 358, 57)
TEXT = {
    'dialogue': '어이 형씨 좋게 협조하면 그냥 보내줄께',
    'monologue': '숲속 멀리서 숲속 멀리서 호랑이가죽으로 된 거적대기를 입은 험상궂게 생긴 녀석이 다가온다',
    'typing': '어이 형씨 좋게 협조',
    'long_name': '가나다라마바사아자차카타파하',
}
PREFIX = 'npc_dialogue_scroll_'


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def resize(im, size):
    return im.convert('RGBa').resize(tuple(max(1, round(v)) for v in size), Image.Resampling.LANCZOS).convert('RGBA')


def keyed(layer, raw_name, width=None, square=None):
    helper = REPO / '.claude/skills/sprite-generation/chroma_key.py'
    spec = importlib.util.spec_from_file_location('canonical_chroma_key', helper)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    alpha_path = SOURCE / f'{layer}_alpha.png'
    module.chroma_key(SOURCE / raw_name, alpha_path, key='magenta', pad=16)
    a = np.array(Image.open(alpha_path).convert('RGBA'))
    # Enclosed gold-ring apertures cannot reach the canonical border flood fill.
    # Magenta is explicitly forbidden in the foreground palette. Remove only
    # remaining pixels exceeding the canonical hard-halo key threshold.
    hole_mask = (module._dominance(a.astype(np.int16), 'magenta') > 10) & (a[:, :, 3] > 0)
    holes = int(hole_mask.sum())
    a[hole_mask, 3] = 0
    a[a[:, :, 3] == 0, :3] = 0
    im = Image.fromarray(a)
    bbox = im.getchannel('A').getbbox()
    crop = im.crop(bbox)
    if square:
        factor = (square - 32) / max(crop.size)
        crop = resize(crop, (crop.width * factor, crop.height * factor))
        out = Image.new('RGBA', (square, square))
        out.alpha_composite(crop, ((square - crop.width) // 2, (square - crop.height) // 2))
    elif width:
        crop = resize(crop, (width - 32, crop.height * (width - 32) / crop.width))
        out = Image.new('RGBA', (crop.width + 32, crop.height + 32))
        out.alpha_composite(crop, (16, 16))
    else:
        out = Image.new('RGBA', (crop.width + 32, crop.height + 32))
        out.alpha_composite(crop, (16, 16))
    # Premultiplied Lanczos can overshoot the red/blue channels by a few values.
    # Apply the canonical magenta despill formula only to that residual key hue.
    b = np.array(out).astype(np.int16)
    excess = module._dominance(b, 'magenta')
    spill = (excess > 10) & (b[:, :, 3] > 0)
    for channel in (0, 2):
        b[:, :, channel] = np.where(spill, np.maximum(0, b[:, :, channel]-excess), b[:, :, channel])
    b[b[:, :, 3] == 0, :3] = 0
    out = Image.fromarray(b.astype(np.uint8))
    out.save(CANDIDATE / f'{PREFIX}{layer}_c01.png')
    return out, holes


def image_report(path):
    im = Image.open(path).convert('RGBA')
    a = np.array(im)
    alpha = a[:, :, 3]
    box = im.getchannel('A').getbbox()
    edge = np.concatenate((alpha[0], alpha[-1], alpha[1:-1, 0], alpha[1:-1, -1]))
    dom = np.minimum(a[:, :, 0].astype(int), a[:, :, 2].astype(int)) - a[:, :, 1].astype(int)
    return dict(path=path.relative_to(ROOT).as_posix(), size=list(im.size), sha256=sha(path),
                alpha_bbox=list(box), alpha_margins=[box[0], box[1], im.width-box[2], im.height-box[3]],
                corner_alpha=[int(alpha[y, x]) for y, x in [(0, 0), (0, -1), (-1, 0), (-1, -1)]],
                opaque_outer_edge_pixels=int((edge > 0).sum()), magenta_visible_pixels=int(((dom > 10) & (alpha > 0)).sum()))


def font(size):
    return ImageFont.truetype(str(REF / 'NanumSquareB.ttf'), round(size))


def wrap(text, f, width):
    lines, line = [], ''
    for char in text:
        if line and f.getlength(line + char) > width:
            lines.append(line.rstrip())
            line = '' if char == ' ' else char
        else:
            line += char
    if line:
        lines.append(line)
    return lines


def compose(size, state, assets):
    w, h = size
    s = min(w / 760, h / 750)
    offset = ((w - 760*s)/2, (h - 750*s)/2)
    extension = min(200, max(0, (w / s - 760) / 2))
    body_x, body_y = offset[0] + (48-extension)*s, offset[1] + 520*s
    body_w = (664 + 2*extension)*s
    k = 170*s/BODY[3]
    origin = (body_x-BODY[0]*k, body_y-BODY[1]*k)
    total_w = body_w + (assets['panel'].width-BODY[2])*k
    total_h = assets['panel'].height*k
    boundaries = [round(origin[0]), round(origin[0]+CUTS[0]*k),
                  round(origin[0]+total_w-(assets['panel'].width-CUTS[1])*k), round(origin[0]+total_w)]
    assert boundaries == sorted(boundaries), 'fixed caps do not fit requested body width'
    canvas = ImageOps.fit(Image.open(REF/'sanjeok_background.png').convert('RGBA'), size, Image.Resampling.LANCZOS)
    pose = 'sanjeok_shadow.png' if state == 'monologue' else 'sanjeok_portrait.png'
    portrait = resize(Image.open(REF/pose).convert('RGBA'), (572*s, 715*s))
    canvas.alpha_composite(portrait, (round(offset[0]-52*s), round(offset[1]+35*s)))
    draw = ImageDraw.Draw(canvas)
    title = '???' if state == 'monologue' else '산적'
    draw.text((w/2, offset[1]+43*s), title, font=font(32*s), fill='#f3ead6', anchor='mt')
    for i, key in enumerate(('panel_left', 'panel_mid', 'panel_right')):
        canvas.alpha_composite(resize(assets[key], (boundaries[i+1]-boundaries[i], round(total_h))), (boundaries[i], round(origin[1])))
    # Offline measured source-window placement. These are proposed art layout
    # numbers, not calls into or modifications of the production visual model.
    name_rect = (body_x+78*s, body_y-35*s, 300*s, assets['nameplate'].height*300*s/assets['nameplate'].width)
    name_size = None
    name_fit = True
    if state != 'monologue':
        canvas.alpha_composite(resize(assets['nameplate'], name_rect[2:]), tuple(round(v) for v in name_rect[:2]))
        factor = name_rect[2]/assets['nameplate'].width
        window = (name_rect[0]+NAME_WINDOW[0]*factor, name_rect[1]+NAME_WINDOW[1]*factor,
                  NAME_WINDOW[2]*factor, NAME_WINDOW[3]*factor)
        label = TEXT['long_name'] if state == 'long_name' else '산적'
        name_size = round(22*s)
        while name_size > round(9*s) and (font(name_size).getlength(label)>window[2]-4*s or sum(font(name_size).getmetrics())>window[3]-2*s):
            name_size -= 1
        name_fit = font(name_size).getlength(label)<=window[2]-4*s and sum(font(name_size).getmetrics())<=window[3]-2*s
        assert name_fit, 'name does not fit measured content window'
        ImageDraw.Draw(canvas).text((window[0]+2*s, window[1]+window[3]/2), label, font=font(name_size), fill='#f3ead6', anchor='lm')
    marker_draw = state != 'typing'
    socket = (boundaries[2]+SOCKET[0]*k, origin[1]+SOCKET[1]*k, SOCKET[2]*k, SOCKET[3]*k)
    if marker_draw:
        side = min(socket[2], socket[3])
        canvas.alpha_composite(resize(assets['marker'], (side, side)), (round(socket[0]), round(socket[1]+(socket[3]-side)/2)))
    # Landscape starts inside the right cap: text remains strictly to its left.
    text_rect = (body_x+120*s, body_y+52*s, boundaries[2]-body_x-132*s, 103*s)
    copy = TEXT['dialogue' if state == 'long_name' else state]
    body_font = font((16 if state == 'monologue' else 18)*s)
    lines = wrap(copy, body_font, text_rect[2])
    line_height = 24*s
    assert len(lines)*line_height <= text_rect[3], 'body copy would be truncated'
    draw = ImageDraw.Draw(canvas)
    for i, line in enumerate(lines):
        draw.text((text_rect[0], text_rect[1]+i*line_height), line, font=body_font, fill='#a9adb5' if state=='monologue' else '#f3ead6', anchor='lt')
    path = QA / f'sanjeok_{state}_{w}x{h}.png'
    canvas.convert('RGB').save(path)
    return dict(path=path.relative_to(ROOT).as_posix(), size=list(size), state=state, wide_extension_base_px=extension,
                proposed_body_rect=[body_x,body_y,body_w,170*s], chrome_bounds=[*origin,total_w,total_h],
                slice_x_boundaries=boundaries, body_text_rect=list(text_rect), lines=lines,
                nameplate_draw=int(state!='monologue'), marker_draw=int(marker_draw), name_font_px=name_size,
                name_fits=name_fit, marker_socket=list(socket), sha256=sha(path),
                evidence_kind='offline composite using production source art and live catalog text; NOT a Godot/Vulkan capture')


def backgrounds_board(assets):
    board = Image.new('RGB', (1500, 1000), '#11151e')
    draw = ImageDraw.Draw(board)
    for i, bg in enumerate(('#11151e', '#ebe5d8')):
        y = i*500
        draw.rectangle((0, y, 1500, y+499), fill=bg)
        p = assets['panel']
        board.paste(resize(p, (1400, p.height*1400/p.width)), (50,y+15), resize(p,(1400,p.height*1400/p.width)))
        n = resize(assets['nameplate'],(550,assets['nameplate'].height*550/assets['nameplate'].width))
        board.paste(n,(350,y+395),n)
        m = resize(assets['marker'],(84,84))
        board.paste(m,(1230,y+390),m)
    board.save(QA/'dark_light_alpha_review.png')


def baseline_inputs():
    paths = {
        'NanumSquareB.ttf': 'godot/assets/fonts/NanumSquareB.ttf',
        'sanjeok_background.png': 'godot/assets/sprites/tower/noncombat/sanjeok_forest_night_background_imagegen_v1.png',
        'sanjeok_portrait.png': 'godot/assets/sprites/tower/noncombat/sanjeok_npc/sanjeok_portrait_closed_sleeve_55head_upperbody_imagegen_v3.png',
        'sanjeok_shadow.png': 'godot/assets/sprites/tower/noncombat/sanjeok_npc/sanjeok_portrait_shadow_55head_upperbody_imagegen_v3.png',
    }
    receipts = []
    for name, path in paths.items():
        blob = subprocess.check_output(['git','show',f'{BASE}:{path}'], cwd=REPO)
        expected = blob.decode().split('oid sha256:')[1].splitlines()[0] if blob.startswith(b'version https://git-lfs.github.com') else hashlib.sha256(blob).hexdigest()
        actual = sha(REF/name)
        assert actual == expected, f'{name}: copied source does not match committed baseline'
        receipts.append(dict(reference=f'references/{name}', production_path=path, sha256=actual, matches_baseline=True))
    catalog = subprocess.check_output(['git','show',f'{BASE}:godot/scripts/tower_ascent/tower_ascent_node_modal_localization.gd'], cwd=REPO).decode('utf-8')
    assert TEXT['dialogue'] in catalog and TEXT['monologue'] in catalog
    return receipts


def measurement_board(assets):
    p = assets['panel']
    canvas = Image.new('RGBA',p.size,'#242630')
    canvas.alpha_composite(p)
    draw = ImageDraw.Draw(canvas)
    x,y,w,h = BODY
    draw.rectangle((x,y,x+w,y+h),outline='#58dcff',width=3)
    for cut in CUTS:
        draw.line((cut,0,cut,p.height),fill='#ffdb62',width=3)
    sx,sy,sw,sh = SOCKET
    sx += CUTS[1]
    draw.rectangle((sx,sy,sx+sw,sy+sh),outline='#82ffb3',width=3)
    draw.text((470,110),'BODY / CUTS / MARKER SOCKET',font=font(28),fill='white')
    canvas.convert('RGB').save(QA/'panel_measurements.png')
    n = assets['nameplate']
    canvas = Image.new('RGBA',n.size,'#242630')
    canvas.alpha_composite(n)
    draw = ImageDraw.Draw(canvas)
    x,y,w,h = NAME_WINDOW
    draw.rectangle((x,y,x+w,y+h),outline='#58dcff',width=2)
    canvas.convert('RGB').save(QA/'nameplate_content_window.png')


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--negative-leg', action='store_true')
    args = parser.parse_args()
    references = baseline_inputs()
    assert sha(REF/'mockup_2026_09_14.png') == REFERENCE_SHA, 'reference hash changed'
    assets, holes = {}, {}
    for layer, raw, kwargs in [('panel','panel_raw_04.png',{}), ('nameplate','nameplate_raw_01.png',{'width':768}), ('marker','marker_raw_01.png',{'square':256})]:
        assets[layer], holes[layer] = keyed(layer, raw, **kwargs)
    panel = assets['panel']
    assert panel.size == (2016,635), 'source geometry needs remeasurement'
    for key, a, b in [('panel_left',0,CUTS[0]),('panel_mid',*CUTS),('panel_right',CUTS[1],panel.width)]:
        assets[key] = panel.crop((a,0,b,panel.height))
        assets[key].save(CANDIDATE/f'{PREFIX}{key}_c01.png')
    assembled = np.concatenate([np.array(assets[k]) for k in ('panel_left','panel_mid','panel_right')], axis=1)
    if args.negative_leg:
        assembled[300,CUTS[0],0] ^= 1
    assert np.array_equal(assembled,np.array(panel)), 'SLICE_REASSEMBLY_RED: one-pixel mismatch detected'
    reports = {k:image_report(CANDIDATE/f'{PREFIX}{k}_c01.png') for k in assets}
    for key,r in reports.items():
        assert r['magenta_visible_pixels']==0 and r['corner_alpha']==[0]*4, f'{key}: alpha/key validation failed'
        if key in ('panel','nameplate','marker'):
            assert r['opaque_outer_edge_pixels']==0 and min(r['alpha_margins'])>=16
    mid = np.array(assets['panel_mid'])
    top = [int(np.where(mid[:,x,3]>0)[0][0]) for x in range(mid.shape[1])]
    bottom = [int(np.where(mid[:,x,3]>0)[0][-1]) for x in range(mid.shape[1])]
    assert max(top)-min(top)==0 and max(bottom)-min(bottom)==0, 'stretch rails not straight'
    assert CUTS[1]-CUTS[0]>=64 and (CUTS[1]-CUTS[0])/BODY[2]>=0.12
    previews = [compose(size,state,assets) for size,state in [((760,750),'dialogue'),((760,750),'monologue'),((760,750),'typing'),((760,750),'long_name'),((1440,900),'dialogue'),((2020,1246),'dialogue')]]
    backgrounds_board(assets)
    measurement_board(assets)
    rgb = np.array(panel)[:,:,:3].astype(float)
    luma = rgb @ np.array([0.2126,0.7152,0.0722])
    lattice_roi = luma[330:410,440:680]
    landscape_roi = luma[340:490,1240:1700]
    review_observations = dict(
        medallion_diameter_approx_px=320, medallion_body_ratio_approx=320/BODY[3], requested_medallion_body_ratio=1.3,
        left_silk_length_approx_px=150, left_silk_body_ratio_approx=150/BODY[3], requested_silk_body_ratio=0.5,
        tassel_below_body=False, nameplate_alpha_aspect=736/99, requested_nameplate_aspect_approx=4,
        body_rect_method='Conservative lacquer-body envelope including curled end shoulders, excluding medallion, tassels and isolated cloud protrusions. Annotated review anchor; confirm production hit rect only after approval.',
        lattice_roi_xywh=[440,330,240,80], lattice_roi_luma_range=[float(lattice_roi.min()),float(lattice_roi.max())],
        landscape_roi_xywh=[1240,340,460,150], landscape_roi_luma_peak=float(landscape_roi.max()),
        contrast_note='8-bit Rec.709 luma in representative non-ornament ROIs; not a whole-image semantic segmentation proof. Gold and crimson ornaments excluded from these ROIs.',
        approval_needed=['Medallion, tassel and ribbon aspect differ from section 1 numeric targets; approval of the visible mockup-based candidate does not automatically waive these targets.',
                         'A tassel projecting a full 0.5*170 below body bottom y690 would reach y775 in 760x750. Final projection/anchor needs approval before wiring.',
                         'The center has faint 8-bit shading variation, no motifs, and exact straight alpha rails; it is not a mathematically constant RGBA column.',
                         'With extra-width/2 extension capped at 200, both requested widescreen examples reach the cap; 1440x900 is not an intermediate-extension case.'])
    qa = dict(reassembly_pixel_identical=True, reassembled_rgba_sha256=hashlib.sha256(assembled.tobytes()).hexdigest(),
              middle_width=CUTS[1]-CUTS[0], middle_body_fraction=(CUTS[1]-CUTS[0])/BODY[2],
              middle_top_rail_y=[min(top),max(top)], middle_bottom_rail_y=[min(bottom),max(bottom)],
              middle_interior_rgb_min=mid[270:565,:,:3].min(axis=(0,1)).tolist(), middle_interior_rgb_max=mid[270:565,:,:3].max(axis=(0,1)).tolist(),
              enclosed_key_cleanup_pixels=holes, previews=previews, review_observations=review_observations,
              art_approval='REQUIRED; numerical art deviations disclosed', runtime_gates='NOT RUN: no runtime changes; section 3 awaits approval')
    manifest = dict(status='APPROVAL REQUIRED', baseline=BASE, generator='built-in image_gen', candidate='C01',
                    coordinate_convention='rect = x,y,width,height; alpha_bbox = exclusive x0,y0,x1,y1',
                    reference=dict(path='references/mockup_2026_09_14.png',size=[1672,941],sha256=REFERENCE_SHA),
                    panel_body_rect=list(BODY), panel_mid_cut_x=list(CUTS), nameplate_content_window_rect=list(NAME_WINDOW),
                    marker_socket_rect_right_cap=list(SOCKET), assets=reports,
                    slice_padding_note='Internal vertical cut edges intentionally touch opaque rails. Padding and outside-edge tests apply to the assembled panel, nameplate and marker. Adding padding to slices would break exact reassembly.',
                    font=dict(path='references/NanumSquareB.ttf',sha256=sha(REF/'NanumSquareB.ttf'),review_only=True),
                    baseline_input_provenance=references,
                    sources=[dict(path=p.relative_to(ROOT).as_posix(),sha256=sha(p)) for p in sorted(SOURCE.glob('*raw*.png'))],
                    qa=qa)
    (ROOT/'manifest.json').write_text(json.dumps(manifest,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
    (QA/'qa_report.json').write_text(json.dumps(qa,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
    print('NPC_DIALOGUE_V2_ART_QA: GREEN reassembly=exact alpha=clean rails=straight previews=6 runtime=unrun approval=required')
    return 0


if __name__ == '__main__':
    try:
        sys.exit(main())
    except AssertionError as exc:
        print(str(exc), file=sys.stderr)
        sys.exit(1)
