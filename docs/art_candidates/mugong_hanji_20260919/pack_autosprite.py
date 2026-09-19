"""Stabilize approved paint plates using ONLY measured AutoSprite motion.

No procedural time function, painted frame, interpolated frame or per-frame
transform. Fixed semantic masks retain source-video RGB changes inside ink;
the approved paper, seal, rigid objects and original alpha remain stationary.
"""
import json, hashlib
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent
sha = lambda p: hashlib.sha256(Path(p).read_bytes()).hexdigest()
Y, X = np.mgrid[:512, :512]
RADIUS = np.sqrt((X-255.5)**2+(Y-255.5)**2)

def motion_mask(key, plate):
    r,g,b = [plate[:,:,i].astype(float) for i in range(3)]
    blue = (b>r*1.08)&(b>g*0.96)&(r<185)
    jade = (g>r*1.08)&(g>b*0.98)&(g<195)
    if key == 'core_stabilize':
        selected = blue & ((X<179)|(X>335)) & (Y>118)&(Y<352)
    elif key == 'limit_break':
        selected = (r>g*1.18)&(g>b*1.10)&(X>198)&(X<332)&(Y>64)&(Y<438)
    elif key == 'dual_catalyst':
        selected = ((jade & (X<273))|((r>g*1.20)&(X>263))) & (Y>137)&(Y<364)&(X>159)&(X<370)
    elif key == 'linked_arsenal':
        selected = blue & (Y>312)&(Y<401)&(X>145)&(X<376)
    elif key == 'returning_light_step':
        selected = jade & (X<260)&(Y>85)&(Y<367)&(r>76)
    elif key == 'spellbreaker_guard':
        selected = blue & (Y<294)&(X<328)
    elif key == 'spectral_twin_throw':
        selected = (r>g*1.04)&(b>g*1.11)&(b>r*1.04)&(r>72)&(X>131)&(Y>195)&(Y<370)
    elif key == 'instant_gauge_full':
        selected = blue & (Y<314)&(X>129)&(X<352)
    elif key == 'instant_monkey_blessing':
        # Jade pigment inside the bundle; face, limbs, tie and silhouette frozen.
        selected = jade & (X>100)&(X<193)&(Y>284)&(Y<347)
    else:
        raise ValueError(key)
    mask = Image.fromarray(np.uint8(selected)*255).filter(ImageFilter.GaussianBlur(2.0))
    m = np.array(mask).astype(float)/255
    m[(RADIUS>228)|((X>362)&(Y>357))] = 0
    m[m<0.02] = 0
    assert np.count_nonzero(m)>200, key
    return m

def rgba_resize(a, size):
    im=Image.fromarray(a).convert('RGBa').resize((size,size),Image.Resampling.LANCZOS).convert('RGBA')
    a=np.array(im); a[a[:,:,3]<=2]=0
    # Lanczos can ring 3-4/255 alpha into the otherwise empty cell border.
    assert max(a[0,:,3].max(),a[-1,:,3].max(),a[:,0,3].max(),a[:,-1,3].max())<=5
    a[0]=0; a[-1]=0; a[:,0]=0; a[:,-1]=0
    return Image.fromarray(a)

