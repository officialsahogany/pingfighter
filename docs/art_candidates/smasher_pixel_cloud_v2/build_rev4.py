"""Rev4 changes ONLY the accepted rev3 one-pixel outline's color."""
from functools import lru_cache
import io
import json
import subprocess
import numpy as np
from PIL import Image, ImageDraw
from build_candidates import ROOT, SPECS, CREAM, CELL, BG, digest, cell_from_sheet
from style_seals import inner_boundary

REV3 = 'cfc3fa7d4d07f88e9c8003184978a8e94cc9d19f'
PREFIX = 'docs/art_candidates/smasher_pixel_cloud_v2/'
MASTER = 'cloud_master_rev4_88x34.png'
# Sampled from BOTH v1 cloud top contour and the original rider contour.
OUTLINE = (17, 10, 18, 255)
PALETTE = np.array([*CREAM.tolist(), OUTLINE], dtype=np.uint8)


@lru_cache(None)
def baseline_bytes(relative):
    return subprocess.check_output(['git','show',REV3+':'+PREFIX+relative], cwd=ROOT)


def baseline(relative):
    return np.array(Image.open(io.BytesIO(baseline_bytes(relative))).convert('RGBA'))


def read(relative):
    return np.array(Image.open(ROOT/relative).convert('RGBA'))


def source_outline():
    # The alpha boundary at this known cloud crown has the desired dark ink.
    v1 = read('source/v1_idle_first_frame_reference.png')
    assert tuple(v1[100,54]) == OUTLINE
    assert inner_boundary(v1[:,:,3]>0)[100,54]
    rider = inner_boundary(v1[:,:,3]>0) & (np.indices(v1.shape[:2])[0] < 90)
    matches = np.argwhere(rider & np.all(v1 == OUTLINE,2))
    assert len(matches)
    return {'reference':'source/v1_idle_first_frame_reference.png',
            'cloud_sample_xy':[54,100], 'character_sample_xy':matches[0][::-1].tolist(),
            'rgba':list(OUTLINE), 'hex':'#110A12'}


def protected(motion):
    mask = baseline(f'qa/{motion}_protection_masks.png')
    return (np.all(mask == (255,255,255,255),2)
            | np.all(mask == (255,120,40,255),2))


def recolor(layer):
    result = layer.copy()
    edge = inner_boundary(layer[:,:,3] > 0)
    assert np.all(layer[edge] == (27,30,62,255))
    assert OUTLINE in map(tuple, PALETTE.tolist())
    # Role-specific palette snap; DO NOT quantize any of the cream bands.
    result[edge] = PALETTE[3]
    return result, edge


def render(rgba, scale=4, bg=BG):
    image = Image.fromarray(rgba).resize((rgba.shape[1]*scale,rgba.shape[0]*scale),Image.Resampling.NEAREST)
    canvas = Image.new('RGB',image.size,bg)
    canvas.paste(image,(0,0),image.getchannel('A'))
    return canvas


