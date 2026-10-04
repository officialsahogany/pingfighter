"""GC originals, normalized art, review boards and runtime asset staging.
Uses pure preparation functions from the preserved GB candidate, never edits it.
"""
from pathlib import Path
import json,sys,shutil
import numpy as np
from PIL import Image
ROOT=Path(__file__).resolve().parent
REPO=ROOT.parents[2]
TASK=Path('D:/tmp/guardian_skill_emblems_20261004')
GB=Path('E:/codex_tmp/bosspong_guardian_skill_emblems_gb_20261004/docs/art_candidates/guardian_skill_emblems_gb_20261004')
sys.path.insert(0,str(GB))
import build_gb as art
art.ROOT=ROOT
from build_gb import sha,js,cp,box,normalize,compose,metrics,text,board,gray,put,R,N
BASE='e3e5d1754b1102430ca99f4f9f0e2d661643fe5c'
GB_COMMIT='e60e45e20ee03f81af54ec1f42db43493ca536d2'
NAMES={'milkring_milk_shot':'백유연포','onimaru_headbutt':'귀각충'}
ART_ROOT='assets/sprites/hud/guardian_skill_emblems/'
REVIEWS=[]
def save(im,name,kind):
    path=ROOT/'review'/name;im.convert('RGB').save(path)
    REVIEWS.append(dict(file='review/'+name,sha256=sha(path),size=list(im.size),kind=kind))
def ref(path):
    dest=ROOT/'reference'/Path(path).name;cp(GB/path,dest)
    return dest
