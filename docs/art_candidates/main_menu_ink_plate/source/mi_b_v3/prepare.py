"""MI-B v3: reframe generated ink; preserve approved v2 paper byte-for-byte."""
from pathlib import Path
import hashlib
import json
import shutil

import numpy as np
from PIL import Image, ImageDraw

SRC = Path(__file__).resolve().parent
ROOT = SRC.parents[1]
OUT = ROOT / 'candidate/mi_b_v3'
QA = ROOT / 'qa/mi_b_v3'
SIZE = (1920, 1080)
PAPER_SHA = 'd8fcce669079e55f3903598f6c2b5d65155af090ae1bf67ee9d5ce62be7bdf9f'
LUMA = np.array([0.2126, 0.7152, 0.0722])


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def smoothstep(v):
    v = np.clip(v, 0, 1)
    return v * v * (3 - 2 * v)


def metrics(a):
    a = a.astype(float) / 255
    left, right = a[:, :960].sum(), a[:, 960:].sum()
    return {'alpha_sum':float(a.sum()), 'coverage_gt_002':float((a > .02).mean()),
            'left_sum':float(left), 'right_sum':float(right),
            'left_right_ratio':float(left / right) if right else None,
            'right_max':float(a[:,960:].max()), 'global_max':float(a.max()),
            'lower_y940_mean':float(a[940:].mean()), 'lower_y940_max':float(a[940:].max()),
            'button_y956_1030_mean':float(a[956:1031].mean()), 'button_y956_1030_max':float(a[956:1031].max())}


def issues(a):
    result = []
    m = metrics(a)
    if np.any(a[380:881,440:1481]): result.append('cloud_reserve_intrusion')
    if np.any(a[58:285,688:1233]): result.append('title_intrusion')
    if np.any(a[:700]): result.append('above_side_y700')
    if not 25000 <= m['alpha_sum'] <= 40000: result.append('ink_total')
    if m['right_max'] < .20: result.append('right_ridge_missing')
    if m['global_max'] > 89/255: result.append('global_alpha_cap')
    if m['lower_y940_mean'] > .06: result.append('lower_mean')
    if m['lower_y940_max'] > .12: result.append('lower_max')
    if m['left_right_ratio'] is None or not 1.8 <= m['left_right_ratio'] <= 2.6: result.append('asymmetry_weight')
    for name, xs in [('left',slice(0,440)),('right',slice(1481,1920))]:
        if not np.any(a[700:781,xs] >= 26): result.append(name+'_ridge_height')
    if not np.any(a[881:901,440:1481] >= 8): result.append('missing_bridge')
    return result


