"""Offline A-3 geometry/palette measurement and candidate previews."""
from pathlib import Path
import copy, hashlib, importlib.util, json, tempfile
import numpy as np
from PIL import Image, ImageDraw

ROOT=Path(__file__).resolve().parents[1]; OUT=ROOT/'images/ui/hud'; PREFIX='top_bar_chrome_imagegen_'
spec=importlib.util.spec_from_file_location('keyer',ROOT/'.claude/skills/sprite-generation/chroma_key.py')
keyer=importlib.util.module_from_spec(spec);spec.loader.exec_module(keyer)
# Read prior semantic boundaries as data only; do not execute the A-2 writer.
prior=json.loads((ROOT/'docs/ember_top_bar_chrome_stage_a2_measurements.json').read_text(encoding='utf-8'))['candidates']['c05']
rs=prior['source_rects']
base={k:rs[k] for k in ['board','plaque_well','knot']}
for k in ['plaques','rails','windows','rail_wells','corners','repeat_rects']:base[k]=[rs[k+'_1'],rs[k+'_2']]
base.update(cuts=[103,618,847,1323,1553,2068],plaque_divider_x=prior['plaque_divider_x_source'],board_divider_x=prior['board_divider_x_source'],repeat_width=prior['repeat_width_px'],repeat_note=prior['repeat_note'])

def xywh(b):return [b[0],b[1],b[2]-b[0],b[3]-b[1]]
def shift(r,o):return [r[0]-o[0],r[1]-o[1],r[2],r[3]]
def box(draw,r,label,color):
 x,y,w,h=r;draw.rectangle([x,y,x+w-1,y+h-1],outline=color,width=2)
 draw.text((x+2,y+2),label,fill=color,stroke_width=1,stroke_fill='black')

