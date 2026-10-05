#!/usr/bin/env python3
"""Pack the painted-chibi Dolmuji general (floor 6 boss, runtime variant `tetriser`) AutoSprite takes into high-frame battle sheets.

Boss standard (user decision 2026-10-05; docs/art/art_direction.md "보스 캐릭터 기준",
docs/sprites/boss_sprite_runtime_contract.md "High-Frame Boss Standard"): the 2026-09-25
watercolor 돌무지 장군 (a stone cairn golem with only an eye slit, 8 cells per motion) is redrawn as a
painted chibi with bold ink outlines. The first chibi set (gate A "A 장승 얼굴": big round amber eyes,
carved brows, a toothy grin) was not landed: the user found it too cute ("지금 얼굴은눈이커서 너무귀여움.
얼굴은 이전스타일이 낫다 몬스터같고"). Gate B kept that chibi body and brought back the old faceless head:
a glowing amber eye slit under a jagged cap stone plus a faint glowing crack mouth (choice "B 눈 틈+금
입"). That pose, keyed and uploaded with the same placement, is AutoSprite character
cmuv7ug510001140u57uxh7ko; its generated "Front Step" pose is the anchor every take starts from. The
expressions act through the slit and the crack mouth (sputtering, blazing, fading to an ember).

Frames come only from the full-frame RGBA re-export (`regenerate_spritesheet`, MAX frame size,
MAX frames, compression "none", removeBg "ultra"). The default palette export is never a frame
source (boss_sheet_color_gate.py). Each motion keeps every distinct native frame of its chosen
span; every frame keeps the position AutoSprite gave it (one camera, one scale, no per-frame
recentering), detached dust fades near the camera border, and each frame is scaled to a 320px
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
CANDIDATE = ROOT / "docs/art_candidates/dolmuji_chibi_highframe_20261005"
RAW = CANDIDATE / "raw_native"
DEST = ROOT / "godot/assets/sprites/bosses/stage6_dolmuji"
OUTPUT_VERSION = 2
RUNTIME_CELL = 320
MAX_COLUMNS = 8
EDGE_FEATHER_FRACTION = 18.0 / 512.0
CHARACTER_ID = "cmuv7ug510001140u57uxh7ko"
ANCHOR_POSE_ID = "cmuv7v9yj001k140ui6pevwzx"
KEY_POSES = {
    "stun_slit": "cmuv7va90000315jl46jfiw5p",
    "victory_blaze": "cmuv7vcg6001o140uilb67tyi",
    "defeat_ember_sulk": "cmuv7vbny001013j6vb2ied75",
}


def span(first: int, last: int, step: int = 1) -> tuple[int, ...]:
    return tuple(range(first, last + 1, step))


# raw stem -> (re-exported spritesheet id, source video id)
TAKES: dict[str, tuple[str, str]] = {
    "walk_front_loop": ("cmuv8odu5001mmq2cnladrdef", "cmuv7wzsr000kd83vp6b3yd4g"),
    "idle_breath_loop": ("cmuv8odz3001smq2cb7elq7ut", "cmuv7wzpg000ad83v1oejbsq2"),
    "fist_smash_v2": ("cmuv92vln000114a8zouf30za", "cmuv8yk020005o83reg5a7qsg"),
    "cast_summon": ("cmuv8odvt001omq2cukgyoc45", "cmuv7wzrp000gd83v5snwaa97"),
    "cast_roar": ("cmuv8odnk001emq2c0i7sgr0e", "cmuv7xbqj000r38ri2ojbabnv"),
    "cast_beam": ("cmuv8odp7001gmq2cowdwstcj", "cmuv7xbis000n38ri0pqn5evd"),
    "dash_left": ("cmuv8odqu001imq2c1k0buk4h", "cmuv7xbax000j38rijic5sljj"),
    "dash_right": ("cmuv8odsg001kmq2c35n7ys9b", "cmuv7xb9q000f38rilqwrumgw"),
    "turn_millstone": ("cmuvhaxds0001ax98zwnehz9a", "cmuvh6sh900065o5rjd2eq75o"),
    "stun_loop": ("cmuv8odlw001cmq2c1ux466ot", "cmuv7xmhf0014d83v20u9h7kr"),
    "victory_once": ("cmuv8odgy0016mq2cs3qen5wm", "cmuv7xmkj001ed83vikk5thij"),
    "victory_laugh_loop": ("cmuv8odk9001amq2cx8fgmwzh", "cmuv7xmi20016d83vuu7dqsgs"),
    "defeat_stand": ("cmuv8odbm0010mq2cgckeo9o8", "cmuv7xx19000vu4cb6ng961hr"),
    "defeat_slump": ("cmuv8odfa0014mq2cu94awi7h", "cmuv7xwl8000pu4cbrydwv0nd"),
    "defeat_sulk_loop": ("cmuv8oddn0012mq2ci87x4pqp", "cmuv7xwz7000tu4cbvh2mdj0y"),
}

# role -> (segments, ground mode). A segment is (label, raw stem, native frames); the renderer maps
# progress onto each segment separately when a motion has more than one. Ground modes: None keeps
# the anchor camera; "fixed" moves the whole take by one offset so its lowest picked row meets the
# anchor ground; "fixed_first" uses the first picked frame; "per_frame" grounds every frame.
# Frames the model doubled (mean RGBA difference below 1.0 from the previous kept frame) are left out.
ROLES: dict[str, tuple[list[tuple[str, str, tuple[int, ...]]], tuple | None]] = {
    # One full two-step cycle: native 5 and 28 match (mean RGBA difference 4.2), so 27 -> 5 loops.
    "walk": ([("loop", "walk_front_loop", span(5, 27))], None),
    # One breath from the anchor and back, the eye slit pulsing (19 and 21 double their neighbours).
    "idle": ([("loop", "idle_breath_loop", (0,) + span(5, 18) + (20,) + span(22, 40))], None),
    # Ball contact, a round trip from the anchor: the fist winds back, the heavy cross punch (native 19-20),
    # the held punch (every other frame; the shared contact moment at progress 0.5 is cell 10 = native 23)
    # and the slow pull back onto the anchor. The first take's dust cloud reached the camera edges right
    # after the punch, so this dust-free take (fist_smash_v2) replaced it.
    "hit": ([("strike", "fist_smash_v2", (0,) + span(13, 21) + (23, 27, 29, 31, 33) + span(34, 39))], None),
    # Stone guard bars and falling stones assembling (1.0 s): both fists overhead with the slit flaring,
    # the two-fist slam with a burst of light, and the crouch over the dust. After native 29 the take's
    # dust reaches the camera edges, so the cast ends by standing straight back up onto the anchor (50,
    # the first frame whose dust has cleared; 45-48 still carry white specks beside the feet).
    "cast_summon": ([("slam", "cast_summon", (0,) + span(3, 29) + (50,))], None),
    # The 천하대장군 intro (0.6 s) and the Crystal Shield forming (1.8 s): the head ducks, the cap stone
    # lifts on a blazing slit, the crack mouth splits into a roaring maw with glowing cracks, and back;
    # the held roar plays every other frame.
    "cast_roar": ([("roar", "cast_roar", (0,) + span(2, 9) + span(10, 32, 2) + span(33, 42))], None),
    # Super laser: the slit flares upward and the chest core lights while the beam charges (0.8 s); the
    # forward crouch blazes and rises back onto the anchor while it fires (1.2 s; 23-25 double 22). The
    # flare of native 6 touches the camera edge and is left out.
    "cast_beam": (
        [
            ("charge", "cast_beam", (0, 3, 4, 5) + span(7, 13)),
            ("fire", "cast_beam", span(14, 22) + span(26, 41)),
        ],
        None,
    ),
    # Lean in, the held shoulder lunge, and the lean-in frames reversed to stand back up (the takes'
    # dust reaches the camera edge after the picked hold: from native 38 on the left, 26 on the right).
    "dash_left": (
        [
            ("in", "dash_left", span(10, 13)),
            ("hold", "dash_left", span(14, 33)),
            ("out", "dash_left", (13, 12, 11, 10)),
        ],
        None,
    ),
    "dash_right": (
        [
            ("in", "dash_right", (7, 8, 9)),
            ("hold", "dash_right", span(10, 25)),
            ("out", "dash_right", (9, 8, 7)),
        ],
        None,
    ),
    # Direction change, the millstone grind: the feet stay planted while the jagged cap stone and then
    # each stone ring of the body turn one by one, the eye slit sweeping round and back to the front
    # (user choice 2026-10-06 "A 맷돌 회전" over the whole-body spin, which suits the lighter bosses).
    "turn": ([("turn", "turn_millstone", (0,) + span(6, 40))], None),
    # Dizzy: the slit sputters and the askew cap stone rocks; 43 returns to the key pose.
    "stun": ([("loop", "stun_loop", (0,) + span(5, 43))], None),
    # Point won: two heavy bounces, then the fists flex up with the slit and the crack mouth blazing
    # (the flare sparks of native 27-28 reach the camera edge and are left out).
    "victory": ([("once", "victory_once", (0,) + span(2, 26) + span(29, 38))], None),
    # The laugh loop starts and ends on the key pose: the blazing mouth pulses with the laughter.
    "victory_loop": ([("loop", "victory_laugh_loop", (0,) + span(2, 42))], None),
    # Point lost: he stays standing, the slit dims, the mouth sags into a jagged grimace and pebbles
    # crumble off his shoulders (27, 29 and 31 double their neighbours).
    "defeat": ([("once", "defeat_stand", (0,) + span(9, 26) + (28, 30, 32, 33))], None),
    # Match lost (loot phase only): he crumples down to sit hugging his knees. The seated key pose sits
    # below the anchor ground, so every frame is grounded.
    "defeat_slump": ([("once", "defeat_slump", span(18, 28))], ("per_frame",)),
    # Sulking on the floor, rubbing the dim slit (27 doubles 26); lowered onto the anchor ground.
    "defeat_loop": ([("loop", "defeat_sulk_loop", (0,) + span(5, 26) + span(28, 45))], ("fixed",)),
}

# The defeat-continue screen cuts boss_victory_sheet into a 4x2 grid of 384px cells (floors 4+).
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
    path = dest / f"dolmuji_{name}_chibi_hf_v{OUTPUT_VERSION}_{grid[0]}x{grid[1]}.png"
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
        "boss": "Dolmuji general (floor 6, runtime variant tetriser), painted chibi high-frame",
        "decided": "2026-10-05 boss standard; gate A user choice: A jangseung face (not landed, too cute); gate B user choice: B eye slit + crack mouth",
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
            "output": f"godot/assets/sprites/bosses/stage6_dolmuji/{path.name}",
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
            "output": f"godot/assets/sprites/bosses/stage6_dolmuji/{path.name}",
            "sha256": hashlib.sha256(payload).hexdigest().upper(),
            "cell_unique_colors": color_gate.cell_color_counts(portal, cols, rows, count, portal_cell),
        }
    manifest["battle_cells_total"] = total_cells
    manifest["battle_texels_total"] = total_texels
    # BPTC stores one byte per texel (16-byte 4x4 blocks), no mipmaps.
    manifest["battle_bptc_bytes"] = total_texels
    board.save(candidate / f"dolmuji_chibi_highframe_motion_contact_v{OUTPUT_VERSION}.png")
    (candidate / f"dolmuji_chibi_highframe_runtime_manifest_v{OUTPUT_VERSION}.json").write_text(
        json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8", newline="\n"
    )
    grids = " ".join(f"{role}={entry['grid'][0]}x{entry['grid'][1]}/{entry['grid'][2]}" for role, entry in manifest["sheets"].items())
    print(f"DOLMUJI_HIGHFRAME_SHEETS_OK v{OUTPUT_VERSION} cells={total_cells} texels={total_texels} anchor={runtime_anchor} {grids}")


if __name__ == "__main__":
    main()
