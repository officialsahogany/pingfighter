#!/usr/bin/env python3
"""Pack the lively frontal Hongryun AutoSprite takes into Stage 5 battle sheets.

Every motion was rendered by AutoSprite (character cmuidieos000hixmuy0ou8x96)
from the same "Front Step Anchor" first frame, 32 native 512px frames per take.
This tool only selects frames, keeps each 512px cell exactly where AutoSprite
placed it (one fixed transform, no per-frame recentering), fades detached
sparks near the cell border, and repacks eight frames into a 4x2 sheet.
"""

from __future__ import annotations

import argparse
import hashlib
import json
from io import BytesIO
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, PngImagePlugin

ROOT = Path(__file__).resolve().parents[2]
CANDIDATE = ROOT / "docs/art_candidates/hongryun_lively_20260926"
RAW = CANDIDATE / "raw"
DEST = ROOT / "godot/assets/sprites/stage5"
CELL = 512
COLS = 4
ROWS = 2
FRAME_COUNT = COLS * ROWS
EDGE_FEATHER_PX = 18
# Feet line and horizontal centre shared by every take (the anchor pose).
GROUND_ANCHOR = (256, 433)

# role -> (raw take, AutoSprite spritesheet id, native frame picks)
ROLES = {
    "walk": ("march_b_raw", "cmuidrkas000d2cll0fngyt67", (2, 4, 6, 7, 9, 10, 12, 14)),
    "idle": ("idle_raw", "cmuidwah20006ccja330nph3c", (6, 8, 10, 12, 20, 22, 24, 26)),
    "hit": ("strike_frontal", "cmuidr8r400012cllj1lfq92e", (8, 9, 11, 13, 14, 15, 16, 17)),
    "attack": ("throw_raw", "cmuidwaoc0008kpld1m6egcnn", (16, 17, 18, 19, 20, 22, 24, 27)),
    "dash_right": ("dash_right", "cmuidm5oo001113y7cs0ep9s3", (6, 7, 8, 9, 12, 22, 28, 30)),
    "dash_left": ("dash_left_retry", "cmuidrc3000052cllvamkc48f", (4, 7, 8, 11, 14, 18, 21, 22)),
    "turn": ("twirl", "cmuidm4cu000612c0y8b0p8te", (5, 6, 8, 10, 12, 14, 18, 22)),
}


def read_take(stem: str) -> list[Image.Image]:
    sheet = Image.open(RAW / f"{stem}_sheet.png").convert("RGBA")
    atlas = json.loads((RAW / f"{stem}_atlas.json").read_text(encoding="utf-8"))["frames"]
    frames = []
    for key in sorted(atlas, key=int):
        spec = atlas[key]
        x, y, w, h = (int(spec[k]) for k in ("x", "y", "w", "h"))
        if (w, h) != (CELL, CELL):
            raise ValueError(f"{stem}: frame {key} is {w}x{h}, expected {CELL}")
        frames.append(sheet.crop((x, y, x + w, y + h)))
    if len(frames) != 32:
        raise ValueError(f"{stem}: expected 32 native frames, got {len(frames)}")
    return frames


def edge_feather_mask() -> np.ndarray:
    ramp = np.ones(CELL, dtype=np.float32)
    t = np.clip(np.arange(CELL, dtype=np.float32) / EDGE_FEATHER_PX, 0.0, 1.0)
    smooth = t * t * t * (t * (t * 6.0 - 15.0) + 10.0)
    ramp = np.minimum(smooth, smooth[::-1])
    return np.minimum.outer(ramp, ramp)


FEATHER = edge_feather_mask()


def feather_cell(frame: Image.Image) -> Image.Image:
    data = np.asarray(frame, dtype=np.float32).copy()
    data[:, :, 3] *= FEATHER
    return Image.fromarray(np.clip(np.rint(data), 0, 255).astype(np.uint8))


def edge_alpha_count(frame: Image.Image) -> int:
    alpha = np.asarray(frame)[:, :, 3]
    return int((alpha[0] > 8).sum() + (alpha[-1] > 8).sum() + (alpha[:, 0] > 8).sum() + (alpha[:, -1] > 8).sum())


def alpha_bbox(frame: Image.Image) -> list[int]:
    alpha = np.asarray(frame)[:, :, 3]
    ys, xs = np.where(alpha > 64)
    return [int(xs.min()), int(ys.min()), int(xs.max()), int(ys.max())]


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--dest", type=Path, default=DEST, help="output folder for the packed sheets")
    dest: Path = parser.parse_args().dest
    dest.mkdir(parents=True, exist_ok=True)
    manifest: dict = {
        "autosprite_character_id": "cmuidieos000hixmuy0ou8x96",
        "anchor_pose_id": "cmuidj0770003evm7owosown0",
        "cell_size": CELL,
        "grid": [COLS, ROWS, FRAME_COUNT],
        "ground_anchor": list(GROUND_ANCHOR),
        "edge_feather_px": EDGE_FEATHER_PX,
        "sheets": {},
    }
    thumb = 128
    board = Image.new("RGB", (FRAME_COUNT * thumb, len(ROLES) * (thumb + 16)), "#241e27")
    draw = ImageDraw.Draw(board)
    for row, (role, (stem, sheet_id, picks)) in enumerate(ROLES.items()):
        if len(picks) != FRAME_COUNT:
            raise ValueError(f"{role}: needs {FRAME_COUNT} picks")
        native = read_take(stem)
        sheet = Image.new("RGBA", (CELL * COLS, CELL * ROWS))
        boxes = []
        for index, source_index in enumerate(picks):
            cell = feather_cell(native[source_index])
            if edge_alpha_count(cell):
                raise ValueError(f"{role}: frame {source_index} still touches the cell edge")
            sheet.alpha_composite(cell, ((index % COLS) * CELL, (index // COLS) * CELL))
            boxes.append(alpha_bbox(cell))
            small = cell.resize((thumb, thumb), Image.Resampling.LANCZOS)
            x, y = index * thumb, row * (thumb + 16)
            board.paste(small, (x, y), small)
            draw.text((x + 3, y + thumb + 1), f"{role} {index}:{source_index}", fill="#f3e6d0")
        path = dest / f"stage5_hongryun_boss_{role}_lively_v1_4x2.png"
        encoded = BytesIO()
        info = PngImagePlugin.PngInfo()
        info.add_text("source", f"autosprite:{sheet_id}")
        sheet.save(encoded, format="PNG", optimize=True, pnginfo=info)
        payload = encoded.getvalue()
        if not path.exists() or path.read_bytes() != payload:
            path.write_bytes(payload)
        manifest["sheets"][role] = {
            "raw_take": f"raw/{stem}_sheet.png",
            "autosprite_spritesheet_id": sheet_id,
            "native_frames": list(picks),
            "output": f"godot/assets/sprites/stage5/{path.name}",
            "sha256": hashlib.sha256(payload).hexdigest().upper(),
            "alpha_bboxes_xyxy": boxes,
        }
    board.save(CANDIDATE / "hongryun_lively_motion_contact_v1.png")
    (CANDIDATE / "hongryun_lively_runtime_manifest_v1.json").write_text(
        json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8"
    )
    print("HONGRYUN_LIVELY_SHEETS_OK " + " ".join(ROLES))


if __name__ == "__main__":
    main()
