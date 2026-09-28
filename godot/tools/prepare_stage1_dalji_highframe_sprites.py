#!/usr/bin/env python3
"""Pack the pixel Stage 1 Dalji high-frame AutoSprite frames into battle sheets.

HF-D2 (2026-09-28): the user kept the pixel Dalji over the painted chibi of HF-D
("달지는 이전 느낌이 더 좋다"). Three AutoSprite sources, all native full-frame RGBA
re-exports (`regenerate_spritesheet`, MAX size and frames, compression "none"); the
default 32-frame export is a 256-colour palette PNG and is never a frame source:

- "v15": the shipped v15 right-run take of the pixel Dalji (character
  cmosppixk00388czerl48g9uq), 49 native 512 px frames.
- "paengi_v2": the shipped v2 spinning-top whip video (character
  cmot12lia0020mi5wdhmra7lk), 49 native 640 px frames. AutoSprite rendered three
  Daljis side by side; the v2 sheet is the left one, so everything right of
  `keep_x_below` is dropped.
- "pixel": every other motion, rendered from the gate A option 1 front-step pose
  (character cmukjybui0015329r19j9ch1j, the same identity re-uploaded on white),
  native 640 px frames.

Each motion keeps every distinct native frame of its chosen span (a native frame
that repeats the previous kept frame is a render hold and is dropped). Each frame
keeps the position AutoSprite gave it (one fixed transform per source, no per-frame
recentering), loses the small detached effect blobs AutoSprite added against the
prompt, and is drawn into a 320 px runtime cell by one scale and one feet anchor per
source: the source's feet land on RUNTIME_ANCHOR and its body is BODY_PX tall, the
size of the old in-game sheets. No colour grade: the pixel palette is kept as is.
Every sheet's grid (columns, rows, frames) is declared in the manifest and mirrored
by MOTION_GRIDS in stage1_dalji_highframe_renderer.gd.

Takes framed off their source's feet line are moved straight down or up onto it:
"fixed" moves the whole take by one offset (sways and hops stay), and "per_frame"
puts every frame's lowest body row on the ground (a sit-down framed higher).

It also writes the continue-screen portal (Stage 1 slices boss_victory_sheet as a
4x2 grid, defeat_continue_visual_projection) from eight evenly spaced cells of the
victory loop, and the paengi switch tips: the v2 sheet's per-frame tips mapped
through the fitted v2-cell -> native transform into the runtime cell.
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
from scipy import ndimage

sys.path.insert(0, str(Path(__file__).resolve().parent))
import boss_sheet_color_gate as color_gate  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
CANDIDATE = ROOT / "docs/art_candidates/dalji_highframe_pixel_20260928"
RAW = CANDIDATE / "raw_native"
DEST = ROOT / "godot/assets/sprites/stage1/dalji"
OUTPUT_VERSION = 2
RUNTIME_CELL = 320
MAX_COLUMNS = 8
# Feet point of every cell (the renderer's SOURCE_GROUND_ANCHOR).
RUNTIME_ANCHOR = (160.0, 261.25)
# Body height in the runtime cell: 96 canvas px at the renderer's 150 / 320 draw scale,
# the size the old in-game sheets had (v15 run 96.1 px, idle 94.7 px).
BODY_PX = 96.0 * RUNTIME_CELL / 150.0
EDGE_FEATHER_PX = 11
# A native frame closer than this (mean abs diff of 64 px premultiplied thumbnails,
# 0-255) to the previous kept frame is a render hold.
HOLD_DIFF = 0.8
# Detached blobs: components not touching the main body (grown by this many px).
BODY_TOUCH_PX = 6

# Per source: native frame size, the feet point that lands on RUNTIME_ANCHOR, and the
# measured body height (bun top to feet) that scales to BODY_PX. Measured once from the
# frames named in "measured_on" (see the manifest); declared here so a re-run is stable.
CAMERAS: dict = {
    # Gate A option 1 identity, 768 px video frames: the character is centred on x 384 and the
    # front-step anchor pose (idle frame 0) stands on y 626 with a 489 px body.
    "pixel": {"native": 768, "feet": (384.0, 626.0), "body_px": 489.0, "measured_on": "idle_raw frame 0"},
    # v15 run, 512 px frames: head centre x 265 (median of all frames), feet line y 495 (lowest
    # foot of the take), median body 470 px (the old in-game run was 96.1 px tall).
    "v15": {"native": 512, "feet": (265.0, 495.0), "body_px": 470.0, "measured_on": "walk_v15_right all frames"},
    # v2 paengi video, 640 px frames with three Daljis. Its camera is the v2 sheet's own cell
    # (see V2_*): feet line y 457, head centre x 242.5, ready-pose body 447 px; each cell's
    # fit maps it onto the native frame the cell came from.
    "paengi_v2": {"native": 640, "feet": (242.5, 457.0), "body_px": 447.0, "measured_on": "v2 sheet cells (ready cells 10-22)", "space": "v2_cell"},
}

# v2 paengi sheet (the shipped dalji_boss_paengi_top_whip_32f_autosprite_v2.png, 8x4 of
# 512 px). AutoSprite rendered three Daljis side by side and the v2 sheet took its phases
# from different ones (windup and crack from the left one, the ready hold from the middle
# one, the cord settling from the right one). V2_CELL_FITS[i] = (native frame, panel, s,
# ox, oy): cell i shows that native frame scaled by s about (ox, oy) (v2 = s * (native -
# origin)), fitted per cell by alpha/colour registration. Each v2 cell's alpha, mapped back
# onto its native frame, picks the same Dalji; whole native components that mostly lie in
# it are kept too, so a switch the v2 cell cut at its top edge comes back. Every colour
# comes from the native frame, drawn by one fixed camera per Dalji (the median fit of her
# cells), so a v2 cell framed off the others does not jump.
V2_SHEET = DEST / "dalji_boss_paengi_top_whip_32f_autosprite_v2.png"
V2_CELL_FITS: tuple = (
    (0, 0, 1.4415, -56.9, 159.6),  # cell 0, left Dalji, err 1.5
    (2, 0, 1.4385, -57.4, 159.2),  # cell 1, left Dalji, err 1.4
    (3, 0, 1.4395, -58.4, 159.2),  # cell 2, left Dalji, err 1.3
    (5, 0, 1.4395, -57.9, 159.2),  # cell 3, left Dalji, err 1.3
    (6, 0, 1.4435, -56.6, 159.8),  # cell 4, left Dalji, err 1.4
    (8, 0, 1.4395, -47.2, 159.2),  # cell 5, left Dalji, err 1.2
    (9, 0, 1.4415, -44.2, 159.6),  # cell 6, left Dalji, err 1.2
    (11, 0, 1.4415, -44.1, 159.6),  # cell 7, left Dalji, err 1.2
    (13, 1, 1.4375, 134.1, 182.8),  # cell 8, middle Dalji, err 5.6
    (14, 1, 1.4415, 136.1, 173.4),  # cell 9, middle Dalji, err 3.8
    (15, 1, 1.4385, 137.0, 159.2),  # cell 10, middle Dalji, err 2.2
    (17, 1, 1.4415, 138.9, 159.6),  # cell 11, middle Dalji, err 1.2
    (19, 1, 1.4415, 139.0, 159.6),  # cell 12, middle Dalji, err 1.2
    (20, 1, 1.4385, 138.5, 159.2),  # cell 13, middle Dalji, err 1.2
    (22, 1, 1.4415, 139.0, 159.6),  # cell 14, middle Dalji, err 1.2
    (23, 1, 1.4415, 139.0, 159.6),  # cell 15, middle Dalji, err 1.2
    (25, 1, 1.4415, 139.0, 159.6),  # cell 16, middle Dalji, err 1.2
    (26, 1, 1.4415, 139.0, 159.6),  # cell 17, middle Dalji, err 1.2
    (28, 1, 1.4415, 139.0, 159.6),  # cell 18, middle Dalji, err 1.2
    (29, 1, 1.4415, 139.0, 159.6),  # cell 19, middle Dalji, err 1.2
    (31, 1, 1.4415, 139.0, 159.6),  # cell 20, middle Dalji, err 1.2
    (33, 1, 1.4415, 139.0, 159.6),  # cell 21, middle Dalji, err 1.2
    (34, 1, 1.4415, 139.0, 159.6),  # cell 22, middle Dalji, err 1.2
    (36, 1, 1.4385, 137.1, 159.2),  # cell 23, middle Dalji, err 2.7
    (37, 2, 1.4405, 353.5, 159.6),  # cell 24, right Dalji, err 1.4
    (39, 2, 1.4405, 353.5, 160.5),  # cell 25, right Dalji, err 1.4
    (39, 2, 1.4405, 353.4, 159.6),  # cell 26, right Dalji, err 1.5
    (41, 2, 1.4405, 353.4, 159.6),  # cell 27, right Dalji, err 1.5
    (41, 2, 1.4405, 353.4, 159.6),  # cell 28, right Dalji, err 1.5
    (44, 2, 1.4405, 353.4, 159.6),  # cell 29, right Dalji, err 1.5
    (44, 2, 1.4405, 353.4, 159.6),  # cell 30, right Dalji, err 1.5
    (48, 2, 1.4405, 353.4, 159.6),  # cell 31, right Dalji, err 1.5
)
V2_MASK_GROW_PX = 2
V2_COMPONENT_SHARE = 0.5
# Switch tips (whip-cord origin) per packed paengi cell, in 320 px runtime-cell coords, read off
# the packed cells at 8-14x: the point where the drawn lash leaves the switch. Windup 0-4: the
# cap on top of the raised handle. Swing and strike 5-7: where the lash meets her body (the
# right fist, the skirt edge, the right foot where the floor lash ends). Held 8-23: the outer
# edge of her right fist on the stick line (the lash flies off that end in 8, 9 and 23).
# Hanging 24-31: the cap at the stick's right end where the lash hangs. They replaced the v2
# per-frame tips (HF-D2 8824f73ee), whose cord crossed her face: the tops park at chin height
# of this sprite and the cord bows up, so a tip on her far side pulls the cord across it.
PAENGI_STICK_END_TIPS = (
    (112.5, 84.5), (110.0, 86.0), (107.0, 88.0), (96.5, 98.0), (91.0, 118.5),
    (130.0, 192.0), (140.0, 205.0), (188.0, 252.0), (149.0, 182.0), (147.0, 182.0),
    (146.0, 182.0), (146.0, 182.0), (146.0, 182.0), (146.0, 182.0), (146.0, 182.0),
    (146.0, 182.0), (146.0, 182.0), (146.0, 182.0), (146.0, 182.0), (146.0, 182.0),
    (146.0, 182.0), (146.0, 182.0), (146.0, 182.0), (146.0, 182.0), (222.5, 174.5),
    (222.5, 174.5), (222.5, 174.5), (222.5, 174.5), (222.5, 174.5), (222.5, 173.5),
    (222.5, 173.5), (222.5, 173.5),
)


def span(first: int, last: int, step: int = 1) -> tuple[int, ...]:
    return tuple(range(first, last + 1, step))


# role -> spec
#   stem: raw_native take, sheet: AutoSprite spritesheet id, camera: CAMERAS key,
#   frames: native frame indices (holds are dropped after selection unless keep_holds),
#   ground: None | "fixed" | "per_frame", clean: drop detached blobs,
#   mirror_of: build as the per-cell mirror of another role.
ROLES: dict = {
    # The shipped v15 run take, all 49 native frames: one seamless loop of three strides
    # (frame 48 repeats frame 0, frame 1 is a render hold); the blink (3-5) stays.
    "walk_right": {"stem": "walk_v15_right", "sheet": "cmujklz75000j111ejf0wcgwu", "camera": "v15", "frames": span(0, 47), "ground": "fixed"},
    # Left run is the per-cell mirror of the right run (sprite skill 13.1.1), never a runtime flip.
    "walk_left": {"mirror_of": "walk_right"},
    # One breath with a blink, anchor to anchor (frame 55 repeats frame 0); every other frame.
    "idle": {"stem": "idle_raw", "sheet": "cmukkbmg60015ehtxo4tsj4h8", "camera": "pixel", "frames": span(0, 54, 2)},
    # The ribbon (weighted tip) swings from the upper left down past her left side, across the
    # ground in front (frame 36, the middle cell) and back up her right side; the cap stays on.
    "hit": {"stem": "hit_retake_raw", "sheet": "cmukkwsct0005puhk9jxq17j3", "camera": "pixel", "frames": span(26, 46)},
    # Lean in, slide, stand back up; every other frame, dust clouds removed.
    "dash_right": {"stem": "dash_right_raw", "sheet": "cmukkbmcw0011ehtxvxlxj4nd", "camera": "pixel", "frames": span(6, 44, 2), "clean": True},
    "dash_left": {"stem": "dash_left_raw", "sheet": "cmukkbmbc000zehtx2opd6dlf", "camera": "pixel", "frames": span(11, 49, 2), "clean": True},
    # One twirl from the front back to the front (front, side, back, side, front).
    "turn": {"stem": "turn_raw", "sheet": "cmukkbm9r000xehtxm6e1pq2d", "camera": "pixel", "frames": span(10, 42)},
    # One woozy sway from the X-eyed stun pose back to it (frame 55 repeats frame 0).
    "stun": {"stem": "stun_raw", "sheet": "cmukkbm6e000tehtxk12jjfqz", "camera": "pixel", "frames": span(0, 54, 2), "ground": "fixed"},
    # One turn under the whirling sangmo ribbon, front to front (front, left, back, right, front),
    # every other frame; she keeps her trousers (the first take turned them into a skirt).
    "whip": {"stem": "whip_retake_raw", "sheet": "cmukkws8g0001puhkqloesem0", "camera": "pixel", "frames": span(8, 48, 2)},
    # The shipped v2 spinning-top whip, the v2 sheet's 32 cells re-cut from the native video.
    "paengi": {"stem": "paengi_v2_native640", "sheet": "cmukk06cz0001v6hfa93b340n", "camera": "paengi_v2", "v2_cells": True},
    # Drum-tapping hops, then the two-fist cheer; the sparkle lines are removed.
    "victory": {"stem": "victory_raw", "sheet": "cmukkbm4p000rehtxjvn6pcs5", "camera": "pixel", "frames": span(6, 44, 2), "clean": True},
    # Cheering hops from the cheer pose back to it; every other frame, confetti removed.
    "victory_loop": {"stem": "victory_loop_raw", "sheet": "cmukkbm2q000pehtxv5wv2nv3", "camera": "pixel", "frames": span(0, 54, 2), "ground": "fixed", "clean": True},
    # Losing a point: flinch, pout, stamp; she stays standing (the take's sit-down is a jump cut).
    "defeat": {"stem": "defeat_raw", "sheet": "cmukkbm04000nehtxgjvw0sqg", "camera": "pixel", "frames": span(0, 43, 2)},
    # Losing the match: from the standing pout her knees slowly give and she sits down,
    # rubbing a teary eye (a separate take; the first defeat take cut straight to sitting).
    "defeat_slump": {"stem": "defeat_slump_raw", "sheet": "cmukkwsaz0003puhknpiw8b57", "camera": "pixel", "frames": span(28, 55)},
    # Seated sniffling; the motion is tiny, so every third frame (frame 55 repeats frame 0).
    "defeat_loop": {"stem": "defeat_loop_raw", "sheet": "cmukkbly4000lehtxcaw0he69", "camera": "pixel", "frames": span(0, 54, 3), "ground": "fixed", "keep_holds": True},
}
NON_SQUARE_ROLES = ("hit",)
PORTAL = {"victory_portal": ("victory_loop", (288, 384))}
PORTAL_GRID = (4, 2)
# Portrait window around the feet, in runtime-cell px: the continue screen fits the cell
# into its box, so the body keeps the old sheet's share (same window as HF-D).
PORTAL_WINDOW = (-90.0, -225.0, 90.0, 15.0)


def read_take(stem: str, native: int) -> list[Image.Image]:
    color_gate.reject_palette_source(RAW / f"{stem}_sheet.png")
    sheet = Image.open(RAW / f"{stem}_sheet.png").convert("RGBA")
    atlas = json.loads((RAW / f"{stem}_atlas.json").read_text(encoding="utf-8"))["frames"]
    frames = []
    for key in sorted(atlas, key=int):
        spec = atlas[key]
        x, y, w, h = (int(spec[k]) for k in ("x", "y", "w", "h"))
        if (w, h) != (native, native):
            raise ValueError(f"{stem}: frame {key} is {w}x{h}, expected {native}")
        frames.append(sheet.crop((x, y, x + w, y + h)))
    return frames


def keep_left(frame: Image.Image, keep_x_below: int | None) -> Image.Image:
    if keep_x_below is None:
        return frame
    data = np.asarray(frame).copy()
    data[:, keep_x_below:, 3] = 0
    return Image.fromarray(data)


def thumb(frame: Image.Image) -> np.ndarray:
    return np.asarray(frame.convert("RGBa").resize((64, 64), Image.Resampling.BILINEAR), dtype=np.float32)


def drop_holds(native: list[Image.Image], picks: tuple[int, ...]) -> list[int]:
    kept: list[int] = []
    last = None
    for index in picks:
        current = thumb(native[index])
        if last is None or float(np.abs(current - last).mean()) >= HOLD_DIFF:
            kept.append(index)
            last = current
    return kept


def remove_detached(frame: Image.Image) -> tuple[Image.Image, int]:
    data = np.asarray(frame).copy()
    mask = data[:, :, 3] > 24
    labels, count = ndimage.label(mask)
    if count <= 1:
        return frame, 0
    sizes = ndimage.sum(mask, labels, range(1, count + 1))
    main = int(np.argmax(sizes)) + 1
    grown = ndimage.binary_dilation(labels == main, iterations=BODY_TOUCH_PX)
    keep_labels = set(np.unique(labels[grown & mask])) - {0}
    keep = np.isin(labels, list(keep_labels))
    near = ndimage.binary_dilation(keep, iterations=3)
    data[:, :, 3] = np.where(near, data[:, :, 3], 0)
    return Image.fromarray(data), count - len(keep_labels)


def edge_feather_mask(size: int) -> np.ndarray:
    t = np.clip(np.arange(size, dtype=np.float32) / EDGE_FEATHER_PX, 0.0, 1.0)
    smooth = t * t * t * (t * (t * 6.0 - 15.0) + 10.0)
    ramp = np.minimum(smooth, smooth[::-1])
    return np.minimum.outer(ramp, ramp)


FEATHER = edge_feather_mask(RUNTIME_CELL)


def feather_cell(frame: Image.Image) -> Image.Image:
    data = np.asarray(frame, dtype=np.float32).copy()
    data[:, :, 3] *= FEATHER
    return Image.fromarray(np.clip(np.rint(data), 0, 255).astype(np.uint8))


def edge_alpha_count(frame: Image.Image, margin: int = 0) -> int:
    alpha = np.asarray(frame)[:, :, 3]
    if margin:
        alpha = alpha.copy()
        alpha[margin:-margin, margin:-margin] = 0
        return int((alpha > 8).sum())
    return int((alpha[0] > 8).sum() + (alpha[-1] > 8).sum() + (alpha[:, 0] > 8).sum() + (alpha[:, -1] > 8).sum())


def alpha_bbox(frame: Image.Image) -> list[int]:
    alpha = np.asarray(frame)[:, :, 3]
    ys, xs = np.where(alpha > 64)
    return [int(xs.min()), int(ys.min()), int(xs.max()), int(ys.max())]


def body_lowest_row(frame: Image.Image) -> int:
    mask = np.asarray(frame)[:, :, 3] > 64
    labels, count = ndimage.label(mask)
    sizes = ndimage.sum(mask, labels, range(1, count + 1))
    ys, _ = np.where(labels == int(np.argmax(sizes)) + 1)
    return int(ys.max())


def ground_offsets(frames: list[Image.Image], mode: str | None, ground: float) -> list[int]:
    if mode is None:
        return [0] * len(frames)
    if mode == "fixed":
        dy = round(ground - max(body_lowest_row(frame) for frame in frames))
        return [dy] * len(frames)
    if mode == "per_frame":
        return [round(ground - body_lowest_row(frame)) for frame in frames]
    raise ValueError(f"unknown ground mode {mode}")


def camera_scale(camera: dict) -> float:
    return BODY_PX / float(camera["body_px"])


def render(frame: Image.Image, camera: dict, dy: int, out_size: tuple[int, int], out_feet: tuple[float, float], extra_scale: float = 1.0) -> Image.Image:
    """Scale a native frame about the camera's feet point onto out_feet in an out_size cell."""
    scale = camera_scale(camera) * extra_scale
    width = max(1, round(frame.width * scale))
    height = max(1, round(frame.height * scale))
    # Premultiplied resize so the transparent surround does not bleed dark fringes.
    small = frame.convert("RGBa").resize((width, height), Image.Resampling.LANCZOS).convert("RGBA")
    feet_x, feet_y = camera["feet"]
    left = round(out_feet[0] - feet_x * scale)
    top = round(out_feet[1] - (feet_y - dy) * scale)
    cell = Image.new("RGBA", out_size)
    # Copy the overlapping part exactly (the cell starts empty, so no blending).
    src_x, src_y = max(0, -left), max(0, -top)
    dst_x, dst_y = max(0, left), max(0, top)
    width = min(small.width - src_x, out_size[0] - dst_x)
    height = min(small.height - src_y, out_size[1] - dst_y)
    if width > 0 and height > 0:
        cell.paste(small.crop((src_x, src_y, src_x + width, src_y + height)), (dst_x, dst_y))
    return cell


