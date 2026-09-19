"""Build an explicit reviewed path list; does not stage or commit anything."""
import json, subprocess
from pathlib import Path
HERE=Path(__file__).resolve().parent; ROOT=HERE.parents[2]
manifest=json.loads((HERE/'runtime_promotion.json').read_text())
paths={e['path'] for e in manifest['entries']}
paths.update(['godot/tests/perk_fusion_byproduct_icon_smoke.gd',
 'godot/tests/mugong_hanji_watercolor_icon_smoke.gd',
 'godot/tests/mugong_hanji_watercolor_icon_smoke.gd.uid',
 'godot/tests/mugong_hanji_watercolor_visual_qa.gd',
 'godot/tools/run_mugong_hanji_qa.ps1',
 'docs/art/mugong_hanji_watercolor_directive_20260919.md'])
for file in HERE.rglob('*'):
    if not file.is_file(): continue
    rel=file.relative_to(HERE)
    if any(part in ('.godot','__pycache__','prepared') for part in rel.parts): continue
    if file.suffix not in ('.py','.ps1','.md','.json','.png','.txt','.mp4','.gd','.godot') and file.name!='.gitattributes': continue
    if file.name in ('cache_receipt.json','source_materialization.json','staging_paths.json'): continue
    paths.add(str(file.relative_to(ROOT)).replace('\\','/'))
assert all((ROOT/p).is_file() for p in paths)
head=subprocess.check_output(['git','rev-parse','HEAD'],cwd=ROOT,text=True).strip()
index=subprocess.check_output(['git','diff','--cached','--name-only'],cwd=ROOT,text=True).strip()
assert set(index.splitlines()).issubset(paths),'Unexpected staging outside this explicit plan; preserve and inspect'
result={'head':head,'branch':subprocess.check_output(['git','branch','--show-current'],cwd=ROOT,text=True).strip(),
        'paths':sorted(paths),'files':len(paths),'bytes':sum((ROOT/p).stat().st_size for p in paths)}
(HERE/'staging_paths.json').write_text(json.dumps(result,indent=2)+'\n')
print('EXPLICIT_STAGE_PLAN',result['files'],'files',result['bytes'],'bytes','HEAD',head,'index_within_owned_plan=True')
