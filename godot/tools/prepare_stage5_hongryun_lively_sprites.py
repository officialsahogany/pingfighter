#!/usr/bin/env python3
"""Pack the lively frontal Hongryun AutoSprite takes into Stage 5 battle sheets.

Every motion was rendered by AutoSprite (character cmuidieos000hixmuy0ou8x96)
at 24 fps. Frames come only from the full-frame RGBA re-export
(`regenerate_spritesheet`, MAX frames, 56 native 512px frames per take). The
default 32-frame export is a 256-colour palette PNG and is never a frame
source (boss sheet directive, 2026-09-27).

High-frame (v3, 2026-09-27): each motion keeps every native frame of its
chosen span (cut only around holds and dust-puff artifacts), so the runtime
plays 12-30 cells per motion instead of 8. Each 512px camera frame keeps the
position AutoSprite gave it (one fixed transform, no per-frame recentering),
fades detached sparks near the border, and is scaled to a 320px runtime cell
(the same camera at 5/8 scale, so the body draws at the same size). Every
sheet's grid (columns, rows, frames) is declared in the manifest and mirrored
by MOTION_GRIDS in the renderer.

Stun, victory and defeat start from dazed, gloating and sulking key poses that
AutoSprite framed higher than the anchor camera, so those takes are moved
straight down onto the anchor's ground line before scaling.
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
CANDIDATE = ROOT / "docs/art_candidates/hongryun_lively_20260926"
RAW = CANDIDATE / "raw_native"
DEST = ROOT / "godot/assets/sprites/stage5"
OUTPUT_VERSION = 3
CELL = 512  # native AutoSprite camera frame
RUNTIME_CELL = 320
MAX_COLUMNS = 8
EDGE_FEATHER_PX = 18
# Feet line and horizontal centre shared by every take (the anchor pose), in the 512px camera.
GROUND_ANCHOR = (256, 433)


def span(first: int, last: int, step: int = 1) -> tuple[int, ...]:
    return tuple(range(first, last + 1, step))


# role -> (native take, AutoSprite spritesheet id, native frames, ground mode)
# Anchor takes (ground mode None) share the "Front Step Anchor" camera
# (cmuidj0770003evm7owosown0) and need no shift. Key poses: stun "Dizzy X Stun"
# cmuj5q1jl000pwl7mz0ynaz4w (X eyes, open mouth, tongue out: the stun face spec,
# user pick over spiral eyes), victory "Victory Laugh" cmuj2ztlv0007bqliho664tie,
# defeat "Defeat Sulk" cmuj2zwj20007bjzvx408i44e. Their standing feet sit near
# y=422 and the seated pose near y=412 instead of 433. "fixed" lowers the whole
# take by one offset so its lowest picked row meets the ground (sways, bounces
# and dips stay). "per_frame" puts every picked frame's lowest row on the
# ground: those one-shots drift from the anchor framing to the key-pose
# framing while she never leaves the ground.
ROLES = {
    # one stride cycle: frame 28 repeats frame 4
    "walk": ("march_b_raw", "cmuijyosh000ow5rz25bh3s7u", span(4, 27), None),
    # breathing, skipping the closed-eye squint at 22-34 so the loop does not blink every second
    "idle": ("idle_raw", "cmuijyoj8000ew5rztqx26urc", span(11, 21) + span(35, 46), None),
    "hit": ("strike_frontal", "cmuijyop5000kw5rz94b73fzi", span(14, 30), None),
    "attack": ("throw_raw", "cmuijyogv000cw5rzxt9srq0g", span(28, 48), None),
    # lean in, slide, recover; 15, 28 and 35 carry large dust-puff blobs
    "dash_right": ("dash_right", "cmuijyp0r000yw5rz55b8uw1b", (10, 11, 12, 13, 14, 16, 19, 22, 25, 30, 37, 42, 47, 50, 52, 53), None),
    # lean in, slide, recover; 10 and 11 carry large dust-puff blobs
    "dash_left": ("dash_left_retry", "cmuijyonh000iw5rzctc9iyor", (6, 7, 8, 9, 12, 14, 16, 19, 22, 25, 28, 31, 34, 36, 37, 39), None),
    # every other frame of the twirl; 28 and 40 carry a white smear
    "turn": ("twirl", "cmuijyoxf000uw5rz71xa6ul2", (9, 11, 13, 15, 17, 19, 21, 23, 25, 27, 30, 32, 34, 36, 38, 41), None),
    # one full sway: left lean, through the middle, right lean, back (37 repeats 12)
    "stun": ("stun_x_loop_raw", "cmuj64ux00007fakkqnj1nx19", span(12, 36), "fixed"),
    # ready stance, crouch, spring, flames burst up, settle; 55 is the held laugh
    "victory": ("victory_burst_raw", "cmuj3ha9n0049drul8quiztvv", span(0, 28) + (55,), "per_frame"),
    # four heel bounces from a low frame (38 repeats 13), so it follows the held laugh
    "victory_loop": ("victory_laugh_loop_raw", "cmuj3habl004bdrulkokzqdp8", span(13, 37), "fixed"),
    # losing a point: flinch, the palm flame fizzles to smoke, she stays standing
    "defeat": ("defeat_slump_raw", "cmuj3had6004ddrulhnmh53x9", span(0, 21), "fixed"),
    # losing the match: knees give, she plops down and lifts a sleeve to her eye
    "defeat_slump": ("defeat_slump_raw", "cmuj3had6004ddrulhnmh53x9", span(22, 47) + (50, 55), "per_frame"),
    # seated sniffling from the sulk pose back to it (every other frame: the motion is small)
    "defeat_loop": ("defeat_sulk_loop_raw", "cmuj3ha710047drul95eu0p4x", span(0, 34, 2), "fixed"),
}

# The defeat-continue portal keeps the Stage 4+ 4x2 / 384px handoff size
# (battle_resources_boss_victory_result_specs_smoke): eight evenly spaced
# frames of the victory loop. output role -> (source role, cell size).
PORTAL_SHEETS = {"victory_portal": ("victory_loop", 384)}
PORTAL_GRID = (4, 2)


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


def lowest_row(frame: Image.Image) -> int:
    return alpha_bbox(frame)[3]


def ground_offsets(frames: list[Image.Image], mode: str | None) -> list[int]:
    if mode is None:
        return [0] * len(frames)
    ground = GROUND_ANCHOR[1]
    if mode == "fixed":
        dy = ground - max(lowest_row(frame) for frame in frames)
        return [dy] * len(frames)
    if mode == "per_frame":
        return [ground - lowest_row(frame) for frame in frames]
    raise ValueError(f"unknown ground mode {mode}")


def shifted(cell: Image.Image, dy: int) -> Image.Image:
    # The edge feather is applied in source space first, so a take clipped at
    # its own frame edge still fades out instead of leaving a straight cut.
    if dy == 0:
        return cell
    out = Image.new("RGBA", cell.size)
    out.paste(cell, (0, dy))
    return out


def scaled(cell: Image.Image, size: int) -> Image.Image:
    # Premultiplied resize so the transparent border does not bleed dark fringes.
    return cell.convert("RGBa").resize((size, size), Image.Resampling.LANCZOS).convert("RGBA")


def grid_for(count: int) -> tuple[int, int]:
    # Near-square atlases: no side more than twice the other, then the fewest
    # empty cells, then the squarest shape.
    best = None
    for cols in range(1, MAX_COLUMNS + 1):
        rows = math.ceil(count / cols)
        key = (max(cols, rows) > 2 * min(cols, rows), cols * rows - count, abs(cols - rows))
        if best is None or key < best[0]:
            best = (key, cols, rows)
    return best[1], best[2]


def write_sheet(dest: Path, name: str, sheet: Image.Image, grid: tuple[int, int, int], cell: int, sheet_id: str) -> tuple[Path, bytes]:
    failures = color_gate.check_image(sheet, grid[0], grid[1], grid[2], cell, name)
    if failures:
        raise ValueError("colour gate failed:\n" + "\n".join(failures))
    path = dest / f"stage5_hongryun_boss_{name}_lively_v{OUTPUT_VERSION}_{grid[0]}x{grid[1]}.png"
    encoded = BytesIO()
    info = PngImagePlugin.PngInfo()
    info.add_text("source", f"autosprite:{sheet_id}")
    info.add_text("grid", f"{grid[0]}x{grid[1]} frames={grid[2]} cell={cell}")
    sheet.save(encoded, format="PNG", optimize=True, pnginfo=info)
    payload = encoded.getvalue()
    if not path.exists() or path.read_bytes() != payload:
        path.write_bytes(payload)
    return path, payload


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--dest", type=Path, default=DEST, help="output folder for the packed sheets")
    dest: Path = parser.parse_args().dest
    dest.mkdir(parents=True, exist_ok=True)
    runtime_anchor = [GROUND_ANCHOR[0] * RUNTIME_CELL / CELL, GROUND_ANCHOR[1] * RUNTIME_CELL / CELL]
    manifest: dict = {
        "autosprite_character_id": "cmuidieos000hixmuy0ou8x96",
        "anchor_pose_id": "cmuidj0770003evm7owosown0",
        "frame_source": "raw_native (full-frame RGBA re-export, 24 fps)",
        "source_cell_size": CELL,
        "runtime_cell_size": RUNTIME_CELL,
        "source_ground_anchor": list(GROUND_ANCHOR),
        "runtime_ground_anchor": runtime_anchor,
        "edge_feather_px": EDGE_FEATHER_PX,
        "min_unique_colors_per_cell": color_gate.MIN_UNIQUE_COLORS,
        "sheets": {},
    }
    placed_by_role: dict[str, list[Image.Image]] = {}
    thumb = 64
    widest = max(len(frames) for _, _, frames, _ in ROLES.values())
    board = Image.new("RGB", (widest * thumb, len(ROLES) * (thumb + 14)), "#241e27")
    draw = ImageDraw.Draw(board)
    total_cells = 0
    total_texels = 0
    for row, (role, (stem, sheet_id, frames, ground_mode)) in enumerate(ROLES.items()):
        native = read_take(stem)
        feathered = []
        for source_index in frames:
            color_gate.check_source_frame(native[source_index], f"{role} source frame {source_index}")
            feathered.append(feather_cell(native[source_index]))
        offsets = ground_offsets(feathered, ground_mode)
        placed = [shifted(cell, dy) for cell, dy in zip(feathered, offsets)]
        placed_by_role[role] = placed
        cols, rows = grid_for(len(frames))
        grid = (cols, rows, len(frames))
        sheet = Image.new("RGBA", (cols * RUNTIME_CELL, rows * RUNTIME_CELL))
        boxes = []
        for index, (source_index, cell) in enumerate(zip(frames, placed)):
            if edge_alpha_count(cell):
                raise ValueError(f"{role}: frame {source_index} still touches the cell edge")
            small = scaled(cell, RUNTIME_CELL)
            if edge_alpha_count(small):
                raise ValueError(f"{role}: frame {source_index} touches the runtime cell edge")
            sheet.alpha_composite(small, ((index % cols) * RUNTIME_CELL, (index // cols) * RUNTIME_CELL))
            boxes.append(alpha_bbox(small))
            preview = small.resize((thumb, thumb), Image.Resampling.LANCZOS)
            x, y = index * thumb, row * (thumb + 14)
            board.paste(preview, (x, y), preview)
        draw.text((3, row * (thumb + 14) + thumb), f"{role} {len(frames)}f {cols}x{rows}", fill="#f3e6d0")
        path, payload = write_sheet(dest, role, sheet, grid, RUNTIME_CELL, sheet_id)
        total_cells += len(frames)
        total_texels += sheet.width * sheet.height
        manifest["sheets"][role] = {
            "raw_take": f"raw_native/{stem}_sheet.png",
            "autosprite_spritesheet_id": sheet_id,
            "native_frames": list(frames),
            "grid": list(grid),
            "cell_size": RUNTIME_CELL,
            "output": f"godot/assets/sprites/stage5/{path.name}",
            "sha256": hashlib.sha256(payload).hexdigest().upper(),
            "cell_unique_colors": color_gate.cell_color_counts(sheet, cols, rows, len(frames), RUNTIME_CELL),
            "alpha_bboxes_xyxy": boxes,
        }
        if ground_mode is not None:
            manifest["sheets"][role]["ground_mode"] = ground_mode
            manifest["sheets"][role]["ground_offsets_px"] = offsets
    for portal_role, (source_role, portal_cell) in PORTAL_SHEETS.items():
        source = placed_by_role[source_role]
        cols, rows = PORTAL_GRID
        count = cols * rows
        picks = [round(i * len(source) / count) for i in range(count)]
        portal = Image.new("RGBA", (portal_cell * cols, portal_cell * rows))
        for index, pick in enumerate(picks):
            cell = scaled(source[pick], portal_cell)
            if edge_alpha_count(cell):
                raise ValueError(f"{portal_role}: cell {index} touches the cell edge")
            portal.alpha_composite(cell, ((index % cols) * portal_cell, (index // cols) * portal_cell))
        source_frames = [manifest["sheets"][source_role]["native_frames"][pick] for pick in picks]
        path, payload = write_sheet(dest, portal_role, portal, (cols, rows, count), portal_cell, manifest["sheets"][source_role]["autosprite_spritesheet_id"])
        manifest["sheets"][portal_role] = {
            "scaled_from": source_role,
            "native_frames": source_frames,
            "grid": [cols, rows, count],
            "cell_size": portal_cell,
            "output": f"godot/assets/sprites/stage5/{path.name}",
            "sha256": hashlib.sha256(payload).hexdigest().upper(),
            "cell_unique_colors": color_gate.cell_color_counts(portal, cols, rows, count, portal_cell),
        }
    manifest["battle_cells_total"] = total_cells
    manifest["battle_texels_total"] = total_texels
    board.save(CANDIDATE / f"hongryun_lively_motion_contact_v{OUTPUT_VERSION}.png")
    (CANDIDATE / f"hongryun_lively_runtime_manifest_v{OUTPUT_VERSION}.json").write_text(
        json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8"
    )
    grids = " ".join(f"{role}={entry['grid'][0]}x{entry['grid'][1]}/{entry['grid'][2]}" for role, entry in manifest["sheets"].items())
    print(f"HONGRYUN_LIVELY_SHEETS_OK v{OUTPUT_VERSION} cells={total_cells} texels={total_texels} {grids}")


if __name__ == "__main__":
    main()
