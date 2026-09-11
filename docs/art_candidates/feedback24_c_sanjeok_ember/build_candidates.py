"""Offline preparation explicitly requested by the FB24-C art handoff.

No generation or runtime wiring: preserve imagegen originals, key magenta,
fit portrait canvases, derive shadow, and assemble review-only contact sheets.
"""
from pathlib import Path
import hashlib
import importlib.util
import json
import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent
REPO = ROOT.parents[2]
spec = importlib.util.spec_from_file_location('chroma', REPO / '.claude/skills/sprite-generation/chroma_key.py')
chroma = importlib.util.module_from_spec(spec)
spec.loader.exec_module(chroma)
OUT = ROOT / 'candidates'
OUT.mkdir(exist_ok=True)
PRE = ROOT / 'previews'
PRE.mkdir(exist_ok=True)
SRC = ROOT / 'sources'

closed = Image.open(SRC / 'closed_sleeve_native_alpha.png').convert('RGBA')
# Tool returned native RGBA despite requesting chroma. Preserve original alpha.
# This magenta rendition is explicitly derived, not an original generator return.
magenta = Image.new('RGBA', closed.size, '#ff00ff')
magenta.alpha_composite(closed)
magenta.convert('RGB').save(SRC / 'closed_sleeve_derived_magenta.png')
chroma.chroma_key(SRC / 'sleeve_raised_source_magenta.png', OUT / 'sleeve_raised_clean_alpha.png', 'magenta', 2000)
# Tiny disconnected chroma islands inside hair/fur are not border-connected.
# The source contract forbids magenta in the character; remove only those pixels.
raised_pixels = np.array(Image.open(OUT / 'sleeve_raised_clean_alpha.png')).astype(np.int16)
island_mask = (raised_pixels[:,:,0]-raised_pixels[:,:,1]>25) & (raised_pixels[:,:,2]-raised_pixels[:,:,1]>25) & (raised_pixels[:,:,3]>0)
island_count = int(island_mask.sum())
raised_pixels[island_mask,3] = 0
Image.fromarray(raised_pixels.astype(np.uint8)).save(OUT / 'sleeve_raised_clean_alpha.png')
chroma.chroma_key(SRC / 'ember_medallion_source_magenta.png', OUT / 'ember_capacity_v1.png', 'magenta', 2000)

