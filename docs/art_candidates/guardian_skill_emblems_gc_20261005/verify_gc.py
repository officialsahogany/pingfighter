"""Offline verification of the GC candidate and the runtime asset contract."""
import hashlib, json, pathlib
from PIL import Image
ROOT = pathlib.Path(__file__).resolve().parent
PROJECT = ROOT.parents[2] / "godot"
checks = 0

def require(ok, label):
    global checks
    assert ok, label
    checks += 1

def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def bbox(image):
    x0, y0, x1, y1 = image.getchannel("A").getbbox()
    return [x0, y0, x1-x0, y1-y0]

def main():
    manifest = json.loads((ROOT / "manifest.json").read_text(encoding="utf-8"))
    runtime = json.loads((PROJECT / "assets/sprites/hud/guardian_skill_emblems/guardian_skill_emblem_manifest.json").read_text(encoding="utf-8"))
    gb = json.loads((ROOT / "reference/gb_manifest.json").read_text(encoding="utf-8"))
    for key, item in manifest["assets"].items():
        path = ROOT / item["file"]
        im = Image.open(path)
        require(im.mode == "RGBA" and im.size == (256,256), key+" format")
        require(sha(path) == item["sha256"], key+" final hash")
        box = bbox(im)
        require(box == item["alpha_bbox"], key+" bbox")
        require(.85 <= max(box[2:])/256 <= .90, key+" occupancy")
        require(max(abs(box[0]+box[2]/2-128),abs(box[1]+box[3]/2-128)) <= 2, key+" center")
        require(not any(0 < a <= 12 for a in im.getchannel("A").getdata()), key+" cleaned alpha")
        original = item["original"]
        require(sha(ROOT/original["file"]) == original["sha256"], key+" preserved original")
        if "previous_original" in item:
            prior = item["previous_original"]
            require(sha(ROOT/prior["file"]) == prior["sha256"], key+" previous raw")
        require(item["user_accepted"] is False and runtime["assets"][key]["user_accepted"] is False, key+" pending")
        require(sha(ROOT/"reference"/path.name.replace("_v2.png","_v1.png")) == gb["assets"][key]["sha256"], key+" v1 preserved")
    require(len(runtime["assets"]) == 25, "25 IDs")
    require(sum(a["user_accepted"] for a in runtime["assets"].values()) == 23, "23 accepted")
    for key,item in runtime["assets"].items():
        path = PROJECT / item["res_path"].removeprefix("res://")
        im = Image.open(path)
        require(sha(path) == item["sha256"], key+" runtime hash")
        require(im.mode == "RGBA" and im.size == (256,256), key+" runtime format")
        require(bbox(im) == item["alpha_bbox"], key+" runtime bbox")
        if item["user_accepted"]:
            require(item["sha256"] == gb["assets"][key]["sha256"], key+" accepted bytes")
    plate = runtime["plate"]
    require(sha(PROJECT/plate["res_path"].removeprefix("res://")) == plate["sha256"], "plate hash")
    require(plate["sha256"] == sha(ROOT/"reference/guardian_skill_emblem_plate_navy_gold_v1.png"), "plate unchanged")
    require(len(list((PROJECT/"assets/sprites/hud/guardian_skill_emblems").glob("*.png"))) == 24, "24 active new PNGs")
    require(len(list((ROOT/"review").glob("*.png"))) == 10, "10 review boards")
    result = {"status":"PASS", "checks":checks, "new_runtime_pngs":24, "ids":25, "accepted_symbols":23, "pending_gc":2}
    (ROOT/"offline_verification.json").write_text(json.dumps(result,indent=2)+"\n",encoding="utf-8")
    print("GC_OFFLINE_VERIFICATION", json.dumps(result))

if __name__ == "__main__":
    main()
