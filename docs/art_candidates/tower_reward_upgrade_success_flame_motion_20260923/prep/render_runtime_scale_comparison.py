"""Static approved art vs motion frames at the 2020x1246 runtime scale (qa/ comparison strip).

Tile 1: lower_crescent (+0.20h) under flame_crown (-0.08h) from the approved 3-piece atlas.
Tiles 2-5: motion sheet frames 0/6/12/18 placed with the host's card-space transform.
Both use the shader palette grade (chroma 0.60, gold_shift 0.35, gold_blue 0.95) and a
straight-alpha MIX over a hanji-coloured card, as tower_reward_upgrade_success_fx_host.gd draws them.

Usage: py -3 render_runtime_scale_comparison.py <approved_atlas.png> <motion_sheet.png> <out.png>
"""
import sys

import numpy as np
from PIL import Image

ATLAS, SHEET, OUT = sys.argv[1:4]
CARD_W, CARD_H = 438.0, 438.0 / (268.0 / 316.0)
BASE = max(CARD_W * 1.28, CARD_H * 1.16) / 800.0
CELL = (644, 796)
GRID_COLS = 6
CARD_CENTER_IN_CELL = (322.0, 376.349)
UNITS_PER_CELL_PX = (1.178998, 1.174592)
TILE = (640, 820)
CARD_CENTER_IN_TILE = (320.0, 380.0)
BG = np.array([11, 16, 22], np.float32) / 255.0
HANJI = np.array([221, 211, 187], np.float32) / 255.0
LUMA = np.array([0.2126, 0.7152, 0.0722], np.float32)
DOWNSCALE = 0.75


def grade(rgb):
    luma = (rgb @ LUMA)[..., None]
    g = luma + (rgb - luma) * 0.60
    g[..., 1] = g[..., 1] + (g[..., 0] - g[..., 1]) * 0.35
    g[..., 2] = g[..., 2] * 0.95
    return np.clip(g, 0, 1)


def resize_rgba(img, size):
    arr = np.asarray(img.convert("RGBA")).astype(np.float32) / 255.0
    pm = arr[..., :3] * arr[..., 3:4]
    ch = [np.asarray(Image.fromarray(np.ascontiguousarray(pm[..., c])).resize(size, Image.LANCZOS)) for c in range(3)]
    a = np.clip(np.asarray(Image.fromarray(np.ascontiguousarray(arr[..., 3])).resize(size, Image.LANCZOS)), 0, 1)
    rgb = np.clip(np.stack(ch, -1) / np.maximum(a, 1e-4)[..., None], 0, 1)
    return rgb, a


def over(canvas, rgb, a, centre):
    h, w = a.shape
    x0 = int(round(centre[0] - w / 2.0))
    y0 = int(round(centre[1] - h / 2.0))
    cx0, cy0 = max(0, x0), max(0, y0)
    cx1, cy1 = min(canvas.shape[1], x0 + w), min(canvas.shape[0], y0 + h)
    src_rgb = grade(rgb[cy0 - y0:cy1 - y0, cx0 - x0:cx1 - x0])
    src_a = a[cy0 - y0:cy1 - y0, cx0 - x0:cx1 - x0][..., None]
    dst = canvas[cy0:cy1, cx0:cx1]
    canvas[cy0:cy1, cx0:cx1] = src_rgb * src_a + dst * (1.0 - src_a)


def blank_tile():
    t = np.empty((TILE[1], TILE[0], 3), np.float32)
    t[:] = BG
    x0 = int(round(CARD_CENTER_IN_TILE[0] - CARD_W / 2.0))
    y0 = int(round(CARD_CENTER_IN_TILE[1] - CARD_H / 2.0))
    t[y0:y0 + int(round(CARD_H)), x0:x0 + int(round(CARD_W))] = HANJI
    return t


atlas = Image.open(ATLAS)
assert atlas.size == (2400, 800), atlas.size
sheet = Image.open(SHEET)
assert sheet.size == (CELL[0] * GRID_COLS, CELL[1] * 4), sheet.size
piece_px = int(round(800 * BASE))
tiles = []
static = blank_tile()
for index, dy in ((0, 0.20 * CARD_H), (1, -0.08 * CARD_H)):  # crescent first, crown over it
    rgb, a = resize_rgba(atlas.crop((index * 800, 0, index * 800 + 800, 800)), (piece_px, piece_px))
    over(static, rgb, a, (CARD_CENTER_IN_TILE[0], CARD_CENTER_IN_TILE[1] + dy))
tiles.append(static)
scale = (UNITS_PER_CELL_PX[0] * BASE, UNITS_PER_CELL_PX[1] * BASE)
size = (int(round(CELL[0] * scale[0])), int(round(CELL[1] * scale[1])))
offset = ((CELL[0] * 0.5 - CARD_CENTER_IN_CELL[0]) * scale[0], (CELL[1] * 0.5 - CARD_CENTER_IN_CELL[1]) * scale[1])
for frame in (0, 6, 12, 18):
    col, row = frame % GRID_COLS, frame // GRID_COLS
    cell = sheet.crop((col * CELL[0], row * CELL[1], (col + 1) * CELL[0], (row + 1) * CELL[1]))
    rgb, a = resize_rgba(cell, size)
    tile = blank_tile()
    over(tile, rgb, a, (CARD_CENTER_IN_TILE[0] + offset[0], CARD_CENTER_IN_TILE[1] + offset[1]))
    tiles.append(tile)
gap = 4
strip = np.zeros((TILE[1], TILE[0] * len(tiles) + gap * (len(tiles) - 1), 3), np.float32)
for k, t in enumerate(tiles):
    strip[:, k * (TILE[0] + gap):k * (TILE[0] + gap) + TILE[0]] = t
img = Image.fromarray((np.clip(strip, 0, 1) * 255 + 0.5).astype(np.uint8))
img = img.resize((int(img.width * DOWNSCALE), int(img.height * DOWNSCALE)), Image.LANCZOS)
img.save(OUT, optimize=True)
print("wrote %s %dx%d (runtime scale x%.2f); base_scale=%.5f motion cell=%s offset=(%.2f, %.2f)" % (
    OUT, img.width, img.height, DOWNSCALE, BASE, size, offset[0], offset[1]))
