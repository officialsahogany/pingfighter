"""Record source/import integrity and assemble inspected Vulkan cells (no art edits)."""
from pathlib import Path
import hashlib
import json
import re
import shutil

import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[2]
GODOT = REPO / "godot"
RUNTIME = GODOT / "assets/sprites/tower/combat/sanjeok"
CAPTURES = GODOT / ".godot/codex_captures/tower_scripted_event"
QA = HERE / "qa"
manifest = json.loads((HERE / "prepared/manifest.json").read_text(encoding="utf-8"))
source_ids = {
    "attack": "cmtxun52z0001hauubfcp5zgm",
    "walk": "cmtxubzvz000rv1y541vm9p46",
    "idle": "cmtxub8d3000dv1y5gj24pxp1",
    "dash": "cmtxuc1oj000dkyqn6307iebx",
    "stun": "cmtxubprp000nv1y5l3xrerqm",
    "victory": "cmtxuamxw0001kyqn8f257782",
    "defeat": "cmtxubgtc000hv1y5j69a1vtf",
}
receipts = []
total_cells = 0
total_bytes = 0
for sheet in manifest["sheets"]:
    path = RUNTIME / sheet["file"]
    payload = path.read_bytes()
    total_bytes += len(payload)
    assert hashlib.sha256(payload).hexdigest() == sheet["sha256"]
    metadata = path.with_suffix(".png.import").read_text(encoding="utf-8")
    imported_path = re.search(r'^path="res://([^"]+)"', metadata, re.M).group(1)
    imported = GODOT / imported_path
    assert imported.is_file()
    md5_data = imported.with_suffix(".md5").read_text(encoding="utf-8")
    source_md5 = hashlib.md5(payload).hexdigest()
    assert f'source_md5="{source_md5}"' in md5_data
    assert 'compress/mode=0' in metadata and 'mipmaps/generate=false' in metadata
    im = Image.open(path).convert("RGBA")
    cols, rows = sheet["grid"]
    assert im.size == (cols * 256, rows * 256)
    for i in range(cols * rows):
        x, y = i % cols * 256, i // cols * 256
        alpha = np.asarray(im.crop((x, y, x + 256, y + 256)))[:, :, 3]
        if i < sheet["frame_count"]:
            assert alpha.max() > 0
            assert not any(np.any(edge > 8) for edge in [alpha[0], alpha[-1], alpha[:, 0], alpha[:, -1]])
            total_cells += 1
        else:
            assert not np.any(alpha)
    receipts.append({**sheet, "autosprite_sheet_id": source_ids[sheet["state"]],
                     "source_md5": source_md5, "import_source_match": True,
                     "ctex_materialized": True, "edge_clipping": False})
assert total_cells == 64
font = ImageFont.truetype("C:/Windows/Fonts/malgun.ttf", 13)
states = ["idle", "walk", "attack", "dash", "stun", "victory", "defeat"]
montage = Image.new("RGB", (190 * 8, 155 * 8), "#222831")
draw = ImageDraw.Draw(montage)
cell_hashes = {}
row = 0
for state in states:
    count = 16 if state == "walk" else 8
    frames = []
    for i in range(count):
        path = CAPTURES / "sanjeok_cells" / f"{state}_{i:02d}.png"
        image = Image.open(path).convert("RGB")
        assert image.size == (760, 750)
        cell_hashes[path.name] = hashlib.sha256(path.read_bytes()).hexdigest()
        crop = image.crop((280, 50, 470, 185))
        col, local_row = i % 8, i // 8
        montage.paste(crop, (col * 190, (row + local_row) * 155 + 20))
        draw.text((col * 190 + 5, (row + local_row) * 155), f"{state} {i:02d}", fill="white", font=font)
        frames.append(crop.resize((380, 270), Image.Resampling.NEAREST))
    if state == "attack":
        frames[0].save(QA / "attack_vulkan_preview.gif", save_all=True, append_images=frames[1:],
                       duration=60, loop=0, disposal=2)
    row += 2 if state == "walk" else 1
montage.save(QA / "runtime_all_cells.png")
for name in ["sanjeok_battle.png", "sanjeok_combat_attack.png", "sanjeok_scoreboard.png", "sanjeok_restored_scoreboard.png"]:
    shutil.copy2(CAPTURES / name, QA / name)
acceptance = {
    "status": "promoted_local_uncommitted",
    "source": "AutoSprite MCP",
    "source_character_id": "cmtxu7tjr000so1hq8l0dncl0",
    "attack_workflow_id": "wf_f8a9e056-0ccf-444f-ab74-fdb4b9a8cd09",
    "generation_credits_used": 80,
    "runtime_path": "res://assets/sprites/tower/combat/sanjeok/",
    "png_bytes": total_bytes,
    "rgba_gpu_mib_no_mipmaps": 17.5,
    "cells": total_cells,
    "sheets": receipts,
    "vulkan_capture_sha256": cell_hashes,
    "note": "Vulkan state/frame forcing verifies visuals; GIF cadence is a preview, not a measured gameplay timing trace.",
}
(HERE / "runtime_acceptance.json").write_text(json.dumps(acceptance, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
print(f"sanjeok_acceptance: sheets={len(receipts)} cells={total_cells} import_md5_match=7 edge_clipping=0 vulkan_cells={len(cell_hashes)}")
