"""Pack the accepted skill-tooltip chrome pieces (Codex imagegen, variant A, user acceptance 2026-10-05) into the
runtime atlas godot/assets/ui/skill_tooltip/skill_tooltip_chrome_atlas_imagegen_v1.png and its manifest.

Run from the repository root:
    py -3 tools/skill_tooltip/pack_skill_tooltip_chrome_atlas.py

Input : docs/art_candidates/skill_tooltip_chrome_20261005/pieces/*.png + codex_manifest.json (source_rect, slice values)
Output: the atlas PNG + skill_tooltip_chrome_atlas_imagegen_v1_manifest.json (piece rects and slice values in atlas px,
        base_per_src for nine-sliced pieces). Copy the printed rects into scripts/hud/skill_tooltip_chrome.gd PIECES.

Pieces are cropped to the manifest source_rect, then resized in premultiplied alpha (no dark fringe) to the size the
4K tooltip needs (scale_factor 2.88). Slice values scale with the same factor.
"""
import json
import sys
from PIL import Image

SRC = "docs/art_candidates/skill_tooltip_chrome_20261005/pieces/"
MANIFEST = "docs/art_candidates/skill_tooltip_chrome_20261005/codex_manifest.json"
OUT = sys.argv[1] if len(sys.argv) > 1 else "godot/assets/ui/skill_tooltip"
VARIANT = "A"
MAX_SCALE = 2.88  # 4K tooltip scale_factor (2160 / 750)

manifest = json.load(open(MANIFEST, encoding="utf-8"))["pieces"]


def crop(piece_key, file_name=None):
    piece = manifest[piece_key]
    x, y, w, h = piece["source_rect"]
    im = Image.open(SRC + (file_name or piece["file"])).convert("RGBA")
    return im.crop((x, y, x + w, y + h)), piece


def resize_premul(im, factor):
    if abs(factor - 1.0) < 1e-6:
        return im
    w = max(1, round(im.width * factor))
    h = max(1, round(im.height * factor))
    return im.convert("RGBa").resize((w, h), Image.LANCZOS).convert("RGBA")


# target base-unit sizes (tooltip px at scale 1) used to choose downscale factors
pieces = {}
images = {}

# frame: keep native (4K tooltip width ~ 320 * 2.88 = 922 px)
frame_im, frame_meta = crop("frame_" + VARIANT)
f_scale = min(1.0, 922.0 / frame_im.width)
frame_im = resize_premul(frame_im, f_scale)
images["frame"] = frame_im
pieces["frame"] = {
    "mode": "v3",
    "top": round(frame_meta["top_cap_px"] * f_scale),
    "bottom": round(frame_meta["bottom_cap_px"] * f_scale),
    "rim": round(frame_meta["side_rim_px"]["left"] * f_scale),
}

# header plate: inner tooltip width 296 base -> 852 px at 4K
head_im, head_meta = crop("header_plate_" + VARIANT)
h_scale = min(1.0, 860.0 / head_im.width)
head_im = resize_premul(head_im, h_scale)
images["header_plate"] = head_im
pieces["header_plate"] = {
    "mode": "v3",
    "top": round(head_meta["top_cap_px"] * h_scale),
    "bottom": round(head_meta["bottom_cap_px"] * h_scale),
}


def nine(key, corner_base, factor):
    im, meta = crop(key)
    im = resize_premul(im, factor)
    m = meta["margins_px"]
    margins = [round(m["left"] * factor), round(m["top"] * factor), round(m["right"] * factor), round(m["bottom"] * factor)]
    images[key] = im
    entry = {"mode": "nine", "margins": margins, "base_per_src": corner_base / max(1, margins[0])}
    return entry, meta


