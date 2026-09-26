"""Sprite sheet frame-edge cuts: source gate, runtime audit and repair (환격전, 2026-09-26).

User report (2026-09-26): Serin's dash dust and the floor-6 boss's dust read as "cut inside a square
box". Cause: AutoSprite renders every motion inside a fixed video frame. Dust, bursts, trails, hair and
limbs that leave that frame are cut there, and packing then places the whole frame inside the runtime
cell, so the cut shows up as a perfectly straight edge INSIDE the cell. Checks that only look at the
runtime cell border pass (vacuous for this failure).

Signature: a painted/LANCZOS-resampled silhouette ramps in over 1-2 px and wanders from row to row
(e.g. 0, 23, 228, 255). A frame cut steps 0 -> 255 in one pixel, on the same column for many rows,
and nothing lies beyond it (it is the content's extreme on that side).

Subcommands
  native <cell> <source png>...
      Authoritative production gate. Any alpha in the outer EDGE_BAND px of any native AutoSprite frame
      (cells of <cell> px, row-major) is a cut. Every packer runs this before packing and refuses the
      frame (regenerate with more padding) or records an explicit `repair` decision.
  audit [--json out] [--list paths.txt] <png or dir>...
      Runtime sheets, candidate list. Per cell: flat straight cuts at the content extreme (left/right/
      top; a flat bottom is feet/dust on the ground) and any content on the cell border. Natural straight
      edges (vertical legs, flat hat tops) can match, so confirm on a zoom board. Grid comes only from a
      manifest next to the sheet or a "<cols>x<rows>_<cell>" filename token whose size matches the image;
      hard-edged (pixel-art/aliased) sheets get the border test only.
  repair <sheet.png> <cols> <rows> <cell> <out.png> --lines left=..,right=..[,top=..,bottom=..]
         [--shape wave|taper] [--sides left,right,...] [--cells 1,2,...] [--report out.json]
      Deterministic dissolve on the declared native-frame edge lines (cell coordinates; any content
      reaching a declared line, +-1 px for a mid-pixel edge, is a cut) and on the cell border, then the
      cell is re-audited. Only pixels inside the band change (RGB kept, alpha floor on touched pixels).
        wave  - narrow band (6-10% of the cell by cut length) waving along the edge: hair ends, light
                rays, speed lines, thrown props.
        taper - dust masses cut on a tall edge (a slide's dust wave, cloud banks): the band deepens toward
                the top of a ground-anchored cut (toward both ends of a mid-air one), so the mass thins
                into wisps along a slope. A plain wave on such a mass leaves a blurred vertical wall at
                game scale (2026-09-27 in-game review of Serin's dash recovery).
      Use it for effect/hair ends only. A cut through a body part or prop (head, hand, foot, weapon,
      shield) needs regeneration with more frame padding, not a fade.

Exit code 1 when anything is flagged (native/audit) or a repaired cell still has a cut (repair).
"""
import hashlib
import json
import re
import sys
from pathlib import Path

import numpy as np
from PIL import Image

STRONG = 48
EMPTY = 8
HARD_IN = 160
CUT_MIN = 96
FLAT_STEP = 16
MIN_HARD_RUN = 3
FRAME_CONTACT = 32
EDGE_BAND = 2
SOFT_EDGE_MIN = 0.2
MAX_SHEET_PIXELS = 40_000_000
FADE_PER_CUT_PX = 1.2
FADE_MIN_OF_CELL = 0.06
FADE_MAX_OF_CELL = 0.10
WAVE_AMP = 0.9
WAVE_FEATURE_OF_WIDTH = 0.7
EDGE_SOFTNESS = 0.5
GRAIN_AMP = 0.15
TAPER_DEPTH_PER_LEN = 1.5
TAPER_MAX_OF_CELL = 0.25
TAPER_BASE = 0.6
ISLAND_MAX_OF_CELL2 = 0.0008
TAPER_POWER = 1.8
TAPER_SOFTNESS = 0.6
TAPER_GRAIN = 0.3
GRID_TOKEN = re.compile(r"(\d+)x(\d+)_(\d+)")
SIDES = ("left", "right", "top", "bottom")
Image.MAX_IMAGE_PIXELS = None