def main():
    OUT.mkdir(parents=True,exist_ok=True)
    QA.mkdir(parents=True,exist_ok=True)
    paper_path = ROOT/'candidate/mi_b_v2/plate_paper_1920x1080.png'
    assert sha(paper_path) == PAPER_SHA, 'Approved paper changed; do not regenerate'
    shutil.copyfile(paper_path, OUT/'plate_paper_1920x1080.png')
    paper = Image.open(paper_path).convert('RGB')
    raw = Image.open(SRC/'ink_white_matte_imagegen.png').convert('RGB')
    assert raw.size == (1672,941)
    # Every crop below is explicit. Both banks and the low central range come
    # from the same imagegen-authored landscape. No mountains are drawn in code.
    def density(box, size, gamma):
        band = raw.crop(box).resize(size,Image.Resampling.LANCZOS)
        optical = np.clip(252 - np.asarray(band,dtype=float) @ LUMA,0,None)
        return (optical / optical.max()) ** gamma

    left_crop = (0,540,540,915)
    right_crop = (1260,650,1672,915)
    center_crop = (0,705,1672,895)
    left = density(left_crop,(440,380),.42)
    right = density(right_crop,(439,380),.80)
    # Feather toward the reserved rectangle; do not leave cut vertical edges.
    left *= smoothstep((439-np.arange(440))/38)[None,:]
    right *= smoothstep(np.arange(439)/32)[None,:]
    side_top = smoothstep(np.arange(380)/12)
    left *= side_top[:,None]
    right *= side_top[:,None]
    banks = np.zeros((1080,1920),dtype=float)
    banks[700:,:440] = left * .349
    banks[700:,1481:] = right * .215
    central = np.zeros_like(banks)
    central_band = density(center_crop,(1920,180),.72)
    central_band *= smoothstep(np.arange(180)/23)[:,None]
    central[880:1060] = central_band * .23

    # Reuse the accepted imagegen-authored mist, moving its emergence to the
    # corrected y880 boundary. It stays a component of the single ink export.
    mist_raw = Image.open(ROOT/'source/mi_b_v2/mist_white_matte_imagegen.png').convert('RGB')
    mist_band = mist_raw.crop((0,290,1672,700)).resize((1920,72),Image.Resampling.LANCZOS)
    mist_density = np.clip(252 - np.asarray(mist_band,dtype=float) @ LUMA,0,None)
    mist_density = (mist_density / mist_density.max()) ** .55
    mist_edge = smoothstep(np.arange(72)/10) * smoothstep((71-np.arange(72))/15)
    mist = np.zeros_like(banks)
    mist[880:952] = mist_density * mist_edge[:,None] * (20/255)
    before_fog = 1-(1-banks)*(1-central)*(1-mist)
    # Only the lower flanks dissolve into paper. This cap is continuous at
    # y940; it cannot erase the tall banks or their shoulders above y910.
    yy = np.arange(1080)
    fog_cap = (89/255) - ((89-30)/255) * smoothstep((yy-910)/30)
    final = np.minimum(before_fog,fog_cap[:,None])
    final *= (1-.80*smoothstep((yy-945)/110))[:,None]
    final[380:881,440:1481] = 0
    alpha = np.rint(final*255).astype(np.uint8)
    preliminary = metrics(alpha)
    (QA/'preliminary_metrics.json').write_text(json.dumps(preliminary,indent=2)+'\n',encoding='utf-8')
    print(json.dumps(preliminary,indent=2))
    print('candidate issues:',issues(alpha))
    rgba = np.full((1080,1920,4),50,dtype=np.uint8)
    rgba[:,:,3] = alpha
    ink = Image.fromarray(rgba)
    composite = Image.alpha_composite(paper.convert('RGBA'),ink).convert('RGB')
    ink.save(OUT/'plate_distant_ink_1920x1080.png')
    composite.save(OUT/'plate_composite_preview_1920x1080.png')
    assert not issues(alpha), issues(alpha)
    assert sha(OUT/'plate_paper_1920x1080.png') == PAPER_SHA
    assert np.array_equal(np.asarray(composite)[380:881,440:1481],np.asarray(paper)[380:881,440:1481])
    assert np.array_equal(np.asarray(composite)[58:285,688:1233],np.asarray(paper)[58:285,688:1233])
    Image.fromarray(alpha).save(QA/'ink_alpha.png')
    Image.fromarray(np.rint(mist*255).astype(np.uint8)).save(QA/'bridge_mist_alpha.png')
    flat = Image.new('RGBA',SIZE,'#F5F0E5')
    Image.alpha_composite(flat,ink).convert('RGB').save(QA/'ink_on_flat_cream.png')
    guides = composite.copy()
    d = ImageDraw.Draw(guides)
    for rect,text in [((440,380,1480,880),'CLOUD RESERVE: alpha 0'),((688,58,1232,284),'TITLE: alpha 0'),
                      ((0,700,439,939),'LEFT BANK'),((1481,700,1919,939),'RIGHT BANK'),
                      ((0,940,1919,1079),'BUTTON PROTECTION: mean <= .06 / max <= .12')]:
        d.rectangle(rect,outline='#557784',width=2)
        d.text((rect[0]+6,rect[1]+6),text,fill='#557784')
    guides.save(QA/'safe_regions_1920x1080.png')
    old_comp = Image.open(ROOT/'candidate/mi_b_v2/plate_composite_preview_1920x1080.png')
    compare = Image.new('RGB',(1920,824),'#25282C')
    d = ImageDraw.Draw(compare)
    for i,(label,im) in enumerate([('V2 / 1:1 crop y700..1079',old_comp),('V3 / 1:1 crop y700..1079',composite)]):
        d.text((16,i*412+8),label,fill='white')
        compare.paste(im.crop((0,700,1920,1080)),(0,i*412+32))
    compare.save(QA/'v2_v3_landscape_1x.png')
    motif = Image.open(ROOT/'candidate/ink_cloud_motif_alpha_2048.png').convert('RGBA')
    motif = motif.crop((343,777,1686,1398)).resize((1000,462),Image.Resampling.LANCZOS)
    title = Image.open(ROOT.parents[2]/'godot/assets/ui/main_menu/main_menu_hwangyeokjeon_title_lockup_a.png').convert('RGBA')
    mockup = composite.convert('RGBA')
    mockup.alpha_composite(motif,(460,408))
    mockup.alpha_composite(title)
    mockup.convert('RGB').save(QA/'static_title_motif1000_QA_ONLY_1920x1080.png')
    sheet = Image.new('RGB',(1920,400),'#25282C')
    d = ImageDraw.Draw(sheet)
    for i,(label,im) in enumerate([('PAPER V2: BYTE IDENTICAL',paper),('INK V3 ON CREAM',Image.alpha_composite(flat,ink)),('COMPOSITE V3',composite)]):
        d.text((i*640+16,12),label,fill='white')
        sheet.paste(im.resize((640,360),Image.Resampling.LANCZOS),(i*640,40))
    sheet.save(QA/'three_layer_contact_sheet.png')
    v1 = np.asarray(Image.open(ROOT/'candidate/plate_distant_ink_1920x1080.png'))[:,:,3]
    v2 = np.asarray(Image.open(ROOT/'candidate/mi_b_v2/plate_distant_ink_1920x1080.png'))[:,:,3]
    negatives = {'v2_missing_ink':issues(v2)}
    assert 'ink_total' in negatives['v2_missing_ink'] and 'right_ridge_missing' in negatives['v2_missing_ink']
    expected_failures = {'reserve':'cloud_reserve_intrusion','bottom_max':'lower_max',
                         'bottom_mean':'lower_mean','right_erased':'right_ridge_missing',
                         'symmetry':'asymmetry_weight','over_mass':'ink_total',
                         'title':'title_intrusion','top':'above_side_y700'}
    for name, expected in expected_failures.items():
        bad = alpha.copy()
        if name == 'reserve': bad[880,440] = 1
        if name == 'bottom_max': bad[940,50] = 31
        if name == 'bottom_mean': bad[940:] = 20
        if name == 'right_erased': bad[:,960:] = 0
        if name == 'symmetry': bad[:,960:] = bad[:,:960][:,::-1]
        if name == 'over_mass': bad[700:940,:440] = 89; bad[700:940,1481:] = 89
        if name == 'title': bad[58,688] = 1
        if name == 'top': bad[699,100] = 1
        negatives[name] = issues(bad)
        assert expected in negatives[name],(name,negatives[name])
    report = {'status':'candidate pixel checks PASS; no runtime promotion','v1':metrics(v1),'v2':metrics(v2),'v3':metrics(alpha),
              'coordinate_interpretation':'reserved x440..1480 and y380..880 inclusive; side right starts1481; center starts881',
              'reserved_nonzero':int(np.count_nonzero(alpha[380:881,440:1481])),
              'title_nonzero':int(np.count_nonzero(alpha[58:285,688:1233])),
              'side_ridge_first_y_at_alpha_01':{k:int(np.where(alpha[:,s]>=26)[0].min()) for k,s in [('left',slice(0,440)),('right',slice(1481,1920))]},
              'right_side_y700_880_max':float(alpha[700:881,1481:].max()/255),
              'right_side_y700_880_pixels_alpha_ge_02':int(np.count_nonzero(alpha[700:881,1481:]>=51)),
              'bridge_rows_center':{str(y):{'mean':float(alpha[y,440:1481].mean()/255),'max':float(alpha[y,440:1481].max()/255)} for y in [880,881,885,890,895,900,910,930,939,940]},
              'paper_reused_byte_identical':True,'paper_sha256':PAPER_SHA,'ink_rgb':[50,50,50],
              'gold_candidate_pixels_RG20_GB30':int(np.count_nonzero((np.asarray(composite,dtype=int)[:,:,0]-np.asarray(composite,dtype=int)[:,:,1]>=20)&(np.asarray(composite,dtype=int)[:,:,1]-np.asarray(composite,dtype=int)[:,:,2]>=30))),
              'source_crops_exclusive':{'left':left_crop,'right':right_crop,'center':center_crop},
              'source_sha256':{'ink_white_matte_imagegen.png':sha(SRC/'ink_white_matte_imagegen.png'),'v2_mist':sha(ROOT/'source/mi_b_v2/mist_white_matte_imagegen.png')},
              'assets':{p.name:{'sha256':sha(p),'mode':Image.open(p).mode,'size':list(Image.open(p).size)} for p in OUT.glob('*.png')},
              'negative_counterproofs':negatives}
    (QA/'metrics.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf-8')
    print('MI-B v3 candidate export / pixel checks: PASS')
    print('MI-B v3 counterproofs: EXPECTED RED detected (9/9)')


if __name__ == '__main__':
    main()
