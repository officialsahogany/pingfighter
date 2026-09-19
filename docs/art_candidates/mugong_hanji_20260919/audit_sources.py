"""Read-only candidate metrics, reference hashes, and comparison manifest."""
import hashlib, json
from pathlib import Path
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent
MAIN = Path("D:/main/bosspong")
def sha(p):
    return hashlib.sha256(Path(p).read_bytes()).hexdigest()
sources = json.loads((ROOT / "sources.json").read_text(encoding="utf-8"))
plan = json.loads(Path("D:/codex_tmp/mugong_style_audit_20260919/production_plan_draft.json").read_text(encoding="utf-8-sig"))
lookup = {e["id"]: e for e in plan["entries"]}
entries=[]
for s in sources["entries"]:
    e = dict(lookup[s["id"]])
    e["status"] = "static_silhouette_review_pending"
    e["conditional_on_person_rule_b"] = False
    e["approved_motif"] = e.pop("motif_proposal").replace("Conditional option B only: ", "")
    e["approved_frame"] = e.pop("proposed_frame")
    path = Path(s["output"])
    a = np.array(Image.open(path).convert("RGBA"))
    h,w = a.shape[:2]
    yy,xx = np.indices((h,w))
    radius = np.hypot(xx-(w-1)/2, yy-(h-1)/2)/(w/2)
    alpha = a[:,:,3]
    corner = [int(alpha[y,x]) for y,x in [(0,0),(0,w-1),(h-1,0),(h-1,w-1)]]
    outside = radius > .98
    paper = (radius > .79)&(radius < .87)&(alpha>242)&(a[:,:,0]>a[:,:,2]*1.1)
    lum = a[:,:,:3].astype(float) @ [0.2126,0.7152,0.0722]
    e.update({
        "source": str(path).replace("\\","/"),
        "candidate": path.name, "sha256": sha(path),
        "generator_source": s["source"], "generator_sha256":sha(s["source"]),
        "prompt": "prompts/"+e["id"]+".txt",
        "prompt_sha256":sha(ROOT/"prompts"/(e["id"]+".txt")),
        "size":[w,h],"mode":"RGBA",
        "corner_alpha":corner,"center_alpha":int(alpha[h//2,w//2]),
        "outside_98pct_max_alpha":int(alpha[outside].max()),
        "outside_98pct_nonzero_pixels":int((alpha[outside]>0).sum()),
        "near_transparent_pixels_alpha_1_2":int(((alpha>0)&(alpha<=2)).sum()),
        "paper_annulus_sample_median_rgb":np.median(a[:,:,:3][paper],axis=0).round(1).tolist(),
        "inner_luma_p05_p50_p95":np.percentile(lum[(radius<.7)&(alpha>242)],[5,50,95]).round(1).tolist(),
        "raw_copy_exact":sha(path)==sha(s["source"]),
        "static_target_size":([128,128] if e["frame_interval_msec"]==250 else [512,512] if e["sheet_frames"] else [256,256]),
        "size_preparation_pending":True,
        "external_alpha_cleanup_pending":bool((alpha[outside]>0).any())
    })
    old=MAIN/"godot"/e["static_source"].removeprefix("res://")
    e["old_static_source"]=str(old).replace("\\","/")
    e["old_static_current_sha256"]=sha(old)
    e["old_source_matches_audit"]=sha(old)==e["static_sha256"]
    e["old_sheet_source"]=""
    if e["sheet_source"]:
        sp=MAIN/"godot"/e["sheet_source"].removeprefix("res://")
        e["old_sheet_source"]=str(sp).replace("\\","/")
        e["old_sheet_current_sha256"]=sha(sp)
    entries.append(e)
refs = [
    ("wash_extension","docs/art_candidates/mugong_wash_20260919/extension_gear_mugong_icon_wash_v1.png"),
    ("wash_blade","docs/art_candidates/mugong_wash_20260919/blade_amp_mugong_icon_wash_v1.png"),
    ("chosik_cleanse","docs/art_candidates/chosik_unified_20260918/smasher_cleanse_skill_orb_watercolor_unified_v1.png"),
    ("chosik_soul","docs/art_candidates/chosik_unified_20260918/soul_summon_art_skill_orb_watercolor_unified_v1.png"),
]
result={
  "phase":"static_silhouette_review", "base":sources["base"],
  "static_count":len(entries), "sheet_count_produced":0,
  "sheet_count_after_static_approval":9, "main_tree_edited":False,
  "runtime_promoted":False, "entries":entries,
  "references":[{"id":i,"source":str(MAIN/p).replace("\\","/"),"sha256":sha(MAIN/p)} for i,p in refs],
  "note":"Raw imagegen RGBA is preserved. Tiny residual alpha and final source-size preparation remain before promotion. Metrics are not a watercolor style percentage."
}
(ROOT/"manifest.json").write_text(json.dumps(result,ensure_ascii=False,indent=2)+"\n",encoding="utf-8")
assert len(entries)==19 and all(e["raw_copy_exact"] for e in entries)
assert all(e["center_alpha"]>=243 for e in entries)
print("STATIC_SOURCE_AUDIT: source_proof_ok count=19 copies_exact=19 centers_ge_0.95=19")
print("corners_clear",sum(e["corner_alpha"]==[0,0,0,0] for e in entries))
print("external_alpha_cleanup_pending",sum(e["external_alpha_cleanup_pending"] for e in entries))
print("old_sources_match",sum(e["old_source_matches_audit"] for e in entries))
if any(e["external_alpha_cleanup_pending"] or e["corner_alpha"]!=[0,0,0,0] for e in entries):
    print("STATIC_PROMOTION_ALPHA_GATE: FAIL residual alpha=1/255; silhouette review candidates only")
    raise SystemExit(1)
