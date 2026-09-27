#!/usr/bin/env python3
"""Pack the Hwanmyo Yeonmyo (Stage 3 boss, compatibility id `menhera`) AutoSprite takes into high-frame battle sheets.

Every motion was rendered by AutoSprite (character cmsa7ivsp001ow1fhja72fok5) at
24 fps. Frames come only from the full-frame RGBA re-export
(`regenerate_single_spritesheet`, frameSize 512, MAX frames, compression
"none", removeBg "ultra"): 49 native 512px frames for the August takes and 56
for the 2026-09-27 stun and idle takes. The accepted 8-cell sheets were packed
from the same videos with the "ultra" background removal (every old cell
matches native frame 6*i of its ultra re-export); the default removal keeps a
dark disc behind the victory ring and a grey bubble behind the tear cast, so it
is not a frame source. The default 32-frame export is a 256-colour palette PNG
and is never a frame source either (boss sheet directive, 2026-09-27).

High-frame (v1, 2026-09-27): each motion keeps every distinct native frame of
the span the accepted 8-cell sheet played (cut only around the model's
repeated first frame, blinks, smears and clipped frames), so the runtime plays
14-47 cells per motion instead of 8. Each 512px camera frame keeps the
position AutoSprite gave it (one fixed transform, no per-frame recentering),
fades detached sparks near the border, and is scaled to a 320px runtime cell
(the same camera at 5/8 scale, so the body draws at one size). Every sheet's
grid (columns, rows, frames) is declared in the manifest and mirrored by
MOTION_GRIDS in stage3_menhera_boss_actor_renderer.gd, together with the cell
where each progress segment starts (MOTION_SEGMENTS).

Takes framed away from the front-step anchor camera are moved straight onto
the anchor's ground line before scaling: the dizzy stun key pose sits higher,
the tear cast pose a little higher, and the chest throw drifts from below the
line to above it while she stays planted.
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
CANDIDATE = ROOT / "docs/art_candidates/yeonmyo_highframe_20260927"
RAW = CANDIDATE / "raw_native"
DEST = ROOT / "godot/assets/sprites/stage3/yeonmyo"
OUTPUT_VERSION = 1
CELL = 512  # native AutoSprite camera frame
RUNTIME_CELL = 320
MAX_COLUMNS = 8
EDGE_FEATHER_PX = 18
# Feet line (lowest opaque row of the planted foot) and horizontal centre of the
# "Front Step Anchor" pose cmsa7xhbk004p29xkt5gyqs86, in the 512px camera.
GROUND_ANCHOR = (256, 420)
CHARACTER_ID = "cmsa7ivsp001ow1fhja72fok5"
ANCHOR_POSE_ID = "cmsa7xhbk004p29xkt5gyqs86"


def span(first: int, last: int, step: int = 1) -> tuple[int, ...]:
    return tuple(range(first, last + 1, step))


# raw stem -> (ultra re-export spritesheet id, source video id, accepted take spritesheet id)
TAKES = {
    "walk_right_ultra": ("cmujkojdl000312k95gwlcxas", "cmsa7zica0058w1fhcgh4b8zg", "cmsa82gge006sqd1pa1v782ll"),
    "walk_left_ultra": ("cmujkol4v000512k9fv7ief8f", "cmsa83ivv007kqd1p5270augl", "cmsa86v9n0010xkqiaijrl6jn"),
    "idle_breath_loop_ultra": ("cmujkudde0005nnn9lrpg63k1", "cmujkp7m2000v8zw3m3dhte0a", "cmujkqodh0006edbvfp6qtyvi"),
    "tearfall_cast_ultra": ("cmujkguaq000i8ew2qa33gxlr", "cmsbi6fw70051b1ky188152wv", "cmsbi8jju000atiwecpvvn00f"),
    "curse_chest_throw_ultra": ("cmujkojbk000112k9h8nahrkv", "cmsbix00h000roxjqy4rh05le", "cmsbiztga004i11mdkkshkece"),
    "hit_seal_burst_v2_ultra": ("cmujkojbq0005lihqymiamjaq", "cmsa89p8500228cmtu4sowhow", "cmsa8cuw5000gprwyq3ahyhqo"),
    "hit_talisman_ring_v3_ultra": ("cmujkonul0007lihqgv2bkd3u", "cmsa8e843007629xktiyzul29", "cmsa8h2ds008729xkv141i8vq"),
    "dash_right_ultra": ("cmujkovop000g12k9p5ur5yoj", "cmsa89p0e001u8cmti56fxocl", "cmsa8csy5003uxkqi4gebqths"),
    "dash_left_ultra": ("cmujkowkp000k8zw37skf2hbq", "cmsa89p27001y8cmtg6hsqufx", "cmsa8c2b2008punybxp4vo3kj"),
    "turn_ultra": ("cmujkoz7h000o8zw3jws3vba4", "cmsa89ows001q8cmtd8h4sl37", "cmsa8cnh3006dw1fh1gjyb8bf"),
    "stun_x_loop_ultra": ("cmujkujmu0007nnn9rrgbgpis", "cmujkp7mx000x8zw355p9p52b", "cmujkql72000110myhhhef441"),
    "victory_ultra": ("cmujkpa0100178zw3eognou94", "cmsa89oi8001i8cmttrcz9qds", "cmsa8brl7008funyb6y7udx9w"),
    "defeat_ultra": ("cmujkoxix000m8zw3yq5w4ijq", "cmsa89oly001m8cmt8xk5cnsv", "cmsa8bitw0031xkqik7u60wc6"),
}

# role -> (segments, ground mode). A segment is (label, raw stem, native frames);
# the renderer maps motion progress onto each segment separately (MOTION_SEGMENTS).
# Ground modes: None keeps the anchor camera; "fixed" lowers or raises the whole
# take by one offset so its lowest picked row meets the ground; "fixed_first"
# uses the first picked frame's feet (talismans or the tail tip dip below them
# later); "per_frame" puts every picked frame's lowest row on the ground.
ROLES = {
    # one stride cycle: native 24 repeats 0; 1 repeats the pinned first frame;
    # the second cycle blinks at 38-40
    "walk_right": ([("loop", "walk_right_ultra", (0,) + span(2, 23))], None),
    # the second stride cycle: 48 repeats 24 (and 0); the first cycle blinks at 22-24
    "walk_left": ([("loop", "walk_left_ultra", span(25, 48))], None),
    # one breath from the front-step anchor back to it (26 repeats 0); the take
    # doubles most frames, so the repeats are dropped
    "idle": ([("loop", "idle_breath_loop_ultra", (0, 4, 6, 7, 8, 9, 10, 11, 12, 14, 15, 18, 21, 24))], None),
    # talisman ring, paws glow, ring scatters and fades (the accepted sheet played 0-42);
    # 1 repeats 0, 28 carries a grey bubble arc. The short blink at 22-24 stays:
    # cutting three frames would make the orbiting talisman ring skip.
    "tearfall_cast": ([("cast", "tearfall_cast_ultra", (0,) + span(2, 27) + span(29, 42))], ("fixed_first",)),
    # wind-up with the chest held (progress 0-0.5), swing and throw until the chest
    # has left the frame (0.5-5/6), empty-paw follow-through after the projectile
    # release at 0.5 s of the 0.6 s window (5/6-1); 1-4 and 16 repeat the frame before
    "curse_chest_throw": (
        [
            ("windup", "curse_chest_throw_ultra", (0,) + span(5, 15) + span(17, 20)),
            ("throw", "curse_chest_throw_ultra", span(21, 31)),
            ("follow", "curse_chest_throw_ultra", span(32, 42, 2)),
        ],
        ("per_frame",),
    ),
    # ball contact, as the accepted composite: seal-burst v2 builds the giant paw
    # (steps 0-3), its fully grown paw is the contact apex (step 4), and the
    # talisman-ring v3 take (ring removed by the ultra matte) recovers (steps 5-7).
    # v2 25-38 push the paw through the bottom of the camera and are not used.
    "attack": (
        [
            ("build", "hit_seal_burst_v2_ultra", (0, 5, 8) + span(10, 23)),
            ("apex", "hit_seal_burst_v2_ultra", (24,)),
            ("recover", "hit_talisman_ring_v3_ultra", span(18, 42, 3)),
        ],
        None,
    ),
    # lean, low slide with squeezed eyes, recovery; the static head and tail are dropped
    "dash_right": ([("dash", "dash_right_ultra", (5,) + span(7, 16) + span(18, 31))], None),
    "dash_left": ([("dash", "dash_left_ultra", (4,) + span(6, 16) + span(18, 32))], None),
    # every other frame of the accepted 0-41 span (it plays in 0.385 s), minus the blink at 6-8
    "turn": ([("turn", "turn_ultra", (0, 2, 4) + span(9, 41, 2))], None),
    # X-eyed dizzy sway (two side-to-side wobbles); 0-2 and 52-55 hold the key pose
    # (the first/last-frame convergence pause), 9 and 21 repeat the frame before
    "stun": ([("loop", "stun_x_loop_ultra", tuple(i for i in span(3, 51) if i not in (9, 21)))], ("fixed",)),
    # talismans light up and ring her, then orbit and dim (the whole take, one pass)
    "victory": ([("once", "victory_ultra", (0,) + span(2, 48))], None),
    # losing a point: talismans droop and fall, she stays standing
    "defeat": ([("once", "defeat_ultra", (0,) + span(2, 21))], None),
    # losing the match (loot phase only): she sinks down and sits among the fallen talismans
    "defeat_slump": ([("once", "defeat_ultra", span(22, 36) + (39,))], None),
}

# The defeat-continue screen cuts boss_victory_sheet into a 4x2 grid
# (defeat_continue_visual_projection.gd): eight evenly spaced frames of the
# victory ring orbit. output role -> (source role, native frames, cell size).
PORTAL_SHEETS = {"victory_portal": ("victory", (20, 23, 26, 29, 32, 35, 38, 41), 384)}
PORTAL_GRID = (4, 2)
# boss_attack_sheet feeds battle_update_effects_sprite_context_builder: a square
# sheet of 512px or more switches the shared ball contact to 16 steps of 0.045 s.
# The contact sheet stays non-square so the shared 8 x 0.075 s clock is unchanged.
NON_SQUARE_ROLES = ("attack",)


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


def ground_offsets(frames: list[Image.Image], mode: tuple | None) -> list[int]:
    if mode is None:
        return [0] * len(frames)
    ground = GROUND_ANCHOR[1]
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


def grid_for(count: int, non_square: bool = False) -> tuple[int, int]:
    # Near-square atlases: no side more than twice the other, then the fewest
    # empty cells, then the squarest shape. A non-square role skips cols == rows.
    best = None
    for cols in range(1, MAX_COLUMNS + 1):
        rows = math.ceil(count / cols)
        if non_square and cols == rows:
            continue
        key = (max(cols, rows) > 2 * min(cols, rows), cols * rows - count, abs(cols - rows))
        if best is None or key < best[0]:
            best = (key, cols, rows)
    return best[1], best[2]


def write_sheet(dest: Path, name: str, sheet: Image.Image, grid: tuple[int, int, int], cell: int, sheet_ids: list[str]) -> tuple[Path, bytes]:
    failures = color_gate.check_image(sheet, grid[0], grid[1], grid[2], cell, name)
    if failures:
        raise ValueError("colour gate failed:\n" + "\n".join(failures))
    path = dest / f"stage3_yeonmyo_{name}_highframe_v{OUTPUT_VERSION}_{grid[0]}x{grid[1]}.png"
    encoded = BytesIO()
    info = PngImagePlugin.PngInfo()
    info.add_text("source", "autosprite:" + ",".join(sheet_ids))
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
        "boss": "Hwanmyo Yeonmyo (Stage 3, compatibility id menhera)",
        "autosprite_character_id": CHARACTER_ID,
        "anchor_pose_id": ANCHOR_POSE_ID,
        "stun_pose_id": "cmujk5wuj000312iddzwr5yk8",
        "frame_source": "raw_native (regenerate_single_spritesheet, frameSize 512, MAX frames, compression none, removeBg ultra; 24 fps)",
        "source_cell_size": CELL,
        "runtime_cell_size": RUNTIME_CELL,
        "source_ground_anchor": list(GROUND_ANCHOR),
        "runtime_ground_anchor": runtime_anchor,
        "edge_feather_px": EDGE_FEATHER_PX,
        "min_unique_colors_per_cell": color_gate.MIN_UNIQUE_COLORS,
        "takes": {stem: {"regenerated_spritesheet_id": ids[0], "video_id": ids[1], "accepted_take_spritesheet_id": ids[2]} for stem, ids in TAKES.items()},
        "sheets": {},
    }
    native_cache: dict[str, list[Image.Image]] = {}
    placed_by_role: dict[str, list[Image.Image]] = {}
    frames_by_role: dict[str, list[int]] = {}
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
                native_cache[stem] = read_take(stem)
            native = native_cache[stem]
            color_gate.check_source_frame(native[source_index], f"{role} {stem} source frame {source_index}")
            feathered.append(feather_cell(native[source_index]))
        offsets = ground_offsets(feathered, ground_mode)
        placed = [shifted(cell, dy) for cell, dy in zip(feathered, offsets)]
        placed_by_role[role] = placed
        frames_by_role[role] = [index for _, index in picks]
        cols, rows = grid_for(len(picks), role in NON_SQUARE_ROLES)
        grid = (cols, rows, len(picks))
        sheet = Image.new("RGBA", (cols * RUNTIME_CELL, rows * RUNTIME_CELL))
        if role in NON_SQUARE_ROLES and sheet.width == sheet.height:
            raise ValueError(f"{role}: boss_attack_sheet must stay non-square, got {sheet.size}")
        boxes = []
        for index, ((stem, source_index), cell) in enumerate(zip(picks, placed)):
            if edge_alpha_count(cell):
                raise ValueError(f"{role}: {stem} frame {source_index} still touches the cell edge")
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
            "output": f"godot/assets/sprites/stage3/yeonmyo/{path.name}",
            "sha256": hashlib.sha256(payload).hexdigest().upper(),
            "cell_unique_colors": color_gate.cell_color_counts(sheet, cols, rows, len(picks), RUNTIME_CELL),
            "alpha_bboxes_xyxy": boxes,
        }
        if ground_mode is not None:
            entry["ground_mode"] = ground_mode[0]
            entry["ground_offsets_px"] = offsets
        manifest["sheets"][role] = entry
    for portal_role, (source_role, native_frames, portal_cell) in PORTAL_SHEETS.items():
        source = placed_by_role[source_role]
        cols, rows = PORTAL_GRID
        count = cols * rows
        if len(native_frames) != count:
            raise ValueError(f"{portal_role}: needs {count} frames")
        picks = [frames_by_role[source_role].index(native) for native in native_frames]
        portal = Image.new("RGBA", (portal_cell * cols, portal_cell * rows))
        for index, pick in enumerate(picks):
            cell = scaled(source[pick], portal_cell)
            if edge_alpha_count(cell):
                raise ValueError(f"{portal_role}: cell {index} touches the cell edge")
            portal.alpha_composite(cell, ((index % cols) * portal_cell, (index // cols) * portal_cell))
        sheet_ids = manifest["sheets"][source_role]["autosprite_spritesheet_ids"]
        path, payload = write_sheet(dest, portal_role, portal, (cols, rows, count), portal_cell, sheet_ids)
        manifest["sheets"][portal_role] = {
            "scaled_from": source_role,
            "native_frames": list(native_frames),
            "grid": [cols, rows, count],
            "cell_size": portal_cell,
            "output": f"godot/assets/sprites/stage3/yeonmyo/{path.name}",
            "sha256": hashlib.sha256(payload).hexdigest().upper(),
            "cell_unique_colors": color_gate.cell_color_counts(portal, cols, rows, count, portal_cell),
        }
    manifest["battle_cells_total"] = total_cells
    manifest["battle_texels_total"] = total_texels
    # BPTC stores one byte per texel (16-byte 4x4 blocks), no mipmaps.
    manifest["battle_bptc_bytes"] = total_texels
    board.save(CANDIDATE / f"yeonmyo_highframe_motion_contact_v{OUTPUT_VERSION}.png")
    (CANDIDATE / f"yeonmyo_highframe_runtime_manifest_v{OUTPUT_VERSION}.json").write_text(
        json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8"
    )
    grids = " ".join(f"{role}={entry['grid'][0]}x{entry['grid'][1]}/{entry['grid'][2]}" for role, entry in manifest["sheets"].items())
    print(f"YEONMYO_HIGHFRAME_SHEETS_OK v{OUTPUT_VERSION} cells={total_cells} texels={total_texels} {grids}")


if __name__ == "__main__":
    main()
