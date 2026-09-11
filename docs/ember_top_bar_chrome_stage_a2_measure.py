"""Reproducible offline A-2 keying, anchor tables and previews. No runtime writes."""
from pathlib import Path
import importlib.util
import tempfile
import json
import hashlib
import numpy as np
from PIL import Image, ImageDraw

ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'images/ui/hud'
PREFIX='top_bar_chrome_imagegen_'
spec=importlib.util.spec_from_file_location('keyer',ROOT/'.claude/skills/sprite-generation/chroma_key.py')
keyer=importlib.util.module_from_spec(spec);spec.loader.exec_module(keyer)
# Rects are source-space x,y,w,h, half-open. Semantic boundaries manually inspected.
DATA={
 'c04':dict(cuts=[42,453,819,1321,1686,2098],
  board=[819,248,502,174], plaques=[[42,248,411,174],[1686,248,412,174]],
  rails=[[453,256,366,157],[1321,256,365,157]],
  windows=[[868,292,171,91],[1094,292,181,91]], board_divider_x=1068,
  plaque_well=[91,275,300,127],plaque_divider_x=247,
  rail_wells=[[521,296,252,78],[1370,296,251,78]],
  knot=[986,209,165,52],corners=[[42,248,64,174],[2035,248,63,174]],
  repeat_rects=[[513,259,89,151],[1387,259,89,151]],repeat_width=[89,89],
  enclosed_key=[[1055,214,30,24]],repeat_note='Border motif pitch approx89px; no seamless tile proof.'),
 'c05':dict(cuts=[103,618,847,1323,1553,2068],
  board=[847,267,476,142],plaques=[[103,267,515,142],[1553,267,515,142]],
  rails=[[618,267,229,142],[1323,267,230,142]],
  windows=[[910,293,153,96],[1112,293,153,96]],board_divider_x=1086,
  plaque_well=[136,284,450,111],plaque_divider_x=354,
  rail_wells=[[685,287,93,101],[1395,287,86,101]],
  knot=[1057,252,57,20],corners=[[103,267,36,142],[2032,267,36,142]],
  repeat_rects=[[702,271,1,134],[1410,271,1,134]],repeat_width=[1,1],
  enclosed_key=[],repeat_note='No periodic motif in smooth span. 1px column is a proposed stretch seed, not a measured repeat period; RGB seamless tile is unverified.'),
}

def rect(b):return [b[0],b[1],b[2]-b[0],b[3]-b[1]]
def xyshift(r,o):return [r[0]-o[0],r[1]-o[1],r[2],r[3]]
def status(v,lo=None,hi=None):return 'PASS' if (lo is None or v>=lo) and (hi is None or v<=hi) else 'FAIL'
def drawbox(draw,r,label,color):
 x,y,w,h=r;draw.rectangle([x,y,x+w-1,y+h-1],outline=color,width=2)
 draw.text((x+2,y+2),label,fill=color,stroke_width=1,stroke_fill='black')

