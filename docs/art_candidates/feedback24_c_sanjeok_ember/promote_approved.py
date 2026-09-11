"""Promote the five approved FB24-C stills; preserve candidate masters."""
from pathlib import Path
from PIL import Image
import shutil
import hashlib
import json

HERE=Path(__file__).resolve().parent
PROJECT=HERE.parents[2]/'godot'
mapping={
 'sanjeok_forest_v1.png':'assets/sprites/tower/noncombat/sanjeok_forest_night_background_imagegen_v1.png',
 'ember_capacity_v1.png':'assets/sprites/perks/tower_ember_capacity_perk_icon_traditional_v1.png',
}
for pose in ('closed_sleeve','shadow','sleeve_raised'):
    mapping['sanjeok_'+pose+'_v1.png']='assets/sprites/tower/noncombat/sanjeok_npc/sanjeok_portrait_'+pose+'_imagegen_v1.png'
receipt=[]
for name,rel in mapping.items():
    source=HERE/'candidates'/name
    target=PROJECT/rel
    target.parent.mkdir(parents=True,exist_ok=True)
    if '/sanjeok_npc/' in rel:
        Image.open(source).resize((440,708),Image.Resampling.LANCZOS).save(target)
    else:
        shutil.copy2(source,target)
    im=Image.open(target)
    receipt.append(dict(path=rel,size=list(im.size),source_sha256=hashlib.sha256(source.read_bytes()).hexdigest(),sha256=hashlib.sha256(target.read_bytes()).hexdigest(),rgba8_vram_upper_bytes=im.width*im.height*4))
(HERE/'promotion_receipt.json').write_text(json.dumps(receipt,indent=2)+'\n',encoding='utf-8')
print('FB24_C_PROMOTION: PASS assets=5 portrait=440x708 rgba8_upper_bytes='+str(sum(x['rgba8_vram_upper_bytes'] for x in receipt)))
