#!/usr/bin/env python3
"""Pack the painted-chibi Oktoseonja AutoSprite takes into high-frame Stage 3 sheets.

Every motion was rendered by AutoSprite (character cmujkgc8500068ew26zkc0mh3,
"Oktoseonja Painted Chibi v2 White") at 24 fps from the "Front Step Painted"
anchor pose or from a key pose of the same character. Frames come only from
the full-frame RGBA re-export (`regenerate_spritesheet`, MAX frames, no
compression: 56 native frames of 768px per take). The default 25/32-frame export
is a palette PNG and is never a frame source.

Each motion keeps the distinct native frames of its chosen span. Frames are cut
only around the model's padding, a body pushed out of frame, white smears and
speed streaks; long slow holds are thinned where the runtime time-compresses the
take. Each 768px camera frame keeps the position AutoSprite gave it (one fixed
transform, no per-frame recentering), fades detached sparks near the border,
gets the readability grade below and is scaled to a 320px runtime cell. Every
sheet's grid (columns, rows, frames) is declared in the manifest and mirrored by
MOTION_GRIDS in the renderer.

Key poses (stun, victory laugh, defeat sulk) that AutoSprite framed higher than
the anchor camera are moved straight down onto the anchor's feet line: "fixed"
lowers a whole loop by one offset, "per_frame" puts every frame's lowest row on
the ground (sitting down), and "ramp" moves the offset linearly from the first
picked frame to the last so a jump keeps its arc while both ends stand on the
ground.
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
CANDIDATE = ROOT / "docs/art_candidates/oktoseonja_highframe_20260927"
RAW = CANDIDATE / "raw_native"
DEST = ROOT / "godot/assets/sprites/stage3/oktoseonja/v4_painted"
OUTPUT_VERSION = 4
CELL = 768  # native AutoSprite camera frame of this character
RUNTIME_CELL = 320
MAX_COLUMNS = 8
EDGE_FEATHER_PX = 27
# Feet line and body axis of the anchor pose ("Front Step Painted"), in the 768px camera.
GROUND_ANCHOR = (387, 654)
# One 768 camera cell draws at this many game px, which keeps the anchor body
# (ear tips to soles, 562 camera px) about 96 game px tall.
RUNTIME_DRAW_SIZE = 131.0


def span(first: int, last: int, step: int = 1) -> tuple[int, ...]:
    return tuple(range(first, last + 1, step))


# role -> (native take, AutoSprite full-frame spritesheet id, native frames, ground mode)
ROLES: dict[str, tuple[str, str, tuple[int, ...], str | None]] = {
    # springy bunny hop: two hops (left, right) close the loop, 48-55 converge on the anchor
    "walk": ("bunny_hop_raw", "cmuk4c70900015h5w6mytulrx", span(4, 25), None),
    # one breath; 0-7 and 35-55 are the model's padding
    "idle": ("idle_raw", "cmuk4emjh000erk9j7g6ur1v2", span(8, 34), None),
    # wind-up, swing, the white mirror flash from 20 (the 0.5 contact apex), cool-down
    "hit": ("strike_raw", "cmuk4emoe000krk9j36jgoe7v", span(5, 35), None),
    # raise to the face and overhead in full, the slow glowing hold every fourth
    # frame, the lowering every other frame (2.2 s of video in the 0.85 s banner)
    "mirror_cast": ("mirror_cast_raw", "cmuk4empr000mrk9jcam7lia3", span(3, 15) + span(17, 41, 4) + span(43, 55, 2), None),
    # gather, swing, jade trail, the burst peaks at 38 (launch); from 39 the rays hit
    # the frame edge and from 40 the whole body is tinted jade
    "rabbit_cast": ("rabbit_cast_raw", "cmuk4emrb000ork9j0gfp5xoz", (11, 13, 15) + span(16, 38), None),
    # 13-16 push the body out of the right edge and 18-20 carry white smears
    "dash_left": ("dash_left_raw", "cmuk4emsw000qrk9jar6113ut", span(9, 12) + span(21, 41, 2) + span(42, 52), None),
    # 9, 18 and 19 carry speed streaks; the long slide is thinned
    "dash_right": ("dash_right_raw", "cmuk4emuf000srk9j5g316key", span(5, 8) + (10, 12, 14, 16, 17) + (20, 21, 23, 25, 27) + span(28, 34) + (36, 38, 40), None),
    # every other frame of the twirl (0.44 s on screen)
    "turn": ("twirl_raw", "cmuk4emmy000irk9j5yeanmxl", span(3, 39, 2), None),
    # one full X-eyed sway from the Dizzy X Stun pose back to it; 41-55 converge
    "stun": ("stun_x_loop_raw", "cmuk4emf7000ark9jt4ym682q", span(3, 40), "fixed"),
    # crouch, hop, the mirror's sun burst, land in the laugh pose (1.44 s at 24 fps)
    "victory": ("victory_burst_raw", "cmuk4em920008rk9jkgrrr83t", span(2, 35), "ramp"),
    # laughing bounce from the laugh pose back to it
    "victory_loop": ("victory_laugh_loop_raw", "cmuk4em7o0006rk9jc16dfezu", span(5, 43), "fixed"),
    # losing a point: she flinches and her ears droop while she stays standing
    "defeat": ("defeat_slump_raw", "cmuk4emhn000crk9j5qvs9vg1", span(9, 22), None),
    # losing the match: she plops down into the sulk pose
    "defeat_slump": ("defeat_slump_raw", "cmuk4emhn000crk9j5qvs9vg1", span(33, 46), "per_frame"),
    # seated sniffling, two small cycles, every other frame
    "defeat_loop": ("defeat_sulk_loop_raw", "cmuk4em640004rk9jj6pzs1hw", span(10, 48, 2), "fixed"),
}

# Readability grade (user 2026-09-28: "어두운 돌바닥에서 남색 치마와 윤곽이 읽히도록
# 대비를 원화보다 조금 진하게"). One set of values for every cell, applied to the
# 768px camera frame before the runtime downscale: a luminance unsharp mask, a
# mild global contrast and saturation lift, a small lift of the dark navy skirt,
# and a soft ink rim on the outer silhouette band. Pixel values are in 768px
# camera units.
GRADE = {
    "contrast": 1.12,
    "saturation": 1.15,
    "unsharp_radius_px": 3.0,
    "unsharp_amount": 0.65,
    "navy_lift": 0.16,
    "rim_px": 4.5,
    "rim_strength": 0.62,
    "rim_color": (26, 22, 34),
}
LUMA = np.array([0.299, 0.587, 0.114], dtype=np.float32)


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


def grade_cell(frame: Image.Image) -> Image.Image:
    data = np.asarray(frame, dtype=np.float32) / 255.0
    rgb, alpha = data[..., :3], data[..., 3]
    radius = GRADE["unsharp_radius_px"]
    lum = (rgb * alpha[..., None]) @ LUMA
    alpha_blur = np.maximum(ndimage.gaussian_filter(alpha, radius), 1e-4)
    detail = lum - ndimage.gaussian_filter(lum, radius) * alpha / alpha_blur
    rgb = rgb + (GRADE["unsharp_amount"] * detail)[..., None]
    rgb = (rgb - 0.5) * GRADE["contrast"] + 0.5
    grey = (rgb @ LUMA)[..., None]
    rgb = grey + (rgb - grey) * GRADE["saturation"]
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    navy = np.clip((b - np.maximum(r, g)) * 4.0, 0.0, 1.0) * np.clip((0.45 - grey[..., 0]) * 4.0, 0.0, 1.0)
    rgb = rgb + (GRADE["navy_lift"] * navy)[..., None] * np.array([0.35, 0.55, 1.0], dtype=np.float32)
    solid = alpha > 0.5
    distance = ndimage.distance_transform_edt(solid)
    band = np.clip(1.0 - (distance - 0.5) / GRADE["rim_px"], 0.0, 1.0) * solid
    band = ndimage.gaussian_filter(band, 0.9) * solid
    ink = np.array(GRADE["rim_color"], dtype=np.float32) / 255.0
    weight = (GRADE["rim_strength"] * band)[..., None]
    rgb = rgb * (1.0 - weight) + ink * weight
    out = np.concatenate([np.clip(rgb, 0.0, 1.0), alpha[..., None]], axis=2)
    return Image.fromarray(np.clip(np.rint(out * 255.0), 0, 255).astype(np.uint8))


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
    if mode == "ramp":
        start = ground - lowest_row(frames[0])
        end = ground - lowest_row(frames[-1])
        last = max(1, len(frames) - 1)
        return [round(start + (end - start) * index / last) for index in range(len(frames))]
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
    path = dest / f"oktoseonja_boss_{name}.png"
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
    parser.add_argument("--no-grade", action="store_true", help="skip the readability grade (comparison boards only)")
    args = parser.parse_args()
    dest: Path = args.dest
    dest.mkdir(parents=True, exist_ok=True)
    runtime_anchor = [GROUND_ANCHOR[0] * RUNTIME_CELL / CELL, GROUND_ANCHOR[1] * RUNTIME_CELL / CELL]
    manifest: dict = {
        "autosprite_character_id": "cmujkgc8500068ew26zkc0mh3",
        "anchor_pose_id": "cmujkh0200013ozqjbcbi5dkc",
        "key_pose_ids": {"stun": "cmuk3zd5u001kn6dc8fsi27pd", "victory_laugh": "cmuk3zdm5001on6dcga2be6yl", "defeat_sulk": "cmuk3zei00003dhfbyv16gq9a"},
        "frame_source": "raw_native (full-frame RGBA re-export, 24 fps)",
        "source_cell_size": CELL,
        "runtime_cell_size": RUNTIME_CELL,
        "runtime_draw_size": RUNTIME_DRAW_SIZE,
        "source_ground_anchor": list(GROUND_ANCHOR),
        "runtime_ground_anchor": runtime_anchor,
        "edge_feather_px": EDGE_FEATHER_PX,
        "readability_grade": None if args.no_grade else {key: list(value) if isinstance(value, tuple) else value for key, value in GRADE.items()},
        "min_unique_colors_per_cell": color_gate.MIN_UNIQUE_COLORS,
        "sheets": {},
    }
    thumb = 64
    widest = max(len(frames) for _, _, frames, _ in ROLES.values())
    board = Image.new("RGB", (widest * thumb, len(ROLES) * (thumb + 14)), "#241e27")
    draw = ImageDraw.Draw(board)
    total_cells = 0
    total_texels = 0
    for row, (role, (stem, sheet_id, frames, ground_mode)) in enumerate(ROLES.items()):
        if list(frames) != sorted(frames) or len(set(frames)) != len(frames):
            raise ValueError(f"{role}: native frames must move forward without repeats")
        native = read_take(stem)
        feathered = []
        for source_index in frames:
            color_gate.check_source_frame(native[source_index], f"{role} source frame {source_index}")
            feathered.append(feather_cell(native[source_index]))
        offsets = ground_offsets(feathered, ground_mode)
        placed = [shifted(cell, dy) for cell, dy in zip(feathered, offsets)]
        cols, rows = grid_for(len(frames))
        grid = (cols, rows, len(frames))
        sheet = Image.new("RGBA", (cols * RUNTIME_CELL, rows * RUNTIME_CELL))
        boxes = []
        for index, (source_index, cell) in enumerate(zip(frames, placed)):
            if edge_alpha_count(cell):
                raise ValueError(f"{role}: frame {source_index} still touches the cell edge")
            small = scaled(cell if args.no_grade else grade_cell(cell), RUNTIME_CELL)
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
            "output": f"godot/assets/sprites/stage3/oktoseonja/v4_painted/{path.name}",
            "sha256": hashlib.sha256(payload).hexdigest().upper(),
            "cell_unique_colors": color_gate.cell_color_counts(sheet, cols, rows, len(frames), RUNTIME_CELL),
            "alpha_bboxes_xyxy": boxes,
        }
        if ground_mode is not None:
            manifest["sheets"][role]["ground_mode"] = ground_mode
            manifest["sheets"][role]["ground_offsets_px"] = offsets
    manifest["battle_cells_total"] = total_cells
    manifest["battle_texels_total"] = total_texels
    suffix = "_ungraded" if args.no_grade else ""
    board.save(CANDIDATE / f"oktoseonja_highframe_motion_contact_v{OUTPUT_VERSION}{suffix}.png")
    (CANDIDATE / f"oktoseonja_highframe_runtime_manifest_v{OUTPUT_VERSION}{suffix}.json").write_text(
        json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8"
    )
    grids = " ".join(f"{role}={entry['grid'][0]}x{entry['grid'][1]}/{entry['grid'][2]}" for role, entry in manifest["sheets"].items())
    print(f"OKTOSEONJA_HIGHFRAME_SHEETS_OK v{OUTPUT_VERSION}{suffix} cells={total_cells} texels={total_texels} {grids}")


if __name__ == "__main__":
    main()
