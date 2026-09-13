"""Reproducible C1 offline compositing/measurement; not Godot runtime proof."""
from pathlib import Path
import hashlib
import io
import json
import re
import subprocess

import cv2
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageOps

ROOT = Path(__file__).resolve().parent
REPO = ROOT.parents[2]
BASE = '962f658b7d0b732df5a1c28e884bcec1f499297a'
DONOR = Path('D:/main/bosspong')
QA = ROOT / 'qa'
SOURCE = ROOT / 'source'
PREFIX = 'forbidden_casket_'
REFERENCE_ROWS = []


def reference(path, save_as=None):
    blob = subprocess.check_output(['git', 'show', BASE + ':' + path], cwd=REPO)
    oid = re.search(rb'oid sha256:([0-9a-f]{64})', blob) if len(blob) < 256 else None
    expected = oid[1].decode() if oid else hashlib.sha256(blob).hexdigest()
    if oid:
        local = REPO / path
        donor = local if local.is_file() and local.stat().st_size > 256 else DONOR / path
        blob = donor.read_bytes()
    assert hashlib.sha256(blob).hexdigest() == expected, 'Reference source drift: ' + path
    REFERENCE_ROWS.append({'path': path, 'base': BASE, 'sha256': expected})
    if save_as:
        (SOURCE / save_as).write_bytes(blob)
    return blob


def asset(name):
    return Image.open(ROOT / 'candidate' / (PREFIX + name + '_imagegen_v1.png')).convert('RGBA')


def validate(im):
    assert im.mode == 'RGBA', 'RGBA required'
    a = np.array(im)[:, :, 3]
    assert max(im.size) <= 1024, 'Asset size limit'
    assert (a[0] == 0).all() and (a[-1] == 0).all(), 'Top/bottom padding'
    assert (a[:, 0] == 0).all() and (a[:, -1] == 0).all(), 'Side padding'
    assert not np.isin(a, [253, 254]).any(), 'Near-opaque alpha normalization'
    assert (a == 0).any() and (a > 0).any(), 'Nonempty cutout'


def paste(canvas, im, rect):
    x, y, w, h = (round(v) for v in rect)
    canvas.alpha_composite(im.resize((w, h), Image.Resampling.LANCZOS), (x, y))


def text_center(canvas, text, xy, font, fill):
    ImageDraw.Draw(canvas).text(xy, text, font=font, fill=fill, anchor='mm')


def warp(im, source_points, dest_points, size=(1024, 768)):
    matrix = cv2.getPerspectiveTransform(np.float32(source_points), np.float32(dest_points))
    return Image.fromarray(cv2.warpPerspective(np.array(im), matrix, size,
                           flags=cv2.INTER_CUBIC, borderMode=cv2.BORDER_CONSTANT)), matrix


