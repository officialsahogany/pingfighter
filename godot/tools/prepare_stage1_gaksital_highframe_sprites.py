#!/usr/bin/env python3
"""Pack the Stage 1 Gaksital (각시탈, variant gaksi) AutoSprite takes into high-frame battle sheets.

Boss standard (user decision 2026-10-05; docs/art/art_direction.md "보스 캐릭터 기준",
docs/sprites/boss_sprite_runtime_contract.md "High-Frame Boss Standard"): the 2026-07 sheets (8-cell
3x3 and 16-cell 4x4 at 256 px, 256-colour palettes, a mirrored walk and one dash sheet) are redrawn
as a painted chibi mask dancer (user 2026-10-07 "각시탈 시트도 현재 기준에 맞나?" -> "시작하자.",
gate A "B 칠한 각시탈", fan "늘 손에 쥠"): the red Hahoe-style mask is his living face, black topknot
with a gold ornament, rainbow saekdong jeogori with a red bow, dark blue sash, white trousers, and the
cream pine-and-plum folding fan always in his right hand. That pose, keyed and uploaded on a 1024
white canvas (body with fan 655 px, centre x 512, feet y 859), is AutoSprite character
cmuwyzg01000ies6t0ovbnr1q; its generated "Front Step" pose is the anchor every neutral take starts
from, and the X-eyed stun, laughing victory and cross-legged sulk key poses start the result takes.

Frames come only from the full-frame RGBA re-export (`regenerate_single_spritesheet`, MAX frame
size, MAX frames, compression "none", removeBg "ultra"). The default palette export is never a
frame source (boss_sheet_color_gate.py). Each motion keeps the distinct native frames of its chosen
span; every frame keeps the camera AutoSprite gave it (one camera, one scale, no recentering) except
where a take drifted away from the anchor framing:
- the sulk key pose came back about 1.27x larger in the camera (the topknot ornament, a rigid gold
  bead, measures 29 px against the anchor's 23 px), and the sit-down take zooms in on the way, so
  those frames are scaled back about their feet (`RESCALE`);
- the dash takes slide the body across the camera, which the battle already does by moving the
  boss, so each dash frame is moved back over the anchor by its trousers' centre (`X_TRACK`);
- takes whose feet AutoSprite framed off the anchor ground are moved onto it (`ground` modes).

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
CANDIDATE = ROOT / "docs/art_candidates/gaksital_chibi_highframe_20261007"
RAW = CANDIDATE / "raw_native"
DEST = ROOT / "godot/assets/sprites/stage1/gaksital"
DEST_RES = "godot/assets/sprites/stage1/gaksital"
OUTPUT_VERSION = 1
RUNTIME_CELL = 320
MAX_COLUMNS = 8
EDGE_FEATHER_FRACTION = 18.0 / 512.0
# Rows above the anchor feet line that hold only the shoes (anchor centre).
FEET_ROWS = 60
CHARACTER_ID = "cmuwyzg01000ies6t0ovbnr1q"
ANCHOR_POSE_ID = "cmuwz0o4v001yab3tze69wi5c"
KEY_POSES = {
    "stun_x_eyes": "cmuwz0ord002nab3tccukhe1e",
    "victory_laugh": "cmuwz0pj5002wab3t7y5mcz1s",
    "defeat_sulk": "cmuwz0q3v0004go383dqrp5d1",
}


def span(first: int, last: int, step: int = 1) -> tuple[int, ...]:
    return tuple(range(first, last + 1, step))


# raw stem -> (re-exported spritesheet id, source video id)
TAKES: dict[str, tuple[str, str]] = {
    "walk_front_loop": ("cmuwzioym000510g0wdekxay3", "cmuwz33u5000ehdraziyn5iqo"),
    "idle_breath_loop": ("cmuwzirfp000810g06a8a7oxf", "cmuwz348a000qhdraopm6dgss"),
    "fan_hit": ("cmuwzj1i9000l10g0uszjodwj", "cmuwz33x2000mhdralx29e2df"),
    "fan_throw": ("cmuwziwda000j10g0qubxpkad", "cmuwz33vk000ghdramm23qc3v"),
    "fan_wind": ("cmuwzixqi0001lvygz9o3igbz", "cmuwz3dp2000n10l4hhcxfcay"),
    "dash_right": ("cmuwzirwv000a10g01aw50hvu", "cmuwz3dca000f10l4xb1xogbd"),
    "dash_left": ("cmuwziygx0003lvyg39ibdojs", "cmuwz3dao000d10l42lwsripz"),
    "twirl_turn": ("cmuwzj2kl0007lvygf0z3vhip", "cmuwz3dnv000l10l4ohoqc8vy"),
    "stun_loop": ("cmuwzj00b0005lvyg00nan4n8", "cmuwz3mrh000d10cmhlnpjsb1"),
    "victory_once": ("cmuwzlrvc000j121qwj3erk6v", "cmuwz3ms9000f10cmd94yiq8r"),
    "victory_laugh_loop": ("cmuwzlhf70001121q1tzt8hm7", "cmuwz3muj000l10cmji7anm6z"),
    "defeat_stand": ("cmuwzlem90002flnrf5xowu8d", "cmuwz3mvp000n10cmh23rn0gf"),
    "defeat_slump": ("cmuwzlshc000l121qqpfa1a1q", "cmuwz3u1m000dt8c5xkxhi0kn"),
    "defeat_sulk_loop": ("cmuwzq2kg0001g8cugqw1xj8h", "cmuwz3u0d000bt8c560yqhp83"),
}

# role -> (segments, ground mode). A segment is (label, raw stem, native frames); the renderer maps
# progress onto each segment separately when a motion has more than one. Ground modes: None keeps
# the anchor camera; "fixed" moves the whole take by one offset so its lowest feet row meets the
# anchor ground; "per_frame" grounds every frame by its feet row, and its optional
# {native frame: native frame} map lets a frame in the air (a hop) borrow a grounded neighbour's
# offset. The feet row is the lowest opaque row under the white trousers, so a fan swung below the
# feet does not count.
# Frames the model doubled (mean RGBA difference below 1.0 from the previous kept frame) are left out.
# Every picked frame keeps its outer 2 px clear (the strict edge gate; only the right dash reached the
# camera edge, from native 21 on, and those frames are not used).
ROLES: dict[str, tuple[list[tuple[str, str, tuple[int, ...]]], tuple | None]] = {
    # Two light bounces from the anchor and back (24 returns to 0; 1-3, 7 and 19 double their neighbours).
    "idle": ([("loop", "idle_breath_loop", (0, 4, 5, 6) + span(8, 18) + span(20, 23))], None),
    # One two-step mask-dance stride in place; 21 returns to 0.
    "walk": ([("loop", "walk_front_loop", span(0, 20))], None),
    # Ball contact, a round trip from the anchor: the fan swats across the body and holds low on the
    # other side, sweeps out to the left and up, and comes back beside his head (1, 2, 4, 25, 27, 29 and
    # 33 double their neighbours).
    "hit": ([("swat", "fan_hit", (0, 3) + span(5, 24) + (26, 28, 30, 31, 32, 34))], None),
    # 부채 던지기: over the 0.8 s windup he snaps the fan shut, draws it out to the left and up behind his
    # head and holds it there; the fans launch on the whip (native 30), then the fan snaps open low at
    # his side and comes back up beside his head (19-21, 23, 35 and 37 double their neighbours).
    "fan_throw": (
        [
            ("windup", "fan_throw", (0,) + span(4, 18) + (22,) + span(24, 29)),
            ("throw", "fan_throw", span(30, 34) + (36,) + span(38, 45)),
        ],
        None,
    ),
    # 부채바람: over the 1.2 s charge the open fan stirs two blurred circles in front of him; the vortex
    # spawns on the huge forward sweep toward the camera (native 37), then he settles back (1-2 double 0).
    "fan_wind": (
        [
            ("charge", "fan_wind", (0,) + span(3, 36)),
            ("sweep", "fan_wind", span(37, 47)),
        ],
        None,
    ),
    # Lean in, the crouched slide (moved back over the anchor), and the lean-in reversed to stand up.
    # The right take slides out of the camera from native 21, so its held slide stops at 20.
    "dash_left": (
        [
            ("in", "dash_left", (0, 10, 11)),
            ("hold", "dash_left", span(12, 38, 2)),
            ("out", "dash_left", (11, 10, 9)),
        ],
        None,
    ),
    "dash_right": (
        [
            ("in", "dash_right", (0, 10, 11)),
            ("hold", "dash_right", span(12, 20)),
            ("out", "dash_right", (11, 10, 9)),
        ],
        None,
    ),
    # Direction change: one dancer's spin on his toes (back view at 16-23), every other native frame.
    "turn": ([("turn", "twirl_turn", span(0, 46, 2))], None),
    # Dizzy with X eyes on the mask, swaying on buckled knees with the fan dangling; 45 returns to 0.
    # The stun key pose stands 10 px above the anchor ground.
    "stun": ([("loop", "stun_loop", span(0, 44))], ("fixed",)),
    # Point won: a springy hop (3-6 in the air keep frame 2's ground), a few skips forward while the
    # fan swings down and is flung overhead into the laugh. The take steps 39 px down the camera on the
    # way, so every landed frame is grounded.
    "victory": ([("once", "victory_once", span(0, 30))], ("per_frame", {3: 2, 4: 2, 5: 2, 6: 2})),
    # The laugh loop on the key pose (1-4 double 0; 46 returns to 0), bouncing on his toes; the key pose
    # stands 39 px below the anchor ground.
    "victory_loop": ([("loop", "victory_laugh_loop", (0,) + span(5, 45))], ("fixed",)),
    # Point lost: shoulders drop and the fan snaps shut, a pout, a huff of fanning and a stamp, then the
    # fan flicks open into the anchor and he stays standing (14-16 and 18-23 hold the pout).
    "defeat": ([("once", "defeat_stand", (0,) + span(2, 13) + (17,) + span(24, 49))], None),
    # Match lost (loot phase only): he sinks to sit cross-legged with the shut fan across his lap.
    "defeat_slump": ([("once", "defeat_slump", span(0, 20) + span(22, 32, 2))], ("per_frame",)),
    # Sulking with folded arms and teary eyes; 41 returns to 0.
    "defeat_loop": ([("loop", "defeat_sulk_loop", (0,) + span(4, 32) + span(34, 39))], ("fixed",)),
}

# role -> ("fixed", zoom) or ("ramp", zoom, end native frame): the take's frames are drawn `zoom`
# times larger than the anchor (from the ornament bead), ramping linearly from 1.0 at native 0 to
# `zoom` at the end frame for the sit-down. Each frame is scaled by 1/zoom about its feet point.
RESCALE: dict[str, tuple] = {
    "defeat_slump": ("ramp", 1.27, 24),
    "defeat_loop": ("fixed", 1.27),
}

# Roles whose frames are moved sideways so the trousers' centre stays over the anchor's.
X_TRACK = ("dash_left", "dash_right")

# The defeat-continue screen cuts boss_victory_sheet into a 4x2 grid of 384px cells.
# output role -> (source role, cell indices of the source role, cell size)
PORTAL_SHEETS: dict[str, tuple[str, tuple[int, ...], int]] = {
    "victory_portal": ("victory_loop", (0, 5, 10, 15, 21, 26, 31, 36), 384),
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


def edge_band_count(frame: Image.Image, band: int = 2) -> int:
    alpha = np.asarray(frame)[:, :, 3]
    return int((alpha[:band] > 0).sum() + (alpha[-band:] > 0).sum() + (alpha[:, :band] > 0).sum() + (alpha[:, -band:] > 0).sum())


def alpha_bbox(frame: Image.Image) -> list[int]:
    alpha = np.asarray(frame)[:, :, 3]
    ys, xs = np.where(alpha > 64)
    return [int(xs.min()), int(ys.min()), int(xs.max()), int(ys.max())]


def trousers(frame: Image.Image) -> tuple[float, int, int]:
    """Centre x and column span of the white trousers (lower 45% of the body)."""
    data = np.asarray(frame).astype(np.int32)
    r, g, b, a = data[..., 0], data[..., 1], data[..., 2], data[..., 3]
    white = (a > 200) & (r > 200) & (g > 200) & (b > 200)
    _, y0, _, y1 = alpha_bbox(frame)
    white[: y0 + int((y1 - y0) * 0.55)] = False
    ys, xs = np.nonzero(white)
    if len(xs) == 0:
        box = alpha_bbox(frame)
        return (box[0] + box[2]) / 2.0, box[0], box[2]
    return float(xs.mean()), int(xs.min()), int(xs.max())


def feet_row(frame: Image.Image) -> int:
    """Lowest opaque row under the trousers' columns (a fan swung below the feet does not count)."""
    _, x0, x1 = trousers(frame)
    alpha = np.asarray(frame)[:, :, 3]
    ys, _ = np.nonzero(alpha[:, max(0, x0 - 12): x1 + 13] > 64)
    return int(ys.max())


