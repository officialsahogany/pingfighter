"""Offline Stage A measurements/previews only; never writes into godot/."""
from pathlib import Path
import importlib.util
import tempfile
import json
import hashlib
import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'images/ui/hud'
PREFIX = 'top_bar_chrome_imagegen_'
spec = importlib.util.spec_from_file_location('keyer', ROOT / '.claude/skills/sprite-generation/chroma_key.py')
keyer = importlib.util.module_from_spec(spec)
spec.loader.exec_module(keyer)

# Manually inspected source-space boundaries; rect = x,y,width,height (half-open).
# Frame/body measurements exclude protruding knot and attached chain ornaments.
DATA = {
 'c01': dict(cuts=[18,278,656,1118,1498,1758], body=[654,354,465,127],
  plaque_body=[66,357,211,123], windows=[[728,385,143,70],[904,385,143,70]],
  divider_x=887, plaque_well=[86,386,159,69], plaque_divider_x=166,
  knot=[786,279,202,95], corners=[[18,349,61,136],[1696,349,62,136]],
  rail_wells=[[340,402,307,36],[1129,402,303,36]],
  repeat_rects=[[372,385,46,67],[1174,385,46,67]], repeat_width=[46,46],
  repeat_status='Approximate decorative motif only; textured wells, no exact tile verified',
  note='Comparison only: dense textured rail wells, long tassels and narrow plaques.'),
 'c02': dict(cuts=[15,323,684,1091,1451,1759], body=[716,378,343,104],
  plaque_body=[57,370,266,112], windows=[[739,400,140,61],[894,400,140,61]],
  divider_x=887, plaque_well=[79,389,224,75], plaque_divider_x=188,
  knot=[789,322,196,66], corners=[[15,381,45,121],[1713,381,46,121]],
  rail_wells=[[400,413,279,25],[1097,413,278,25]],
  repeat_rects=[[414,401,40,50],[1141,401,40,50]], repeat_width=[40,40],
  repeat_status='Approximate motif pitch only; ornaments occupy flame channel, no exact tile verified',
  note='Comparison only: rail ornament competes with flame sockets; plaques too narrow.'),
 'c03': dict(cuts=[35,442,794,1255,1607,2016], body=[814,293,421,131],
  plaque_body=[101,284,341,138], windows=[[844,320,161,73],[1043,320,161,73]],
  divider_x=1024, plaque_well=[120,306,302,94], plaque_divider_x=270,
  knot=[906,222,237,79], corners=[[35,285,70,136],[1943,285,73,136]],
  rail_wells=[[505,328,277,51],[1265,328,279,51]],
  repeat_rects=[[523,307,46,96],[1297,307,46,96]], repeat_width=[46,46],
  repeat_status='Approximate border motif pitch; smooth well stretch candidate, no exact tile verified',
  note='Preferred art direction only: clearer empty channels; plaque width and BOARD aspect still miss target.'),
}

def xywh(b):
 return [b[0], b[1], b[2]-b[0], b[3]-b[1]]

def translated(r, offset):
 return [r[0]-offset[0],r[1]-offset[1],r[2],r[3]]

def box(draw, r, color, label):
 x,y,w,h=r
 draw.rectangle([x,y,x+w-1,y+h-1],outline=color,width=2)
 draw.text((x+2,y+2),label,fill=color,stroke_width=1,stroke_fill='black')

records={}
ENCLOSED_KEY = {'c01': [], 'c02': [[324,404,28,37],[1423,404,28,37]], 'c03': [[1014,230,21,22]]}
def clean_enclosed(im, name):
 arr=np.array(im).astype(np.int16)
 for x,y,w,h in ENCLOSED_KEY[name]:
  region=arr[y:y+h,x:x+w]
  dom=region[:,:,1]-np.maximum(region[:,:,0],region[:,:,2])
  mask=dom>38
  for ring in (1,2): mask |= keyer._dilate(mask,ring)&(dom>10)
  region[:,:,3][mask]=0
  edge=keyer._dilate(mask,3)&~mask
  region[:,:,1][edge]=np.minimum(region[:,:,1][edge],np.maximum(region[:,:,0],region[:,:,2])[edge])
 return Image.fromarray(arr.astype(np.uint8))

