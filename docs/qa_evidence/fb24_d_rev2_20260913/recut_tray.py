"""Deterministic v1b recut of the approved FB24 D tray; no new painted pixels."""
from pathlib import Path
import hashlib
import json
from PIL import Image

ROOT = Path(__file__).resolve().parents[3]
ASSETS = ROOT / "godot/assets/ui/hud/fb24_d"
SOURCE = ASSETS / "boss_skill_card_tray_imagegen_v1.png"
OUTPUT = ASSETS / "boss_skill_card_tray_imagegen_v1b.png"
assert hashlib.sha256(SOURCE.read_bytes()).hexdigest() == "2299c95a1b9823697e1b52c074abcae505e4555e20872aa995ec9e777e8bb9c8"
im = Image.open(SOURCE).convert("RGBA")
assert im.size == (761, 1354)
out = Image.new("RGBA", (638, 816))
pieces = []


def paste(name, source, target):
    x, y, w, h = target
    part = im.crop(source).resize((w, h), Image.Resampling.LANCZOS)
    out.alpha_composite(part, (x, y))
    pieces.append(dict(name=name, source_xyxy=source, target_xywh=target))


# Inner quiet well, unornamented vertical brass and the innermost cap rules.
paste("quiet_well", (104, 444, 654, 944), (44, 88, 550, 640))
paste("left_inner_rail", (52, 450, 96, 944), (0, 88, 44, 640))
paste("right_inner_rail", (665, 450, 709, 944), (594, 88, 44, 640))
paste("top_inner_rule", (214, 145, 557, 160), (0, 73, 638, 15))
paste("bottom_inner_rule", (213, 1198, 560, 1216), (0, 728, 638, 18))
paste("top_flower", (276, 0, 487, 146), (266, 0, 106, 73))
paste("bottom_flower", (276, 1209, 487, 1354), (268, 744, 102, 70))
out.save(OUTPUT)
digest = lambda p: hashlib.sha256(p.read_bytes()).hexdigest()
manifest = {
    "asset_id": "boss_skill_card_tray_imagegen_v1b",
    "approval": {"feedback_batch": "feedback24_d_rev2", "status": "approved_source_recut_candidate"},
    "approved_source": {"path": "res://assets/ui/hud/fb24_d/boss_skill_card_tray_imagegen_v1.png", "sha256": digest(SOURCE),
                        "original_candidate": "docs/art_candidates/feedback24_d/d1_boss_tray_v1_source.png"},
    "runtime_texture": {"path": "res://assets/ui/hud/fb24_d/" + OUTPUT.name, "size": list(out.size), "sha256": digest(OUTPUT)},
    "coordinate_contract": {"rect_format": "xywh", "grid": [1, 1, 1], "nine_patch_x": [0, 44, 594, 638],
                            "nine_patch_y": [0, 88, 728, 816], "content": [44, 88, 550, 640],
                            "alpha_bbox_xyxy": list(out.getbbox()), "side_per_card_width": 0.08,
                            "cap_per_unfitted_card_width": 0.16, "runtime_scale": "fixed caps and corner flowers; stretch quiet well and brass rails"},
    "recut_pieces": pieces,
    "runtime_contract": {"label_policy": "live_runtime_text_only", "hot_path_load": False},
    "import_policy": {"compress_mode": 0, "fix_alpha_border": True, "mipmaps_generate": False},
}
OUTPUT.with_name(OUTPUT.stem + "_manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
assert all(out.getpixel(p)[3] == 0 for p in [(0,0),(637,0),(0,815),(637,815)])
print("FB24_D_RECUT_OK", out.size, digest(OUTPUT))
