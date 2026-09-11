"""Apply the verdict's explicit crop/mask/alpha operations, preserving sources."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter
import numpy as np
from scipy import ndimage
import hashlib,json

HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[2]
OUT=ROOT/'godot/assets/ui/hud/fb24_d'
OUT.mkdir(parents=True,exist_ok=True)
SPECS=[
 ('d1_boss_tray','boss_skill_card_tray'),
 ('d1_owned_socket','owned_mugong_socket'),
 ('d2_confirm_panel','confirm_dialog_panel'),
 ('d3_upgrade_panel','reward_upgrade_panel'),
 ('d3_reward_socket','reward_upgrade_socket'),
]
for source_id,name in SPECS:
    source=HERE/(source_id+'_v1_source.png')
    im=Image.open(source).convert('RGBA')
    source_crop=[0,0,*im.size]
    if name=='owned_mugong_socket':
        source_crop=[188,188,1066,1066]
        im=im.crop(source_crop)
    if name=='reward_upgrade_socket':
        mask=Image.new('L',im.size)
        d=ImageDraw.Draw(mask)
        d.ellipse((231,222,1021,1016),fill=255)
        d.polygon([(624,180),(695,250),(695,990),(624,1085),(555,990),(555,250)],fill=255)
        mask=mask.filter(ImageFilter.GaussianBlur(1))
        pixels=np.array(im)
        pixels[:,:,3]=np.minimum(pixels[:,:,3],np.array(mask))
        im=Image.fromarray(pixels)
    pixels=np.array(im)
    a=pixels[:,:,3]
    a[a<32]=0
    a[a>=240]=255
    labels,count=ndimage.label(a>0)
    sizes=np.bincount(labels.ravel());sizes[0]=0
    keep=int(sizes.argmax())
    a[labels!=keep]=0
    pixels[:,:,3]=a
    pixels[a==0,:3]=0
    im=Image.fromarray(pixels)
    bbox=im.getchannel('A').getbbox()
    cropped=im.crop(bbox)
    final=Image.new('RGBA',(cropped.width+16,cropped.height+16))
    final.paste(cropped,(8,8))
    path=OUT/(name+'_imagegen_v1.png')
    final.save(path)
    origin=[source_crop[0]+bbox[0]-8,source_crop[1]+bbox[1]-8]
    def rect(x,y,w,h):return [x-origin[0],y-origin[1],w,h]
    regions={}
    if name=='boss_skill_card_tray':
        regions=dict(top_cap=[0,0,761,444],stretch_body=[0,444,761,500],bottom_cap=[0,944,761,410],content=rect(285,195,550,1010))
    if name=='confirm_dialog_panel':
        regions=dict(center_top=rect(1010,65,96,85),center_bottom=rect(1010,580,96,60),content=rect(250,180,1615,365))
    if name=='reward_upgrade_panel':
        regions=dict(title=rect(192,207,370,58),information=rect(1640,303,340,120),slots=rect(165,287,1410,150),stretch=rect(660,245,800,210))
    if name=='reward_upgrade_socket':
        regions=dict(badge_plate=[229,735,347,105],badge_safe=[285,759,238,56])
    manifest=dict(asset_id=name+'_imagegen_v1',approval=dict(feedback_batch='feedback24_d',status='approved' if 'socket' not in name else 'approved_rev1_wired'),
        approved_source=dict(candidate_path=str(source.relative_to(ROOT)).replace('\\','/'),candidate_size=list(Image.open(source).size),candidate_sha256=hashlib.sha256(source.read_bytes()).hexdigest(),crop_xyxy=source_crop,trim_bbox_xyxy=list(bbox)),
        runtime_texture=dict(path='res://'+str(path.relative_to(ROOT/'godot')).replace('\\','/'),size=list(final.size),sha256=hashlib.sha256(path.read_bytes()).hexdigest()),
        coordinate_contract=dict(rect_format='xywh',grid=[1,1,1],source_origin=origin,source_rects=regions,alpha_bbox_xyxy=list(final.getchannel('A').getbbox()),runtime_scale='fixed decorative regions; stretch quiet spans only' if 'socket' not in name else 'uniform contain; reward filled-cell badge plate reused at 0.9 cell width'),
        alpha_preparation=dict(opaque_threshold=240,discard_below=32,component='largest 4-connected',padding=8),
        runtime_contract=dict(label_policy='live_runtime_text_only',hot_path_load=False),
        import_policy=dict(compress_mode=0,fix_alpha_border=True,mipmaps_generate=False))
    if name=='confirm_dialog_panel':
        manifest['coordinate_contract']['source_column_edges']=[0,250,992,1088,1829,2079]
        manifest['coordinate_contract']['source_row_edges']=[0,200,383,563]
        manifest['coordinate_contract']['target_caps']={'left':78,'center':36,'right':78,'top':62,'bottom':62}
    if name=='reward_upgrade_panel':
        manifest['coordinate_contract']['source_column_edges']=[0,630,1592,2142]
    (OUT/(name+'_imagegen_v1_manifest.json')).write_text(json.dumps(manifest,indent=2)+'\n',encoding='utf-8')
    print(name,final.size,origin)
