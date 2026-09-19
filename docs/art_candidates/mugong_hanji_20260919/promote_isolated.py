"""Copy the reviewed 19+9 payload to existing paths in this isolated tree only."""
import json, hashlib, subprocess, shutil
from pathlib import Path
HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[2]
assert ROOT == Path('D:/codex_tmp/bosspong_mugong_hanji_20260919')
branch=subprocess.check_output(['git','branch','--show-current'],cwd=ROOT,text=True).strip()
assert branch=='codex/mugong-hanji-watercolor-20260919'
manifest=json.loads((HERE/'final_manifest.json').read_text(encoding='utf-8'))
assert len(manifest['entries'])==19
assert sum(bool(e.get('sheet')) for e in manifest['entries'])==9
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
rows=[]
for e in manifest['entries']:
    for kind in ['static','sheet']:
        if kind not in e: continue
        source=HERE/e[kind]
        dest=ROOT/'godot'/e['runtime_'+kind+'_path'].removeprefix('res://')
        assert dest.is_relative_to(ROOT/'godot/assets/sprites/perks') and dest.exists()
        assert sha(source)==e[kind+'_sha256']
        before=sha(dest)
        shutil.copyfile(source,dest)
        assert sha(dest)==sha(source)
        rows.append({'id':e['id'],'kind':kind,'path':str(dest.relative_to(ROOT)).replace('\\','/'),
                     'before_sha256':before,'after_sha256':sha(dest)})
(HERE/'runtime_promotion.json').write_text(json.dumps({'branch':branch,'head':subprocess.check_output(['git','rev-parse','HEAD'],cwd=ROOT,text=True).strip(),'entries':rows},indent=2)+'\n')
print('ISOLATED_RUNTIME_COPY: ok statics=19 sheets=9 existing_paths_only main_untouched')
