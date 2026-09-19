"""Read-only landing overlap check; never update the main working tree."""
from pathlib import Path
import json,hashlib,subprocess
HERE=Path(__file__).resolve().parent
main=Path('D:/main/bosspong')
data=json.loads((HERE/'runtime_promotion.json').read_text())
rows=[]
for e in data['entries']:
    p=main/e['path']; current=hashlib.sha256(p.read_bytes()).hexdigest() if p.exists() else 'missing'
    rows.append({'path':e['path'],'main_sha256':current,'base_sha256':e['before_sha256'],
                 'main_equals_base':current==e['before_sha256'],'main_equals_candidate':current==e['after_sha256']})
result={'main_head':subprocess.check_output(['git','rev-parse','HEAD'],cwd=main,text=True).strip(),
 'main_read_only':True,'runtime_paths':rows,'changed_since_base':[r['path'] for r in rows if not r['main_equals_base']]}
(HERE/'main_overlap.json').write_text(json.dumps(result,indent=2)+'\n')
print('MAIN_OVERLAP',len(result['changed_since_base']),'of 28 runtime paths changed; main HEAD',result['main_head'])
