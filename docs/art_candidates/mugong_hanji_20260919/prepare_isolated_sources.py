"""Materialize exact local LFS blobs in this isolated tree; never read dirty main sources."""
from pathlib import Path
import subprocess,hashlib,json,shutil
ROOT=Path(__file__).resolve().parents[3]
assert ROOT.name=="bosspong_mugong_hanji_20260919",ROOT
common=Path(subprocess.check_output(["git","rev-parse","--git-common-dir"],cwd=ROOT,text=True).strip())
if not common.is_absolute(): common=(ROOT/common).resolve()
paths=subprocess.check_output(["git","lfs","ls-files","--name-only"],cwd=ROOT,text=True).splitlines()
copied=[]; missing=[]; total=0
for rel in paths:
    if not (rel.startswith("godot/") or rel.startswith("docs/art/")): continue
    target=ROOT/rel
    with target.open("rb") as f: head=f.read(256)
    if not head.startswith(b"version https://git-lfs.github.com/spec/v1"): continue
    lines=head.decode().splitlines()
    oid=next(s.split("sha256:")[1] for s in lines if s.startswith("oid "))
    expected=int(next(s.split()[1] for s in lines if s.startswith("size ")))
    blob=common/"lfs/objects"/oid[:2]/oid[2:4]/oid
    if not blob.exists(): missing.append(rel);continue
    if blob.stat().st_size!=expected or hashlib.sha256(blob.read_bytes()).hexdigest()!=oid:
        raise RuntimeError("Local LFS object hash mismatch: "+rel)
    shutil.copyfile(blob,target); total+=expected; copied.append(rel)
report={"copied":copied,"copied_bytes":total,"missing_local_objects":missing,"root":str(ROOT)}
(Path(__file__).parent/"source_materialization.json").write_text(json.dumps(report,indent=2)+"\n")
print("LOCAL_LFS_MATERIALIZE",len(copied),"bytes",total,"missing",len(missing),flush=True)
if missing: print(missing[:15])
