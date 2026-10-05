#!/usr/bin/env python3
"""Pack the painted-chibi Mukseon (floor 7 boss, runtime variant `akamu_rigo`) AutoSprite takes into high-frame battle sheets.

Boss standard (user decision 2026-10-05; docs/art/art_direction.md "보스 캐릭터 기준",
docs/sprites/boss_sprite_runtime_contract.md "High-Frame Boss Standard"): the 2026-09-25
watercolor Mukseon (realistic proportions, 8 cells per motion) is redrawn as a painted chibi
that keeps the black veil (gate A choice "A 복면 유지"). The first chibi repaint kept the old
watercolor face (small almond eyes, eyelid and lash detail, fine hair strands, no outline); after
the user's "얼굴이 좀 너무 사실적이지 않나" gate B restyled only the head (big glossy eyes with
crimson irises and upturned corners, solid hair masses, bold ink outline; choice "B2 또렷한 눈").
That pose, keyed and uploaded with the same placement as before, is AutoSprite character
cmuv0eu08000712ep5rwjwri5; its uploaded "Original" pose is the front-step anchor every take starts from.

Frames come only from the full-frame RGBA re-export (`regenerate_spritesheet`, MAX frame size,
MAX frames, compression "none", removeBg "ultra"). The default palette export is never a frame
source (boss_sheet_color_gate.py). Each motion keeps every distinct native frame of its chosen
span; every frame keeps the position AutoSprite gave it (one camera, one scale, no per-frame
recentering), detached sparks fade near the camera border, and each frame is scaled to a 320px
runtime cell. Key-pose takes that AutoSprite framed higher than the anchor camera are moved
straight onto the anchor's ground line (`ground` modes below).

The raw re-export is not committed. Point --raw at it (default: the candidate folder's
raw_native/). Each take needs `<stem>_sheet.png` and `<stem>_atlas.json`.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import math
import sys
from io import BytesIO
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, PngImagePlugin

sys.path.insert(0, str(Path(__file__).resolve().parent))
import boss_sheet_color_gate as color_gate  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
CANDIDATE = ROOT / "docs/art_candidates/mukseon_chibi_highframe_20261005"
RAW = CANDIDATE / "raw_native"
DEST = ROOT / "godot/assets/sprites/bosses/stage7_mukseon"
OUTPUT_VERSION = 2
RUNTIME_CELL = 320
MAX_COLUMNS = 8
EDGE_FEATHER_FRACTION = 18.0 / 512.0
CHARACTER_ID = "cmuv0eu08000712ep5rwjwri5"
ANCHOR_POSE_ID = "cmuv0eu10000912eptn2aixs3"
KEY_POSES = {
    "stun_x": "cmuv0fnnh0003ly856w24mzdv",
    "victory_laugh": "cmuv0fojl0003fljs35n9osrw",
    "defeat_sulk": "cmuv0fpaw0007fljsvk0qt5fz",
}


def span(first: int, last: int, step: int = 1) -> tuple[int, ...]:
    return tuple(range(first, last + 1, step))


# raw stem -> (re-exported spritesheet id, source video id)
TAKES: dict[str, tuple[str, str]] = {
    "walk_front_loop": ("cmuv0zwsi00162gryv8o6phpr", "cmuv0h045000yxn5ruza68kgl"),
    "idle_breath_loop": ("cmuv0zwvv001a2gryg06va0oj", "cmuv0gztm000oxn5r3n4ls0fj"),
    "fan_strike_v2": ("cmuv0zwu200182gryjuumvkw7", "cmuv0gzvf000uxn5rznbz7bcp"),
    "shuriken_throw_v2": ("cmuv0zwxf001c2gryt34bnbhi", "cmuv0gzs8000mxn5rhce2x64q"),
    "clone_seal_v2": ("cmuv0qgty000rrrpx4ag1e1kc", "cmuv0nxu6000dvi3a1bb313ue"),
    "dash_right": ("cmuv0zwpj00122gryop1bs395", "cmuv0h57a000su3lvgnlwf8lj"),
    "dash_left": ("cmuv0zwo000102gryq6xvqn5t", "cmuv0h58d000wu3lvueeszsov"),
    "twirl_turn": ("cmuv0zwm5000y2grylkkhbvqm", "cmuv0h5ja0012u3lv9v1sub7s"),
    "stun_x_loop": ("cmuv0zwka000w2gry3k617d7o", "cmuv0i6u9000ldp0mwc1qvpzs"),
    "victory_once": ("cmuv0zwgd000s2gryctvadtu9", "cmuv0i6w1000rdp0mo7s28ozr"),
    "victory_laugh_loop": ("cmuv0zwc2000o2gryh324lgtn", "cmuv0i6yh000zdp0mmnvoij07"),
    "defeat_stand_v3": ("cmuv1bd31001p149zh0ryd0qu", "cmuv18w1o0008149znn0l3yek"),
    "defeat_slump_v3": ("cmuv1bfrz001s149z4trqv1xz", "cmuv18w7l000c149zy1j9djnj"),
    "defeat_sulk_loop": ("cmuv0zwep000q2gryu06yb7up", "cmuv0i6wx000tdp0mx12jd7an"),
}

# role -> (segments, ground mode). A segment is (label, raw stem, native frames); the renderer maps
# progress onto each segment separately when a motion has more than one. Ground modes: None keeps
# the anchor camera; "fixed" moves the whole take by one offset so its lowest picked row meets the
# anchor ground; "fixed_first" uses the first picked frame; "per_frame" grounds every frame.
# Frames the model doubled (mean RGBA difference below 1.0 from the previous kept frame) are left out.
ROLES: dict[str, tuple[list[tuple[str, str, tuple[int, ...]]], tuple | None]] = {
    # The second stride cycle: 26 sits on the anchor and 51 returns to it, so 50 -> 26 loops.
    "walk": ([("loop", "walk_front_loop", span(26, 50))], None),
    # One breath from the anchor and back. 12-19 close the eyes (a long blink) and are left out: once
    # every 1.25 s loop it reads as a twitch; the body moves 1 px across the gap.
    "idle": ([("loop", "idle_breath_loop", (0,) + span(5, 11) + span(20, 32))], None),
    # Ball contact, a round trip from the anchor: coil, a forehand swipe (native 10), the backhand
    # ink-crescent swat (native 16, cell 10) into the crouched strike (cells 11-17, the shared contact
    # moment at progress 0.5 is cell 12), and the recovery back onto the anchor.
    "hit": ([("strike", "fan_strike_v2", span(6, 30))], None),
    # Throwing stars: the fan opens as a guard and she crouches while the cast charges (0.30 s), then
    # the free hand flicks with a steel glint, she holds the crouch and rises back onto the anchor (the
    # 0.20 s throw window).
    "cast_shuriken": (
        [
            ("windup", "shuriken_throw_v2", span(6, 18)),
            ("release", "shuriken_throw_v2", span(19, 26) + (29, 30) + span(31, 36)),
        ],
        None,
    ),
    # Shadow clones (and the cloud veil's 0.4 s precast): the sword-mudra before the veil with the fan
    # open beside the face, held, then lowered back onto the anchor. The take has no smoke (the first
    # take's grey ink smoke grew past the camera edge); the clone effect is drawn by the game.
    "cast_clone": ([("cast", "clone_seal_v2", (0,) + span(2, 14) + (16, 17, 18, 20, 22, 34) + span(38, 46))], None),
    # Lean in, the held low lunge, and the lean-in frames reversed to stand back up (the take holds the
    # lunge to its end).
    "dash_right": (
        [
            ("in", "dash_right", (11, 13, 14, 15, 17, 18)),
            ("hold", "dash_right", span(19, 43, 2)),
            ("out", "dash_right", (18, 17, 15, 14, 13, 11)),
        ],
        None,
    ),
    "dash_left": (
        [
            ("in", "dash_left", span(7, 11)),
            ("hold", "dash_left", span(12, 18) + span(20, 34, 2)),
            ("out", "dash_left", (11, 10, 9, 8, 7)),
        ],
        None,
    ),
    # One spin with the fan swept open, landing back on the anchor (every other frame: it plays in
    # under half a second).
    "turn": ([("turn", "twirl_turn", span(4, 40, 2))], None),
    # X-eyed dizzy sway: right, left and a small right wobble; 45 is the key pose again.
    "stun": ([("loop", "stun_x_loop", (0,) + span(7, 45))], None),
    # Point won: she bobs up on her toes, sweeps the fan open overhead and settles into the laugh pose.
    "victory": ([("once", "victory_once", (0,) + span(2, 32))], None),
    # The laugh loop starts and ends on the key pose: crescent eyes, the open fan fanning up and down.
    "victory_loop": ([("loop", "victory_laugh_loop", (0,) + span(4, 48))], None),
    # Point lost: she stays standing, shoulders sagging, eyes welling up.
    "defeat": ([("once", "defeat_stand_v3", (0,) + span(11, 22))], None),
    # Match lost (loot phase only): she sinks down to sit, starting where her sagging height matches the
    # end of the point-lost reaction. The sitting key pose sits above the anchor ground, so every frame
    # is lowered onto it.
    "defeat_slump": ([("once", "defeat_slump_v3", span(12, 28))], ("per_frame",)),
    # Sulking on the floor with the face buried in the knees. The key pose sits above the anchor
    # ground, so the whole take is lowered onto it.
    "defeat_loop": ([("loop", "defeat_sulk_loop", (0,) + span(7, 18) + span(20, 24) + span(26, 30) + span(32, 36) + span(38, 44))], ("fixed",)),
}

# The defeat-continue screen cuts boss_victory_sheet into a 4x2 grid of 384px cells (floors 4+).
# output role -> (source role, cell indices of the source role, cell size)
PORTAL_SHEETS: dict[str, tuple[str, tuple[int, ...], int]] = {
    "victory_portal": ("victory_loop", (0, 6, 12, 17, 23, 29, 35, 40), 384),
}

PORTAL_GRID = (4, 2)


def read_take(raw: Path, stem: str) -> tuple[list[Image.Image], int]:
    sheet_path = raw / f"{stem}_sheet.png"
    color_gate.reject_palette_source(sheet_path)
    sheet = Image.open(sheet_path).convert("RGBA")
    atlas = json.loads((raw / f"{stem}_atlas.json").read_text(encoding="utf-8"))["frames"]
    frames = []
    size = None
    for key in sorted(atlas, key=int):
        spec = atlas[key]
        x, y, w, h = (int(spec[k]) for k in ("x", "y", "w", "h"))
        if w != h:
            raise ValueError(f"{stem}: frame {key} is {w}x{h}, expected a square camera frame")
        if size is None:
            size = w
        elif w != size:
            raise ValueError(f"{stem}: frame {key} is {w}px, expected {size}px like frame 0")
        frames.append(sheet.crop((x, y, x + w, y + h)))
    return frames, int(size)


def edge_feather_mask(cell: int) -> np.ndarray:
    feather_px = max(1.0, EDGE_FEATHER_FRACTION * cell)
    t = np.clip(np.arange(cell, dtype=np.float32) / feather_px, 0.0, 1.0)
    smooth = t * t * t * (t * (t * 6.0 - 15.0) + 10.0)
    ramp = np.minimum(smooth, smooth[::-1])
    return np.minimum.outer(ramp, ramp)


_FEATHER: dict[int, np.ndarray] = {}


def feather_cell(frame: Image.Image) -> Image.Image:
    cell = frame.width
    if cell not in _FEATHER:
        _FEATHER[cell] = edge_feather_mask(cell)
    data = np.asarray(frame, dtype=np.float32).copy()
    data[:, :, 3] *= _FEATHER[cell]
    return Image.fromarray(np.clip(np.rint(data), 0, 255).astype(np.uint8))


def edge_alpha_count(frame: Image.Image) -> int:
    alpha = np.asarray(frame)[:, :, 3]
    return int((alpha[0] > 8).sum() + (alpha[-1] > 8).sum() + (alpha[:, 0] > 8).sum() + (alpha[:, -1] > 8).sum())


def alpha_bbox(frame: Image.Image) -> list[int]:
    alpha = np.asarray(frame)[:, :, 3]
    ys, xs = np.where(alpha > 64)
    return [int(xs.min()), int(ys.min()), int(xs.max()), int(ys.max())]


def lowest_row(frame: Image.Image) -> int:
    return alpha_bbox(frame)[3]


def ground_offsets(frames: list[Image.Image], mode: tuple | None, ground: int) -> list[int]:
    if mode is None:
        return [0] * len(frames)
    if mode[0] == "fixed":
        dy = ground - max(lowest_row(frame) for frame in frames)
        return [dy] * len(frames)
    if mode[0] == "fixed_first":
        dy = ground - lowest_row(frames[0])
        return [dy] * len(frames)
    if mode[0] == "per_frame":
        return [ground - lowest_row(frame) for frame in frames]
    raise ValueError(f"unknown ground mode {mode}")


def shifted(cell: Image.Image, dy: int) -> Image.Image:
    # The edge feather runs in source space first, so a take clipped at its own camera edge
    # still fades out instead of leaving a straight cut after the move.
    if dy == 0:
        return cell
    out = Image.new("RGBA", cell.size)
    out.paste(cell, (0, dy))
    return out


def scaled(cell: Image.Image, size: int) -> Image.Image:
    # Premultiplied resize so the transparent border does not bleed dark fringes.
    return cell.convert("RGBa").resize((size, size), Image.Resampling.LANCZOS).convert("RGBA")


def grid_for(count: int) -> tuple[int, int]:
    # Near-square atlases: no side more than twice the other, then the fewest empty cells,
    # then the squarest shape.
    best = None
    for cols in range(1, MAX_COLUMNS + 1):
        rows = math.ceil(count / cols)
        key = (max(cols, rows) > 2 * min(cols, rows), cols * rows - count, abs(cols - rows))
        if best is None or key < best[0]:
            best = (key, cols, rows)
    return best[1], best[2]


def write_sheet(dest: Path, name: str, sheet: Image.Image, grid: tuple[int, int, int], cell: int, sheet_ids: list[str]) -> tuple[Path, bytes]:
    failures = color_gate.check_image(sheet, grid[0], grid[1], grid[2], cell, name)
    if failures:
        raise ValueError("colour gate failed:\n" + "\n".join(failures))
    path = dest / f"mukseon_{name}_chibi_hf_v{OUTPUT_VERSION}_{grid[0]}x{grid[1]}.png"
    encoded = BytesIO()
    info = PngImagePlugin.PngInfo()
    info.add_text("source", "autosprite:" + ",".join(sheet_ids))
    info.add_text("grid", f"{grid[0]}x{grid[1]} frames={grid[2]} cell={cell}")
    sheet.save(encoded, format="PNG", optimize=True, pnginfo=info)
    payload = encoded.getvalue()
    if not path.exists() or path.read_bytes() != payload:
        path.write_bytes(payload)
    return path, payload


def anchor_ground(raw: Path) -> tuple[int, int, int]:
    """Feet line and horizontal centre of the front-step anchor, from the idle take's first frame."""
    frames, cell = read_take(raw, ROLES["idle"][0][0][1])
    first = frames[ROLES["idle"][0][0][2][0]]
    x0, _, x1, y1 = alpha_bbox(first)
    return (x0 + x1) // 2, y1, cell


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--raw", type=Path, default=RAW, help="folder with <stem>_sheet.png and <stem>_atlas.json")
    parser.add_argument("--dest", type=Path, default=DEST, help="output folder for the packed sheets")
    parser.add_argument("--candidate", type=Path, default=CANDIDATE, help="folder for the manifest and contact board")
    args = parser.parse_args()
    raw: Path = args.raw
    dest: Path = args.dest
    candidate: Path = args.candidate
    dest.mkdir(parents=True, exist_ok=True)
    candidate.mkdir(parents=True, exist_ok=True)
    anchor_x, anchor_y, camera = anchor_ground(raw)
    runtime_anchor = [anchor_x * RUNTIME_CELL / camera, anchor_y * RUNTIME_CELL / camera]
    manifest: dict = {
        "boss": "Mukseon (floor 7, runtime variant akamu_rigo), painted chibi high-frame",
        "decided": "2026-10-05 boss standard; gate A user choice: keep the black veil; gate B user choice: B2 fierce chibi eyes",
        "autosprite_character_id": CHARACTER_ID,
        "anchor_pose_id": ANCHOR_POSE_ID,
        "key_pose_ids": KEY_POSES,
        "frame_source": "raw_native (regenerate_spritesheet, frameSize MAX, maxFrames MAX, compression none, removeBg ultra; 24 fps)",
        "source_cell_size": camera,
        "runtime_cell_size": RUNTIME_CELL,
        "source_ground_anchor": [anchor_x, anchor_y],
        "runtime_ground_anchor": runtime_anchor,
        "edge_feather_px": round(EDGE_FEATHER_FRACTION * camera, 2),
        "min_unique_colors_per_cell": color_gate.MIN_UNIQUE_COLORS,
        "takes": {stem: {"regenerated_spritesheet_id": ids[0], "video_id": ids[1]} for stem, ids in TAKES.items()},
        "sheets": {},
    }
    native_cache: dict[str, list[Image.Image]] = {}
    placed_by_role: dict[str, list[Image.Image]] = {}
    thumb = 64
    widest = max(sum(len(frames) for _, _, frames in segments) for segments, _ in ROLES.values())
    board = Image.new("RGB", (widest * thumb, len(ROLES) * (thumb + 14)), "#241e27")
    draw = ImageDraw.Draw(board)
    total_cells = 0
    total_texels = 0
    for row, (role, (segments, ground_mode)) in enumerate(ROLES.items()):
        picks: list[tuple[str, int]] = []
        segment_rows = []
        for label, stem, frames in segments:
            segment_rows.append({"label": label, "first_cell": len(picks), "cells": len(frames), "raw_take": f"raw_native/{stem}_sheet.png", "native_frames": list(frames)})
            picks.extend((stem, index) for index in frames)
        feathered = []
        for stem, source_index in picks:
            if stem not in native_cache:
                frames_read, cell = read_take(raw, stem)
                if cell != camera:
                    raise ValueError(f"{stem}: camera {cell}px differs from the anchor camera {camera}px")
                native_cache[stem] = frames_read
            native = native_cache[stem]
            color_gate.check_source_frame(native[source_index], f"{role} {stem} source frame {source_index}")
            feathered.append(feather_cell(native[source_index]))
        offsets = ground_offsets(feathered, ground_mode, anchor_y)
        placed = [shifted(cell, dy) for cell, dy in zip(feathered, offsets)]
        placed_by_role[role] = placed
        cols, rows = grid_for(len(picks))
        grid = (cols, rows, len(picks))
        sheet = Image.new("RGBA", (cols * RUNTIME_CELL, rows * RUNTIME_CELL))
        boxes = []
        for index, ((stem, source_index), cell) in enumerate(zip(picks, placed)):
            if edge_alpha_count(cell):
                raise ValueError(f"{role}: {stem} frame {source_index} still touches the camera edge")
            small = scaled(cell, RUNTIME_CELL)
            if edge_alpha_count(small):
                raise ValueError(f"{role}: {stem} frame {source_index} touches the runtime cell edge")
            sheet.alpha_composite(small, ((index % cols) * RUNTIME_CELL, (index // cols) * RUNTIME_CELL))
            boxes.append(alpha_bbox(small))
            preview = small.resize((thumb, thumb), Image.Resampling.LANCZOS)
            x, y = index * thumb, row * (thumb + 14)
            board.paste(preview, (x, y), preview)
        draw.text((3, row * (thumb + 14) + thumb), f"{role} {len(picks)}f {cols}x{rows}", fill="#f3e6d0")
        sheet_ids = sorted({TAKES[stem][0] for _, stem, _ in segments})
        path, payload = write_sheet(dest, role, sheet, grid, RUNTIME_CELL, sheet_ids)
        total_cells += len(picks)
        total_texels += sheet.width * sheet.height
        entry = {
            "segments": segment_rows,
            "autosprite_spritesheet_ids": sheet_ids,
            "grid": list(grid),
            "cell_size": RUNTIME_CELL,
            "output": f"godot/assets/sprites/bosses/stage7_mukseon/{path.name}",
            "sha256": hashlib.sha256(payload).hexdigest().upper(),
            "cell_unique_colors": color_gate.cell_color_counts(sheet, cols, rows, len(picks), RUNTIME_CELL),
            "alpha_bboxes_xyxy": boxes,
        }
        if ground_mode is not None:
            entry["ground_mode"] = ground_mode[0]
            entry["ground_offsets_px"] = offsets
        manifest["sheets"][role] = entry
    for portal_role, (source_role, cells, portal_cell) in PORTAL_SHEETS.items():
        source = placed_by_role[source_role]
        cols, rows = PORTAL_GRID
        count = cols * rows
        if len(cells) != count:
            raise ValueError(f"{portal_role}: needs {count} cells")
        portal = Image.new("RGBA", (portal_cell * cols, portal_cell * rows))
        for index, pick in enumerate(cells):
            cell = scaled(source[pick], portal_cell)
            if edge_alpha_count(cell):
                raise ValueError(f"{portal_role}: cell {index} touches the cell edge")
            portal.alpha_composite(cell, ((index % cols) * portal_cell, (index // cols) * portal_cell))
        sheet_ids = manifest["sheets"][source_role]["autosprite_spritesheet_ids"]
        path, payload = write_sheet(dest, portal_role, portal, (cols, rows, count), portal_cell, sheet_ids)
        manifest["sheets"][portal_role] = {
            "scaled_from": source_role,
            "source_cells": list(cells),
            "grid": [cols, rows, count],
            "cell_size": portal_cell,
            "output": f"godot/assets/sprites/bosses/stage7_mukseon/{path.name}",
            "sha256": hashlib.sha256(payload).hexdigest().upper(),
            "cell_unique_colors": color_gate.cell_color_counts(portal, cols, rows, count, portal_cell),
        }
    manifest["battle_cells_total"] = total_cells
    manifest["battle_texels_total"] = total_texels
    # BPTC stores one byte per texel (16-byte 4x4 blocks), no mipmaps.
    manifest["battle_bptc_bytes"] = total_texels
    board.save(candidate / f"mukseon_chibi_highframe_motion_contact_v{OUTPUT_VERSION}.png")
    (candidate / f"mukseon_chibi_highframe_runtime_manifest_v{OUTPUT_VERSION}.json").write_text(
        json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8", newline="\n"
    )
    grids = " ".join(f"{role}={entry['grid'][0]}x{entry['grid'][1]}/{entry['grid'][2]}" for role, entry in manifest["sheets"].items())
    print(f"MUKSEON_HIGHFRAME_SHEETS_OK v{OUTPUT_VERSION} cells={total_cells} texels={total_texels} anchor={runtime_anchor} {grids}")


if __name__ == "__main__":
    main()
