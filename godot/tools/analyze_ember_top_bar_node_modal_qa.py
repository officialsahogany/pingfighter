"""Measure the rendered HUD and title masks from the production Vulkan captures."""
import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'docs/qa_evidence/ember_top_bar_node_modal_20260913'


def bbox(mask):
    y, x = np.where(mask)
    return [int(x.min()), int(y.min()), int(x.max()+1), int(y.max()+1)] if len(x) else [0,0,0,0]


def load(prefix, suffix):
    return np.asarray(Image.open(OUT / (prefix + suffix + '.png')).convert('RGB')).astype(np.int16)


rows = []
for receipt in json.loads((OUT / 'capture_receipts.json').read_text(encoding='utf-8')):
    prefix = receipt['prefix']
    full, hidden, untitled = (load(prefix, s) for s in ['_hud', '_no_hud', '_no_title'])
    # Titles and the complete band/inside-currency layout occupy the first 16%.
    # Modal action/result changes after purification are far below this region.
    limit = int(full.shape[0] * .16)
    hud_mask = np.max(np.abs(full[:limit] - hidden[:limit]), axis=2) > 4
    title_mask = np.max(np.abs(hidden[:limit] - untitled[:limit]), axis=2) > 4
    covered = title_mask & hud_mask
    hbox, tbox, overlap = bbox(hud_mask), bbox(title_mask), bbox(covered)
    # Measure band-only bounds; inside currency sits below the board in 760px.
    band_limit = 44 if receipt['size'][0] == 760 else (64 if receipt['size'][1] == 1080 else 80)
    band = hud_mask.copy()
    band[band_limit:] = False
    band_box = bbox(band)
    assert np.count_nonzero(band) > 1500, (prefix, 'HUD absent above opaque modal')
    assert np.count_nonzero(title_mask) > 20, (prefix, 'title mask absent')
    row = dict(receipt, hud_pixels=int(hud_mask.sum()), band_pixels=int(band.sum()),
               hud_bbox=hbox, band_bbox=band_box, title_bbox=tbox,
               title_covered_pixels=int(covered.sum()), covered_bbox=overlap,
               vertical_gap_px=tbox[1]-band_box[3])
    tooltip = load(prefix, '_tooltip')
    tooltip_mask = np.max(np.abs(tooltip - full), axis=2) > 4
    # Tooltip body extends below the band onto the opaque modal. Ignore the
    # modal action/result region changed by purification in the rest capture.
    tooltip_mask[:band_limit] = False
    tooltip_mask[int(full.shape[0] * .40):] = False
    row['tooltip_pixels'] = int(tooltip_mask.sum())
    assert row['tooltip_pixels'] > 1500, (prefix, 'tooltip hidden under modal')
    if receipt['kind'] == 'rest':
        healed = load(prefix, '_healed')
        delta = np.max(np.abs(full[:band_limit] - healed[:band_limit]),axis=2)>4
        row['heal_changed_band_pixels'] = int(delta.sum())
        assert row['heal_changed_band_pixels'] > 40, (prefix,'purification did not change pixels')
    rows.append(row)
    print(prefix, 'band_pixels='+str(row['band_pixels']), 'title_covered='+str(row['title_covered_pixels']),
          'gap_px='+str(row['vertical_gap_px']))

(OUT / 'pixel_metrics.json').write_text(json.dumps(rows, indent=2, ensure_ascii=False)+'\n',encoding='utf-8')
for width, height in [(1920,1080),(760,750)]:
    sheet = Image.new('RGB',(960,5*140),'#171a20')
    draw = ImageDraw.Draw(sheet)
    for i,kind in enumerate(['rest','shop','training','guardian_spring','fallen_monk']):
        p=f'{width}x{height}_{kind}'
        im=Image.open(OUT/(p+'_hud.png')).convert('RGB')
        im=im.crop((0,0,width,int(height*.16)))
        im.thumbnail((960,116))
        sheet.paste(im,((960-im.width)//2,i*140+24))
        draw.text((10,i*140+5),p,fill='white')
    sheet.save(OUT/f'{width}x{height}_top_contact.png')
print('NODE_MODAL_PIXEL_QA PASS cases='+str(len(rows)))