# corners: section plate ~6 base px, preview window ~10 base, keycap ~5 base. Source scaled so 4K draws ~1:1.
pieces["section_plate"], _ = nine("section_plate", 6.0, 6.0 * MAX_SCALE / 72.0)
pieces["preview_window"], window_meta = nine("preview_window", 11.0, 11.0 * MAX_SCALE / 112.0)
pw_factor = 11.0 * MAX_SCALE / 112.0
wx, wy, ww, wh = window_meta["source_rect"]
hx, hy, hw, hh = window_meta["inner_hole_rect"]
# content inset = hole edge distance from the cropped piece edge, in scaled atlas px
pieces["preview_window"]["content_inset"] = [
    round((hx - wx) * pw_factor), round((hy - wy) * pw_factor),
    round(((wx + ww) - (hx + hw)) * pw_factor), round(((wy + wh) - (hy + hh)) * pw_factor),
]
pieces["keycap"], _ = nine("keycap", 5.0, 5.0 * MAX_SCALE / 105.0)

# seal plate: ~22 base tall -> 63 px at 4K
seal_im, seal_meta = crop("seal_plate")
s_scale = 63.0 / seal_im.height
seal_im = resize_premul(seal_im, s_scale)
images["seal_plate"] = seal_im
pieces["seal_plate"] = {
    "mode": "h3",
    "left": round(seal_meta["end_cap_px"]["left"] * s_scale),
    "right": round(seal_meta["end_cap_px"]["right"] * s_scale),
}

# backdrop: inner window ~250 x 76 base -> 720 px at 4K
back = Image.open(SRC + "preview_backdrop.png").convert("RGBA")
b_scale = 760.0 / back.width
images["preview_backdrop"] = resize_premul(back, b_scale)
pieces["preview_backdrop"] = {"mode": "fit"}

for icon in ("icon_qi", "icon_cooldown"):
    im, _ = crop(icon)
    factor = 56.0 / im.height
    images[icon] = resize_premul(im, factor)
    pieces[icon] = {"mode": "fit"}

# shelf packing: frame on the left, everything else stacked in columns to the right
PAD = 4
order = ["header_plate", "preview_backdrop", "preview_window", "section_plate", "seal_plate", "keycap", "icon_qi", "icon_cooldown"]
x0 = images["frame"].width + PAD * 2
cursor_x, cursor_y, row_h = x0, PAD, 0
atlas_w = 2048
placements = {"frame": (PAD, PAD)}
for key in order:
    im = images[key]
    if cursor_x + im.width + PAD > atlas_w:
        cursor_x = x0
        cursor_y += row_h + PAD
        row_h = 0
    placements[key] = (cursor_x, cursor_y)
    cursor_x += im.width + PAD
    row_h = max(row_h, im.height)
atlas_h = max(images["frame"].height + PAD * 2, cursor_y + row_h + PAD)
atlas_h = ((atlas_h + 3) // 4) * 4
atlas = Image.new("RGBA", (atlas_w, atlas_h), (0, 0, 0, 0))
for key, (px, py) in placements.items():
    atlas.alpha_composite(images[key], (px, py))
    w, h = images[key].size
    pieces[key]["rect"] = [px, py, w, h]

name = "skill_tooltip_chrome_atlas_imagegen_v1"
atlas.save(OUT + "/" + name + ".png", optimize=True)
manifest_out = {
    "asset": "res://assets/ui/skill_tooltip/" + name + ".png",
    "generator": "Codex built-in imagegen (image_gen.imagegen), variant A accepted by the user 2026-10-05",
    "source": "docs/art_candidates/skill_tooltip_chrome_20261005/",
    "packer": "tools/skill_tooltip/pack_skill_tooltip_chrome_atlas.py",
    "runtime": "scripts/hud/skill_tooltip_chrome.gd (PIECES), prewarmed by battle_resources core texture specs",
    "size": [atlas_w, atlas_h],
    "pieces": pieces,
}
json.dump(manifest_out, open(OUT + "/" + name + "_manifest.json", "w", encoding="utf-8"), indent=1, ensure_ascii=False)
print(name, atlas.size)
for key, val in pieces.items():
    print(key, val)