def grid_for(count: int, non_square: bool = False) -> tuple[int, int]:
    # Near-square atlases: no side more than twice the other, then the fewest
    # empty cells, then the squarest shape. A ball-contact sheet feeds
    # boss_attack_sheet, whose square shape would switch the shared contact
    # clock to 16 x 0.045 s, so it must stay non-square.
    best = None
    for cols in range(1, MAX_COLUMNS + 1):
        rows = math.ceil(count / cols)
        if non_square and cols == rows:
            continue
        key = (max(cols, rows) > 2 * min(cols, rows), cols * rows - count, abs(cols - rows))
        if best is None or key < best[0]:
            best = (key, cols, rows)
    return best[1], best[2]


def cell_counts(sheet: Image.Image, grid, cell) -> list[int]:
    data = np.ascontiguousarray(np.asarray(sheet.convert("RGBA")))
    counts = []
    for index in range(grid[2]):
        row, col = divmod(index, grid[0])
        block = data[row * cell[1]:(row + 1) * cell[1], col * cell[0]:(col + 1) * cell[0]]
        counts.append(int(np.unique(np.ascontiguousarray(block).view(np.uint32)).size))
    return counts


def write_sheet(dest: Path, name: str, sheet: Image.Image, grid: tuple[int, int, int], cell, sheet_id: str) -> tuple[Path, bytes, list[int]]:
    cell_w, cell_h = (cell, cell) if isinstance(cell, int) else cell
    counts = cell_counts(sheet, grid, (cell_w, cell_h))
    failures = [] if sheet.mode == "RGBA" else [f"{name}: mode {sheet.mode}, expected RGBA"]
    failures += [f"{name}: cell {i} has {c} unique colours (< {color_gate.MIN_UNIQUE_COLORS})" for i, c in enumerate(counts) if c < color_gate.MIN_UNIQUE_COLORS]
    if failures:
        raise ValueError("colour gate failed:\n" + "\n".join(failures))
    path = dest / f"dalji_boss_{name}_hf_v{OUTPUT_VERSION}_{grid[0]}x{grid[1]}.png"
    encoded = BytesIO()
    info = PngImagePlugin.PngInfo()
    info.add_text("source", f"autosprite:{sheet_id}")
    info.add_text("grid", f"{grid[0]}x{grid[1]} frames={grid[2]} cell={cell_w}x{cell_h}")
    sheet.save(encoded, format="PNG", optimize=True, pnginfo=info)
    payload = encoded.getvalue()
    if not path.exists() or path.read_bytes() != payload:
        path.write_bytes(payload)
    return path, payload, counts