# ---------------------------------------------------------------- shared helpers

def runs_of(mask):
    """[(start, length)] of consecutive True values."""
    out, start = [], None
    for index, value in enumerate(list(mask) + [False]):
        if value and start is None:
            start = index
        elif not value and start is not None:
            out.append((start, index - start))
            start = None
    return out


def _scalar(value):
    return int(value[0] if isinstance(value, list) else value)


def _candidates_from_manifest(data):
    if not isinstance(data, dict):
        return []
    blocks = []
    grid = data.get("grid")
    if isinstance(grid, dict):
        blocks += [(b.get("columns"), b.get("rows"), b.get("cell")) for b in (grid, grid.get("default"), grid.get("loops")) if isinstance(b, dict)]
    runtime = data.get("runtime_grid")
    if isinstance(runtime, dict):
        blocks.append((runtime.get("cols"), runtime.get("rows"), runtime.get("cell")))
    sheets = data.get("sheets")
    if isinstance(sheets, list):
        blocks += [(s["grid"][0], s["grid"][1], s.get("cell")) for s in sheets
                   if isinstance(s, dict) and isinstance(s.get("grid"), list) and len(s["grid"]) >= 2]
    out = []
    for cols, rows, cell in blocks:
        try:
            out.append((_scalar(cols), _scalar(rows), _scalar(cell)))
        except (TypeError, ValueError, IndexError):
            continue
    return out


def grid_for(path: Path, size):
    """Declared grid only; a candidate is used when its sheet size equals the image size."""
    candidates = []
    manifests = [path.parent / "manifest.json", *sorted(path.parent.glob("*_manifest.json"))]
    for manifest in manifests:
        if manifest.exists():
            try:
                candidates += _candidates_from_manifest(json.loads(manifest.read_text(encoding="utf-8")))
            except (ValueError, OSError):
                pass
    match = GRID_TOKEN.search(path.stem)
    if match:
        candidates.insert(0, (int(match.group(1)), int(match.group(2)), int(match.group(3))))
    for cols, rows, cell in candidates:
        if (cols * cell, rows * cell) == tuple(size):
            return cols, rows, cell
    return None


def edge_softness(alpha):
    """Fraction of silhouette boundary pixels with partial alpha (pixel art / aliased renders ~0)."""
    solid = alpha > 0
    interior = solid.copy()
    interior[1:, :] &= solid[:-1, :]
    interior[:-1, :] &= solid[1:, :]
    interior[:, 1:] &= solid[:, :-1]
    interior[:, :-1] &= solid[:, 1:]
    boundary = solid & ~interior
    count = int(boundary.sum())
    return 1.0 if count == 0 else float(((alpha < 240) & boundary).sum()) / count


# ---------------------------------------------------------------- detection

def _oriented(alpha, side):
    """View the cell so that `side` is column 0 and rows run along the edge."""
    return {"left": alpha, "right": alpha[:, ::-1], "top": alpha.T, "bottom": alpha.T[:, ::-1]}[side]


