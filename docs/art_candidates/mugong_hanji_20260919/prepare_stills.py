"""Authorized alpha cleanup and deterministic source-size preparation. No repainting."""
import json, hashlib
from pathlib import Path
import numpy as np
from PIL import Image
ROOT=Path(__file__).resolve().parent
sha=lambda p:hashlib.sha256(Path(p).read_bytes()).hexdigest()
data=json.loads((ROOT/"manifest.json").read_text(encoding="utf-8"))
edits={e["id"]:e for e in json.loads((ROOT/"revision2_sources.json").read_text(encoding="utf-8"))["edits"]}
out=ROOT/"prepared"; out.mkdir(exist_ok=True)
entries=[]
for e in data["entries"]:
    src=Path(edits[e["id"]]["output"]) if e["id"] in edits else ROOT/e["candidate"]
    a=np.array(Image.open(src).convert("RGBA"))
    original=a.copy()
    residue=(a[:,:,3]>0)&(a[:,:,3]<=2)
    a[residue]=0
    a[a[:,:,3]==0,:3]=0
    # Real painted edge and all visible pigment pixels are unchanged.
    visible=original[:,:,3]>2
    assert np.array_equal(a[visible],original[visible])
    clean=Image.fromarray(a)
    master=out/(e["id"]+"_clean_master.png"); clean.save(master)
    sizes=sorted(set([512]+e["static_target_size"][:1]))
    variants={}
    for size in sizes:
        im=clean.convert("RGBa").resize((size,size),Image.Resampling.LANCZOS).convert("RGBA")
        q=np.array(im); q[q[:,:,3]<=2]=0
        im=Image.fromarray(q)
        dst=out/(e["id"]+"_"+str(size)+".png"); im.save(dst)
        assert all(im.getpixel(c)[3]==0 for c in [(0,0),(size-1,0),(0,size-1),(size-1,size-1)])
        assert im.getpixel((size//2,size//2))[3]>=243
        variants[str(size)]={"path":str(dst),"sha256":sha(dst)}
    entries.append({"id":e["id"],"name":e["name"],"source":str(src),"source_sha256":sha(src),
        "clean_master":str(master),"clean_master_sha256":sha(master),
        "removed_residual_pixels":int(residue.sum()),"max_removed_alpha":2,
        "visible_pixels_unchanged":True,"variants":variants,
        "runtime_static_path":e["static_source"],"runtime_sheet_path":e["sheet_source"],
        "runtime_static_size":e["static_target_size"][0],"frames":e["sheet_frames"],
        "frame_interval_msec":e["frame_interval_msec"],"sheet_size":e.get("sheet_size"),
        "static_review":"17 approved; two corrections per user review executed"})
(ROOT/"prepared_manifest.json").write_text(json.dumps({"postprocess":"alpha<=2 ->0; premultiplied Lanczos resize; no RGB repaint or procedural animation","entries":entries},ensure_ascii=False,indent=2)+"\n",encoding="utf-8")
print("HANJI_PREPARED: ok entries=19 corners=0 centers>=0.95 visible_source_pixels_preserved")