def build():
    sample = source_outline()
    contract = json.loads(baseline_bytes('candidate_contract.json'))
    old_master = baseline('source/cloud_master_rev3_88x34.png')
    master, edge = recolor(old_master)
    Image.fromarray(master).save(ROOT/'source'/MASTER)
    render(master,8).save(ROOT/'qa/cloud_master_rev4_8x.png')
    overview = Image.new('RGB',(1920,5*680),BG)
    receipts = []
    for row, (record, spec) in enumerate(zip(contract['sheets'], SPECS, strict=True)):
        motion, version, cols, rows, frames, name = spec
        old = baseline(name)
        v1 = read(record['reference'])
        layer3 = baseline(f'qa/{motion}_cloud_layer.png')
        layer4, rim = recolor(layer3)
        visible = rim & ~protected(motion)
        assert np.all(old[visible] == (27,30,62,255))
        candidate = old.copy()
        candidate[visible] = PALETTE[3]
        Image.fromarray(candidate).save(ROOT/name)
        layer_name = f'qa/{motion}_rev4_cloud_layer.png'
        Image.fromarray(layer4).save(ROOT/layer_name)
        render(candidate,2).save(ROOT/f'qa/{motion}_rev4_cells_2x.png')
        compare = Image.new('RGB',(cols*CELL*12,rows*CELL*4+32),BG)
        for i, (label, sheet) in enumerate([(f'v1 approved (source v{version})',v1),('rev3 cfc3fa7d4',old),('rev4 v1 contour #110A12',candidate)]):
            compare.paste(render(sheet),(i*cols*CELL*4,32))
            ImageDraw.Draw(compare).text((i*cols*CELL*4+12,10),f'{motion} / {label} / NEAREST 4x',fill='white')
            first = cell_from_sheet(sheet,0,cols)
            overview.paste(render(first),(i*640,row*680+32))
            ImageDraw.Draw(overview).text((i*640+12,row*680+10),f'{motion} / {label}',fill='white')
        compare.save(ROOT/f'qa/{motion}_v1_rev3_rev4_compare_4x.png')
        for tag, previous in [('v1',v1),('rev3',old)]:
            diff = np.any(cell_from_sheet(previous,0,cols) != cell_from_sheet(candidate,0,cols),2)
            mask = np.zeros((160,160,4),np.uint8)
            mask[diff] = (255,255,255,255)
            Image.fromarray(mask).save(ROOT/f'qa/{motion}_{tag}_rev4_diff_mask.png')
            render(mask).save(ROOT/f'qa/{motion}_{tag}_rev4_diff_mask_4x.png')
        receipts.append({'motion':motion,'rev3_visible_outline_pixels':int(visible.sum()),
                         'rev3_visible_outline_rgba':[27,30,62,255],
                         'rev3_visible_yellow_outline_pixels':0,
                         'changed_pixels':int(np.any(candidate != old,2).sum())})
        record['candidate_sha256'] = digest(ROOT/name)
        record['cloud_layer'] = layer_name
        record['cloud_layer_sha256'] = digest(ROOT/layer_name)
    overview.save(ROOT/'qa/first_frames_v1_rev3_rev4_overview_4x.png')
    overview.crop((0,0,1920,680)).save(ROOT/'qa/idle_v1_rev3_rev4_first_frame_4x.png')
    # A light review matte also exposes the preserved one-pixel edge clearly.
    matte = Image.new('RGB',(2304,384),(170,185,205))
    v1 = read('source/v1_idle_first_frame_reference.png')
    rev3 = baseline(SPECS[0][5])[:160,:160]
    rev4 = read(SPECS[0][5])[:160,:160]
    for i, cell in enumerate([v1,rev3,rev4]):
        matte.paste(render(cell[90:134,32:128],8,(170,185,205)),(i*768,32))
        ImageDraw.Draw(matte).text((i*768+12,10),['v1','rev3 #1B1E3E','rev4 #110A12'][i],fill=(0,0,0))
    matte.save(ROOT/'qa/outline_color_v1_rev3_rev4_light_8x.png')
    provenance = {
        'revision':'rev4', 'parent':REV3, 'generation_calls':0,
        'selected_v1_outline':sample,
        'source_has_multiple_outline_colors':True,
        'selection_reason':'Use the darker v1 upper-cloud contour ink also present on the rider contour; no new RGB color is invented.',
        'rev3_palette_snap_allowed':json.loads(baseline_bytes('candidate_contract.json'))['cloud_palette_rgba'],
        'v1_selected_outline_was_in_rev3_snap_allowlist':False,
        'rev4_palette_snap_allowed':PALETTE.tolist(),
        'v1_selected_outline_is_in_rev4_snap_allowlist':True,
        'diagnosis':{
            'outline_deletion_or_yellow_substitution_reproduced':False,
            'observed_preflight_boundary_rgba':np.unique(baseline('source/cloud_rev3b_snap_preview.png')[inner_boundary(baseline('source/cloud_rev3b_snap_preview.png')[:,:,3]>0)],axis=0).tolist(),
            'observed_rev3_master_boundary_rgba':np.unique(old_master[edge],axis=0).tolist(),
            'observed_rev3_final_pngs':receipts,
            'cause':'The rev3 outline role was pinned to #1B1E3E while the darker original upper-outline #110A12 was omitted from its four-color allowlist. Pixel audits show the navy line survived final composition; the claim that it was removed or painted tan is not reproduced.',
            'review_visibility_factor':'The #1B1E3E rim is close to the dark QA matte #232733. This can reduce perceived line weight, but is a visual explanation rather than evidence of deleted pixels.',
            'fix':'Snap ONLY existing one-pixel rim pixels to the sampled v1 #110A12 role. Preserve rev3 alpha, shape, fill, spiral, character, masks and translations byte-for-byte.'},
        'operations':['read pinned rev3 commit','recolor existing outline only','export 5 same-grid candidates','NEAREST comparison exports'],
        'runtime_changes':0}
    (ROOT/'rev4_provenance.json').write_text(json.dumps(provenance,indent=2)+'\n',encoding='utf-8')
    contract['status'] = 'art_candidate_rev4_review_pending'
    contract['rejected_previous_candidate'] = REV3
    contract['source'].update({'master_file':'source/'+MASTER,'master_sha256':digest(ROOT/'source'/MASTER),
                               'finishing_receipt':'rev4_provenance.json',
                               'export':'Pinned rev3 pixels; ONLY 1px outline role snapped to sampled v1 #110A12; no resampling or fill edits'})
    contract['cloud_palette_rgba'] = PALETTE.tolist()
    contract['seals'].update({'outline_color_equals_v1':sample,'non_outline_diff_vs_rev3':0,
                             'alpha_diff_vs_rev3':0,'current_runner':'seal_rev4.py'})
    (ROOT/'candidate_contract.json').write_text(json.dumps(contract,indent=2)+'\n',encoding='utf-8')
    print('NR_ART_1_REV4_BUILD: 5 sheets / 56 frames / outline-color-only / runtime writes=0')


if __name__ == '__main__':
    build()