records={}
for name,d in DATA.items():
 src=OUT/(PREFIX+name+'_source.png')
 original=Image.open(src).convert('RGBA')
 with tempfile.TemporaryDirectory(prefix='ember_a2_') as t:
  f=Path(t)/'full.png';keyer.chroma_key(src,f,'green',4096)
  full=Image.open(f).convert('RGBA')
  a=np.array(full).astype(np.int16)
 for x,y,w,h in d['enclosed_key']:
  q=a[y:y+h,x:x+w];dom=q[:,:,1]-np.maximum(q[:,:,0],q[:,:,2]);mask=dom>38
  for ring in (1,2):mask|=keyer._dilate(mask,ring)&(dom>10)
  q[:,:,3][mask]=0;edge=keyer._dilate(mask,3)&~mask
  q[:,:,1][edge]=np.minimum(q[:,:,1][edge],np.maximum(q[:,:,0],q[:,:,2])[edge])
 full=Image.fromarray(a.astype(np.uint8));bbox=full.getchannel('A').getbbox()
 crop=[max(0,bbox[0]-10),max(0,bbox[1]-10),min(full.width,bbox[2]+10),min(full.height,bbox[3]+10)]
 alpha=full.crop(crop);alpha.save(OUT/(PREFIX+name+'_alpha.png'),optimize=True)
 ar=np.asarray(alpha);corners=[int(ar[y,x,3]) for x,y in [(0,0),(-1,0),(0,-1),(-1,-1)]]
 assert corners==[0]*4
 assert np.array_equal(np.asarray(full)[crop[1]:crop[3],crop[0]:crop[2]],ar)
 rects={k:d[k] for k in ['board','plaque_well','knot']}
 for key in ['plaques','rails','windows','rail_wells','corners','repeat_rects']:
  for i,r in enumerate(d[key]):rects[f'{key}_{i+1}']=r
 for i,key in enumerate(['L-plaque','L-rail','BOARD','R-rail','R-plaque']):
  rects[key]=[d['cuts'][i],bbox[1],d['cuts'][i+1]-d['cuts'][i],bbox[3]-bbox[1]]
 assert d['cuts'][0]==bbox[0] and d['cuts'][-1]==bbox[2]
 bh=d['board'][3]; bw=d['board'][2];rise=d['board'][1]-bbox[1]
 ratios=dict(board_wh=bw/bh,rail_body_h_over_board_h=[r[3]/bh for r in d['rails']],
  upper_protrusion_over_board_h=rise/bh,plaque_w_over_board_w=[r[2]/bw for r in d['plaques']],
  groove_h_over_rail_h=[r[3]/d['rails'][i][3] for i,r in enumerate(d['rail_wells'])],
  groove_h_over_body_envelope_h=[r[3]/bh for r in d['rail_wells']],
  at1080_total_h=(bbox[3]-bbox[1])*52/bh,at1080_board_w=bw*52/bh)
 gates=dict(board_wh=status(ratios['board_wh'],3.5,3.7),
  constant_body=status(min(ratios['rail_body_h_over_board_h']),1,1.1),
  upper_protrusion=status(ratios['upper_protrusion_over_board_h'],hi=.15),
  plaque_width=status(min(ratios['plaque_w_over_board_w']),1,1.2),
  groove_height=status(min(ratios['groove_h_over_rail_h']),.5),
  total1080=status(ratios['at1080_total_h'],hi=64),
  source_margin=status(min(bbox[0],bbox[1],full.width-bbox[2],full.height-bbox[3]),60))
 records[name]=dict(ratios=ratios,gates=gates,source_size=list(full.size),alpha_size=list(alpha.size),
  source_keyed_bbox=rect(bbox),alpha_bbox=rect(alpha.getchannel('A').getbbox()),crop_offset=crop[:2],
  source_margins_ltrb=[bbox[0],bbox[1],full.width-bbox[2],full.height-bbox[3]],
  source_corner_rgb=list(original.getpixel((0,0)))[:3],
  source_rects=rects,alpha_rects={k:xyshift(r,crop) for k,r in rects.items()},
  board_divider_x_source=d['board_divider_x'],plaque_divider_x_source=d['plaque_divider_x'],
  board_divider_x_alpha=d['board_divider_x']-crop[0],plaque_divider_x_alpha=d['plaque_divider_x']-crop[0],
  upper_protrusion_px=rise,below_body_px=max(0,bbox[3]-(d['board'][1]+bh)),
  repeat_width_px=d['repeat_width'],repeat_note=d['repeat_note'],enclosed_key_rects=d['enclosed_key'],
  corner_alpha=corners,source_sha256=hashlib.sha256(src.read_bytes()).hexdigest(),
  alpha_sha256=hashlib.sha256((OUT/(PREFIX+name+'_alpha.png')).read_bytes()).hexdigest())
 canvas=Image.new('RGBA',alpha.size,(35,35,35,255));canvas.alpha_composite(alpha);draw=ImageDraw.Draw(canvas)
 for key in ['L-plaque','L-rail','BOARD','R-rail','R-plaque']:drawbox(draw,xyshift(rects[key],crop),key,'cyan')
 for key in ['board','windows_1','windows_2','plaque_well','rail_wells_1','rail_wells_2','knot']:drawbox(draw,xyshift(rects[key],crop),key,'yellow')
 canvas.convert('RGB').save(OUT/(PREFIX+name+'_anchors.png'))
 # Silhouette scaled so nontransparent bbox (not padding) is exactly64 high.
 silhouette=alpha.crop(alpha.getchannel('A').getbbox())
 silhouette=silhouette.resize((round(silhouette.width*64/silhouette.height),64),Image.Resampling.LANCZOS)
 silhouette.save(OUT/(PREFIX+name+'_silhouette64.png'))

