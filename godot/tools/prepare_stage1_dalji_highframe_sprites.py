#!/usr/bin/env python3
"""Pack the Stage 1 Dalji high-frame AutoSprite frames into battle sheets (v4, the run's design).

HF-D4 (2026-10-04): the 9/27 sheets the HF-D3 takes started from do not agree with each
other ("옛9/27의 시트 자체가 통일성이없음. 캐릭터의 아이덴티티가 조금씩 달라짐"), and the user
named the run sheet's design as the reference ("이동할때 시트 디자인을 기준으로 해야할거같음"):
brown top bun, small round black cap, white hair ribbons, red hibiscus, black jeogori with
a yellow collar and red-yellow sleeve trim, white sleeves, red sash, white trousers, brown
shoes, hip drum. So every new motion descends from the run character's own base image (the
walk reference of AutoSprite character cmosppixk00388czerl48g9uq, the v15 run's source),
never from a redrawn pose: that image was uploaded unchanged, one take let her stop and
stand (its last native frame is the standing pose in the same drawing), and every motion
starts from that standing frame (turbo, `turboMode: first_frame`, `raw_prompt`, the
uploaded frame as the first and, for loops and returns, the last frame). Takes that
continue another motion (stun loop, victory loop, match-defeat slump, sulk loop) start from
the previous take's last native frame. All frames are native full-frame RGBA re-exports
(`regenerate_spritesheet`, MAX size and frames, compression "none"); the default 32-frame
export is a 256-colour palette PNG and is never a frame source.

The run (v15) and spinning-top (v2 paengi) sheets are kept as they are (`*_hf_v2_*`, packed
by the v2 tool at 2bb28d619): the run is the reference itself.

Every canon take keeps the standing frame's framing (each take's first frame is the
uploaded frame pixel for pixel), so one camera serves them all: the walk reference pose
(450 native px) lands at the run's in-game body height (96 canvas px), the standing head's
centre on the runtime feet x (the mean of the left and right runs' head centres), and the
standing feet line on the runtime ground.

Each motion keeps every distinct native frame of its chosen span (a native frame that
repeats the previous kept frame is a render hold and is dropped), keeps the position
AutoSprite gave it (one fixed transform, no per-frame recentring), and is drawn into a 320
px runtime cell. No colour grade. Every sheet's grid (columns, rows, frames) is declared in
the manifest and mirrored by MOTION_GRIDS in stage1_dalji_highframe_renderer.gd.

It also writes the continue-screen portal (Stage 1 slices boss_victory_sheet as a 4x2
grid, defeat_continue_visual_projection) from eight evenly spaced cells of the victory
loop.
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
CANDIDATE = ROOT / "docs/art_candidates/dalji_highframe_canon_20261004"
RAW = CANDIDATE / "raw_native"
DEST = ROOT / "godot/assets/sprites/stage1/dalji"
V2_MANIFEST = ROOT / "docs/art_candidates/dalji_highframe_pixel_20260928/dalji_highframe_runtime_manifest_v2.json"
OUTPUT_VERSION = 4
RUNTIME_CELL = 320
MAX_COLUMNS = 8
# Feet point of every cell (the renderer's SOURCE_GROUND_ANCHOR).
RUNTIME_ANCHOR = (160.0, 261.25)
# The run's in-game body height (96 canvas px at the renderer's 150 / 320 draw scale) in
# the runtime cell.
CANON_BODY_PX = 96.0 * RUNTIME_CELL / 150.0
EDGE_FEATHER_PX = 11
# A native frame closer than this (mean abs diff of 64 px premultiplied thumbnails,
# 0-255) to the previous kept frame is a render hold.
HOLD_DIFF = 0.8
# Detached blobs: components not touching the main body (grown by this many px).
BODY_TOUCH_PX = 6

# One camera for every canon take (768 px native frames). body_px: the standing take's
# first frame is the walk reference pose (451 px), the run's own drawing, so 450 native px
# is the run's 96 canvas px. feet: the standing frame's head centre (head x 251-511) and
# the line under its lowest body row (619).
NATIVE = 768
CAMERAS: dict = {
    "canon": {"native": NATIVE, "feet": (381.0, 620.0), "body_px": 450.0, "reference": "canon_stand native 55, the standing frame every take starts from"},
}


def span(first: int, last: int, step: int = 1) -> tuple[int, ...]:
    return tuple(range(first, last + 1 if step > 0 else last - 1, step))


STAND = "canon_stand native 55"
# role -> spec
#   stem: raw_native take, sheet: AutoSprite spritesheet id (the MAX re-export), camera:
#   CAMERAS key, start: the frame the take starts from, frames: native frame indices (holds
#   are dropped after selection unless keep_holds), ground: None | "fixed" | "per_frame",
#   clean: drop detached blobs. Loops keep every picked frame (keep_holds): their motion is
#   subtle, and dropping near-repeats would bunch the rhythm.
ROLES: dict = {
    # Breathing sway from the standing frame back to it (frame 55 repeats frame 0).
    "idle": {"stem": "c_idle", "sheet": "cmusy2us2000bhdwee3qg5b6g", "camera": "canon", "start": STAND, "frames": span(0, 54, 2), "keep_holds": True},
    # The HF-D3 power strike the user asked for ("팔을 위로 올렸다가 빠르게 내리치면서 힘차게
    # 공격하는듯한 표정"): she raises the drumstick high with a determined frown (native 6-14),
    # holds it up (22-30; the take's small dip 16-21 is skipped), swings down in two frames
    # (31-32) with a wide-open shout, the burst flashes on the drum (33-35, mid-sheet like
    # HF-D3), sparks fly (36-39) and she settles (40-46). The frames are picked by hand for that
    # timing, so holds are kept. Only spark tips of 35-39 reach the native frame edge; that part
    # lies outside the runtime cell and the edge feather fades the rest.
    "hit": {"stem": "c_hit_powerF", "sheet": "cmutfck4p0001gxf39cjsofs2", "camera": "canon", "start": STAND,
            "frames": (6, 8, 10, 12, 14, 22, 24, 26, 28, 30, 31, 32, 33, 34, 35, 36, 37, 38, 39, 40, 42, 44, 46), "keep_holds": True},
    # Crouch, lunge and slide, every other frame, the heel puffs removed. The stand-up is
    # left out: the walk follows the dash.
    "dash_right": {"stem": "c_dash_right2", "sheet": "cmusyfeg50006ylq57lrygi38", "camera": "canon", "start": STAND, "frames": span(6, 40, 2), "clean": True},
    # The left take dashes left and then back to the right: only its crouch and leftward
    # lunge are kept (native 13 smears).
    "dash_left": {"stem": "c_dash_left2", "sheet": "cmusz2pku0001p6uvf5zb5ecl", "camera": "canon", "start": STAND, "frames": (10, 12) + span(14, 31), "clean": True},
    # The first of the take's three twirls: front, right, back, left, front, with a hop.
    "turn": {"stem": "c_turn", "sheet": "cmusy2uoc0007hdwezm23sql6", "camera": "canon", "start": STAND, "frames": span(0, 13)},
    # Blue-faced spiral-eyed sway from the dizzy take's last frame back to it; the sparks stay.
    "stun": {"stem": "c_stun_loop", "sheet": "cmusyfe55000nrdl07n0yp9o5", "camera": "canon", "start": "c_dizzy native 55 (dizzy onset from the standing frame)", "frames": span(0, 54, 2), "keep_holds": True},
    # One turn under the spinning sangmo ribbon, from the take's second turn (the ribbon
    # disk fully open). The take turns front, left, back, right; the old sheet turned front,
    # right, back, left, so the native frames run backwards from the front (45) round to
    # just after the front again (24; native 23 matches 45).
    "whip": {"stem": "c_whip", "sheet": "cmusy2umj0005hdweeqf03xn6", "camera": "canon", "start": STAND, "frames": span(45, 24, -1)},
    # Cheer, jump for joy with both arms up, land, V-sign; ends on native 55, the victory
    # loop's first frame.
    "victory": {"stem": "c_victory", "sheet": "cmusy2uu4000dhdweza93xghx", "camera": "canon", "start": STAND, "frames": span(1, 55, 2)},
    # Giggling V-sign bounce from the victory take's last frame back to it.
    "victory_loop": {"stem": "c_victory_loop", "sheet": "cmusyfgyi0006yygbv39p9skt", "camera": "canon", "start": "c_victory native 55", "frames": span(0, 54, 2), "keep_holds": True},
    # Losing a point: a startled wince with yellow shock marks, stamping, then a standing
    # pout; ends on native 55, the slump's first frame, and stays standing.
    "defeat": {"stem": "c_defeat", "sheet": "cmusy2uya000hhdweegeeavki", "camera": "canon", "start": STAND, "frames": span(1, 55, 2)},
    # Losing the match: from the standing pout her knees give and she kneels, drum set
    # down, crying; ends on native 55, the sulk loop's first frame.
    "defeat_slump": {"stem": "c_defeat_slump", "sheet": "cmusyfe8g000prdl0i050ro38", "camera": "canon", "start": "c_defeat native 55", "frames": span(1, 55, 2)},
    # Kneeling sobs from the slump's last frame back to it.
    "defeat_loop": {"stem": "c_defeat_loop", "sheet": "cmusz27cx000e13xouw919w4t", "camera": "canon", "start": "c_defeat_slump native 55", "frames": span(0, 54, 2), "keep_holds": True},
}
NON_SQUARE_ROLES = ("hit",)
# Kept from HF-D2 (native frames of the v15 run and v2 paengi takes).
KEPT_V2_ROLES = ("walk_right", "walk_left", "paengi")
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
        dy = round(ground - 1 - max(body_lowest_row(frame) for frame in frames))
        return [dy] * len(frames)
    if mode == "per_frame":
        return [round(ground - 1 - body_lowest_row(frame)) for frame in frames]
    raise ValueError(f"unknown ground mode {mode}")


def camera_scale(camera: dict) -> float:
    return CANON_BODY_PX / float(camera["body_px"])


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


def prepared_frames(role_name: str, role: dict, report: dict) -> tuple[list[Image.Image], list[int], list[int]]:
    camera = CAMERAS[role["camera"]]
    native = read_take(role["stem"], camera["native"])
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


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--dest", type=Path, default=DEST, help="output folder for the packed sheets")
    dest: Path = parser.parse_args().dest
    dest.mkdir(parents=True, exist_ok=True)
    pending = [name for name, role in ROLES.items() if role["sheet"] == "PENDING"]
    if pending:
        raise ValueError(f"AutoSprite sheet ids missing for {pending}")
    v2_manifest = json.loads(V2_MANIFEST.read_text(encoding="utf-8"))
    manifest: dict = {
        "frame_source": "raw_native (full-frame RGBA re-exports, 24 fps)",
        "generation": "AutoSprite turbo, turboMode first_frame, raw_prompt, first frame = the standing frame of the run character's walk reference or the previous take's last frame",
        "runtime_cell_size": RUNTIME_CELL,
        "runtime_ground_anchor": list(RUNTIME_ANCHOR),
        "canon_body_px": CANON_BODY_PX,
        "cameras": CAMERAS,
        "edge_feather_px": EDGE_FEATHER_PX,
        "hold_diff": HOLD_DIFF,
        "grade": None,
        "min_unique_colors_per_cell": color_gate.MIN_UNIQUE_COLORS,
        "sheets": {},
    }
    report: dict = {}
    frames_by_role: dict[str, list[Image.Image]] = {}
    offsets_by_role: dict[str, list[int]] = {}
    contact_rows = []
    total_cells = 0
    total_texels = 0
    for role_name in KEPT_V2_ROLES:
        entry = dict(v2_manifest["sheets"][role_name])
        entry["kept_from"] = "HF-D2 v2 (native frames of the v15 run and v2 paengi takes)"
        manifest["sheets"][role_name] = entry
        total_cells += entry["grid"][2]
        total_texels += entry["grid"][0] * entry["grid"][1] * RUNTIME_CELL * RUNTIME_CELL
    for role_name, role in ROLES.items():
        frames, picks, offsets = prepared_frames(role_name, role, report)
        camera = CAMERAS[role["camera"]]
        cells = []
        for index, (frame, dy) in enumerate(zip(frames, offsets)):
            cell = feather_cell(render(frame, camera, dy, (RUNTIME_CELL, RUNTIME_CELL), RUNTIME_ANCHOR))
            if edge_alpha_count(cell, margin=2):
                raise ValueError(f"{role_name}: cell {index} (native {picks[index]}) touches the runtime cell edge")
            cells.append(cell)
        frames_by_role[role_name] = frames
        offsets_by_role[role_name] = offsets
        cols, rows = grid_for(len(cells), role_name in NON_SQUARE_ROLES)
        grid = (cols, rows, len(cells))
        sheet = pack(cells, cols, rows, RUNTIME_CELL)
        path, payload, counts = write_sheet(dest, role_name, sheet, grid, RUNTIME_CELL, role["sheet"])
        total_cells += len(cells)
        total_texels += sheet.width * sheet.height
        entry = {
            "raw_take": f"raw_native/{role['stem']}_sheet.png",
            "autosprite_spritesheet_id": role["sheet"],
            "start": role["start"],
            "camera": role["camera"],
            "native_frames": picks,
            "grid": list(grid),
            "cell_size": RUNTIME_CELL,
            "output": f"godot/assets/sprites/stage1/dalji/{path.name}",
            "sha256": hashlib.sha256(payload).hexdigest().upper(),
            "cell_unique_colors": counts,
            "alpha_bboxes_xyxy": [alpha_bbox(cell) for cell in cells],
        }
        if role.get("ground"):
            entry["ground_mode"] = role["ground"]
            entry["ground_offsets_px"] = report[role_name]["offsets"]
        if role.get("clean"):
            entry["detached_blobs_removed"] = report[role_name]["detached_blobs_removed"]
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
