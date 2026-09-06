"""Compare real Vulkan captures and assemble crops; no art generation."""
from pathlib import Path
import hashlib
import json
import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[2]
ACCEPTED = HERE / 'accepted_c01'
LOCALES = ['ko', 'en', 'ja', 'zh', 'es', 'pt-BR', 'ru']
font = ImageFont.truetype(str(REPO / 'godot/assets/fonts/NanumSquareB.ttf'), 20)
sheet = Image.new('RGB', (1520, 7 * 355), '#151a1f')
draw = ImageDraw.Draw(sheet)
for index, locale in enumerate(LOCALES):
    y = index * 355
    draw.text((16, y + 8), f'{locale} / D2', font=font, fill='#efe3c8')
    draw.text((776, y + 8), f'{locale} / D3 floor 11', font=font, fill='#efe3c8')
    swap = Image.open(ACCEPTED / f'd2_{locale}_5_select0_760x750.png')
    floor = Image.open(ACCEPTED / f'd3_{locale}_floor11_760x750.png')
    sheet.paste(swap.crop((0, 220, 760, 535)), (0, y + 35))
    sheet.paste(floor.crop((0, 130, 760, 445)), (760, y + 35))
sheet.save(HERE / 'seven_locale_capture_crops.png')
comparisons = []
for lane, name in [('D2', 'd2_ko_5_select1_760x750.png'), ('D3', 'd3_ko_floor2_760x750.png')]:
    positive = ACCEPTED / name
    negative = HERE / 'reverse' / name
    a = np.asarray(Image.open(positive).convert('RGB')).astype(np.int16)
    b = np.asarray(Image.open(negative).convert('RGB')).astype(np.int16)
    changed = int((np.max(np.abs(a - b), axis=2) > 8).sum())
    assert changed > 10000, (lane, changed)
    comparisons.append({'lane': lane, 'changed_pixels_gt_8': changed,
                        'positive_sha256': hashlib.sha256(positive.read_bytes()).hexdigest(),
                        'negative_sha256': hashlib.sha256(negative.read_bytes()).hexdigest()})
(HERE / 'pixel_counterproof.json').write_text(json.dumps(comparisons, indent=2), encoding='utf-8')
print('FB23_PIXEL_COUNTERPROOF_OK', json.dumps(comparisons))