def side_cut_rows(alpha, side, line=None, tolerance=0):
    """Rows (along the edge) where content is cut flat on one column.

    For each row the cut position p is the outermost pixel with alpha >= CUT_MIN whose alpha is within
    FLAT_STEP of the next pixel inward (the content is flat right up to p, unlike an anti-aliased ramp
    such as 23, 228, 255), with at most one partial pixel (a frame edge falling mid-pixel) and nothing
    else beyond it. Rows count when p equals the reference line (+-tolerance): the given frame line, or
    by default the extreme p of the cell. Returns (line, mask) in this side's own column coordinates
    converted back to cell coordinates."""
    view = _oriented(alpha, side).astype(np.int16)
    rows, depth = view.shape
    strong = view >= CUT_MIN
    first = np.where(strong.any(axis=1), strong.argmax(axis=1), -1)
    ok = first >= 0
    index = np.clip(first, 0, depth - 2)
    at = view[np.arange(rows), index]
    inner = view[np.arange(rows), index + 1]
    ok &= np.abs(at - inner) <= FLAT_STEP
    beyond_partial = np.where(index >= 1, view[np.arange(rows), np.clip(index - 1, 0, depth - 1)], 0)
    ok &= beyond_partial <= HARD_IN
    far = np.array([view[r, :max(0, index[r] - 1)].max(initial=0) for r in range(rows)])
    ok &= far <= EMPTY
    if not ok.any():
        return None, np.zeros(rows, bool)
    if line is None:
        reference = int(first[ok].min())
    else:
        reference = line if side in ("left", "top") else (depth - 1 - line)
    mask = ok & (np.abs(first - reference) <= tolerance)
    cell_line = reference if side in ("left", "top") else depth - 1 - reference
    return cell_line, mask


def cell_cuts(alpha, sides=SIDES, lines=None, tolerance=1):
    """Frame cuts in one cell: content on the cell border, or a flat straight cut on the content's
    extreme column/row. With `lines` ({side: cell coordinate}) only cuts on those frame lines count.
    A flat bottom inside the cell is feet/dust on the ground and is only a cut on the cell border or on
    an explicitly given bottom line."""
    h, w = alpha.shape
    if not (alpha > EMPTY).any():
        return []
    cuts = []
    for side in sides:
        vertical = side in ("left", "right")
        size = w if vertical else h
        border_line = 0 if side in ("left", "top") else size - 1
        edge = alpha[:, border_line] if vertical else alpha[border_line, :]
        border_mask = edge >= STRONG
        if border_mask.any():
            kind, line, mask, need = "cell-border", border_line, border_mask, 1
        else:
            given = None if lines is None else lines.get(side)
            if lines is not None and given is None:
                continue
            if given is None and side == "bottom":
                continue
            if given is not None:
                # A declared native-frame edge: nothing natural ends exactly on it, so any content
                # reaching it (the last native column/row, +-tolerance for a mid-pixel edge) is cut.
                lo, hi = max(0, given - tolerance), min(size - 1, given + tolerance)
                band = alpha[:, lo:hi + 1] if vertical else alpha[lo:hi + 1, :].T
                line, mask, kind, need = given, band.max(axis=1) >= FRAME_CONTACT, "frame-edge", 1
            else:
                line, mask = side_cut_rows(alpha, side)
                kind, need = "flat-cut", MIN_HARD_RUN
                if line is None:
                    continue
        segments = [r for r in runs_of(mask) if r[1] >= need]
        if segments:
            profile = np.zeros(mask.size, np.float32)
            for start, length in segments:
                profile[start:start + length] = 1.0
            cuts.append({"side": side, "line": int(line), "kind": kind, "segments": segments,
                         "longest": max(n for _s, n in segments), "profile": profile})
    return cuts


def describe(cuts):
    return [{"side": c["side"], "line": c["line"], "kind": c["kind"], "longest": c["longest"],
             "segments": [list(s) for s in c["segments"]]} for c in cuts]


# ---------------------------------------------------------------- repair

def _smooth_noise_1d(length, feature, rng):
    knots = int(np.ceil(length / feature)) + 2
    values = rng.random(knots)
    positions = np.arange(length) / feature
    base = np.floor(positions).astype(int)
    frac = positions - base
    frac = frac * frac * (3 - 2 * frac)
    return values[base] * (1 - frac) + values[base + 1] * frac


