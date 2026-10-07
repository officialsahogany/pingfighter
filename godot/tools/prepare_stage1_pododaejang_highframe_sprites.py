#!/usr/bin/env python3
"""Pack the Stage 1 Pododaejang (포도대장, variant podo) AutoSprite takes into high-frame battle sheets.

Boss standard (user decision 2026-10-05; docs/art/art_direction.md "보스 캐릭터 기준",
docs/sprites/boss_sprite_runtime_contract.md "High-Frame Boss Standard"): the 2026-06 sheets (8-cell
3x3 and one 16-cell 4x4 at 256 px, 256-colour palettes, a walk and a run toward the camera, a jump
for the victory) are redrawn as a painted chibi chief constable (user 2026-10-08 "포도대장 만들기
진행하자", gate A "B 칠한 포도대장"): the black wide-brim gat with its bead chin strap, a stern bearded
face, the navy official robe with the gold crane rank badge, the studded belt and the coiled binding
rope (포승줄) at his left hip. That pose, keyed and uploaded on a 1024 white canvas (body 655 px,
centre x 512, feet y 859), is AutoSprite character cmuybr33v000712xkhb15heds; its generated
"Front Step" pose is the anchor every neutral take starts from, and the X-eyed stun, laughing
victory, cross-legged sulk and rope-haul key poses start the other takes. The rope is thrown with
its end kept in his fists (the game draws the flying and the binding rope); ball contact is an open
palm push.

Frames come only from the full-frame RGBA re-export (`regenerate_single_spritesheet`, MAX frame
size, MAX frames, compression "none", removeBg "ultra"). The default palette export is never a
frame source (boss_sheet_color_gate.py). Each motion keeps the distinct native frames of its chosen
span; every frame keeps the camera AutoSprite gave it (one camera, one scale, no recentering) except
where a take drifted away from the anchor framing (`RESCALE`, `X_TRACK`, `ground` modes).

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
CANDIDATE = ROOT / "docs/art_candidates/pododaejang_chibi_highframe_20261008"
RAW = CANDIDATE / "raw_native"
DEST = ROOT / "godot/assets/sprites/stage1/pododaejang"
DEST_RES = "godot/assets/sprites/stage1/pododaejang"
OUTPUT_VERSION = 1
RUNTIME_CELL = 320
MAX_COLUMNS = 8
EDGE_FEATHER_FRACTION = 18.0 / 512.0
# Rows above the anchor feet line that hold only the boots (anchor centre).
FEET_ROWS = 60
CHARACTER_ID = "cmuybr33v000712xkhb15heds"
ANCHOR_POSE_ID = "cmuybsg3i0003i7wg89v6gjr2"
KEY_POSES = {
    "stun_x_eyes": "cmuybsppu0004zh682uuayndo",
    "victory_laugh": "cmuybsgxg0003d3ijx8n683il",
    "defeat_sulk": "cmuybsmae000xi7wgltez5qkf",
    "rope_haul": "cmuybsifp0007i7wgyo64dfxv",
}


def span(first: int, last: int, step: int = 1) -> tuple[int, ...]:
    return tuple(range(first, last + 1, step))


# raw stem -> (re-exported spritesheet id, source video id)
TAKES: dict[str, tuple[str, str]] = {
    "walk_front_loop": ("", "cmuybv202000pz0bgvje43ey8"),
    "idle_breath_loop": ("", "cmuybv2d1000xz0bgajw45khd"),
    "palm_hit": ("", "cmuybv21k000rz0bg6tluzizg"),
    "rope_throw": ("", "cmuybv2jc0011z0bg5bmjzx9s"),
    "rope_haul_loop": ("", "cmuybvd0n001uz0bgk67vmxld"),
    "summon_call": ("", "cmuybvczj001sz0bglq987i8h"),
    "dash_right": ("", "cmuybvcle001kz0bgef7vb4bc"),
    "dash_left": ("", "cmuybvcmv001oz0bgy7x7y8un"),
    "spin_turn": ("", "cmuybvodt000gjq4qa2tb1zoj"),
    "stun_loop": ("", "cmuybvof6000mjq4q9is6d4nn"),
    "victory_once": ("", "cmuybvod1000ejq4qgwqbydh5"),
    "victory_laugh_loop": ("", "cmuybvohc000qjq4qlvio8nis"),
    "defeat_stand": ("", "cmuybvtf8001ajq4qufrel75m"),
    "defeat_slump": ("", "cmuybvtcl0016jq4qkrthnqti"),
    "defeat_sulk_loop": ("", "cmuybvtl9001ejq4q9xdx77gj"),
}

# role -> (segments, ground mode). A segment is (label, raw stem, native frames); the renderer maps
# progress onto each segment separately when a motion has more than one. Ground modes: None keeps
# the anchor camera; "fixed" moves the whole take by one offset so its lowest feet row meets the
# anchor ground; "per_frame" grounds every frame by its feet row, and its optional
# {native frame: native frame} map lets a frame in the air (a hop) or one with the rope hanging
# below the feet borrow a neighbour's offset. The feet row is the lowest opaque row under the navy
# robe, so a rope swung to the side does not count.
# Frames the model doubled (mean RGBA difference below 1.0 from the previous kept frame) are left out;
# the walk take came back at 12 fps (every odd native frame repeats the even one). Every picked frame
# keeps its outer 2 px clear (the strict edge gate; only the thrown rope reaches the camera edge, from
# native 36 on, and those frames are not used).
ROLES: dict[str, tuple[list[tuple[str, str, tuple[int, ...]]], tuple | None]] = {
    # The take holds the anchor for 0-8, breathes and glances over 9-26 and is back on 0 at 27.
    "idle": ([("loop", "idle_breath_loop", (0,) + span(9, 26))], None),
    # Two strides of a stiff official's march toward the camera; 54 returns to 0.
    "walk": ([("loop", "walk_front_loop", (0,) + span(4, 52, 2))], None),
    # Ball contact: one open-palm halt push, held, and back. He steps toward the camera on the push
    # (brim up to 1.13x, feet 31 px down), so each frame is scaled back by its brim and grounded.
    # The slow lean before the push (7-12) is thinned so the palm lands early in the 0.6 s contact.
    # 26 cells keep the atlas non-square (4x7): it feeds boss_attack_sheet, and a square atlas would
    # switch the shared contact clock to 16 x 0.045 s.
    "hit": ([("push", "palm_hit", (0, 11, 12, 13) + span(14, 22) + (24,) + span(33, 43) + (45,))], ("per_frame",)),
    # 포승줄: he takes the coil off his hip and settles into a wide stance (every third frame of the
    # slow grab), whirls the rope over his gat (14-28) and flings it forward (29-32); the game draws
    # the flying and binding rope from his fists from the last cell on, the haul pose (49) with the
    # rope gone. 33-48 (the rope on the floor in front of him, off the camera edge) are not used.
    # The fling leans toward the camera (brim up to 1.12x); the rope hanging below the feet on the
    # fling frames would read as feet, so those borrow the last whirl frame's ground.
    "rope_throw": (
        [
            ("whirl", "rope_throw", (0, 3, 6, 9, 12) + span(13, 28)),
            ("fling", "rope_throw", span(29, 32) + (49,)),
        ],
        ("per_frame", {29: 28, 30: 28, 31: 28, 32: 28}),
    ),
    # Hauling the bound target: two heaves on the rope-haul key pose; 43 returns to 0. The key pose
    # stands 23 px above the anchor ground.
    "rope_haul": (
        [("loop", "rope_haul_loop", (0, 5, 6, 7, 8) + span(10, 16) + span(18, 22) + (24,) + span(27, 30) + span(32, 37) + span(39, 42))],
        ("fixed",),
    ),
    # 포졸 부르기: a hand cupped at his mouth bellowing, the other arm pointing out, and back.
    "summon": ([("call", "summon_call", (0,) + span(3, 20) + (22, 23, 26, 28, 29) + span(31, 41))], None),
    # Lean in, the crouched slide with a hand on the gat brim (moved back over the anchor), and the
    # lean-in reversed to stand up.
    "dash_left": (
        [
            ("in", "dash_left", (0, 9, 10)),
            ("hold", "dash_left", span(11, 18) + (20, 22)),
            ("out", "dash_left", (10, 9, 8)),
        ],
        None,
    ),
    "dash_right": (
        [
            ("in", "dash_right", (0, 10, 11)),
            ("hold", "dash_right", span(12, 22) + (24, 25, 26, 28, 30)),
            ("out", "dash_right", (11, 10, 9)),
        ],
        None,
    ),
    # Direction change: both hands on the gat, one full spin (back view at 19-23) and back; the slow
    # hands-up and settle are thinned so the spin fills most of the 0.44 s.
    "turn": ([("turn", "spin_turn", (0, 3, 6, 9, 12) + span(14, 29) + (32, 35, 38, 41))], None),
    # Dizzy with X eyes, the gat askew, wobbling on buckled knees; 50 returns to 0. The stun key pose
    # stands 13 px above the anchor ground.
    "stun": ([("loop", "stun_loop", (0,) + span(3, 49))], ("fixed",)),
    # Point won: a smug hop (4-8 in the air keep frame 3's ground), then a fist on the hip, the beard
    # stroked and a big laugh. The take lands 20 px up the camera, so every landed frame is grounded.
    "victory": (
        [("once", "victory_once", (0,) + span(2, 15) + span(19, 28) + (30, 31))],
        ("per_frame", {4: 3, 5: 3, 6: 3, 7: 3, 8: 3}),
    ),
    # The laugh loop on the key pose (1-4 double 0; 47 returns to 0); the key pose stands 20 px above
    # the anchor ground.
    "victory_loop": ([("loop", "victory_laugh_loop", (0,) + span(5, 44) + (46,))], ("fixed",)),
    # Point lost: he scowls, tugs his gat brim down and stamps, then straightens up and stays standing.
    "defeat": ([("once", "defeat_stand", (0,) + span(7, 14) + span(16, 22) + (24,) + span(27, 32))], None),
    # Match lost (loot phase only): he sinks to sit cross-legged with folded arms. The take steps
    # toward the camera as he sits (brim 1.05-1.07x), so each frame is scaled back by its brim.
    "defeat_slump": ([("once", "defeat_slump", span(0, 18) + (20, 22, 24, 28, 30))], ("per_frame",)),
    # Sulking with folded arms, sniffling, nose up in a huff; 39 returns to 0. The sulk key pose is
    # 1.056x the anchor (mean brim 337 px against 319).
    "defeat_loop": (
        [("loop", "defeat_sulk_loop", (0, 5, 6, 8, 10, 12, 14, 17, 19, 21) + span(22, 26) + span(34, 38))],
        ("fixed",),
    ),
}

# role -> ("fixed", zoom), ("ramp", zoom, end native frame) or ("brim", max zoom): the take's frames
# are drawn `zoom` times larger than the anchor; each frame is scaled by 1/zoom about its feet point.
# "brim" measures each frame's gat brim against the anchor's.
RESCALE: dict[str, tuple] = {
    "hit": ("brim", 1.2),
    "rope_throw": ("brim", 1.2),
    "defeat_slump": ("brim", 1.12),
    "defeat_loop": ("fixed", 1.056),
}

# Roles whose frames are moved sideways so the robe's centre stays over the anchor's.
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
    """Centre x and column span of the navy robe skirt (lower 45% of the body)."""
    data = np.asarray(frame).astype(np.int32)
    r, g, b, a = data[..., 0], data[..., 1], data[..., 2], data[..., 3]
    navy = (a > 200) & (b - r > 25) & (b - g > 12) & (b < 170)
    _, y0, _, y1 = alpha_bbox(frame)
    navy[: y0 + int((y1 - y0) * 0.55)] = False
    ys, xs = np.nonzero(navy)
    if len(xs) == 0:
        box = alpha_bbox(frame)
        return (box[0] + box[2]) / 2.0, box[0], box[2]
    return float(xs.mean()), int(xs.min()), int(xs.max())


def feet_row(frame: Image.Image) -> int:
    """Lowest opaque row under the robe's columns (a rope swung below the feet does not count)."""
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


