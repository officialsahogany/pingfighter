"""Offline candidate assembly. These are not Godot execution screenshots.

Only composites accepted-reference-derived bitmaps and existing game icons/text;
does not paint replacement chrome or write runtime files.
"""
from pathlib import Path
import json
from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[2]
QA = json.loads((HERE / 'alpha_qa.json').read_text(encoding='utf-8'))['assets']
FONT = REPO / 'godot/assets/fonts/NanumSquareB.ttf'
BRUSH = REPO / 'godot/assets/fonts/NanumBrushScript-Regular.ttf'
ASSETS = {key: Image.open(REPO / value['candidate']).convert('RGBA') for key, value in QA.items()}
SKILLS = [('shadow_step', '선풍각'), ('marshal_kick', '무영발'),
          ('blade_rush', '월영참'), ('chaos_spear', '혼천흑창'),
          ('phantom_kick', '연환무영각'), ('dark_blade', '혈영참')]
# Source-pixel xywh: manually inspected safe regions, conservatively inset.
# These are candidate proposals, not yet approved runtime layout constants.
ANCHORS = {
    'd2_panel': {'inner_border': [115, 48, 1740, 690],
                 'title_safe': [640, 85, 690, 125],
                 'cards_safe': [160, 300, 1650, 360],
                 'hint_safe': [620, 678, 730, 45]},
    'd2_card': {'label_safe': [215, 900, 825, 150],
                'socket_box': [310, 200, 640, 590]},
    'd2_selection': {'registration': 'identical source canvas and crop to d2_card'},
    'd2_socket': {'aperture_center': [624, 606], 'safe_radius': 425,
                  'measured_center_row_hole': [176, 1073],
                  'measured_center_column_hole': [175, 1037]},
    'd3_nameplate': {'title_safe': [405, 345, 990, 180],
                     'horizontal_stretch_strip': [790, 249, 180, 372],
                     'note': 'fixed ends; horizontal stretching only'},
    'd3_seal': {'label_safe': [340, 400, 570, 410]},
    'd3_cloud_1': {'anchor_role': 'upper left, behind plaque'},
    'd3_cloud_2': {'anchor_role': 'lower right, behind plaque'},
    'd3_cloud_3': {'anchor_role': 'lower left, behind plaque'},
}


def font(size, brush=False):
    return ImageFont.truetype(str(BRUSH if brush else FONT), size)


def label(canvas, text, center, size, fill, max_width=None, brush=False):
    draw = ImageDraw.Draw(canvas)
    f = font(size, brush)
    while max_width and draw.textlength(text, font=f) > max_width and size > 9:
        size -= 1
        f = font(size, brush)
    draw.text(center, text, font=f, anchor='mm', fill=fill)
    return size


def paste(canvas, image, x, y, width, height=None):
    height = round(image.height * width / image.width) if height is None else height
    scaled = image.resize((round(width), round(height)), Image.Resampling.LANCZOS)
    canvas.alpha_composite(scaled, (round(x), round(y)))
    return scaled.size


def swap(count):
    canvas = Image.new('RGBA', (760, 430), '#151a1f')
    label(canvas, f'후보 c01 · {count}개 슬롯 · 오프라인 조합 / 런타임 미승격', (380, 24), 16, '#efe3c8')
    panel = ASSETS['d2_panel']
    x, y, width = 12, 62, 736
    scale = width / panel.width
    paste(canvas, panel, x, y, width)
    off = QA['d2_panel']['source_to_candidate_offset']
    def at(sx, sy):
        return (x + (sx + off[0]) * scale, y + (sy + off[1]) * scale)
    label(canvas, '초식 교체', at(985, 148), 36, '#292a25', brush=True)
    label(canvas, '새 초식: 천뢰진각', at(985, 250), 14, '#67502e')
    left, top = at(160, 300)
    available = 1650 * scale
    gap = 10
    side = min(360 * scale, (available - gap * (count - 1)) / count)
    left += (available - count * side - gap * (count - 1)) / 2
    rects = []
    for index, (key, name) in enumerate(SKILLS[:count]):
        cx = left + index * (side + gap)
        cy = top + (360 * scale - side) / 2
        paste(canvas, ASSETS['d2_card'], cx, cy, side, side)
        if index == 1:
            paste(canvas, ASSETS['d2_selection'], cx, cy, side, side)
        # Socket and icon share one measured source-aperture transform.
        socket = ASSETS['d2_socket']
        sw = side * .61
        factor = sw / socket.width
        sx, sy = cx + (side - sw) / 2, cy + side * .13
        offset = QA['d2_socket']['source_to_candidate_offset']
        center = ((624 + offset[0]) * factor, (606 + offset[1]) * factor)
        diameter = round(850 * factor)
        icon = Image.open(REPO / f'godot/assets/sprites/skills/viper_{key}_skill_orb.png').convert('RGBA')
        icon = icon.resize((diameter, diameter), Image.Resampling.LANCZOS)
        mask = Image.new('L', icon.size)
        ImageDraw.Draw(mask).ellipse((0, 0, diameter - 1, diameter - 1), fill=255)
        # Preserve the icon's native transparency within the circle.
        from PIL import ImageChops
        icon.putalpha(ImageChops.multiply(icon.getchannel('A'), mask))
        canvas.alpha_composite(icon, (round(sx + center[0] - diameter / 2), round(sy + center[1] - diameter / 2)))
        paste(canvas, socket, sx, sy, sw)
        label(canvas, name, (cx + side / 2, cy + side * .80), 16, '#352d25', side * .82)
        rects.append([round(v, 2) for v in (cx, cy, side, side)])
    label(canvas, 'Enter 선택 / Esc 취소', at(985, 700), 12, '#685536')
    canvas.convert('RGB').save(HERE / f'c01_swap_{count}_offline.png')
    return canvas, rects


