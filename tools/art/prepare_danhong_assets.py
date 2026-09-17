"""Deterministic AutoSprite slicing, alpha cleanup, and fixed-transform export.

No motion synthesis or per-frame recentering. Source atlas coordinates are the
authority; each body motion receives the same transform as the canonical idle.
"""
from __future__ import annotations

import hashlib
import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
CANDIDATE = ROOT / "docs/art_candidates/stage5_danhong"
SOURCE = CANDIDATE / "source"
OUT = ROOT / "godot/assets/sprites/stage5/danhong"
QA = CANDIDATE / "qa"
CELL = (384, 512)


def load_cells(name: str) -> list[Image.Image]:
    atlas = json.loads((SOURCE / f"{name}.atlas.json").read_text(encoding="utf-8"))
    image = Image.open(SOURCE / f"{name}.png").convert("RGBA")
    frames = atlas["frames"]
    cells = []
    for key in sorted(frames, key=int):
        entry = frames[key]
        box = (entry["x"], entry["y"], entry["x"] + entry["w"], entry["y"] + entry["h"])
        if box[2] > image.width or box[3] > image.height:
            raise ValueError(f"{name}: atlas exceeds actual image")
        cells.append(image.crop(box))
    return cells


def sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def save_sheet(name: str, cells: list[Image.Image], cols: int) -> dict:
    if not cells:
        raise ValueError(name)
    size = cells[0].size
    rows = (len(cells) + cols - 1) // cols
    sheet = Image.new("RGBA", (size[0] * cols, size[1] * rows))
    edge_count = 0
    bboxes = []
    for index, cell in enumerate(cells):
        if cell.size != size:
            raise ValueError("mixed cell size")
        alpha = np.asarray(cell.getchannel("A"))
        edge_count += int(np.count_nonzero(alpha[0]) + np.count_nonzero(alpha[-1]) + np.count_nonzero(alpha[:, 0]) + np.count_nonzero(alpha[:, -1]))
        bboxes.append(cell.getbbox())
        sheet.alpha_composite(cell, ((index % cols) * size[0], (index // cols) * size[1]))
    if edge_count:
        raise ValueError(f"{name}: {edge_count} alpha pixels touch cell borders")
    path = OUT / f"danhong_{name}_autosprite_v1.png"
    sheet.save(path)
    return {"path": "res://" + path.relative_to(ROOT / "godot").as_posix(), "cols": cols, "rows": rows, "frames": len(cells), "cell": size, "alpha_bboxes": bboxes, "edge_alpha_count": edge_count, "sha256": sha(path)}


def preview(name: str, cells: list[Image.Image]) -> None:
    # QA only: show every cell at gameplay size on a dark background, plus 2x.
    image = Image.new("RGB", (len(cells) * 156, 390), "#1b2028")
    draw = ImageDraw.Draw(image)
    for index, cell in enumerate(cells):
        small = cell.resize((132, 176), Image.Resampling.NEAREST)
        image.paste(small, (index * 156 + 12, 22), small)
        draw.text((index * 156 + 12, 3), f"{name} {index + 1}", fill="white")
        box = cell.getbbox()
        if box:
            close = cell.crop(box)
            close.thumbnail((145, 174), Image.Resampling.NEAREST)
            image.paste(close, (index * 156 + (156 - close.width) // 2, 210), close)
    image.save(QA / f"{name}_all_frames.png")


def clean_static(name: str, target: tuple[int, int]) -> dict:
    image = Image.open(SOURCE / f"{name}_autosprite_v1.png").convert("RGBA")
    pixels = np.array(image)
    rgb = pixels[:, :, :3].astype(np.int16)
    # The preview's pure white includes the seal's enclosed center. The paper
    # itself is ivory and remains opaque; validate it in the dark QA preview.
    white = (rgb.min(axis=2) >= 242) & ((rgb.max(axis=2) - rgb.min(axis=2)) <= 14)
    pixels[white, 3] = 0
    pixels[pixels[:, :, 3] == 0, :3] = 0
    clean = Image.fromarray(pixels)
    box = clean.getbbox()
    if box is None:
        raise ValueError(f"empty {name}")
    crop = clean.crop(box)
    crop.thumbnail((target[0] - 8, target[1] - 8), Image.Resampling.NEAREST)
    cell = Image.new("RGBA", target)
    cell.alpha_composite(crop, ((target[0] - crop.width) // 2, (target[1] - crop.height) // 2))
    result = save_sheet(name, [cell], 1)
    result["source"] = str((SOURCE / f"{name}_autosprite_v1.png").relative_to(ROOT)).replace("\\", "/")
    result["source_sha256"] = sha(SOURCE / f"{name}_autosprite_v1.png")
    preview(name, [cell])
    return result


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    QA.mkdir(parents=True, exist_ok=True)
    source_manifest = json.loads((CANDIDATE / "source_manifest.json").read_text(encoding="utf-8"))
    anchor = load_cells("walk_front_v2")
    bboxes = [cell.getbbox() for cell in anchor]
    if any(box is None for box in bboxes):
        raise ValueError("empty idle frame")
    reference_height = max(box[3] for box in bboxes) - min(box[1] for box in bboxes)
    scale = 256.0 / reference_height
    reference_baseline = max(box[3] for box in bboxes)
    outputs = {}
    for motion in ["idle", "walk_left", "walk_right", "attack", "dash", "victory", "defeat", "stun", "cast"]:
        source_name = "walk_front_v2" if motion == "idle" else ("walk_v4" if motion.startswith("walk_") else (motion + "_padded" if motion in ["attack", "dash", "victory", "cast"] else motion))
        cells = load_cells(source_name)
        selected_indices = list(range(len(cells)))
        if motion.startswith("walk_"):
            # Chronological extraction of front-facing generated key poses.
            # Never synthesize an in-between or reverse the source animation.
            selected_indices = [0, 2, 5, 6, 8, 9, 12, 15]
            cells = [cells[index] for index in selected_indices]
        if len(cells) != 8 or any(cell.size != (512, 512) for cell in cells):
            raise ValueError(f"{motion}: expected eight 512x512 source cells")
        converted = []
        motion_cell = (448, 512) if motion == "dash" else CELL
        source_padding_ratio = 1.5 if source_name.endswith("_padded") else 1.0
        family_scale = scale * source_padding_ratio
        family_baseline = 256 + (reference_baseline - 256) / source_padding_ratio
        for cell in cells:
            resized = cell.resize((round(cell.width * family_scale), round(cell.height * family_scale)), Image.Resampling.NEAREST)
            dest = Image.new("RGBA", motion_cell)
            dest.alpha_composite(resized, (round(motion_cell[0] * 0.5 - 256 * family_scale), round(410 - family_baseline * family_scale)))
            converted.append(dest)
        result = save_sheet(motion, converted, 4)
        result["source"] = source_manifest[source_name]
        result["source_sha256"] = sha(SOURCE / f"{source_name}.png")
        result["shared_fixed_transform"] = {"scale": family_scale, "source_anchor": [256, family_baseline], "target_anchor": [motion_cell[0] // 2, 410], "source_padding_ratio": source_padding_ratio}
        result["source_frame_indices"] = selected_indices
        if motion.startswith("walk_"):
            result["direction_policy"] = "same neutral front-facing walk for both lateral directions; never mirrored"
        outputs[motion] = result
        preview(motion, converted)
    # Offline portrait crop of the same accepted AutoSprite identity.
    portrait = anchor[0].crop((180, 0, 395, 215)).resize((256, 256), Image.Resampling.NEAREST)
    portrait.save(OUT / "danhong_portrait_autosprite_v1.png")
    outputs["portrait"] = {"path": "res://assets/sprites/stage5/danhong/danhong_portrait_autosprite_v1.png", "cols": 1, "rows": 1, "frames": 1, "cell": [256, 256], "source": "walk_front_v2 frame 0 crop [180,0,395,215]", "sha256": sha(OUT / "danhong_portrait_autosprite_v1.png")}
    for name, target in [("talisman", (96, 160)), ("seal", (256, 256))]:
        outputs[name] = clean_static(name, target)
    flames = load_cells("flame")
    if len(flames) != 16:
        raise ValueError("flame requires 16 source frames")
    safe_flames = []
    for cell in flames:
        inset = cell.resize((224, 224), Image.Resampling.NEAREST)
        safe = Image.new("RGBA", (256, 256))
        safe.alpha_composite(inset, (16, 16))
        safe_flames.append(safe)
    outputs["flame"] = save_sheet("flame", safe_flames, 4)
    outputs["flame"]["source"] = source_manifest["flame"]
    preview("flame", safe_flames)
    manifest = {"boss_id": "danhong", "stage": 5, "generator": "AutoSprite MCP", "body_draw_canvas": [132, 176], "dash_draw_canvas": [154, 176], "body_height_target_game_units": 88, "body_size_reference": "Menhera body class", "runtime_import": "VRAM compressed, no mipmaps, max atlas 1792x1024", "assets": outputs}
    path = OUT / "danhong_assets_manifest.json"
    path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    for asset in outputs.values():
        import_path = ROOT / "godot" / (asset["path"].removeprefix("res://") + ".import")
        if not import_path.exists():
            import_path.write_text('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[deps]\n\nsource_file="' + asset["path"] + '"\n\n[params]\n\ncompress/mode=2\ncompress/high_quality=true\nmipmaps/generate=false\nprocess/fix_alpha_border=true\nprocess/premult_alpha=false\nprocess/size_limit=0\n', encoding="utf-8")
    print(json.dumps({"assets": len(outputs), "manifest": str(path), "body_scale": scale, "edge_alpha_count": 0}))


if __name__ == "__main__":
    main()
