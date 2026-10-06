#!/usr/bin/env python3
"""Pack the tower club bandit (산적; gameplay stage 1 / variant podo, encounter `sanjeok`) AutoSprite takes into high-frame battle sheets.

Boss standard (user decision 2026-10-05; docs/art/art_direction.md "보스 캐릭터 기준",
docs/sprites/boss_sprite_runtime_contract.md "High-Frame Boss Standard"): the 2026-09-27 painted
bandit sheets (7 motions, 8-16 cells each, aliased onto the Pododaejang slots) are redrawn as a
rugged bearded painted chibi with bold ink outlines (user 2026-10-06 "수염난 투박한 치비로 가야지",
gate A choice "B 찡그린 투박이": heavy knotted brows, narrowed eyes, a gruff frown in a full black
beard, black topknot, tiger-skin mantle, ink-black hanbok, rope belt, leg wraps, straw sandals and a
huge rope-bound wooden club on his right shoulder). That pose, keyed and uploaded on a 1024 white
canvas (body 655 px, centre x 512, feet y 859), is AutoSprite character cmuw515900004rmypwa295r3m;
its generated "Front Step" pose is the anchor every neutral take starts from, and the batting-stance,
X-eyed stun, roaring-laugh victory and cross-legged sulk key poses start the skill and result takes.

Frames come only from the full-frame RGBA re-export (`regenerate_spritesheet`, MAX frame size,
MAX frames, compression "none", removeBg "ultra"). The default palette export is never a frame
source (boss_sheet_color_gate.py). Each motion keeps every distinct native frame of its chosen
span; every frame keeps the position AutoSprite gave it (one camera, one scale, no per-frame
recentering), detached dust fades near the camera border, and each frame is scaled to a 320px
runtime cell. Key-pose takes that AutoSprite framed off the anchor camera's ground line are moved
straight onto it (`ground` modes below).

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
CANDIDATE = ROOT / "docs/art_candidates/sanjeok_chibi_highframe_20261006"
RAW = CANDIDATE / "raw_native"
DEST = ROOT / "godot/assets/sprites/tower/combat/sanjeok"
DEST_RES = "godot/assets/sprites/tower/combat/sanjeok"
OUTPUT_VERSION = 1
RUNTIME_CELL = 320
MAX_COLUMNS = 8
EDGE_FEATHER_FRACTION = 18.0 / 512.0
# Rows above the anchor feet line that hold only the sandals (anchor centre).
FEET_ROWS = 60
CHARACTER_ID = "cmuw515900004rmypwa295r3m"
ANCHOR_POSE_ID = "cmuw52138000lb3o9z7c1ud2v"
KEY_POSES = {
    "batting_stance": "cmuw547e9000j8gqr7qkh7app",
    "stun_x_eyes": "cmuw51yyk0008b3o9luk04cyp",
    "victory_roar_laugh": "cmuw51zoz000cb3o9rjq9fo86",
    "defeat_sulk": "cmuw51zvp000grmypie39eg2x",
}


def span(first: int, last: int, step: int = 1) -> tuple[int, ...]:
    return tuple(range(first, last + 1, step))


# raw stem -> (re-exported spritesheet id, source video id)
TAKES: dict[str, tuple[str, str]] = {
    "walk_front_loop": ("cmuw5z7ew002gbp34ejbgjvic", "cmuw5955m000i4z3h8gh1kzgy"),
    "idle_breath_loop": ("cmuw5z7g8002ibp349xdstgy0", "cmuw59545000c4z3hgmv3znu3"),
    "club_hit": ("cmuw5z7hm002kbp34hcmccwh4", "cmuw5953c000a4z3hp2id6km3"),
    "club_ready": ("cmuw5z7di002ebp34mvatskft", "cmuw59569000k4z3hk3jbnbe2"),
    "club_charge_loop": ("cmuw5z7920028bp34w7rewfm3", "cmuw59gow000v8ngqalwe83xs"),
    "club_swing": ("cmuw5z77n0026bp34za5s30pu", "cmuw59gpz000x8ngqntcnn1to"),
    "bomb_throw_v2": ("cmuw6ptj30002tij2f8nwfkpq", "cmuw5us7l000b90rjj3afw4o5"),
    "dash_left_v3": ("cmuw6ymwo000h1458yt9y8d54", "cmuw6uc1000048bzic8phijjt"),
    "dash_right": ("cmuw5z7c0002cbp34q27ki32a", "cmuw59g99000n8ngq6navued6"),
    "twirl_turn": ("cmuw5z72u0020bp34qrabor10", "cmuw59sl2000q11rwpghqb2es"),
    "stun_loop": ("cmuw5z71f001ybp34ezfst9jl", "cmuw59sxr000w11rwc22gzu9j"),
    "victory_once": ("cmuw5z74f0022bp34ivwfaxe6", "cmuw59skf000o11rwqqpgxy6z"),
    "victory_laugh_loop": ("cmuw5z6ve001qbp34h8enizc7", "cmuw59zl5001l11rwkqwy2xpq"),
    "defeat_stand": ("cmuw5z6x5001sbp34cmmt5fj2", "cmuw59zjl001f11rw4doquiae"),
    "defeat_slump": ("cmuw5z701001wbp34p0vvmngf", "cmuw59zgo001911rwkq3tuqzh"),
    "defeat_sulk_loop": ("cmuw5z6yj001ubp343q2scuuc", "cmuw59ziu001d11rwph2jmr1w"),
}

# role -> (segments, ground mode). A segment is (label, raw stem, native frames); the renderer maps
# progress onto each segment separately when a motion has more than one. Ground modes: None keeps
# the anchor camera; "fixed" moves the whole take by one offset so its lowest picked row meets the
# anchor ground; "fixed_first" uses the first picked frame; "per_frame" grounds every frame, and its
# optional {native frame: native frame} map lets a frame whose lowest row is not the feet (the club
# swept below them) borrow a neighbour's offset.
# Frames the model doubled (mean RGBA difference below 1.0 from the previous kept frame) are left out,
# and so are frames whose club or dust reaches the camera edge (the strict 2px edge gate).
# The batting-stance key pose came back framed lower in the camera (feet 670 against the anchor's 647;
# the head and eye spacing match within about 4%), so every take that holds the stance is moved onto
# the anchor ground.
ROLES: dict[str, tuple[list[tuple[str, str, tuple[int, ...]]], tuple | None]] = {
    # One slow heavy breath from the anchor and back (1, 31, 32, 34, 36 double their neighbours).
    "idle": ([("loop", "idle_breath_loop", (0,) + span(2, 30) + (33, 35, 37, 38, 39))], None),
    # One full two-step swagger: native 3 and 27 match (mean RGBA difference 2.9), so 26 -> 3 loops.
    "walk": ([("loop", "walk_front_loop", span(3, 26))], None),
    # Ball contact, a round trip from the anchor: the club comes off the shoulder (8-9 and 11 reach the
    # top edge), swats low across the front and holds out to the side (16-21 reach the right edge),
    # sweeps back (25-29 reach the top edge) and lands back on the shoulder.
    "hit": ([("strike", "club_hit", (0,) + span(3, 7) + (10,) + span(12, 15) + span(22, 24) + span(30, 35))], None),
    # 방망이강타 ready (the ball closing in, 0.5 s): the club rises off the shoulder and he drops into the
    # wide batting stance. The take wanders through a left-hand grip with the club overhead (9-24, partly
    # at the top edge), so the clip cuts from the raised club straight into the settled stance (25 is left
    # out too: grounded onto the anchor line, its raised club reaches the top edge).
    "club_ready": ([("ready", "club_ready", (0, 2, 4, 6, 7, 8) + span(26, 31))], ("per_frame",)),
    # The held charge (1-3 s): two straining rocks of the cocked club; 41 returns to 0 (1 and 2 double 0).
    "club_charge": ([("loop", "club_charge_loop", (0,) + span(3, 40))], ("fixed",)),
    # Release: the club cocks higher over the last 0.1 s of the charge (whip), then the twisted
    # follow-through with the mantle flaring is the contact cell held through the impact hitstop, the
    # club behind him, and the heave back onto the shoulder. The whole full-speed arc reaches the camera
    # edge (12-13, 15-17; the motion-blurred low sweep 14 smears faint club alpha into the bottom edge),
    # and so does the club going back over his head (27).
    "club_swing": (
        [
            ("whip", "club_swing", span(8, 11)),
            ("follow", "club_swing", span(18, 26) + span(28, 33)),
        ],
        ("per_frame",),
    ),
    # 화약탄 투척: the empty free hand (viewer's right) rises beside his head and cocks back over the 0.6 s
    # windup, where the game draws the held bomb in it, then the arm snaps forward and down and comes
    # back. The first take showed a real ball flying at the camera, so this retake mimes the throw; its
    # 18-19 still flash a red ball and 24-28 carry broken arc trails, so both are left out.
    "bomb_throw": (
        [
            ("windup", "bomb_throw_v2", (0,) + span(6, 17)),
            ("throw", "bomb_throw_v2", span(20, 23) + span(29, 34)),
        ],
        None,
    ),
    # Lean left and slide over with a puff at the heel, the held crouch, and the lean-in frames reversed
    # to stand back up. The first two left takes charged at the camera (the body grew 17-35%); this third
    # one keeps his size and ground line (1-9 double 0; 23, 25 double their neighbours).
    "dash_left": (
        [
            ("in", "dash_left_v3", (0,) + span(10, 13)),
            ("hold", "dash_left_v3", span(14, 22) + (24, 26)),
            ("out", "dash_left_v3", (13, 12, 11, 10)),
        ],
        None,
    ),
    # Lean in, the crouched lunge with the dust puff, and the lean-in frames reversed to stand back up
    # (the take ends crouched; 1, 2 and 33 double their neighbours).
    "dash_right": (
        [
            ("in", "dash_right", (0,) + span(6, 11)),
            ("hold", "dash_right", span(12, 32)),
            ("out", "dash_right", (11, 10, 9, 8, 7, 6)),
        ],
        ("per_frame",),
    ),
    # Direction change: the first of the take's two spins (the tiger mantle flaring, a puff at the
    # feet), then the settle back to the anchor.
    "turn": ([("turn", "twirl_turn", (0,) + span(4, 12) + span(26, 30))], None),
    # Dizzy with X eyes, swaying right, left and right with the club dragging; the club head reaches the
    # left edge at 15-19; 43 returns to 0.
    "stun": ([("loop", "stun_loop", (0,) + span(2, 14) + span(20, 42))], None),
    # Point won: two proud hops, the club thrust straight up (21-23 reach the top edge) and overhead in a
    # roaring laugh.
    "victory": ([("once", "victory_once", (0,) + span(2, 20) + span(24, 36))], None),
    # The laugh loop starts and ends on the key pose (1-4 double 0); 49 returns to 0.
    "victory_loop": ([("loop", "victory_laugh_loop", (0,) + span(5, 48))], None),
    # Point lost: he grits his teeth, jerks the club upright and stamps, then hoists it back onto the
    # shoulder and stays standing.
    "defeat": ([("once", "defeat_stand", span(0, 36))], None),
    # Match lost (loot phase only): he drops to sit cross-legged with the club across his lap. The plop
    # (19-22) lands lower in the camera than the settled sit, so every frame is grounded.
    "defeat_slump": ([("once", "defeat_slump", (0, 3, 6, 9, 12, 15) + span(16, 30) + span(32, 34))], ("per_frame",)),
    # Sulking with folded arms and teary eyes; 43 returns to 0.
    "defeat_loop": ([("loop", "defeat_sulk_loop", (0,) + span(4, 12) + span(14, 16) + span(18, 20) + span(22, 39) + (41, 42))], None),
}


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


def ground_offsets(frames: list[Image.Image], mode: tuple | None, ground: int, picks: list[tuple[str, int]] | None = None, native: dict | None = None) -> list[int]:
    if mode is None:
        return [0] * len(frames)
    if mode[0] == "per_frame" and len(mode) > 1:
        borrow: dict[int, int] = mode[1]
        offsets = []
        for frame, (stem, index) in zip(frames, picks or []):
            if index in borrow:
                offsets.append(ground - lowest_row(feather_cell(native[stem][borrow[index]])))
            else:
                offsets.append(ground - lowest_row(frame))
        return offsets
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
    path = dest / f"sanjeok_{name}_chibi_hf_v{OUTPUT_VERSION}_{grid[0]}x{grid[1]}.png"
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
    """Feet line and horizontal centre of the front-step anchor, from the idle take's first frame.

    The shouldered club pushes the alpha box to one side, so the centre is the sandals' (the bottom
    FEET_ROWS rows), not the box's.
    """
    frames, cell = read_take(raw, ROLES["idle"][0][0][1])
    first = frames[ROLES["idle"][0][0][2][0]]
    _, _, _, y1 = alpha_bbox(first)
    alpha = np.asarray(first)[:, :, 3]
    _, xs = np.where(alpha[y1 - FEET_ROWS:y1 + 1] > 64)
    return (int(xs.min()) + int(xs.max())) // 2, y1, cell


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
        "boss": "Tower club bandit 산적 (stage 1 / variant podo, encounter sanjeok), rugged bearded painted chibi high-frame",
        "decided": "2026-10-06 boss standard (user: 수염난 투박한 치비); gate A user choice: B 찡그린 투박이 (scowling brute)",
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
        offsets = ground_offsets(feathered, ground_mode, anchor_y, picks, native_cache)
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
        manifest["sheets"][role] = entry
    manifest["battle_cells_total"] = total_cells
    manifest["battle_texels_total"] = total_texels
    # BPTC stores one byte per texel (16-byte 4x4 blocks), no mipmaps.
    manifest["battle_bptc_bytes"] = total_texels
    board.save(candidate / f"sanjeok_chibi_highframe_motion_contact_v{OUTPUT_VERSION}.png")
    (candidate / f"sanjeok_chibi_highframe_runtime_manifest_v{OUTPUT_VERSION}.json").write_text(
        json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8", newline="\n"
    )
    grids = " ".join(f"{role}={entry['grid'][0]}x{entry['grid'][1]}/{entry['grid'][2]}" for role, entry in manifest["sheets"].items())
    print(f"SANJEOK_HIGHFRAME_SHEETS_OK v{OUTPUT_VERSION} cells={total_cells} texels={total_texels} anchor={runtime_anchor} {grids}")


if __name__ == "__main__":
    main()