def pack(cells: list[Image.Image], cols: int, rows: int, cell) -> Image.Image:
    cell_w, cell_h = (cell, cell) if isinstance(cell, int) else cell
    sheet = Image.new("RGBA", (cols * cell_w, rows * cell_h))
    for index, image in enumerate(cells):
        sheet.alpha_composite(image, ((index % cols) * cell_w, (index // cols) * cell_h))
    return sheet


def v2_panel_cameras() -> dict[int, dict]:
    """One fixed camera per Dalji of the v2 video: the median of her cells' fits."""
    base = CAMERAS["paengi_v2"]
    cameras = {}
    for panel in sorted({fit[1] for fit in V2_CELL_FITS}):
        fits = [fit for fit in V2_CELL_FITS if fit[1] == panel]
        s = float(np.median([fit[2] for fit in fits]))
        ox = float(np.median([fit[3] for fit in fits]))
        oy = float(np.median([fit[4] for fit in fits]))
        cameras[panel] = {
            "native": base["native"],
            "feet": (base["feet"][0] / s + ox, base["feet"][1] / s + oy),
            "body_px": base["body_px"] / s,
        }
    return cameras


def v2_cell_frames(native: list[Image.Image]) -> tuple[list[Image.Image], list[dict]]:
    """Each v2 cell's alpha mapped back onto its native frame picks the v2 Dalji.

    Only the v2 alpha is read (as a mask); every colour comes from the native frame. Returns
    the masked native frames and each cell's camera (its Dalji's fixed camera).
    """
    sheet = Image.open(V2_SHEET).convert("RGBA")
    panel_cameras = v2_panel_cameras()
    frames = []
    cameras = []
    for cell, (native_index, panel, s, ox, oy) in enumerate(V2_CELL_FITS):
        alpha = sheet.crop(((cell % 8) * 512, (cell // 8) * 512, (cell % 8 + 1) * 512, (cell // 8 + 1) * 512)).getchannel("A")
        frame = native[native_index]
        # native (x, y) -> v2 cell (s * (x - ox), s * (y - oy))
        warped = alpha.transform(frame.size, Image.AFFINE, (s, 0.0, -s * ox, 0.0, s, -s * oy), resample=Image.BILINEAR)
        mask = ndimage.binary_dilation(np.asarray(warped) > 16, iterations=V2_MASK_GROW_PX)
        data = np.asarray(frame).copy()
        solid = data[:, :, 3] > 24
        labels, count = ndimage.label(solid)
        keep = mask.copy()
        if count:
            index = range(1, count + 1)
            inside = ndimage.sum(mask & solid, labels, index)
            sizes = ndimage.sum(solid, labels, index)
            for label, (hit, size) in enumerate(zip(inside, sizes), start=1):
                if size and hit / size > V2_COMPONENT_SHARE:
                    keep |= labels == label
        data[:, :, 3] = np.where(keep, data[:, :, 3], 0)
        frames.append(Image.fromarray(data))
        cameras.append(panel_cameras[panel])
    return frames, cameras


def prepared_frames(role_name: str, role: dict, report: dict) -> tuple[list[Image.Image], list[int], list[int]]:
    camera = CAMERAS[role["camera"]]
    native = [keep_left(frame, camera.get("keep_x_below")) for frame in read_take(role["stem"], camera["native"])]
    if role.get("v2_cells"):
        frames, cameras = v2_cell_frames(native)
        picks = [fit[0] for fit in V2_CELL_FITS]
        offsets = [0] * len(frames)
        for index, frame in zip(picks, frames):
            color_gate.check_source_frame(frame, f"{role_name} source frame {index}")
        report[role_name] = {"picks": picks, "offsets": offsets, "detached_blobs_removed": [], "cameras": cameras}
        return frames, picks, offsets
    picks = list(role["frames"]) if role.get("keep_holds") else drop_holds(native, role["frames"])
    frames = []
    removed = []
    for index in picks:
        frame = native[index]
        color_gate.check_source_frame(frame, f"{role_name} source frame {index}")
        if role.get("clean"):
            frame, dropped = remove_detached(frame)
            removed.append(dropped)
        frames.append(frame)
    offsets = ground_offsets(frames, role.get("ground"), camera["feet"][1])
    report[role_name] = {"picks": picks, "offsets": offsets, "detached_blobs_removed": removed}
    return frames, picks, offsets


def paengi_tips() -> list[list[float]]:
    """The measured stick-end tip of every packed paengi cell (runtime-cell coords)."""
    if len(PAENGI_STICK_END_TIPS) != len(V2_CELL_FITS):
        raise ValueError("every paengi cell needs its stick-end tip")
    return [[x, y] for x, y in PAENGI_STICK_END_TIPS]


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--dest", type=Path, default=DEST, help="output folder for the packed sheets")
    dest: Path = parser.parse_args().dest
    dest.mkdir(parents=True, exist_ok=True)
    manifest: dict = {
        "frame_source": "raw_native (full-frame RGBA re-exports, 24 fps)",
        "runtime_cell_size": RUNTIME_CELL,
        "runtime_ground_anchor": list(RUNTIME_ANCHOR),
        "body_px": BODY_PX,
        "cameras": CAMERAS,
        "edge_feather_px": EDGE_FEATHER_PX,
        "hold_diff": HOLD_DIFF,
        "grade": None,
        "min_unique_colors_per_cell": color_gate.MIN_UNIQUE_COLORS,
        "v2_paengi_cell_fits": [list(fit) for fit in V2_CELL_FITS],
        "v2_panel_cameras": {str(panel): camera for panel, camera in v2_panel_cameras().items()},
        "sheets": {},
    }
    report: dict = {}
    frames_by_role: dict[str, list[Image.Image]] = {}
    cells_by_role: dict[str, list[Image.Image]] = {}
    offsets_by_role: dict[str, list[int]] = {}
    picks_by_role: dict[str, list[int]] = {}
    contact_rows = []
    total_cells = 0
    total_texels = 0
    for role_name, role in ROLES.items():
        if "mirror_of" in role:
            source_name = role["mirror_of"]
            # Per-cell mirror (sprite skill 13.1.1): left[i] == hflip(right[i]); never the whole sheet.
            cells = [cell.transpose(Image.Transpose.FLIP_LEFT_RIGHT) for cell in cells_by_role[source_name]]
            source = ROLES[source_name]
            picks = picks_by_role[source_name]
        else:
            frames, picks, offsets = prepared_frames(role_name, role, report)
            cameras = report[role_name].get("cameras") or [CAMERAS[role["camera"]]] * len(frames)
            cells = []
            for index, (frame, dy, camera) in enumerate(zip(frames, offsets, cameras)):
                cell = feather_cell(render(frame, camera, dy, (RUNTIME_CELL, RUNTIME_CELL), RUNTIME_ANCHOR))
                if edge_alpha_count(cell, margin=2):
                    raise ValueError(f"{role_name}: cell {index} touches the runtime cell edge")
                cells.append(cell)
            frames_by_role[role_name] = frames
            offsets_by_role[role_name] = offsets
            source = role
        cells_by_role[role_name] = cells
        picks_by_role[role_name] = picks
        cols, rows = grid_for(len(cells), role_name in NON_SQUARE_ROLES)
        grid = (cols, rows, len(cells))
        sheet = pack(cells, cols, rows, RUNTIME_CELL)
        path, payload, counts = write_sheet(dest, role_name, sheet, grid, RUNTIME_CELL, source["sheet"])
        total_cells += len(cells)
        total_texels += sheet.width * sheet.height
        entry = {
            "raw_take": f"raw_native/{source['stem']}_sheet.png",
            "autosprite_spritesheet_id": source["sheet"],
            "camera": source["camera"],
            "native_frames": picks,
            "grid": list(grid),
            "cell_size": RUNTIME_CELL,
            "output": f"godot/assets/sprites/stage1/dalji/{path.name}",
            "sha256": hashlib.sha256(payload).hexdigest().upper(),
            "cell_unique_colors": counts,
            "alpha_bboxes_xyxy": [alpha_bbox(cell) for cell in cells],
        }
        if "mirror_of" in role:
            entry["mirror_of"] = role["mirror_of"]
        else:
            if role.get("ground"):
                entry["ground_mode"] = role["ground"]
                entry["ground_offsets_px"] = report[role_name]["offsets"]
            if role.get("clean"):
                entry["detached_blobs_removed"] = report[role_name]["detached_blobs_removed"]
        if role_name == "paengi":
            entry["switch_tips_runtime"] = paengi_tips()
        manifest["sheets"][role_name] = entry
        contact_rows.append((role_name, cells, grid))
    for portal_role, (source_role, cell_size) in PORTAL.items():
        frames = frames_by_role[source_role]
        offsets = offsets_by_role[source_role]
        camera = CAMERAS[ROLES[source_role]["camera"]]
        count = PORTAL_GRID[0] * PORTAL_GRID[1]
        picks = [round(i * len(frames) / count) % len(frames) for i in range(count)]
        window_w = PORTAL_WINDOW[2] - PORTAL_WINDOW[0]
        extra = cell_size[0] / window_w
        portal_feet = (-PORTAL_WINDOW[0] * extra, -PORTAL_WINDOW[1] * extra)
        cells = [render(frames[pick], camera, offsets[pick], cell_size, portal_feet, extra) for pick in picks]
        for index, cell in enumerate(cells):
            if edge_alpha_count(cell):
                raise ValueError(f"{portal_role}: cell {index} touches the portal cell edge")
        sheet = pack(cells, PORTAL_GRID[0], PORTAL_GRID[1], cell_size)
        grid = (PORTAL_GRID[0], PORTAL_GRID[1], count)
        path, payload, counts = write_sheet(dest, portal_role, sheet, grid, cell_size, manifest["sheets"][source_role]["autosprite_spritesheet_id"])
        manifest["sheets"][portal_role] = {
            "picked_cells_of": source_role,
            "native_frames": [manifest["sheets"][source_role]["native_frames"][pick] for pick in picks],
            "grid": list(grid),
            "cell_size": list(cell_size),
            "runtime_window_around_feet": list(PORTAL_WINDOW),
            "output": f"godot/assets/sprites/stage1/dalji/{path.name}",
            "sha256": hashlib.sha256(payload).hexdigest().upper(),
            "cell_unique_colors": counts,
        }
    manifest["battle_cells_total"] = total_cells
    manifest["battle_texels_total"] = total_texels
    thumb_px = 72
    widest = max(len(cells) for _, cells, _ in contact_rows)
    board = Image.new("RGB", (widest * thumb_px, len(contact_rows) * (thumb_px + 16)), "#241e27")
    draw = ImageDraw.Draw(board)
    for row, (role_name, cells, grid) in enumerate(contact_rows):
        for index, cell in enumerate(cells):
            preview = cell.resize((thumb_px, thumb_px), Image.Resampling.LANCZOS)
            board.paste(preview, (index * thumb_px, row * (thumb_px + 16)), preview)
        draw.text((3, row * (thumb_px + 16) + thumb_px + 1), f"{role_name} {grid[2]}f {grid[0]}x{grid[1]}", fill="#f3e6d0")
    board.save(CANDIDATE / f"dalji_highframe_motion_contact_v{OUTPUT_VERSION}.png")
    (CANDIDATE / f"dalji_highframe_runtime_manifest_v{OUTPUT_VERSION}.json").write_text(
        json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8"
    )
    grids = " ".join(f"{name}={e['grid'][0]}x{e['grid'][1]}/{e['grid'][2]}" for name, e in manifest["sheets"].items())
    print(f"DALJI_HIGHFRAME_SHEETS_OK v{OUTPUT_VERSION} cells={total_cells} texels={total_texels} {grids}")


if __name__ == "__main__":
    main()