def stretch_plate(width, height):
    original = ASSETS['d3_nameplate']
    factor = height / original.height
    base = original.resize((round(original.width * factor), height), Image.Resampling.LANCZOS)
    edge = round(570 * factor)
    assert width > 2 * edge
    result = Image.new('RGBA', (width, height))
    result.alpha_composite(base.crop((0, 0, edge, height)), (0, 0))
    middle = base.crop((edge, 0, base.width - edge, height))
    result.alpha_composite(middle.resize((width - 2 * edge, height), Image.Resampling.LANCZOS), (edge, 0))
    result.alpha_composite(base.crop((base.width - edge, 0, base.width, height)), (width - edge, 0))
    return result


def floor_preview(title, floor, locale, theme):
    canvas = Image.new('RGBA', (760, 390), '#151a1f' if theme == 'dark' else '#efe3c8')
    ink = '#efe3c8' if theme == 'dark' else '#151a1f'
    label(canvas, f'후보 c01 · {locale} · {floor}층 · 오프라인 정적 조합', (380, 25), 16, ink)
    f = font(42 if locale == 'ko' else 23, locale == 'ko')
    width = max(500, min(718, round(ImageDraw.Draw(canvas).textlength(title, font=f)) + 120))
    paste(canvas, ASSETS['d3_cloud_1'], 30, 112, 238)
    paste(canvas, ASSETS['d3_cloud_2'], 495, 224, 218)
    paste(canvas, ASSETS['d3_cloud_3'], 150, 271, 250)
    canvas.alpha_composite(stretch_plate(width, 132), ((760 - width) // 2, 172))
    paste(canvas, ASSETS['d3_seal'], 331, 96, 98, 98)
    label(canvas, f'{floor}층' if locale == 'ko' else f'Этаж {floor}', (380, 145), 27 if locale == 'ko' else 19, '#efd69b', 78, locale == 'ko')
    size = label(canvas, title, (380, 238), f.size, '#e8c572', width - 110, locale == 'ko')
    canvas.convert('RGB').save(HERE / f'c01_floor_{locale}_{floor}_{theme}_offline.png')
    return canvas, {'locale': locale, 'floor': floor, 'width': width, 'font_size': size, 'bitmap_layers': 5}


def main():
    report = {'status': 'offline_candidate_proposals_not_runtime_geometry', 'coordinates': 'source xywh unless stated', 'anchors': ANCHORS}
    swap_sheet = Image.new('RGB', (760, 1290))
    report['swap_preview_rects'] = {}
    for index, count in enumerate([3, 5, 6]):
        canvas, rects = swap(count)
        swap_sheet.paste(canvas, (0, 430 * index))
        report['swap_preview_rects'][str(count)] = rects
    swap_sheet.save(HERE / 'c01_swap_review.png')
    floor_sheet = Image.new('RGB', (1520, 1170))
    report['floor_examples'] = []
    for row, (title, number, locale) in enumerate([
        ('봉인된 용소', 2, 'ko'), ('무너진 신전', 9, 'ko'),
        ('Облачный мост Четырёх Небесных Царей', 11, 'ru')]):
        for column, theme in enumerate(['dark', 'light']):
            canvas, result = floor_preview(title, number, locale, theme)
            floor_sheet.paste(canvas, (column * 760, row * 390))
            report['floor_examples'].append(result)
    floor_sheet.save(HERE / 'c01_floor_review.png')
    (HERE / 'candidate_anchors.json').write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding='utf-8')
    print('FB23_OFFLINE_COMPOSITION_OK swap=3,5,6 floor=ko2,ko9,ru11 themes=dark,light runtime_promoted=0')


if __name__ == '__main__':
    main()