def main():
    QA.mkdir(exist_ok=True)
    body, lid, box, glow = (asset(n) for n in ['body', 'lid', 'item_box', 'item_box_glow'])
    for im in (body, lid, box, glow):
        validate(im)
    # Real rejected generator outputs must fail the same asset admission checks.
    negatives = []
    for name in ['lid_rejected_checker_v1.png', 'item_box_rejected_checker.png']:
        try:
            validate(Image.open(SOURCE / name))
        except AssertionError as error:
            negatives.append({'source': name, 'rejected': str(error)})
        else:
            raise AssertionError('Checkerboard counterproof was admitted')

    # Measured pixel positions on the prepared PNGs, not inferred image grids.
    lid_hinges = [[175, 320], [847, 320]]
    body_hinges = [[244, 144], [782, 144]]
    control_source = [[25, 68], [998, 68], *lid_hinges]
    control_closed = [[27, 326], [998, 326], *body_hinges]
    projected, matrix = warp(lid, control_source, control_closed)
    closed = body.copy()
    closed.alpha_composite(projected)
    # Static open silhouette for approval; C2 phase/timeline is deliberately absent.
    control_open = [[151, 75], [874, 75], *body_hinges]
    open_lid, open_matrix = warp(lid, control_source, control_open)
    opened = open_lid.copy()
    opened.alpha_composite(body)
    plane = np.float32([[[25,68],[998,68],[998,320],[25,320]]])
    closed_quad = cv2.perspectiveTransform(plane, matrix)[0].tolist()
    measured = cv2.perspectiveTransform(np.float32([lid_hinges]), matrix)[0]
    hinge_error = float(np.max(np.abs(measured - np.float32(body_hinges))))
    assert hinge_error < 0.01
    closed.save(QA / 'closed_assembly_1024x768.png')
    opened.save(QA / 'open_assembly_1024x768.png')

    bg = Image.open(io.BytesIO(reference('godot/assets/sprites/stage1/stage1_center_background_python_v1.png',
                                       'reference_battle_background.png'))).convert('RGBA')
    brush_data = reference('godot/assets/fonts/NanumBrushScript-Regular.ttf')
    font_data = reference('godot/assets/fonts/NanumSquareB.ttf')
    labels = ['토벽패', '폭화탄', '도깨비\n보따리']
    icon_paths = ['wall_icon_hq_v1.png', 'pokhwatan_icon_imagegen_v1.png', 'pandora_box_icon_hq_v1.png']
    icons = [Image.open(io.BytesIO(reference('godot/assets/sprites/items/' + name,
              'reference_' + name))).convert('RGBA') for name in icon_paths]
    icon_window = [150, 145, 620, 570]
    badge_window = [220, 146, 550, 187]
    icon_content = [190, 197, 578, 561]
    name_window = [150, 620, 620, 835]
    preview_rows = []
    for width, height in [(760,750), (2020,1246)]:
        canvas = Image.new('RGBA', (width,height), (10,10,15,255))
        field_w = round(height * 760 / 750)
        paste(canvas, bg, ((width-field_w)/2, 0, field_w, height))
        canvas = Image.alpha_composite(canvas, Image.new('RGBA', canvas.size, (3,2,8,180)))
        body_w = min(width*.46,930)
        scale = body_w / 1024
        body_rect = [width*.5-body_w*.5, height*.58-768*scale*.5, body_w, 768*scale]
        paste(canvas, opened, body_rect)
        title_size = 44 if width == 760 else 72
        text_center(canvas, '금기개함', (width*.5,height*.14),
                    ImageFont.truetype(io.BytesIO(brush_data),title_size), (249,218,146,255))
        normal_size = 14 if width == 760 else 23
        normal = ImageFont.truetype(io.BytesIO(font_data),normal_size)
        text_center(canvas, '아이템을 선택하세요', (width*.5,height*.14+title_size*.72), normal, (212,210,209,255))
        card_w = body_w*.26
        card_h = card_w*1024/768
        card_rows = []
        for index in range(3):
            card = box.copy()
            if index == 1:
                # Generated light remains within the measured dark icon recess.
                light = glow.copy()
                light.putalpha(light.getchannel('A').point(lambda a: round(a*.60)))
                paste(card, light, (137,126,496,451))
            badge_font = ImageFont.truetype(io.BytesIO(font_data), 66)
            text_center(card, '액티브', (384,167), badge_font, (191,154,235,255))
            icon = icons[index]
            content = icon_content
            icon.thumbnail((round((content[2]-content[0])*.92),round((content[3]-content[1])*.92)),Image.Resampling.LANCZOS)
            card.alpha_composite(icon,(round((content[0]+content[2]-icon.width)/2),round((content[1]+content[3]-icon.height)/2)))
            name_font = ImageFont.truetype(io.BytesIO(font_data), 76)
            lines = labels[index].split('\n')
            for line_index,line in enumerate(lines):
                cy = 728 + (line_index-(len(lines)-1)/2)*87
                text_center(card,line,(384,cy),name_font,(247,239,221,255))
            cx = width*.5+(index-1)*body_w*.32
            cy = height*.35 - (body_w*.025 if index == 1 else 0)
            rect = [cx-card_w*.5,cy-card_h*.5,card_w,card_h]
            paste(canvas,card,rect)
            card_rows.append(rect)
        text_center(canvas, '←/→ / 클릭 / Enter', (width*.5,body_rect[1]+632*scale+30),normal,(205,201,197,255))
        qa_font = ImageFont.truetype(io.BytesIO(font_data), 13 if width == 760 else 18)
        text_center(canvas,'C1 아트 후보 · 오프라인 합성 · 런타임 검증 전',(width*.5,height-25),qa_font,(156,156,164,255))
        canvas.convert('RGB').save(QA / f'preview_{width}x{height}.png')
        preview_rows.append({'size':[width,height],'body_rect':body_rect,'card_rects':card_rows,
                             'name_font_display_px':76*card_w/768})

    # Transparent-edge readability on light and dark; clean and measured views.
    sheet = Image.new('RGB',(1536,1024),(19,21,28))
    for col,color in enumerate([(19,21,28),(225,221,208)]):
        pane=Image.new('RGBA',(768,1024),color+(255,))
        paste(pane,body,(12,8,744,558))
        paste(pane,lid,(12,492,744,279))
        paste(pane,box,(75,756,171,228))
        paste(pane,glow,(350,760,218,218))
        sheet.paste(pane.convert('RGB'),(col*768,0))
    sheet.save(QA/'alpha_light_dark_contact.png')
    anchors = box.copy()
    d = ImageDraw.Draw(anchors)
    for rect,color in [(icon_window,'cyan'),(badge_window,'magenta'),(icon_content,'yellow'),(name_window,'lime')]:
        d.rectangle(rect,outline=color,width=3)
    anchors.save(QA/'item_box_measured_windows.png')
    manifest={'status':'C1_REVIEW_PENDING','base_head':BASE,
        'scope':'Candidate PNGs and offline compositing only. No runtime references/imports or C2 code.',
        'generated_with':'built-in image_gen','assets':json.loads((QA/'asset_metrics.json').read_text()),
        'single_cell_grid':[1,1,1],'units':'prepared candidate pixels; content windows use x0,y0,x1,y1; preview rectangles and glow destination use x,y,width,height',
        'body':{'hinge_centers':body_hinges,'hinge_pivot':[513,144],'front_rim_y':326},
        'lid':{'hinge_centers':lid_hinges,'hinge_pivot':[511,320],
               'closed_pivot_translation_before_projection':[2,-176],
               'source_plane_quad':plane[0].tolist(),'closed_quad_in_body_coordinates':closed_quad,
               'closed_source_to_body_homography':matrix.tolist(),'static_open_homography':open_matrix.tolist(),
               'hinge_mapping_max_error_px':hinge_error,
               'note':'Lower source edge is the rear hinge. Closed projection reverses source Y. Slight rear overhang covers the body rim; a plain top-left offset alone is not sufficient.'},
        'item_box':{'icon_window':icon_window,'source_badge_window':badge_window,
                    'icon_content_window':icon_content,'name_window':name_window,
                    'glow_destination_xywh':[137,126,496,451],
                    'glow_blend':'straight-alpha generated spread, preview opacity 0.60; inside icon recess only'},
        'title_plaque':'omitted; use existing NanumBrushScript title rule in C2',
        'c2_import_contract':{'promoted':False,'max_edge':1024,'compress/mode':2,
                    'process/fix_alpha_border':True,'required':'editor-owned sidecar + ctex materialization; never headless --import; confirm target VRAM format'},
        'references':REFERENCE_ROWS,'previews':preview_rows,'negative_asset_admission':negatives,
        'unrun_gates':['C2 timeline/input/reverse smoke','Godot headless load and warning scan','Vulkan production render','VRAM import/export'],
        'note':'Decorative art contains no text. All QA labels/icons are composited separately and are not baked into candidate PNGs.'}
    (ROOT/'manifest.json').write_text(json.dumps(manifest,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
    print('C1_ASSET_ADMISSION_OK assets=4 transparent_edges=4 alpha_253_254=0 size_limit=1024')
    print('C1_COUNTERPROOF_OK rejected_checker_sources=2')
    print(f'C1_ALIGNMENT_OK hinge_error_px={hinge_error:.6f}')
    print('C1_OFFLINE_PREVIEW_OK sizes=760x750,2020x1246 production_render=UNRUN')


if __name__ == '__main__':
    main()
