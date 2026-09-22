"""Measure the grip anchor of every Horan (commando) painted aim sheet frame.

The twin-stick aim body sheets are empty-grip: the weapon is a separate overlay
that `stage1_player_sprite_renderer._draw_commando_aim_overlay` rotates about
the fists. The fist position per frame is authored here from the packed 160px
sheets and pasted into `FRAME_ANCHORS` of
`godot/scripts/characters/commando_aim_anchor_table.gd`.

Side bands (left / right): the aim arm is the horizontal extreme of the body in
the arm band, so the anchor is the alpha centroid of the outermost `DEPTH` px
of the silhouette inside `ARM_ROWS`.
Center band: both fists are hidden behind the torso (rear view, arms forward),
so the overlay is drawn BEHIND the body from a fixed anchor and only the muzzle
end shows past her head; the constant is authored, not measured. It sits to the
RIGHT of the head centre on purpose -- a chest-centre anchor sends the barrel
straight over the crown, which reads as a hat once the weapon is longer than the
temporary hand cannon (measured on the 2026-09-22 Joseon redesign: the net gun
bell became a funnel on her head, the singijeon rack a feather crown).

Usage (from the repo root):

    py tools/author_commando_aim_anchors.py            # print the GDScript block
    py tools/author_commando_aim_anchors.py --check    # exit 1 if the table drifted
"""

from __future__ import annotations

import os
import re
import sys

import numpy as np
from PIL import Image

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SHEET_ROOT = os.path.join(REPO_ROOT, "godot", "assets", "sprites", "characters", "commando", "painted")
TABLE_PATH = os.path.join(REPO_ROOT, "godot", "scripts", "characters", "commando_aim_anchor_table.gd")

CELL = 160
COLS = 4
FRAMES = 8
ALPHA_MIN = 96
# Rows that can contain the raised aim arm (below the buns, above the skirt hem).
ARM_ROWS = (62, 104)
# How much of the arm tip (from the outermost column inward) counts as the fist.
DEPTH = 9
CENTER_ANCHOR = (101.0, 66.0)

# animation id -> (sheet file, band)
SHEETS = {
    "aim_idle_left": ("horan_rear_aim_idle_left_p2p_v1_4x2_160.png", "left"),
    "aim_idle_center": ("horan_rear_aim_idle_center_p2p_v1_4x2_160.png", "center"),
    "aim_idle_right": ("horan_rear_aim_idle_right_p2p_v1_4x2_160.png", "right"),
    "aim_walk_left_left": ("horan_rear_aim_walk_left_left_p2p_v1_4x2_160.png", "left"),
    "aim_walk_left_center": ("horan_rear_aim_walk_left_center_p2p_v1_4x2_160.png", "center"),
    "aim_walk_left_right": ("horan_rear_aim_walk_left_right_p2p_v1_4x2_160.png", "right"),
    "aim_walk_right_left": ("horan_rear_aim_walk_right_left_p2p_v1_4x2_160.png", "left"),
    "aim_walk_right_center": ("horan_rear_aim_walk_right_center_p2p_v1_4x2_160.png", "center"),
    "aim_walk_right_right": ("horan_rear_aim_walk_right_right_p2p_v1_4x2_160.png", "right"),
}


def cell_alpha(sheet: np.ndarray, frame: int) -> np.ndarray:
    col = frame % COLS
    row = frame // COLS
    return sheet[row * CELL:(row + 1) * CELL, col * CELL:(col + 1) * CELL, 3]


def measure_side(alpha: np.ndarray, band: str) -> tuple[float, float]:
    mask = np.zeros_like(alpha, dtype=bool)
    mask[ARM_ROWS[0]:ARM_ROWS[1], :] = alpha[ARM_ROWS[0]:ARM_ROWS[1], :] >= ALPHA_MIN
    ys, xs = np.nonzero(mask)
    if xs.size == 0:
        raise RuntimeError("no arm-band alpha")
    columns = np.arange(CELL)[None, :]
    if band == "left":
        tip = mask & (columns <= xs.min() + DEPTH)
    else:
        tip = mask & (columns >= xs.max() - DEPTH)
    ys, xs = np.nonzero(tip)
    return float(xs.mean()), float(ys.mean())


def measure_all() -> dict[str, list[tuple[float, float]]]:
    result: dict[str, list[tuple[float, float]]] = {}
    for animation_id, (file_name, band) in SHEETS.items():
        path = os.path.join(SHEET_ROOT, file_name)
        sheet = np.array(Image.open(path).convert("RGBA"))
        if sheet.shape[:2] != (CELL * 2, CELL * COLS):
            raise RuntimeError(f"{file_name}: expected 640x320, got {sheet.shape[1]}x{sheet.shape[0]}")
        anchors = []
        for frame in range(FRAMES):
            if band == "center":
                anchors.append(CENTER_ANCHOR)
            else:
                anchors.append(measure_side(cell_alpha(sheet, frame), band))
        result[animation_id] = anchors
    return result


def format_block(measured: dict[str, list[tuple[float, float]]]) -> str:
    lines = ["const FRAME_ANCHORS := {"]
    for animation_id, anchors in measured.items():
        cells = ", ".join(f"Vector2({x:.1f}, {y:.1f})" for x, y in anchors)
        lines.append(f'\t"{animation_id}": [{cells}],')
    lines.append("}")
    return "\n".join(lines)


def main() -> int:
    block = format_block(measure_all())
    if "--check" in sys.argv:
        with open(TABLE_PATH, encoding="utf-8") as handle:
            table = handle.read()
        match = re.search(r"const FRAME_ANCHORS := \{\n(?:\t.*\n)*\}", table)
        if match is None or match.group(0) != block:
            print("commando_aim_anchor_table.gd FRAME_ANCHORS drifted from the measured sheets")
            print(block)
            return 1
        print("FRAME_ANCHORS matches the packed sheets")
        return 0
    print(block)
    return 0


if __name__ == "__main__":
    sys.exit(main())