def main():
    data=json.loads((ROOT/'prepared_manifest.json').read_text(encoding='utf-8'))
    out=ROOT/'final'; out.mkdir(exist_ok=True)
    records=[]
    for entry in data['entries']:
        key=entry['id']; size=entry['runtime_static_size']
        dst=out/(key+'_static.png')
        rec={k:v for k,v in entry.items() if k not in ('variants','clean_master')}
        if not entry['frames']:
            dst.write_bytes(Path(entry['variants'][str(size)]['path']).read_bytes())
        else:
            rawroot=ROOT/'autosprite'/(key+'_v2' if key in ('dual_catalyst','spectral_twin_throw') else key)
            if not (rawroot/'atlas.json').exists():
                print('WAITING_SOURCE',key); continue
            atlas=json.loads((rawroot/'atlas.json').read_text())
            specs=atlas['frames']; assert len(specs)==8
            raw=Image.open(rawroot/'raw_sheet.png').convert('RGBA')
            rawframes=[]
            for i in range(8):
                f=specs[str(i)]; assert (f['w'],f['h'])==(512,512)
                rawframes.append(np.array(raw.crop((f['x'],f['y'],f['x']+512,f['y']+512))))
            plate=np.array(Image.open(entry['variants']['512']['path']).convert('RGBA'))
            mask=motion_mask(key,plate)
            Image.fromarray(np.uint8(mask*255)).save(out/(key+'_motion_mask.png'))
            frames=[]; changes=[]
            for i,source in enumerate(rawframes):
                # Remove source's constant codec/colour offset and retain only
                # real frame-to-frame change. Same pixel coordinates in all 8.
                delta=source[:,:,:3].astype(float)-rawframes[0][:,:,:3].astype(float)
                q=plate.copy()
                q[:,:,:3]=np.uint8(np.clip(np.rint(plate[:,:,:3]+delta*mask[:,:,None]),0,255))
                q[q[:,:,3]==0]=0
                assert np.array_equal(q[mask==0],plate[mask==0])
                assert np.array_equal(q[:,:,3],plate[:,:,3])
                im=rgba_resize(q,size); frames.append(im)
                changes.append(float(np.abs(q[:,:,:3].astype(float)-plate[:,:,:3])[mask>0].mean()))
            # The 128px fallback is precisely the final frame0, not another resize route.
            frames[0].save(dst)
            sheet=Image.new('RGBA',(size*8,size))
            for i,im in enumerate(frames): sheet.paste(im,(i*size,0))
            sheet_path=out/(key+'_sheet.png'); sheet.save(sheet_path)
            assert np.array_equal(np.array(frames[0]),np.array(sheet.crop((0,0,size,size))))
            assert max(changes)>0.10, (key,changes)
            rec.update(sheet=str(sheet_path.relative_to(ROOT)),sheet_sha256=sha(sheet_path),
                raw_source_directory=str(rawroot.relative_to(ROOT)),raw_sheet_sha256=sha(rawroot/'raw_sheet.png'),atlas_sha256=sha(rawroot/'atlas.json'),
                video_sha256=sha(rawroot/'source.mp4'),grid=[8,1,8],source_frame_order=list(range(8)),
                fixed_transform='identity 512x512, then one common Lanczos resize',
                motion_mask=str((out/(key+'_motion_mask.png')).relative_to(ROOT)),
                masked_rgb_motion_mae=changes,paper_seal_rim_rgba_changes=0,alpha_frame_changes=0,
                fallback_equals_frame0=True)
            strip=Image.new('RGB',(8*144,202),(24,38,43)); draw=ImageDraw.Draw(strip)
            for i,im in enumerate(frames):
                for s,y in [(96,4),(48,104),(32,158)]:
                    tile=im.resize((s,s),Image.Resampling.LANCZOS); strip.paste(tile,(i*144+8,y),tile)
                draw.text((i*144+111,9),str(i),fill='white')
            strip.save(out/(key+'_all_frames_96_48_32.png'))
        rec.update(static=str(dst.relative_to(ROOT)),static_sha256=sha(dst))
        image=np.array(Image.open(dst)); a=image[:,:,3]
        assert not np.any(a[0]) and not np.any(a[-1]) and not np.any(a[:,0]) and not np.any(a[:,-1]),key
        assert a[size//2,size//2]>=243,key
        records.append(rec)
    report={'state':'prepared_for_isolated_runtime' if len(records)==19 else 'awaiting_source',
        'method':'Approved fixed plate + fixed-mask AutoSprite RGB temporal residual; alpha fixed; no invented frames',
        'entries':records}
    (ROOT/'final_manifest.json').write_text(json.dumps(report,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
    print('HANJI_PACK: entries',len(records),'sheets',sum(bool(e.get('sheet')) for e in records),'fixed_plate_and_alpha=ok')

if __name__=='__main__': main()