def _smooth_noise_2d(h, w, feature, rng):
    gh, gw = max(2, int(np.ceil(h / feature)) + 2), max(2, int(np.ceil(w / feature)) + 2)
    coarse = Image.fromarray(rng.random((gh, gw)).astype(np.float32))
    return np.asarray(coarse.resize((w + int(feature) * 2, h + int(feature) * 2), Image.Resampling.BICUBIC))[
        int(feature):int(feature) + h, int(feature):int(feature) + w].clip(0.0, 1.0)


def _spread(values, radius, sigma):
    if radius > 0:
        padded = np.pad(values, radius)
        values = np.max(np.stack([padded[i:i + values.size] for i in range(2 * radius + 1)]), axis=0)
    if sigma > 0:
        span = int(np.ceil(sigma * 3))
        kernel = np.exp(-0.5 * (np.arange(-span, span + 1) / sigma) ** 2)
        values = np.convolve(np.pad(values, span, mode="edge"), kernel / kernel.sum(), mode="valid")
    return values


def taper_cell(rgba, cuts, cell, seed):
    """Dust masses cut on a tall edge (a slide's dust wave, a cloud bank): dissolve deeper toward the top
    of a ground-anchored cut (toward both ends of a mid-air one), so the mass thins out into wisps along
    a slope instead of ending on a blurred wall."""
    return dissolve_cell(rgba, cuts, cell, seed, TAPER_SOFTNESS, TAPER_GRAIN, taper=True)


def dissolve_cell(rgba, cuts, cell, seed, softness=None, grain_amp=None, taper=False):
    """Erode content towards each cut. Returns the new RGBA cell (uint8).

    Within a band whose depth scales with the cut length, a noisy boundary replaces the ruled line:
    t = distance/depth + grain jitter, alpha *= smoothstep over [0.5 - softness/2, 0.5 + softness/2].
    A narrow softness keeps light dust/cloud opaque with a puffy ragged edge (a wide linear fade
    turns light dust into a grey fog over dark backgrounds)."""
    softness = EDGE_SOFTNESS if softness is None else softness
    grain_amp = GRAIN_AMP if grain_amp is None else grain_amp
    h, w = rgba.shape[:2]
    alpha = rgba[:, :, 3].astype(np.float32)
    multiplier = np.ones((h, w), np.float32)
    rng = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:h, 0:w]
    grain = _smooth_noise_2d(h, w, max(3.0, cell * 0.03), rng)
    for cut in cuts:
        side, line, profile = cut["side"], cut["line"], cut["profile"]
        vertical = side in ("left", "right")
        distance = {"left": xx - line, "right": line - xx, "top": yy - line, "bottom": line - yy}[side].astype(np.float32)
        along = yy if vertical else xx
        segments = _merged_segments(profile, profile.size) if taper else runs_of(profile > 0)
        for start, length in segments:
            segment = np.zeros_like(profile)
            segment[start:start + length] = 1.0
            if taper:
                width = float(np.clip(TAPER_DEPTH_PER_LEN * length, FADE_MIN_OF_CELL * cell, TAPER_MAX_OF_CELL * cell))
            else:
                width = float(np.clip(FADE_PER_CUT_PX * length, FADE_MIN_OF_CELL * cell, FADE_MAX_OF_CELL * cell))
            strength = _spread(segment, int(width / 4), width / 5)
            peak = strength.max()
            if peak <= 0:
                continue
            strength = np.maximum(strength / peak * segment.max(), segment)  # full strength on every cut row
            wave = _smooth_noise_1d(profile.size, max(3.0, width * WAVE_FEATURE_OF_WIDTH), rng)
            depth = width * (1.0 - WAVE_AMP / 2.0 + WAVE_AMP * wave)
            if taper:
                positions = np.arange(profile.size, dtype=np.float32)
                end = start + length - 1
                view = _oriented(alpha, side)
                base = line if side in ("left", "top") else view.shape[1] - 1 - line
                below = view[end + 1:min(view.shape[0], end + 4), max(0, base - 1):base + 4]
                anchored = vertical and (below.size == 0 or below.max() < FRAME_CONTACT)
                if anchored:
                    nt = np.clip((end - positions) / max(1.0, length - 1.0), 0.0, 1.0)
                    shape = 1.0 - (1.0 - nt) ** TAPER_POWER
                else:
                    nt = np.clip(np.abs(positions - (start + end) / 2.0) / max(1.0, length / 2.0), 0.0, 1.0)
                    shape = nt ** 2
                depth = depth * (TAPER_BASE + (1.0 - TAPER_BASE) * shape)
            t = distance / depth[along] + grain_amp * (grain - 0.5)
            lo, hi = 0.5 - softness / 2.0, 0.5 + softness / 2.0
            t = np.clip((t - lo) / max(1e-6, hi - lo), 0.0, 1.0)
            # the line, the +-1 px tolerance band around it and a mid-pixel partial column always clear
            t[distance < 2.0] = 0.0
            fade = t * t * t * (t * (t * 6 - 15) + 10)
            local = 1.0 - strength[along] * (1.0 - fade)
            multiplier = np.minimum(multiplier, local)
    # Only pixels the dissolve actually reached change; faint pixels elsewhere stay byte-identical
    # (player wall anchors are measured at alpha > 0, so a global alpha floor would move them).
    touched = multiplier < 1.0
    out = rgba.copy()
    new_alpha = np.round(alpha * multiplier)
    new_alpha = np.where(_islands_left_by_dissolve(new_alpha, touched, cell), 0.0, new_alpha)
    cleared = touched & (new_alpha < EMPTY)
    new_alpha[cleared] = 0
    out[:, :, 3] = np.where(touched, new_alpha, alpha).astype(np.uint8)
    out[cleared] = 0
    return out


