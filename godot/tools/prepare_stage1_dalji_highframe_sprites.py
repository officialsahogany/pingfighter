#!/usr/bin/env python3
"""Pack the painted Stage 1 Dalji high-frame AutoSprite takes into battle sheets.

HF-D (2026-09-28): every motion was rendered by AutoSprite (character
cmuk3zwd70001banits6zvvmj, the painted chibi Dalji picked at gate A) at 24 fps.
Frames come only from the full-frame RGBA re-export (`regenerate_spritesheet`,
MAX frames, compression "none"; 56 native 512 px frames per take). The default
32-frame export is a 256-colour palette PNG and is never a frame source.

Each motion keeps every distinct native frame of its chosen span (a native
frame that repeats the previous kept frame is a render hold and is dropped).
Each 512 px camera frame keeps the position AutoSprite gave it (one fixed
transform per take, no per-frame recentering), loses the small detached
effect blobs AutoSprite added against the prompt (run dust, dash streaks,
victory confetti), fades anything near the border, gets one mild colour grade
so the painted colours hold up at battle scale, and is scaled to a 320 px
runtime cell (the same camera at 5/8 scale). Every sheet's grid (columns,
rows, frames) is declared in the manifest and mirrored by MOTION_GRIDS in
stage1_dalji_highframe_renderer.gd.

Key poses framed off the anchor's feet line are moved straight down or up onto
it: "fixed" moves the whole take by one offset (sways and hops stay), and
"per_frame" puts every frame's lowest body row on the ground (a sit-down that
AutoSprite framed higher).

It also writes the continue-screen portal: Stage 1 slices boss_victory_sheet
as a 4x2 grid (defeat_continue_visual_projection), so eight evenly spaced
cells of the victory loop become a 4x2 sheet of portrait cells.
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
CANDIDATE = ROOT / "docs/art_candidates/dalji_highframe_20260927"
RAW = CANDIDATE / "raw_native"
DEST = ROOT / "godot/assets/sprites/stage1/dalji"
OUTPUT_VERSION = 1
CELL = 512  # native AutoSprite camera frame
RUNTIME_CELL = 320
MAX_COLUMNS = 8
EDGE_FEATHER_PX = 18
# Feet line and horizontal centre of the anchor pose (idle frame 0), in the 512 px camera.
GROUND_ANCHOR = (256, 418)
ANCHOR = {"character": "cmuk3zwd70001banits6zvvmj", "pose": "cmuk3zwe70003banixz62qyk5"}
# A native frame closer than this (mean abs diff of 64 px premultiplied
# thumbnails, 0-255) to the previous kept frame is a render hold.
HOLD_DIFF = 0.8
# Mild grade applied to the character only: the painted palette reads washed
# out at battle scale (user request 2026-09-28).
GRADE_CONTRAST = 1.10
GRADE_SATURATION = 1.10
# Detached blobs: components not touching the main body (grown by this many px).
BODY_TOUCH_PX = 6

def span(first: int, last: int, step: int = 1) -> tuple[int, ...]:
    return tuple(range(first, last + 1, step))


# role -> spec
#   stem: raw_native take, sheet: AutoSprite spritesheet id,
#   frames: native frame indices (holds are dropped after selection unless keep_holds),
#   ground: None | "fixed" | "per_frame", clean: drop detached blobs,
#   mirror_of: build as the per-cell mirror of another role.
ROLES: dict = {
    # One seamless stride loop: frame 38 repeats frame 0 (1.58 s at 24 fps); run dust removed.
    "walk_right": {"stem": "walk_right_raw", "sheet": "cmuk4eal6000aa5l5uofh6ox4", "frames": span(0, 37), "ground": "fixed", "clean": True},
    # Left run is the per-cell mirror of the right run (sprite skill 13.1.1), never a runtime flip.
    "walk_left": {"mirror_of": "walk_right"},
    # One breath: frame 27 repeats frame 0; the take renders most poses twice.
    "idle": {"stem": "idle_raw", "sheet": "cmuk4eazk000qa5l5qjnqwp01", "frames": span(0, 26)},
    # Sangmo ribbon whirl: over the top, down the right, a snap across the ground in front
    # (frame 36, the middle cell), up the left. Frames 42+ cross her face and are left out.
    "hit": {"stem": "hit_raw", "sheet": "cmuk4eavs000ma5l5bo296pl8", "frames": span(30, 41)},
    # Lean in, slide, stand back up; every other frame, speed streaks and dust removed.
    "dash_right": {"stem": "dash_right_raw", "sheet": "cmuk4eaql000ga5l515tv0j58", "frames": span(3, 37, 2), "clean": True},
    "dash_left": {"stem": "dash_left_raw", "sheet": "cmuk4easa000ia5l5x9nivm4l", "frames": span(14, 54, 2), "clean": True},
    # One hop-twirl from the front back to the front (each pose is rendered twice).
    "turn": {"stem": "turn_raw", "sheet": "cmuk4eaou000ea5l5b66wfobk", "frames": span(7, 51)},
    # One woozy sway from the X-eyed stun pose back to it (frame 27 repeats frame 0).
    "stun": {"stem": "stun_raw", "sheet": "cmuk4eaxu000oa5l5xpv2ykg9", "frames": span(0, 26)},
    # One pirouette under the whirling sangmo halo, front to front (frame 43 repeats frame 6);
    # every other frame, since the skill spins it 2.5 times a second.
    "whip": {"stem": "whip_raw", "sheet": "cmuk4ea7r0001a5l5ik3fzzgv", "frames": span(6, 42, 2), "ground": "fixed"},
    # Windup, the crack a quarter of the way in (frame 22, the top launches at 0.25), then
    # the cord settling back; every other frame of the slow return.
    "paengi": {"stem": "paengi_raw", "sheet": "cmuk4eab30003a5l5cjr7g83r", "frames": span(16, 27) + span(29, 55, 2)},
    # Laugh, drum tap, rise into the two-fist cheer; the light-ray burst frames (4-12) are
    # left out and the confetti is removed.
    "victory": {"stem": "victory_raw", "sheet": "cmuk4eamz000ca5l56y6k4q2w", "frames": span(13, 55), "clean": True},
    # Five cheering hops from the cheer pose back to it (frame 46 repeats frame 0); every other
    # frame keeps the loop inside the VRAM budget; confetti removed.
    "victory_loop": {"stem": "victory_loop_raw", "sheet": "cmuk4ead10006a5l5vvni91eu", "frames": span(0, 45, 2), "clean": True},
    # Losing a point: flinch, pout, stamp; she stays standing.
    "defeat": {"stem": "defeat_raw", "sheet": "cmuk4eau4000ka5l5lfwuw2i8", "frames": span(0, 30)},
    # Losing the match: knees give and she plops down; the seated frames were framed higher.
    "defeat_slump": {"stem": "defeat_raw", "sheet": "cmuk4eau4000ka5l5lfwuw2i8", "frames": span(31, 55), "ground": "per_frame"},
    # Seated sniffling; the motion is tiny, so every third frame (frame 49 repeats frame 0).
    "defeat_loop": {"stem": "defeat_loop_raw", "sheet": "cmuk4eahm0008a5l5ji7fx8bg", "frames": span(0, 48, 3), "ground": "fixed", "keep_holds": True},
}
NON_SQUARE_ROLES = ("hit",)
PORTAL = {"victory_portal": ("victory_loop", (288, 384))}
PORTAL_GRID = (4, 2)
# Portrait window of the 512 px camera around the anchor feet: the continue
# screen fits the cell into its box, so the body keeps the old sheet's share.
PORTAL_WINDOW = (256 - 144, GROUND_ANCHOR[1] - 360, 256 + 144, GROUND_ANCHOR[1] + 24)


def read_take(stem: str) -> list[Image.Image]:
    color_gate.reject_palette_source(RAW / f"{stem}_sheet.png")
    sheet = Image.open(RAW / f"{stem}_sheet.png").convert("RGBA")
    atlas = json.loads((RAW / f"{stem}_atlas.json").read_text(encoding="utf-8"))["frames"]
    frames = []
    for key in sorted(atlas, key=int):
        spec = atlas[key]
        x, y, w, h = (int(spec[k]) for k in ("x", "y", "w", "h"))
        if (w, h) != (CELL, CELL):
            raise ValueError(f"{stem}: frame {key} is {w}x{h}, expected {CELL}")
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


def grade(frame: Image.Image) -> Image.Image:
    data = np.asarray(frame, dtype=np.float32).copy()
    rgb = data[:, :, :3] / 255.0
    rgb = (rgb - 0.5) * GRADE_CONTRAST + 0.5
    luma = rgb @ np.array([0.299, 0.587, 0.114], dtype=np.float32)
    rgb = luma[:, :, None] + (rgb - luma[:, :, None]) * GRADE_SATURATION
    data[:, :, :3] = np.clip(rgb, 0.0, 1.0) * 255.0
    return Image.fromarray(np.clip(np.rint(data), 0, 255).astype(np.uint8))


def edge_feather_mask() -> np.ndarray:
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


def body_lowest_row(frame: Image.Image) -> int:
    mask = np.asarray(frame)[:, :, 3] > 64
    labels, count = ndimage.label(mask)
    sizes = ndimage.sum(mask, labels, range(1, count + 1))
    ys, _ = np.where(labels == int(np.argmax(sizes)) + 1)
    return int(ys.max())


def ground_offsets(frames: list[Image.Image], mode: str | None) -> list[int]:
    if mode is None:
        return [0] * len(frames)
    ground = GROUND_ANCHOR[1]
    if mode == "fixed":
        dy = ground - max(body_lowest_row(frame) for frame in frames)
        return [dy] * len(frames)
    if mode == "per_frame":
        return [ground - body_lowest_row(frame) for frame in frames]
    raise ValueError(f"unknown ground mode {mode}")


def shifted(cell: Image.Image, dy: int) -> Image.Image:
    if dy == 0:
        return cell
    out = Image.new("RGBA", cell.size)
    out.paste(cell, (0, dy))
    return out


def scaled(cell: Image.Image, size) -> Image.Image:
    size = (size, size) if isinstance(size, int) else size
    # Premultiplied resize so the transparent border does not bleed dark fringes.
    return cell.convert("RGBa").resize(size, Image.Resampling.LANCZOS).convert("RGBA")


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


def place_role(role_name: str, role: dict, report: dict) -> tuple[list[Image.Image], list[int]]:
    native = read_take(role["stem"])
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
    feathered = [feather_cell(frame) for frame in frames]
    offsets = ground_offsets(feathered, role.get("ground"))
    placed = [grade(shifted(cell, dy)) for cell, dy in zip(feathered, offsets)]
    report[role_name] = {"picks": picks, "offsets": offsets, "detached_blobs_removed": removed}
    return placed, picks


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--dest", type=Path, default=DEST, help="output folder for the packed sheets")
    dest: Path = parser.parse_args().dest
    dest.mkdir(parents=True, exist_ok=True)
    runtime_anchor = [GROUND_ANCHOR[0] * RUNTIME_CELL / CELL, GROUND_ANCHOR[1] * RUNTIME_CELL / CELL]
    manifest: dict = {
        "autosprite_character_id": ANCHOR["character"],
        "anchor_pose_id": ANCHOR["pose"],
        "frame_source": "raw_native (full-frame RGBA re-export, 24 fps)",
        "source_cell_size": CELL,
        "runtime_cell_size": RUNTIME_CELL,
        "source_ground_anchor": list(GROUND_ANCHOR),
        "runtime_ground_anchor": runtime_anchor,
        "edge_feather_px": EDGE_FEATHER_PX,
        "hold_diff": HOLD_DIFF,
        "grade": {"contrast": GRADE_CONTRAST, "saturation": GRADE_SATURATION},
        "min_unique_colors_per_cell": color_gate.MIN_UNIQUE_COLORS,
        "sheets": {},
    }
    report: dict = {}
    placed_by_role: dict[str, list[Image.Image]] = {}
    picks_by_role: dict[str, list[int]] = {}
    contact_rows = []
    total_cells = 0
    total_texels = 0
    for role_name, role in ROLES.items():
        if "mirror_of" in role:
            source_name = role["mirror_of"]
            # Per-cell mirror (sprite skill 13.1.1): left[i] == hflip(right[i]); never the whole sheet.
            placed = [cell.transpose(Image.Transpose.FLIP_LEFT_RIGHT) for cell in placed_by_role[source_name]]
            source = ROLES[source_name]
            picks = picks_by_role[source_name]
        else:
            placed, picks = place_role(role_name, role, report)
            source = role
        placed_by_role[role_name] = placed
        picks_by_role[role_name] = picks
        cols, rows = grid_for(len(placed), role_name in NON_SQUARE_ROLES)
        grid = (cols, rows, len(placed))
        small_cells = []
        boxes = []
        for index, cell in enumerate(placed):
            if edge_alpha_count(cell):
                raise ValueError(f"{role_name}: cell {index} still touches the camera edge")
            small = scaled(cell, RUNTIME_CELL)
            if edge_alpha_count(small):
                raise ValueError(f"{role_name}: cell {index} touches the runtime cell edge")
            small_cells.append(small)
            boxes.append(alpha_bbox(small))
        sheet = pack(small_cells, cols, rows, RUNTIME_CELL)
        path, payload, counts = write_sheet(dest, role_name, sheet, grid, RUNTIME_CELL, source["sheet"])
        total_cells += len(placed)
        total_texels += sheet.width * sheet.height
        entry = {
            "raw_take": f"raw_native/{source['stem']}_sheet.png",
            "autosprite_spritesheet_id": source["sheet"],
            "native_frames": picks,
            "grid": list(grid),
            "cell_size": RUNTIME_CELL,
            "output": f"godot/assets/sprites/stage1/dalji/{path.name}",
            "sha256": hashlib.sha256(payload).hexdigest().upper(),
            "cell_unique_colors": counts,
            "alpha_bboxes_xyxy": boxes,
        }
        if "mirror_of" in role:
            entry["mirror_of"] = role["mirror_of"]
        else:
            if role.get("ground"):
                entry["ground_mode"] = role["ground"]
                entry["ground_offsets_px"] = report[role_name]["offsets"]
            if role.get("clean"):
                entry["detached_blobs_removed"] = report[role_name]["detached_blobs_removed"]
        manifest["sheets"][role_name] = entry
        contact_rows.append((role_name, small_cells, grid))
    for portal_role, (source_role, cell_size) in PORTAL.items():
        source = placed_by_role[source_role]
        count = PORTAL_GRID[0] * PORTAL_GRID[1]
        picks = [round(i * len(source) / count) % len(source) for i in range(count)]
        cells = [scaled(source[pick].crop(PORTAL_WINDOW), cell_size) for pick in picks]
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
            "camera_window_xyxy": list(PORTAL_WINDOW),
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
