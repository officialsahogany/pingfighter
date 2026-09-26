"""Serin slide dust parity (2026-09-27): the right slide/recover AutoSprite clips lost their pale dust to background
removal, the left ones kept it. Transplant the left frames' dust layer, mirrored, under the right frames.

- dust layer: light pixels (luma >= LIGHT) in the largest light connected mass of the lower band, grown one ring into
  soft partial-alpha edge pixels; the body (dark) is never copied.
- alignment: mirror the left frame, then search the (dx, dy) that best overlaps the mirrored left lower-body mask with
  the right frame's lower-body mask (the dust attaches to the legs/cloak on the ground).
- composite: the right frame is drawn OVER the mirrored dust (dust sits behind the body), pixels outside the dust keep
  their exact bytes.
usage: py -3 dust_transplant.py <left sheet> <right sheet> <out sheet> <pairs "l:r,l:r,..."> [board.png]
"""
import sys
from collections import deque

import numpy as np
from PIL import Image, ImageDraw

CELL = 160
LIGHT = 105
BODY_DARK = 95
LOWER_BAND = (100, 160)


def luma(rgb):
    return 0.299 * rgb[..., 0] + 0.587 * rgb[..., 1] + 0.114 * rgb[..., 2]


def dust_mask(cell):
    rgb = cell[..., :3].astype(np.float32)
    alpha = cell[..., 3].astype(np.float32)
    light = (luma(rgb) >= LIGHT) & (alpha >= 16)
    light[:LOWER_BAND[0], :] = False
    # largest 4-connected light mass in the lower band
    seen = np.zeros_like(light)
    best = []
    for y0, x0 in zip(*np.nonzero(light)):
        if seen[y0, x0]:
            continue
        comp, queue = [], deque([(y0, x0)])
        seen[y0, x0] = True
        while queue:
            y, x = queue.popleft()
            comp.append((y, x))
            for ny, nx in ((y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)):
                if 0 <= ny < CELL and 0 <= nx < CELL and light[ny, nx] and not seen[ny, nx]:
                    seen[ny, nx] = True
                    queue.append((ny, nx))
        if len(comp) > len(best):
            best = comp
    mask = np.zeros_like(light)
    for y, x in best:
        mask[y, x] = True
    # grow one ring into faint soft-edge pixels that are not body-dark
    grown = mask.copy()
    grown[1:, :] |= mask[:-1, :]
    grown[:-1, :] |= mask[1:, :]
    grown[:, 1:] |= mask[:, :-1]
    grown[:, :-1] |= mask[:, 1:]
    soft = grown & (alpha > 0) & ((luma(rgb) >= BODY_DARK) | (alpha < 96))
    return mask | soft


def body_mask(cell):
    rgb = cell[..., :3].astype(np.float32)
    m = (cell[..., 3] >= 128) & (luma(rgb) < BODY_DARK)
    m[:LOWER_BAND[0], :] = False
    return m


def shift(a, dx, dy):
    out = np.zeros_like(a)
    h, w = a.shape[:2]
    ys, yd = (slice(max(0, -dy), h - max(0, dy)), slice(max(0, dy), h - max(0, -dy)))
    xs, xd = (slice(max(0, -dx), w - max(0, dx)), slice(max(0, dx), w - max(0, -dx)))
    out[yd, xd] = a[ys, xs]
    return out


def best_offset(left_cell, right_cell):
    mirrored = left_cell[:, ::-1].copy()
    lb, rb = body_mask(mirrored), body_mask(right_cell)
    best = (-1.0, 0, 0)
    for dy in range(-8, 9):
        for dx in range(-30, 31):
            s = shift(lb, dx, dy)
            inter = (s & rb).sum()
            union = (s | rb).sum()
            iou = inter / union if union else 0.0
            if iou > best[0]:
                best = (iou, dx, dy)
    return best


def transplant(left_cell, right_cell, offset):
    """One fixed offset for the whole sequence: the dust is anchored to the ground like in the left clip,
    per-frame body fits would make it jitter."""
    mirrored = left_cell[:, ::-1].copy()
    iou, dx, dy = offset
    dm = shift(dust_mask(mirrored), dx, dy)
    dust = shift(mirrored, dx, dy)
    layer = np.zeros_like(right_cell)
    layer[dm] = dust[dm]
    base = Image.fromarray(layer)
    base.alpha_composite(Image.fromarray(right_cell))
    out = np.asarray(base).copy()
    untouched = ~dm
    out[untouched] = right_cell[untouched]
    return out, (round(float(iou), 3), dx, dy, int(dm.sum()))


if __name__ == "__main__":
    left_path, right_path, out_path, pairs_arg, ref_arg = sys.argv[1:6]
    board_path = sys.argv[6] if len(sys.argv) > 6 else None
    left = np.array(Image.open(left_path).convert("RGBA"))
    right = np.array(Image.open(right_path).convert("RGBA"))
    result = right.copy()
    tiles = []
    rl, rr = (int(v) for v in ref_arg.split(":"))
    ref = best_offset(left[(rl // 4) * CELL:(rl // 4 + 1) * CELL, (rl % 4) * CELL:(rl % 4 + 1) * CELL],
                      right[(rr // 4) * CELL:(rr // 4 + 1) * CELL, (rr % 4) * CELL:(rr % 4 + 1) * CELL])
    print("reference left #%d / right #%d: iou=%.3f dx=%d dy=%d" % (rl, rr, ref[0], ref[1], ref[2]))
    for pair in pairs_arg.split(","):
        li, ri = (int(v) for v in pair.split(":"))
        lx, ly = (li % 4) * CELL, (li // 4) * CELL
        rx, ry = (ri % 4) * CELL, (ri // 4) * CELL
        new_cell, info = transplant(left[ly:ly + CELL, lx:lx + CELL], right[ry:ry + CELL, rx:rx + CELL], ref)
        result[ry:ry + CELL, rx:rx + CELL] = new_cell
        print("left #%d -> right #%d  iou=%.3f dx=%d dy=%d dust_px=%d" % ((li, ri) + info))
        if board_path:
            row = []
            for label, c in (("left #%d" % li, left[ly:ly + CELL, lx:lx + CELL]), ("right #%d now" % ri, right[ry:ry + CELL, rx:rx + CELL]), ("right #%d +dust" % ri, new_cell)):
                b = Image.new("RGBA", (CELL, CELL), (72, 48, 44, 255))
                b.alpha_composite(Image.fromarray(c))
                b = b.resize((CELL * 2, CELL * 2), Image.Resampling.LANCZOS)
                ImageDraw.Draw(b).text((4, 4), label, fill=(255, 255, 0, 255))
                row.append(b)
            tiles.append(row)
    Image.fromarray(result).save(out_path, optimize=True)
    if board_path:
        out = Image.new("RGBA", (3 * 324, len(tiles) * 324), (0, 0, 0, 255))
        for r, row in enumerate(tiles):
            for c, t in enumerate(row):
                out.paste(t, (c * 324, r * 324))
        out.save(board_path)
        print(board_path, out.size)