def main():
    for d in ['final','originals','prompts','review','reference']:(ROOT/d).mkdir(parents=True,exist_ok=True)
    gm=json.loads((GB/'manifest.json').read_text('utf-8'))
    jobs=json.loads((TASK/'gc_generation_receipts.json').read_text('utf-8'))
    js(ROOT/'generation_sources.json',jobs)
    cp(TASK/'GATE_GC_R_BRIEF.md',ROOT/'GATE_GC_R_BRIEF.md')
    cp(GB/'manifest.json',ROOT/'reference/gb_manifest.json')
    plate=Image.open(ref(gm['plate']['file'])).convert('RGBA')
    boss=Image.open(ref(gm['references']['plate']['file'])).convert('RGBA')
    symbols={};entries={};olds={}
    for j in jobs:
        key=j['id'];suffix='_r2' if j.get('revision')==2 else ''
        raw=ROOT/'originals'/f'{key}_imagegen_original_v2{suffix}.png'
        cp(Path(j['source']),raw);cp(raw,TASK/'sources/gc'/raw.name)
        im=Image.open(raw);final=normalize(im)
        out=ROOT/'final'/f'guardian_skill_emblem_{key}_imagegen_v2.png';final.save(out)
        (ROOT/'prompts'/f'{key}.txt').write_text(j['prompt']+'\n',encoding='utf-8',newline='\n')
        symbols[key]=final;olds[key]=Image.open(ref(gm['assets'][key]['file'])).convert('RGBA')
        entries[key]=dict(id=key,name=NAMES[key],version='v2',file=out.relative_to(ROOT).as_posix(),sha256=sha(out),
            alpha_bbox=box(final),user_accepted=False,metrics=metrics(final,plate),
            original=dict(file=raw.relative_to(ROOT).as_posix(),sha256=sha(raw),source=j['source'],size=list(im.size),mode=im.mode))
        if 'previous' in j:
            previous=ROOT/'originals'/f'{key}_imagegen_original_v2.png'
            cp(Path(j['previous']['source']),previous)
            entries[key]['previous_original']=dict(file=previous.relative_to(ROOT).as_posix(),sha256=sha(previous),reason='centered star read as decorative topper')
    floor_info={}
    floors={}
    for s in [1,3,7]:
        old=gm['floor_references'][str(s)];p=ref(old['bottom_crop_file'])
        floor_info[str(s)]=dict(old,local_bottom_crop=p.relative_to(ROOT).as_posix(),gc_provenance='GB/GA snapshot preserved; not a current game capture')
        for f in [1,2]:floors[s,f]=Image.open(p).convert('RGBA').resize((round(470*1.44*f),round(180*1.44*f)),R)
    for f,label,size in [(1,'1080p',(35,46)),(2,'4k',(70,92))]:
        im=board((850,640),f'GC · {label} 원 배율 · v2 두 장',f'판 {size[0]}×{size[1]}px · 창 96% · 1·3·7층 플레이어 쪽 바닥 에셋 정적 합성')
        for row,s in enumerate([1,3,7]):
            y=107+row*170;text(im,(20,y+63),f'{s}층',20,True)
            for col,key in enumerate(NAMES):
                x=88+col*370;fl=floors[s,f]
                patch=fl.crop(((fl.width-350)//2,(fl.height-157)//2,(fl.width+350)//2,(fl.height+157)//2))
                text(patch,(15,8),NAMES[key],19,True);put(patch,((350-size[0])//2,47),plate,symbols[key],size)
                im.alpha_composite(patch,(x,y))
        save(im,f'01_native_{label}.png','native_floor_composite')
    im=board((1120,590),'GC · 22px 흑백 오해 판독','원화 256px / 판 35×46px / 흑백 최근접 4배 · 판독 문구는 SELF_REVIEW.md')
    for i,key in enumerate(NAMES):
        x=30+i*550;text(im,(x,108),NAMES[key]+' v2',23,True)
        im.alpha_composite(symbols[key],(x,160));put(im,(x+290,175),plate,symbols[key],(35,46))
        put(im,(x+355,175),plate,symbols[key],(35,46),True,4)
    save(im,'02_gray_misreading.png','grayscale_misreading_review')
    im=board((1120,500),'GC · 동일 문양 보스 판 / 남색 판','각 쌍 왼쪽 먹·주홍 / 오른쪽 남색·금 · 144×192 보조와 35×46·70×92 원 배율')
    for i,key in enumerate(NAMES):
        x=25+i*550;text(im,(x,104),NAMES[key],22,True)
        for j,p in enumerate([boss,plate]):
            put(im,(x+j*200,148),p,symbols[key],(144,192))
            put(im,(x+j*200,365),p,symbols[key],(35,46));put(im,(x+j*200+65,365),p,symbols[key],(70,92))
    save(im,'03_plate_comparison.png','boss_guardian_plate_comparison')
    im=board((1200,560),'GC · 수락 보스 기준 4장과 한 줄','보스 43×58·86×115 / 수호령 35×46·70×92 · 아래 문양 보조 확대')
    keys=art.ANCHORS+list(NAMES)
    for i,key in enumerate(keys):
        x=22+i*195;anchor=key in art.ANCHORS
        s=Image.open(ref(gm['references'][key]['file'])).convert('RGBA') if anchor else symbols[key]
        p=boss if anchor else plate
        text(im,(x,100),art.ANAMES[art.ANCHORS.index(key)] if anchor else NAMES[key],18,True)
        put(im,(x+52,149),p,s,(43,58) if anchor else (35,46));put(im,(x+34,240),p,s,(86,115) if anchor else (70,92))
        im.alpha_composite(s.resize((145,145),R),(x+12,390))
    save(im,'04_anchor_line.png','four_accepted_anchors')
    im=board((1220,260),'GC · 규격과 명도 수치','저대비 <0.12 비율은 참고값 · 원 배율 의미 판독이 우선')
    rows=['id\tfill\talpha_bbox\tcenter_offset\tmean_luma_difference\tlow_contrast_fraction\t1080p_low_contrast\t4k_low_contrast']
    for i,(key,e) in enumerate(entries.items()):
        m=e['metrics']
        rows.append('\t'.join(map(str,[key,m['fill_long_axis'],m['alpha_bbox'],m['center_offset'],m['mean_luma_difference'],m['low_contrast_fraction'],m['1080p']['low_contrast_fraction'],m['4k']['low_contrast_fraction']])))
        text(im,(24,115+i*52),f"{e['name']}  채움 {m['fill_long_axis']:.3f}  중심 {m['center_offset']}  명도차 {m['mean_luma_difference']:+.3f}  저대비 {m['low_contrast_fraction']:.3f}  1080p {m['1080p']['low_contrast_fraction']:.3f}  4K {m['4k']['low_contrast_fraction']:.3f}",18)
    (ROOT/'metrics.tsv').write_text('\n'.join(rows)+'\n',encoding='utf-8',newline='\n')
    save(im,'05_metrics.png','quantitative_advisory')
    p=cp(GB/'review/06_plate_coordinates.png',ROOT/'review/06_plate_coordinates.png')
    REVIEWS.append(dict(file='review/06_plate_coordinates.png',sha256=sha(p),kind='accepted_plate_coordinates',size=list(Image.open(p).size)))
    milk=Image.open(ref(gm['assets']['milkring_milk_production']['file'])).convert('RGBA')
    im=board((920,500),'GC · 보얀소 두 스킬','백유영약 수락본 / 백유연포 v2 · 35×46·70×92 원 배율과 흑백 최근접 4배')
    for i,(name,s) in enumerate([('백유영약 · 수락',milk),('백유연포 v2 · 후보',symbols['milkring_milk_shot'])]):
        x=30+i*450;text(im,(x,112),name,22,True);put(im,(x,173),plate,s,(35,46));put(im,(x+70,168),plate,s,(70,92));put(im,(x+220,167),plate,s,(35,46),True,4)
    save(im,'07_milkring_pair.png','same_guardian_pair')
    im=board((1240,800),'GC · v1 / v2 비교','각 행 왼쪽 v1(보존) / 오른쪽 v2(후보) · 원화 보조, 35×46, 70×92, 흑백 최근접 4배')
    for row,key in enumerate(NAMES):
        y=115+row*330;text(im,(22,y),NAMES[key],22,True)
        for col,(s,label) in enumerate([(olds[key],'v1'),(symbols[key],'v2')]):
            x=30+col*610;text(im,(x,y+38),label,20,True)
            im.alpha_composite(s.resize((160,160),R),(x,y+78))
            put(im,(x+177,y+90),plate,s,(35,46));put(im,(x+235,y+80),plate,s,(70,92))
            put(im,(x+357,y+75),plate,s,(35,46),True,4)
    save(im,'08_v1_v2.png','revision_native_and_grayscale')
    moon=Image.open(ref(gm['assets']['lunabi_headbutt']['file'])).convert('RGBA')
    pairs=[]
    for bk in ['cotton_throw','cotton_bomb']:
        pairs.append(('백유연포 / '+bk,symbols['milkring_milk_shot'],boss,Image.open(ref(gm['references'][bk]['file'])).convert('RGBA')))
    pairs.append(('귀각충 / 월각돌진',symbols['onimaru_headbutt'],plate,moon))
    im=board((1330,600),'GC · 충돌 짝','각 쌍 같은 35×46 및 70×92 크기 · 아래 흑백 최근접 4배')
    for i,(label,s,p,other) in enumerate(pairs):
        x=20+i*440;text(im,(x,108),label,18,True)
        for j,(pp,ss) in enumerate([(plate,s),(p,other)]):
            put(im,(x+15+j*206,165),pp,ss,(35,46));put(im,(x+75+j*206,150),pp,ss,(70,92))
            put(im,(x+20+j*206,310),pp,ss,(35,46),True,4)
    save(im,'09_collision_pairs.png','named_boss_and_guardian_collisions')
    js(ROOT/'manifest.json',dict(schema_version=1,gate='GC',status='review_pending',user_accepted=False,
        base_commit=BASE,branch='codex/guardian-skill-emblems-runtime-20261005',gb_commit=GB_COMMIT,
        alpha_bbox_format='[x,y,width,height], alpha>0',assets=entries,plate=dict(gm['plate'],gc_file='reference/'+Path(gm['plate']['file']).name),
        floor_references=floor_info,review_boards=REVIEWS,scope='offline candidate; R runtime tracks GC acceptance separately'))
    # R assets: 25 IDs minus two reused boss sources = 23 new symbol PNGs + one plate.
    runtime=REPO/'godot'/ART_ROOT;runtime.mkdir(parents=True,exist_ok=True)
    rassets={}
    for key,e in gm['assets'].items():
        fresh=key in entries
        chosen=entries[key] if fresh else e;origin=ROOT if fresh else GB
        if 'runtime_reference' in e:
            path=e['runtime_reference'];reuse=True
        else:
            dest=runtime/Path(chosen['file']).name
            if fresh and dest.exists() and sha(dest)!=chosen['sha256']:
                prior=json.loads((runtime/'guardian_skill_emblem_manifest.json').read_text('utf-8'))['assets'][key]
                assert not prior['user_accepted'] and sha(dest)==prior['sha256']
                shutil.copyfile(origin/chosen['file'],dest)
            else:cp(origin/chosen['file'],dest)
            path='res://'+ART_ROOT+dest.name;reuse=False
        assert sha(origin/chosen['file'])==chosen['sha256']
        rassets[key]=dict(id=key,name=e['name'],res_path=path,sha256=chosen['sha256'],alpha_bbox=chosen['alpha_bbox'],
            user_accepted=not fresh,reuses_boss_asset=reuse,source_commit=GB_COMMIT if not fresh else 'this_GC_candidate',
            candidate_file=('docs/art_candidates/guardian_skill_emblems_gc_20261005/' if fresh else 'docs/art_candidates/guardian_skill_emblems_gb_20261004/')+chosen['file'])
    dest=cp(GB/gm['plate']['file'],runtime/Path(gm['plate']['file']).name)
    rplate=dict(id='plate',res_path='res://'+ART_ROOT+dest.name,sha256=sha(dest),alpha_bbox=gm['plate']['alpha_bbox'],
        inner_rect=[34,72,124,130],ring_anchor=[95,228],user_accepted=True,source_commit=GB_COMMIT)
    js(runtime/'guardian_skill_emblem_manifest.json',dict(schema_version=1,plate=rplate,assets=rassets,
        symbol_count=25,new_symbol_files=23,new_png_files_with_plate=24,reused_boss_paths=2,
        pending_user_acceptance=list(NAMES),status='isolated_runtime_candidate_review_pending'))
    print(f'GC_BUILD_COMPLETE symbols=2 boards={len(REVIEWS)} R_IDS=25 R_NEW_PNGS=24 REUSED=2')
if __name__=='__main__':main()