records={}
for name,dy in [('c06',-4),('c07',-6)]:
 d=copy.deepcopy(base)
 for k in ['board','plaque_well','knot']:d[k][1]+=dy
 for k in ['plaques','rails','windows','rail_wells','corners','repeat_rects']:
  for r in d[k]:r[1]+=dy
 d['cuts'][-1]=2069;d['plaques'][1][2]+=1;d['corners'][1][2]+=1
 if name=='c07':d['knot'][1]=245;d['knot'][3]=21
 src=OUT/(PREFIX+name+'_source.png');original=Image.open(src).convert('RGBA')
 alpha_path=OUT/(PREFIX+name+'_alpha.png')
 print(keyer.chroma_key(src,alpha_path,'green',10))
 with tempfile.TemporaryDirectory(prefix='ember_a3_') as t:
  f=Path(t)/'full.png';keyer.chroma_key(src,f,'green',4096);full=Image.open(f).convert('RGBA')
 bbox=full.getchannel('A').getbbox();o=[bbox[0]-10,bbox[1]-10]
 alpha=Image.open(alpha_path).convert('RGBA');a=np.asarray(alpha)
 assert np.array_equal(np.asarray(full)[o[1]:o[1]+alpha.height,o[0]:o[0]+alpha.width],a)
 corners=[int(a[y,x,3]) for x,y in [(0,0),(-1,0),(0,-1),(-1,-1)]];assert corners==[0]*4
 rects={k:d[k] for k in ['board','plaque_well','knot']}
 for k in ['plaques','rails','windows','rail_wells','corners','repeat_rects']:
  for i,r in enumerate(d[k]):rects[f'{k}_{i+1}']=r
 for i,k in enumerate(['L-plaque','L-rail','BOARD','R-rail','R-plaque']):rects[k]=[d['cuts'][i],bbox[1],d['cuts'][i+1]-d['cuts'][i],bbox[3]-bbox[1]]
 bw,bh=d['board'][2:];rise=d['board'][1]-bbox[1]
 metrics=dict(board_wh=bw/bh,rail_h_over_board_h=min(r[3]/bh for r in d['rails']),
  upper_over_board_h=rise/bh,plaque_w_over_board_w=[r[2]/bw for r in d['plaques']],
  groove_h_over_rail_h=[r[3]/d['rails'][i][3] for i,r in enumerate(d['rail_wells'])],
  at1080_total_h=(bbox[3]-bbox[1])*52/bh,at1080_board_w=bw*52/bh)
 # Each functional recessed cell is a well: split L-plaque at the gold divider.
 x,y,w,h=d['plaque_well'];div=d['plaque_divider_x']
 sample_wells=dict(rail_L=d['rail_wells'][0],rail_R=d['rail_wells'][1],
  plaque_L=[x,y,div-3-x,h],plaque_R=[div+4,y,x+w-div-4,h],
  board_L=d['windows'][0],board_R=d['windows'][1])
 samples={};fullarr=np.asarray(full)
 for label,(x,y,w,h) in sample_wells.items():
  sx=x+w//2-16;sy=y+h//2-16;q=fullarr[sy:sy+32,sx:sx+32]
  assert q.shape==(32,32,4) and np.all(q[:,:,3]==255)
  mean=q[:,:,:3].mean(axis=(0,1)); lum=float(mean@np.array([.2126,.7152,.0722]))
  samples[label]=dict(source_rect=[sx,sy,32,32],mean_rgb=mean.tolist(),luma_255=lum,pass_luma=lum<=45)
 rgb=a[:,:,:3].astype(np.float64);support=a[:,:,3]>0
 red=support&(rgb[:,:,0]>140)&(rgb[:,:,0]>rgb[:,:,1]*1.8)&(rgb[:,:,0]>rgb[:,:,2]*1.8)
 redratio=float(red.sum()/support.sum());maxluma=max(s['luma_255'] for s in samples.values())
 gates=dict(board_wh=3.3<=metrics['board_wh']<=3.7,constant_body=1<=metrics['rail_h_over_board_h']<=1.1,
  upper_protrusion=metrics['upper_over_board_h']<=.15,plaque_width=all(1<=v<=1.2 for v in metrics['plaque_w_over_board_w']),
  groove_height=min(metrics['groove_h_over_rail_h'])>=.5,palette_luma=maxluma<=45,palette_red=redratio<=.05,
  total1080=metrics['at1080_total_h']<=64)
 record=dict(metrics=metrics,gates=gates,palette_samples=samples,max_sample_luma=maxluma,
  red_pixel_count=int(red.sum()),alpha_pixel_count=int(support.sum()),red_area_ratio=redratio,
  source_size=list(full.size),alpha_size=list(alpha.size),source_keyed_bbox=xywh(bbox),alpha_bbox=xywh(alpha.getchannel('A').getbbox()),crop_offset=o,
  source_margins_ltrb=[bbox[0],bbox[1],full.width-bbox[2],full.height-bbox[3]],source_corner_rgb=list(original.getpixel((0,0)))[:3],
  source_rects=rects,alpha_rects={k:shift(r,o) for k,r in rects.items()},
  board_divider_x_source=d['board_divider_x'],plaque_divider_x_source=d['plaque_divider_x'],
  board_divider_x_alpha=d['board_divider_x']-o[0],plaque_divider_x_alpha=d['plaque_divider_x']-o[0],
  upper_protrusion_px=rise,below_body_px=bbox[3]-(d['board'][1]+bh),repeat_width_px=d['repeat_width'],repeat_note=d['repeat_note'],corner_alpha=corners,
  source_sha256=hashlib.sha256(src.read_bytes()).hexdigest(),alpha_sha256=hashlib.sha256(alpha_path.read_bytes()).hexdigest())
 records[name]=record
 canvas=Image.new('RGBA',alpha.size,(35,35,35,255));canvas.alpha_composite(alpha);draw=ImageDraw.Draw(canvas)
 for k in ['L-plaque','L-rail','BOARD','R-rail','R-plaque']:box(draw,shift(rects[k],o),k,'cyan')
 for k in ['board','windows_1','windows_2','plaque_well','rail_wells_1','rail_wells_2','knot']:box(draw,shift(rects[k],o),k,'yellow')
 for k,s in samples.items():box(draw,shift(s['source_rect'],o),k,'white')
 canvas.convert('RGB').save(OUT/(PREFIX+name+'_anchors.png'))
 sil=alpha.crop(alpha.getchannel('A').getbbox());sil=sil.resize((round(sil.width*64/sil.height),64),Image.Resampling.LANCZOS)
 sil.save(OUT/(PREFIX+name+'_silhouette64.png'))
 # Red-mask receipt makes threshold scope visible without altering art.
 mask=Image.new('RGBA',alpha.size,(0,0,0,0));ma=np.array(mask);ma[red]=[255,0,0,255]
 Image.fromarray(ma).save(OUT/(PREFIX+name+'_red_mask.png'))

for label,color in [('black',(0,0,0)),('light',(239,233,220))]:
 sheet=Image.new('RGB',(2200,720),color);draw=ImageDraw.Draw(sheet)
 for i,name in enumerate(records):
  y=24+i*350;draw.text((24,y),name+' / native pixels',fill='white' if label=='black' else 'black')
  im=Image.open(OUT/(PREFIX+name+'_alpha.png'));sheet.paste(im,(24,y+24),im)
  sil=Image.open(OUT/(PREFIX+name+'_silhouette64.png'));sheet.paste(sil,(460,y+245),sil)
  draw.text((24,y+270),'64px silhouette / offline preview',fill='white' if label=='black' else 'black')
 sheet.save(OUT/(PREFIX+'a3_preview_'+label+'.png'))