for label,color in [('black',(0,0,0)),('light',(239,233,220))]:
 sheet=Image.new('RGB',(2200,860),color);draw=ImageDraw.Draw(sheet)
 for i,name in enumerate(DATA):
  y=24+i*410;ink='white' if label=='black' else 'black'
  draw.text((24,y),name+' / native pixels',fill=ink)
  alpha=Image.open(OUT/(PREFIX+name+'_alpha.png'));sheet.paste(alpha,(24,y+22),alpha)
  sil=Image.open(OUT/(PREFIX+name+'_silhouette64.png'));sheet.paste(sil,(450,y+296),sil)
  draw.text((24,y+315),'64px silhouette / offline preview',fill=ink)
 sheet.save(OUT/(PREFIX+'a2_preview_'+label+'.png'))

manifest=dict(method='Exact alpha support; manual semantic rectangles approx +/-3px. Body means outer lacquer rectangle, including red side caps but excluding attached chain rings. Constant-height gate uses rail body, not full envelope.',candidates=records)
(ROOT/'docs/ember_top_bar_chrome_stage_a2_measurements.json').write_text(json.dumps(manifest,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
lines=['# A-2 판정값 측정표','', '| 판정값 / 목표 | c04 | c05 |','|---|---|---|']
rows=[('판 몸체 w/h (3.5~3.7)','board_wh','board_wh'),('띠 레일 몸체 h / 판 h (1.00~1.10)','rail_body_h_over_board_h','constant_body'),('위 돌출 / 판 h (≤0.15)','upper_protrusion_over_board_h','upper_protrusion'),('명판 w / 판 w (1.0~1.2)','plaque_w_over_board_w','plaque_width'),('홈 h / 띠 레일 몸체 h (≥0.50)','groove_h_over_rail_h','groove_height'),('1080p 띠 전체 h (≤64px)','at1080_total_h','total1080'),('1080p 판 폭 (기준 약186px)','at1080_board_w',None)]
for label,k,g in rows:
 vals=[]
 for c in records.values():
  v=c['ratios'][k];s=' / '.join(f'{x:.3f}' for x in v) if isinstance(v,list) else f'{v:.3f}'
  vals.append(s+(' '+c['gates'][g] if g else ''))
 lines.append('| '+label+' | '+' | '.join(vals)+' |')
lines+=['','수치 판정은 저장된 의미 rect의 명목값입니다. 수동 경계 약 ±3px 오차이며 근소한 경계는 별도 주의가 필요합니다. c04 홈은 78/157=0.497로 0.50 바로 아래입니다. 몸체 전체 높이174를 분모로 쓰면 0.448로 더 낮습니다.','', '## 원본 및 앵커 좌표','', 'rect=(x,y,w,h), 우측/하단 미포함. source 기준이며 JSON에 crop 후 alpha 좌표도 포함합니다.','', '| 항목 | c04 | c05 |','|---|---|---|']
for field in ['source_size','alpha_size','source_keyed_bbox','alpha_bbox','crop_offset','source_margins_ltrb','source_corner_rgb','board_divider_x_source','plaque_divider_x_source','upper_protrusion_px','below_body_px','repeat_width_px']:
 lines.append('| '+field+' | '+' | '.join(str(records[c][field]) for c in DATA)+' |')
for k in records['c04']['source_rects']:
 lines.append('| '+k+' | '+' | '.join(str(records[c]['source_rects'][k]) for c in DATA)+' |')
lines+=['','c05 반복 폭 1px는 반복 주기 실측값이 아니라 무늬 없는 홈의 스트레치 seed 제안입니다. 정확한 타일 반복은 미검증입니다. c04는 약89px 테두리 모티프입니다. 두 후보 모두 5구역에서 연결 고리/매듭을 제외한 평탄 구간만 늘려야 하며 B 배선은 하지 않았습니다.','']
(ROOT/'docs/ember_top_bar_chrome_stage_a2_measurements.md').write_text('\n'.join(lines),encoding='utf-8')
print(json.dumps({k:dict(ratios=v['ratios'],gates=v['gates'],bbox=v['source_keyed_bbox']) for k,v in records.items()},indent=2))
print('A2_PIXEL_QA PASS candidates=2 corners=8/8 crop_mapping=2/2; ART_GEOMETRY c04=FAIL c05=FAIL')