def ground_offsets(frames: list[Image.Image], mode: tuple | None, ground: int, picks: list[tuple[str, int]] | None = None, native: dict | None = None) -> list[int]:
    if mode is None:
        return [0] * len(frames)
    if mode[0] == "fixed":
        dy = ground - max(feet_row(frame) for frame in frames)
        return [dy] * len(frames)
    if mode[0] == "per_frame":
        borrow: dict[int, int] = mode[1] if len(mode) > 1 else {}
        offsets = []
        for frame, (stem, index) in zip(frames, picks or []):
            if index in borrow:
                offsets.append(ground - feet_row(feather_cell(native[stem][borrow[index]])))
            else:
                offsets.append(ground - feet_row(frame))
        return offsets
    raise ValueError(f"unknown ground mode {mode}")


def zoom_for(spec: tuple, native_index: int) -> float:
    if spec[0] == "fixed":
        return float(spec[1])
    if spec[0] == "ramp":
        zoom, end = float(spec[1]), int(spec[2])
        return 1.0 + (zoom - 1.0) * min(1.0, native_index / float(end))
    raise ValueError(f"unknown rescale {spec}")


def rescaled(cell: Image.Image, zoom: float) -> Image.Image:
    """Shrink a frame drawn `zoom` times too large back to the anchor size about its feet point."""
    if abs(zoom - 1.0) < 1e-6:
        return cell
    cx, _, _ = trousers(cell)
    fy = feet_row(cell)
    size = cell.width
    small = cell.convert("RGBa").resize((max(1, round(size / zoom)), max(1, round(size / zoom))), Image.Resampling.LANCZOS).convert("RGBA")
    out = Image.new("RGBA", cell.size)
    out.alpha_composite(small, (round(cx - cx / zoom), round(fy - fy / zoom)))
    return out