def fit_portrait(im):
    canvas = Image.new('RGBA', (880, 1416))
    im = im.copy()
    im.thumbnail((836, 1344), Image.Resampling.LANCZOS)
    canvas.alpha_composite(im, ((880-im.width)//2, (1416-im.height)//2))
    return canvas

closed = fit_portrait(closed)
closed.save(OUT / 'sanjeok_closed_sleeve_v1.png')
raised = fit_portrait(Image.open(OUT / 'sleeve_raised_clean_alpha.png').convert('RGBA'))
# Lanczos ringing can reintroduce a few saturated boundary pixels after keying.
rp = np.array(raised).astype(np.int16)
spill = (rp[:,:,0]-rp[:,:,1]>25) & (rp[:,:,2]-rp[:,:,1]>25) & (rp[:,:,3]>0)
excess = np.minimum(rp[:,:,0],rp[:,:,2])-rp[:,:,1]
rp[:,:,0] = np.where(spill,rp[:,:,0]-excess,rp[:,:,0])
rp[:,:,2] = np.where(spill,rp[:,:,2]-excess,rp[:,:,2])
raised = Image.fromarray(rp.astype(np.uint8))
raised.save(OUT / 'sanjeok_sleeve_raised_v1.png')
shadow = Image.new('RGBA', closed.size, (20,20,20,0))
shadow.putalpha(closed.getchannel('A'))
shadow.save(OUT / 'sanjeok_shadow_v1.png')
Image.open(SRC / 'forest_v2.png').save(OUT / 'sanjeok_forest_v1.png')

font_path = Path('C:/Windows/Fonts/malgun.ttf')
font = ImageFont.truetype(str(font_path), 23)
small = ImageFont.truetype(str(font_path), 17)
def text(draw, xy, s, fill='#ead6ab', f=font):
    draw.text(xy, s, font=f, fill=fill)

sheet = Image.new('RGB', (1040, 950), '#242424')
d = ImageDraw.Draw(sheet)
text(d,(25,12),'C1 산적 3포즈 · 승인 대기 · 220×354 픽셀 미리보기')
for row, bg in enumerate(('#0b1a14','#e8ddc4')):
    for col, (name, im) in enumerate((('shadow',shadow),('closed_sleeve',closed),('sleeve_raised',raised))):
        x,y = 55+col*330,65+row*440
        d.rectangle((x-15,y-8,x+275,y+414), fill=bg)
        tile = im.resize((220,354),Image.Resampling.LANCZOS)
        sheet.paste(tile,(x+15,y+35),tile)
        text(d,(x,y),name, '#dbc799' if row==0 else '#29251e',small)
sheet.save(PRE / 'c1_portraits_dark_light.png')

icon = Image.open(OUT / 'ember_capacity_v1.png').convert('RGBA')
sheet = Image.new('RGB',(1040,590),'#242424')
d=ImageDraw.Draw(sheet)
text(d,(25,12),'C2 강자의 여유 · 불씨 용량 +1 · 승인 대기')
for idx,bg in enumerate(('#0b1a14','#e8ddc4')):
    x=20+idx*510
    d.rectangle((x,60,x+490,570),fill=bg)
    tile=icon.resize((340,340),Image.Resampling.LANCZOS)
    sheet.paste(tile,(x+75,75),tile)
    for j,size in enumerate((24,36,42,64,96)):
        tile=icon.resize((size,size),Image.Resampling.LANCZOS)
        sheet.paste(tile,(x+20+j*93,440),tile)
        text(d,(x+20+j*93,542),str(size)+'px','#dbc799' if idx==0 else '#29251e',small)
sheet.save(PRE/'c2_icon_dark_light_sizes.png')

overview=Image.new('RGB',(1500,950),'#202322')
d=ImageDraw.Draw(overview)
text(d,(25,15),'배치 C · C1~C2 후보 아트 · 정본 미승격 / 런타임 미배선')
bg=Image.open(OUT/'sanjeok_forest_v1.png').resize((650,650))
overview.paste(bg,(25,75))
text(d,(25,745),'C1 배경 · 밤 숲길 / 달 / 안개 / 좌측 여백')
for i,(name,im) in enumerate((('shadow',shadow),('closed_sleeve',closed),('sleeve_raised',raised))):
    tile=im.resize((220,354),Image.Resampling.LANCZOS)
    overview.paste(tile,(735+i*245,110),tile)
    text(d,(735+i*245,480),name,f=small)
tile=icon.resize((310,310),Image.Resampling.LANCZOS)
overview.paste(tile,(900,565),tile)
text(d,(860,900),'C2 강자의 여유 · 불씨 +1')
overview.save(PRE/'candidate_overview.png')

facts=[]
for path in sorted(OUT.glob('*.png')):
    im=Image.open(path).convert('RGBA')
    a=np.array(im)
    alpha=a[:,:,3]
    magenta_count=int(((a[:,:,0].astype(int)-a[:,:,1]>25)&(a[:,:,2].astype(int)-a[:,:,1]>25)&(alpha>16)).sum())
    facts.append(dict(path=str(path.relative_to(ROOT)).replace('\\','/'),size=list(im.size),sha256=hashlib.sha256(path.read_bytes()).hexdigest(),transparent_pixels=int((alpha==0).sum()),corners_alpha=[int(alpha[0,0]),int(alpha[0,-1]),int(alpha[-1,0]),int(alpha[-1,-1])],magenta_pixels=magenta_count))
assert all(x['corners_alpha']==[0]*4 for x in facts if 'forest' not in x['path'])
assert all(x['magenta_pixels']==0 for x in facts)
assert np.array_equal(np.array(shadow)[:,:,3],np.array(closed)[:,:,3])
assert Image.open(OUT/'sanjeok_forest_v1.png').size==(1254,1254)
assert 1254**2<=1600000
receipt=dict(status='CANDIDATE_ONLY_REVIEW_PENDING',checks='PASS',shadow_rgb=20,shadow_target_brightness=0.08,shadow_alpha_equal=True,files=facts,raised_chroma_islands_removed=island_count,native_alpha_preserved=True,closed_magenta='Derived composite; generator returned native alpha. Not an original chroma return.',runtime_wiring=False,runtime_checks='UNRUN_APPROVAL_GATE')
(ROOT/'asset_qa.json').write_text(json.dumps(receipt,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
print('FB24_C_ASSET_QA: PASS files='+str(len(facts))+' fringe=0 shadow_alpha_equal=true')