manifest=dict(method='Semantic rects visually checked, approximate +/-3px. Exact alpha bbox/crop. Palette uses six functional well centers32x32, excludes gold divider. Luma=0.2126R+0.7152G+0.0722B on encoded8bit sRGB (not linear-light luminance). Red denominator is all pixels alpha>0, unweighted; strict requested inequalities.',candidates=records)
(ROOT/'docs/ember_top_bar_chrome_stage_a3_measurements.json').write_text(json.dumps(manifest,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
lines=['# A-3 판정값 측정표','', '| 판정값 / 목표 | c06 | c07 |','|---|---|---|']
fields=[('판 w/h (3.3~3.7)','board_wh','board_wh'),('띠/판 h (1.00~1.10)','rail_h_over_board_h','constant_body'),('위 돌출/판 h (≤0.15)','upper_over_board_h','upper_protrusion'),('명판/판 w (1.0~1.2)','plaque_w_over_board_w','plaque_width'),('홈/띠 h (≥0.50)','groove_h_over_rail_h','groove_height'),('1080p 전체 h (≤64px)','at1080_total_h','total1080'),('1080p 판 w (약186px 기준)','at1080_board_w',None)]
for label,k,g in fields:
 vals=[]
 for c in records.values():
  v=c['metrics'][k];st=' / '.join(f'{x:.3f}' for x in v) if isinstance(v,list) else f'{v:.3f}'
  vals.append(st+(' '+('PASS' if c['gates'][g] else 'FAIL') if g else ''))
 lines.append('| '+label+' | '+' | '.join(vals)+' |')
for label,k,scale,g in [('팔레트1: 샘플 최대 휘도 (≤45)','max_sample_luma',1,'palette_luma'),('팔레트2: 빨강 면적 % (≤5%)','red_area_ratio',100,'palette_red')]:
 lines.append('| '+label+' | '+' | '.join(f"{c[k]*scale:.3f} {'PASS' if c['gates'][g] else 'FAIL'}" for c in records.values())+' |')
lines+=['','## 중앙32×32 팔레트 샘플','', '좌측 통화 명판은 금 구분선 기준 두 홈으로 나눕니다. 각 홈의 중앙을 측정하며 구분선 자체는 칠기 대표색에서 제외합니다. 오른쪽 장식 명판의 부적 중앙은 금 장식이므로 기능성 홈 샘플 대상이 아닙니다. 휘도는8bit RGB 가중값 Y′=0.2126R+0.7152G+0.0722B입니다.','', '| 후보/샘플 | source rect | 평균 RGB | 휘도 /255 |','|---|---|---|---|']
for name,c in records.items():
 for k,s in c['palette_samples'].items():lines.append(f"| {name}/{k} | {s['source_rect']} | {', '.join(f'{v:.2f}' for v in s['mean_rgb'])} | {s['luma_255']:.3f} |")
lines+=['','## 픽셀 수와 원본 좌표','', 'rect=(x,y,w,h), 우측/하단 미포함. 의미 경계 약±3px; 알파 bbox는 정확한 픽셀 측정.','', '| 항목 | c06 | c07 |','|---|---|---|']
for k in ['red_pixel_count','alpha_pixel_count','source_size','alpha_size','source_keyed_bbox','alpha_bbox','crop_offset','source_margins_ltrb','source_corner_rgb','board_divider_x_source','plaque_divider_x_source','upper_protrusion_px','below_body_px','repeat_width_px']:
 lines.append('| '+k+' | '+' | '.join(str(c[k]) for c in records.values())+' |')
for k in records['c06']['source_rects']:lines.append('| '+k+' | '+' | '.join(str(c['source_rects'][k]) for c in records.values())+' |')
lines+=['','반복1px는 무늬 없는 레일의 스트레치 seed 제안이며 실제 반복 주기나 seamless tile 보증이 아닙니다.','']
(ROOT/'docs/ember_top_bar_chrome_stage_a3_measurements.md').write_text('\n'.join(lines),encoding='utf-8')
print(json.dumps({k:{f:v[f] for f in ['metrics','gates','max_sample_luma','red_area_ratio','source_keyed_bbox']} for k,v in records.items()},indent=2))
print('A3_PIXEL_QA PASS candidates=2 corners=8/8 crop_mapping=2/2 palette_samples=12/12')