def brim_width(frame: Image.Image) -> int:
    """Width of the gat brim, the rigid scale reference: the widest row of near-black, colourless
    opaque pixels in the top 40% of the body (the navy sleeves and robe are blue, so a raised arm
    does not count)."""
    data = np.asarray(frame).astype(np.int32)
    alpha = data[..., 3]
    ys, _ = np.nonzero(alpha > 64)
    y0, y1 = int(ys.min()), int(ys.max())
    top = data[..., :3].max(axis=2)
    low = data[..., :3].min(axis=2)
    black = (alpha > 200) & (top < 70) & (top - low < 22) & (data[..., 2] - data[..., 0] < 18)
    best = 0
    for y in range(y0, y0 + int((y1 - y0) * 0.4)):
        row = np.nonzero(black[y])[0]
        if len(row) > 20:
            best = max(best, int(row.max() - row.min()))
    return best


def zoom_for(spec: tuple, native_index: int, source: Image.Image | None = None, anchor_brim: int = 0) -> float:
    if spec[0] == "fixed":
        return float(spec[1])
    if spec[0] == "ramp":
        zoom, end = float(spec[1]), int(spec[2])
        return 1.0 + (zoom - 1.0) * min(1.0, native_index / float(end))
    if spec[0] == "brim":
        # Measured per frame: a take that steps toward the camera is scaled back by its brim width;
        # below 1.5% the frame is left alone (measurement noise).
        ratio = brim_width(source) / float(anchor_brim)
        return min(float(spec[1]), ratio) if ratio > 1.015 else 1.0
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
    path = dest / f"pododaejang_{name}_chibi_hf_v{OUTPUT_VERSION}_{grid[0]}x{grid[1]}.png"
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
    """Feet line, boots' centre and robe's centre of the front-step anchor (the idle take's first frame).

    The gat brim and the sleeves push the alpha box to the sides, so the centre is the boots'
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
    anchor_brim = brim_width(read_take(raw, ROLES["idle"][0][0][1])[0][ROLES["idle"][0][0][2][0]])
    runtime_anchor = [anchor_x * RUNTIME_CELL / camera, anchor_y * RUNTIME_CELL / camera]
    manifest: dict = {
        "boss": "Stage 1 Pododaejang 포도대장 (variant podo), painted chibi chief constable high-frame",
        "decided": "2026-10-05 boss standard; user 2026-10-07 \"포도대장의 시트는 어떠한가\" -> 2026-10-08 \"포도대장 만들기 진행하자\"; gate A: B 칠한 포도대장, rope end kept in hand (haul loop while bound), palm-push ball contact",
        "autosprite_character_id": CHARACTER_ID,
        "anchor_pose_id": ANCHOR_POSE_ID,
        "key_pose_ids": KEY_POSES,
        "frame_source": "raw_native (regenerate_single_spritesheet, frameSize MAX, maxFrames MAX, compression none, removeBg ultra; 24 fps)",
        "source_cell_size": camera,
        "runtime_cell_size": RUNTIME_CELL,
        "source_ground_anchor": [anchor_x, anchor_y],
        "runtime_ground_anchor": runtime_anchor,
        "anchor_robe_x": round(anchor_trousers_x, 2),
        "anchor_brim_px": anchor_brim,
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
            zoom = zoom_for(RESCALE[role], source_index, source, anchor_brim) if role in RESCALE else 1.0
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
    board.save(candidate / f"pododaejang_chibi_highframe_motion_contact_v{OUTPUT_VERSION}.png")
    (candidate / f"pododaejang_chibi_highframe_runtime_manifest_v{OUTPUT_VERSION}.json").write_text(
        json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8", newline="\n"
    )
    grids = " ".join(f"{role}={entry['grid'][0]}x{entry['grid'][1]}/{entry['grid'][2]}" for role, entry in manifest["sheets"].items())
    print(f"PODODAEJANG_HIGHFRAME_SHEETS_OK v{OUTPUT_VERSION} cells={total_cells} texels={total_texels} anchor={runtime_anchor} {grids}")


if __name__ == "__main__":
    main()