for name, d in DATA.items():
 src=OUT/(PREFIX+name+'_source.png')
 alpha=Image.open(OUT/(PREFIX+name+'_alpha.png')).convert('RGBA')
 with tempfile.TemporaryDirectory(prefix='ember_stage_a_') as temp:
  full=Path(temp)/'full.png'
  keyer.chroma_key(src, full, 'green', 4096)
  fullim=Image.open(full).convert('RGBA')
  bbox=fullim.getchannel('A').getbbox()
 offset=[max(0,bbox[0]-10),max(0,bbox[1]-10)]
 fullim=clean_enclosed(fullim,name)
 alpha=fullim.crop((offset[0],offset[1],offset[0]+alpha.width,offset[1]+alpha.height))
 alpha.save(OUT/(PREFIX+name+'_alpha.png'),optimize=True)
 original=Image.open(src).convert('RGBA')
 a=np.asarray(alpha)
 rgb=a[:,:,:3].astype(np.int16)
 green=(a[:,:,3]>0)&(rgb[:,:,1]-np.maximum(rgb[:,:,0],rgb[:,:,2])>10)
 corners=[int(a[y,x,3]) for x,y in [(0,0),(-1,0),(0,-1),(-1,-1)]]
 assert corners==[0,0,0,0]
 assert (np.asarray(fullim)[offset[1]:offset[1]+alpha.height,offset[0]:offset[0]+alpha.width]==a).all()
 rects={k:v for k,v in d.items() if k in ['body','plaque_body','plaque_well','knot']}
 for k in ['windows','corners','rail_wells','repeat_rects']:
  for i,r in enumerate(d[k]): rects[k+'_'+str(i+1)]=r
 for i,label in enumerate(['L-plaque','L-rail','BOARD','R-rail','R-plaque']):
  # All five slices share the complete keyed bbox vertical extent; no art clipped vertically.
  rects[label]=[d['cuts'][i],bbox[1],d['cuts'][i+1]-d['cuts'][i],bbox[3]-bbox[1]]
 # Snap only extreme outer cuts to the actual alpha support.
 rects['L-plaque'][2]+=rects['L-plaque'][0]-bbox[0]
 rects['L-plaque'][0]=bbox[0]
 rects['R-plaque'][2]=bbox[2]-rects['R-plaque'][0]
 rec=dict(source_size=list(original.size),alpha_size=list(alpha.size),
  source_keyed_bbox=xywh(bbox),alpha_bbox=xywh(alpha.getchannel('A').getbbox()),
  source_to_alpha_offset=offset,source_rects=rects,
  alpha_rects={k:translated(r,offset) for k,r in rects.items()},
  divider_x_source=d['divider_x'],divider_x_alpha=d['divider_x']-offset[0],
  plaque_divider_x_source=d['plaque_divider_x'],plaque_divider_x_alpha=d['plaque_divider_x']-offset[0],
  knot_rise_px=d['body'][1]-d['knot'][1],repeat_width_px=d['repeat_width'],
  repeat_status=d['repeat_status'],board_body_aspect=round(d['body'][2]/d['body'][3],3),
  plaque_to_board_width=round(d['plaque_body'][2]/d['body'][2],3),
  corner_alpha=corners,remaining_green_dominant_pixels=int(green.sum()),
  source_corner_rgba=list(original.getpixel((0,0))),note=d['note'])
 rec['enclosed_key_cleanup_source_rects']=ENCLOSED_KEY[name]
 records[name]=rec
 preview=Image.new('RGBA',alpha.size,(35,35,35,255));preview.alpha_composite(alpha)
 draw=ImageDraw.Draw(preview)
 for k in ['L-plaque','L-rail','BOARD','R-rail','R-plaque']:
  box(draw,rec['alpha_rects'][k],'cyan',k)
 for k in ['windows_1','windows_2','plaque_well','knot']:
  box(draw,rec['alpha_rects'][k],'yellow',k)
 preview.convert('RGB').save(OUT/(PREFIX+name+'_anchors.png'))

for label,color in [('black',(0,0,0)),('light',(239,233,220))]:
 sheet=Image.new('RGB',(2088,1120),color)
 draw=ImageDraw.Draw(sheet)
 for i,name in enumerate(DATA):
  alpha=Image.open(OUT/(PREFIX+name+'_alpha.png')).convert('RGBA')
  y=30+i*360
  ink='white' if label=='black' else 'black'
  draw.text((24,y),name+' | native source pixels',fill=ink)
  sheet.paste(alpha,(24,y+24),alpha)
  small=alpha.copy(); small.thumbnail((1400,64),Image.Resampling.LANCZOS)
  draw.text((24,y+308),'64px total silhouette preview (not runtime proof)',fill=ink)
  sheet.paste(small,(475,y+278),small)
 sheet.save(OUT/(PREFIX+'preview_'+label+'.png'))

manifest=dict(coordinates='x,y,width,height; half-open; source and cropped alpha explicitly separate',
 measurement_method='Alpha support computed exactly. Semantic bounds manually inspected to approx +/-3px; repeat widths approximate, not seamless tile guarantees.',
 candidates=records)
(ROOT/'docs/ember_top_bar_chrome_stage_a_measurements.json').write_text(json.dumps(manifest,indent=2,ensure_ascii=False)+'\n',encoding='utf-8')
print(json.dumps({k:{f:v[f] for f in ['source_size','alpha_size','source_keyed_bbox','source_to_alpha_offset','board_body_aspect','plaque_to_board_width']} for k,v in records.items()}))
print('STAGE_A_PIXEL_QA PASS candidates=3 corners=12/12 crop_mapping=3/3')