def _islands_left_by_dissolve(new_alpha, touched, cell):
    """Small specks the dissolve cut loose from a mass: 4-connected components of visible pixels that lie
    entirely inside the touched band and are smaller than ISLAND_MAX_OF_CELL2 * cell^2. Objects that were
    already separate (debris, stars) keep untouched pixels and are never removed."""
    visible = new_alpha >= EMPTY
    candidates = visible & touched
    remove = np.zeros_like(visible)
    seen = np.zeros_like(visible)
    h, w = visible.shape
    limit = max(4, int(ISLAND_MAX_OF_CELL2 * cell * cell))
    for y0, x0 in zip(*np.nonzero(candidates)):
        if seen[y0, x0]:
            continue
        stack, component, inside = [(y0, x0)], [], True
        seen[y0, x0] = True
        while stack:
            y, x = stack.pop()
            component.append((y, x))
            if not touched[y, x]:
                inside = False
            for ny, nx in ((y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)):
                if 0 <= ny < h and 0 <= nx < w and visible[ny, nx] and not seen[ny, nx]:
                    seen[ny, nx] = True
                    stack.append((ny, nx))
        if inside and len(component) <= limit:
            for y, x in component:
                remove[y, x] = True
    return remove


def _merged_segments(profile, total):
    """Contact segments with short gaps closed (a one-row alpha dip between two puffs must not split
    one cut into two shapes: the seam between them would read as a dark slit)."""
    segments = runs_of(profile > 0)
    merged = []
    for start, length in segments:
        if merged:
            prev_start, prev_length = merged[-1]
            gap = start - (prev_start + prev_length)
            if gap <= max(3, int(0.25 * min(prev_length, length))):
                merged[-1] = (prev_start, start + length - prev_start)
                continue
        merged.append((start, length))
    return merged


# ---------------------------------------------------------------- subcommands

