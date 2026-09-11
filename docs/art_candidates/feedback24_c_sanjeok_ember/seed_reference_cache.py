"""Seed only two reference imports from a read-only sibling donor.

No Godot process/import. Source + .import + md5 and copied bytes are verified.
This is not a claim that the complete project's runtime cache is hydrated.
"""
from pathlib import Path
import hashlib
import json
import re
import shutil

HERE=Path(__file__).resolve().parent
PROJECT=HERE.parents[2]/'godot'
DONOR=Path('E:/codex_tmp/bosspong_autosave_s7_5c1a2dc19/godot')
ASSETS=('assets/sprites/perks/common_refresh_perk_icon_traditional_v2.png',
        'assets/sprites/tower/noncombat/shop_arena_background_imagegen_v1.png')
def digest(p,kind='sha256'):
    return hashlib.new(kind,p.read_bytes()).hexdigest()
records=[]
for rel in ASSETS:
    target=PROJECT/rel
    source=DONOR/rel
    ti=Path(str(target)+'.import')
    si=Path(str(source)+'.import')
    assert digest(target)==digest(source),rel+' source mismatch'
    assert digest(ti)==digest(si),rel+' import mismatch'
    artifacts=sorted(set(re.findall(r'res://\.godot/imported/([^"\r\n]+)',ti.read_text(encoding='utf-8'))))
    assert artifacts,rel+' no artifacts'
    for artifact in artifacts:
        cache=DONOR/'.godot/imported'/artifact
        sidecar=cache.with_suffix('.md5')
        md5=sidecar.read_text(encoding='utf-8')
        assert 'source_md5="'+digest(source,'md5')+'"' in md5,rel+' stale cache'
        for item in (cache,sidecar):
            dst=PROJECT/'.godot/imported'/item.name
            dst.parent.mkdir(parents=True,exist_ok=True)
            before=digest(item)
            if dst.exists():
                assert digest(dst)==before,'Existing target differs; preserve it'
            else:
                shutil.copy2(item,dst)
            assert digest(dst)==before==digest(item)
            records.append(dict(asset=rel,artifact=item.name,bytes=dst.stat().st_size,sha256=before,source_sha256=digest(source),import_sha256=digest(si)))
receipt=dict(donor=str(DONOR),target=str(PROJECT),scope='2 reference assets only; not full runtime hydration',files=records,total_bytes=sum(x['bytes'] for x in records),status='PASS')
(HERE/'cache_seed_receipt.json').write_text(json.dumps(receipt,indent=2)+'\n',encoding='utf-8')
print('FB24_C_REFERENCE_CACHE: PASS files='+str(len(records))+' bytes='+str(receipt['total_bytes']))
