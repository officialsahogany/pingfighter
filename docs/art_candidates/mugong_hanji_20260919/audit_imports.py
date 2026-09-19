"""Read-only materialization barrier for the 28 promoted runtime payloads."""
from pathlib import Path
import re, json, hashlib
HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[2]
rows=json.loads((HERE/'runtime_promotion.json').read_text())['entries']
result=[]
for e in rows:
    source=ROOT/e['path']; side=Path(str(source)+'.import')
    text=side.read_text(encoding='utf-8')
    artifacts=set(re.findall(r'res://(\.godot/imported/[^"\r\n]+)',text))
    md5s={re.match(r'(.+?-[0-9a-f]{32})',a)[1]+'.md5' for a in artifacts}
    expected=hashlib.md5(source.read_bytes()).hexdigest()
    current=all((ROOT/'godot'/a).exists() for a in artifacts)
    for md5 in md5s:
        p=ROOT/'godot'/md5
        current=current and p.exists() and ('source_md5="'+expected+'"') in p.read_text()
    result.append({'path':e['path'],'source_md5':expected,'materialized_current':current})
(HERE/'import_barrier.json').write_text(json.dumps(result,indent=2)+'\n')
print('HANJI_IMPORT_BARRIER',sum(r['materialized_current'] for r in result),'/',len(result))