def native(argv):
    out_json = _pop_option(argv, "--json")
    cell = int(argv[0])
    results = []
    for path in argv[1:]:
        image = Image.open(path).convert("RGBA")
        alpha_all = np.asarray(image.getchannel("A"))
        cols = image.width // cell
        frames = []
        for row in range(image.height // cell):
            for col in range(cols):
                alpha = alpha_all[row * cell:(row + 1) * cell, col * cell:(col + 1) * cell]
                if alpha.max() == 0:
                    continue
                touch = {
                    "left": int((alpha[:, :EDGE_BAND] > 0).any(axis=1).sum()),
                    "right": int((alpha[:, -EDGE_BAND:] > 0).any(axis=1).sum()),
                    "top": int((alpha[:EDGE_BAND, :] > 0).any(axis=0).sum()),
                    "bottom": int((alpha[-EDGE_BAND:, :] > 0).any(axis=0).sum()),
                }
                touch = {k: v for k, v in touch.items() if v}
                if touch:
                    frames.append({"frame": row * cols + col, "edge_pixels": touch})
        results.append({"source": str(path), "cell": cell, "touching_frames": frames})
        detail = ", ".join("#%d %s" % (f["frame"], f["edge_pixels"]) for f in frames)
        print("%s%s  %s" % ("CUT " if frames else "ok  ", path, detail))
    if out_json:
        Path(out_json).write_text(json.dumps(results, ensure_ascii=False, indent=1), encoding="utf-8")
    return 1 if any(r["touching_frames"] for r in results) else 0


def audit_sheet(path: Path):
    try:
        image = Image.open(path)
    except OSError as error:
        return {"sheet": str(path), "skipped": "unreadable: %s" % error}
    if image.width * image.height > MAX_SHEET_PIXELS:
        return {"sheet": str(path), "skipped": "larger than a runtime sheet %s" % (image.size,)}
    grid = grid_for(path, image.size)
    if grid is None:
        return {"sheet": str(path), "skipped": "no declared grid matching %s" % (image.size,)}
    cols, rows, cell = grid
    alpha_all = np.asarray(image.convert("RGBA").getchannel("A"))
    hard_edged = edge_softness(alpha_all) < SOFT_EDGE_MIN
    cells = []
    for index in range(cols * rows):
        x, y = (index % cols) * cell, (index // cols) * cell
        cuts = cell_cuts(alpha_all[y:y + cell, x:x + cell])
        if hard_edged:
            cuts = [c for c in cuts if c["kind"] == "cell-border"]
        if cuts:
            cells.append({"cell": index, "cuts": describe(cuts)})
    return {"sheet": str(path), "grid": [cols, rows, cell], "hard_edged": hard_edged, "cells": cells}


def audit(argv):
    out_json = _pop_option(argv, "--json")
    list_file = _pop_option(argv, "--list")
    paths = []
    if list_file:
        paths += [Path(line.strip()) for line in Path(list_file).read_text(encoding="utf-8").splitlines() if line.strip()]
    for arg in argv:
        p = Path(arg)
        paths.extend(sorted(p.rglob("*.png")) if p.is_dir() else [p])
    seen, unique = set(), []
    for p in paths:
        key = str(p.resolve()).lower()
        if key not in seen:
            seen.add(key)
            unique.append(p)
    results = [audit_sheet(p) for p in unique]
    audited = [r for r in results if not r.get("skipped")]
    for r in audited:
        if r["cells"]:
            parts = []
            for entry in r["cells"]:
                parts.append("#%d %s" % (entry["cell"], "/".join("%s@%d%s%d" % (c["side"][0].upper(), c["line"], "B" if c["kind"] == "cell-border" else "~", c["longest"]) for c in entry["cuts"])))
            print("CUT %s%s  %s" % ("[hard-edged] " if r["hard_edged"] else "", r["sheet"], ", ".join(parts)))
    print("audited %d sheets (%d hard-edged: border test only), %d with cuts, skipped %d" % (
        len(audited), sum(1 for r in audited if r["hard_edged"]), sum(1 for r in audited if r["cells"]), len(results) - len(audited)))
    if out_json:
        Path(out_json).write_text(json.dumps(results, ensure_ascii=False, indent=1), encoding="utf-8")
    return 1 if any(r["cells"] for r in audited) else 0


def repair(argv):
    report_path = _pop_option(argv, "--report")
    only_cells = _pop_option(argv, "--cells")
    only_sides = _pop_option(argv, "--sides")
    lines_arg = _pop_option(argv, "--lines")
    shape = _pop_option(argv, "--shape") or "wave"
    assert shape in ("wave", "taper"), shape
    sheet_path, cols, rows, cell, out_path = argv[0], int(argv[1]), int(argv[2]), int(argv[3]), argv[4]
    cells_filter = {int(v) for v in only_cells.split(",")} if only_cells else None
    sides = tuple(only_sides.split(",")) if only_sides else SIDES
    lines = {k: int(v) for k, v in (item.split("=") for item in lines_arg.split(","))} if lines_arg else None
    source = Image.open(sheet_path).convert("RGBA")
    assert source.size == (cols * cell, rows * cell), (source.size, cols, rows, cell)
    pixels = np.array(source)
    name = Path(sheet_path).name
    report = {"source": str(sheet_path), "source_sha256": hashlib.sha256(Path(sheet_path).read_bytes()).hexdigest(),
              "grid": [cols, rows, cell], "sides": list(sides), "frame_lines": lines, "shape": shape, "cells": []}
    remaining = 0
    for index in range(cols * rows):
        if cells_filter is not None and index not in cells_filter:
            continue
        x, y = (index % cols) * cell, (index // cols) * cell
        block = pixels[y:y + cell, x:x + cell].copy()
        cuts = cell_cuts(block[:, :, 3], sides, lines)
        if not cuts:
            continue
        seed = int(hashlib.sha256(("%s#%d" % (name, index)).encode()).hexdigest()[:8], 16)
        fixed = dissolve_cell(block, cuts, cell, seed) if shape == "wave" else taper_cell(block, cuts, cell, seed)
        after = cell_cuts(fixed[:, :, 3], sides, lines)
        remaining += len(after)
        pixels[y:y + cell, x:x + cell] = fixed
        report["cells"].append({"cell": index, "seed": seed, "before": describe(cuts), "after": describe(after),
                                "alpha_sum_before": int(block[:, :, 3].astype(np.int64).sum()),
                                "alpha_sum_after": int(fixed[:, :, 3].astype(np.int64).sum())})
    Image.fromarray(pixels).save(out_path, optimize=True)
    report["output"] = str(out_path)
    report["output_sha256"] = hashlib.sha256(Path(out_path).read_bytes()).hexdigest()
    report["remaining_cuts"] = remaining
    for entry in report["cells"]:
        print("#%d %s -> %s (alpha %.1f%%)" % (entry["cell"],
              "/".join("%s@%d%d" % (c["side"][0].upper(), c["line"], c["longest"]) for c in entry["before"]),
              "/".join("%s@%d%d" % (c["side"][0].upper(), c["line"], c["longest"]) for c in entry["after"]) or "clean",
              100.0 * entry["alpha_sum_after"] / max(1, entry["alpha_sum_before"])))
    print("repaired %d cells, remaining cuts %d -> %s" % (len(report["cells"]), remaining, out_path))
    if report_path:
        Path(report_path).write_text(json.dumps(report, ensure_ascii=False, indent=1), encoding="utf-8")
    return 1 if remaining else 0


def _pop_option(argv, flag):
    if flag in argv:
        i = argv.index(flag)
        value = argv[i + 1]
        del argv[i:i + 2]
        return value
    return None


def main(argv):
    if not argv or argv[0] not in ("native", "audit", "repair"):
        print(__doc__)
        return 2
    return {"native": native, "audit": audit, "repair": repair}[argv[0]](list(argv[1:]))


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