def shifted(cell: Image.Image, dx: int, dy: int) -> Image.Image:
    # The edge feather runs in source space first, so a take clipped at its own camera edge
    # still fades out instead of leaving a straight cut after the move.
    if dx == 0 and dy == 0:
        return cell
    out = Image.new("RGBA", cell.size)
    out.paste(cell, (dx, dy))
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
    path = dest / f"gaksital_{name}_chibi_hf_v{OUTPUT_VERSION}_{grid[0]}x{grid[1]}.png"
    encoded = BytesIO()
    info = PngImagePlugin.PngInfo()
    info.add_text("source", "autosprite:" + ",".join(sheet_ids))
    info.add_text("grid", f"{grid[0]}x{grid[1]} frames={grid[2]} cell={cell}")
    sheet.save(encoded, format="PNG", optimize=True, pnginfo=info)
    payload = encoded.getvalue()
    if not path.exists() or path.read_bytes() != payload:
        path.write_bytes(payload)
    return path, payload


def anchor_ground(raw: Path) -> tuple[int, int, float, int]:
    """Feet line, shoes' centre and trousers' centre of the front-step anchor (the idle take's first frame).

    The open fan and the free hand push the alpha box to the sides, so the centre is the shoes'
    (the bottom FEET_ROWS rows), not the box's.
    """
    frames, cell = read_take(raw, ROLES["idle"][0][0][1])
    first = frames[ROLES["idle"][0][0][2][0]]
    _, _, _, y1 = alpha_bbox(first)
    alpha = np.asarray(first)[:, :, 3]
    _, xs = np.where(alpha[y1 - FEET_ROWS:y1 + 1] > 64)
    trousers_x, _, _ = trousers(first)
    return (int(xs.min()) + int(xs.max())) // 2, y1, trousers_x, cell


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
    anchor_x, anchor_y, anchor_trousers_x, camera = anchor_ground(raw)
    runtime_anchor = [anchor_x * RUNTIME_CELL / camera, anchor_y * RUNTIME_CELL / camera]
    manifest: dict = {
        "boss": "Stage 1 Gaksital 각시탈 (variant gaksi), painted chibi mask dancer high-frame",
        "decided": "2026-10-05 boss standard; user 2026-10-07 \"각시탈 시트도 현재 기준에 맞나?\" -> \"시작하자.\"; gate A: B 칠한 각시탈, fan always in hand",
        "autosprite_character_id": CHARACTER_ID,
        "anchor_pose_id": ANCHOR_POSE_ID,
        "key_pose_ids": KEY_POSES,
        "frame_source": "raw_native (regenerate_single_spritesheet, frameSize MAX, maxFrames MAX, compression none, removeBg ultra; 24 fps)",
        "source_cell_size": camera,
        "runtime_cell_size": RUNTIME_CELL,
        "source_ground_anchor": [anchor_x, anchor_y],
        "runtime_ground_anchor": runtime_anchor,
        "anchor_trousers_x": round(anchor_trousers_x, 2),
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
        zooms = []
        for stem, source_index in picks:
            if stem not in native_cache:
                frames_read, cell = read_take(raw, stem)
                if cell != camera:
                    raise ValueError(f"{stem}: camera {cell}px differs from the anchor camera {camera}px")
                native_cache[stem] = frames_read
            native = native_cache[stem]
            source = native[source_index]
            color_gate.check_source_frame(source, f"{role} {stem} source frame {source_index}")
            if edge_band_count(source):
                raise ValueError(f"{role}: {stem} frame {source_index} reaches the camera edge")
            zoom = zoom_for(RESCALE[role], source_index) if role in RESCALE else 1.0
            zooms.append(round(zoom, 4))
            feathered.append(rescaled(feather_cell(source), zoom))
        offsets = ground_offsets(feathered, ground_mode, anchor_y, picks, native_cache)
        x_offsets = [round(anchor_trousers_x - trousers(cell)[0]) for cell in feathered] if role in X_TRACK else [0] * len(feathered)
        placed = [shifted(cell, dx, dy) for cell, dx, dy in zip(feathered, x_offsets, offsets)]
        placed_by_role[role] = placed
        cols, rows = grid_for(len(picks))
        grid = (cols, rows, len(picks))
        sheet = Image.new("RGBA", (cols * RUNTIME_CELL, rows * RUNTIME_CELL))
        boxes = []
        for index, ((stem, source_index), cell) in enumerate(zip(picks, placed)):
            if edge_alpha_count(cell):
                raise ValueError(f"{role}: {stem} frame {source_index} touches the camera edge after placement")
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
            "output": f"{DEST_RES}/{path.name}",
            "sha256": hashlib.sha256(payload).hexdigest().upper(),
            "cell_unique_colors": color_gate.cell_color_counts(sheet, cols, rows, len(picks), RUNTIME_CELL),
            "alpha_bboxes_xyxy": boxes,
        }
        if ground_mode is not None:
            entry["ground_mode"] = ground_mode[0]
            if len(ground_mode) > 1:
                entry["ground_borrow"] = {str(k): v for k, v in ground_mode[1].items()}
            entry["ground_offsets_px"] = offsets
        if role in RESCALE:
            entry["rescale"] = list(RESCALE[role])
            entry["zoom_per_cell"] = zooms
        if role in X_TRACK:
            entry["x_offsets_px"] = x_offsets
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
            "output": f"{DEST_RES}/{path.name}",
            "sha256": hashlib.sha256(payload).hexdigest().upper(),
            "cell_unique_colors": color_gate.cell_color_counts(portal, cols, rows, count, portal_cell),
        }
    manifest["battle_cells_total"] = total_cells
    manifest["battle_texels_total"] = total_texels
    # BPTC stores one byte per texel (16-byte 4x4 blocks), no mipmaps.
    manifest["battle_bptc_bytes"] = total_texels
    board.save(candidate / f"gaksital_chibi_highframe_motion_contact_v{OUTPUT_VERSION}.png")
    (candidate / f"gaksital_chibi_highframe_runtime_manifest_v{OUTPUT_VERSION}.json").write_text(
        json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8", newline="\n"
    )
    grids = " ".join(f"{role}={entry['grid'][0]}x{entry['grid'][1]}/{entry['grid'][2]}" for role, entry in manifest["sheets"].items())
    print(f"GAKSITAL_HIGHFRAME_SHEETS_OK v{OUTPUT_VERSION} cells={total_cells} texels={total_texels} anchor={runtime_anchor} {grids}")


if __name__ == "__main__":
    main()
