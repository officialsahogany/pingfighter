"""Seed independent cache files only when donor source/import hashes match.

Does not run Godot, change donors, symlink caches, or import new candidates.
"""
from pathlib import Path
import hashlib,json,re,shutil,sys

root=Path(__file__).resolve().parent
target=root.parents[2]/'godot'
donor=Path(sys.argv[1])
assert target.resolve() == Path('C:/codex_gate_trees/fb24_d_ui_chrome_20260911/godot').resolve()
flag=Path('D:/tmp/stutter_audit_0902/LANE_BUSY.flag')
def guard():
    if flag.exists(): raise RuntimeError('Foreign measurement lane: cache seed deferred')
    if shutil.disk_usage(target).free < 80*1024**3+32*1024**2: raise RuntimeError('80 GiB reserve')
def sha(p): return hashlib.file_digest(p.open('rb'),'sha256').hexdigest()
guard()
rows=[]; skipped=0
for sidecar in sorted(donor.rglob('*.import')):
    if '.godot' in sidecar.parts: continue
    guard()
    rel=sidecar.relative_to(donor)
    destside=target/rel
    src=Path(str(sidecar)[:-7]); dst=target/src.relative_to(donor)
    if not destside.is_file() or not dst.is_file() or not src.is_file():
        skipped+=1; continue
    sh=sha(src); ih=sha(sidecar)
    if sha(dst)!=sh or sha(destside)!=ih:
        skipped+=1;continue
    for name in re.findall(r'res://(\.godot/imported/[^"\s]+)',sidecar.read_text(encoding='utf-8')):
        origin=donor/name; dest=target/name
        if not origin.is_file(): continue
        if any(r['artifact']==name for r in rows):continue
        guard(); ah=sha(origin)
        dest.parent.mkdir(parents=True,exist_ok=True)
        if dest.exists(): assert sha(dest)==ah
        else: shutil.copyfile(origin,dest)
        assert sha(origin)==ah and sha(dest)==ah and sha(src)==sh and sha(sidecar)==ih
        rows.append(dict(source=str(src.relative_to(donor)),source_sha256=sh,import_sha256=ih,artifact=name,sha256=ah,bytes=dest.stat().st_size))
receipt=dict(donor=str(donor),target=str(target),complete=True,artifact_count=len(rows),bytes=sum(r['bytes'] for r in rows),skipped_sidecars=skipped,artifacts=rows)
receipt_path=Path('D:/codex_tmp/fb24_d_evidence_20260911/cache_seed_receipt.json')
receipt_path.parent.mkdir(parents=True,exist_ok=True)
receipt_path.write_text(json.dumps(receipt,indent=2)+'\n',encoding='utf-8')
print('FB24_D_CACHE_SEED PASS artifacts=%d bytes=%d skipped_sidecars=%d' % (len(rows),receipt['bytes'],skipped))
