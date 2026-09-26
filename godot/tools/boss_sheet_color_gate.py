#!/usr/bin/env python3
"""Packing gate for runtime boss sprite sheets.

AutoSprite's default 32-frame export is a 256-colour palette PNG with dither
(the directive of 2026-09-27 measured 221-256 colours per frame). Frames taken
from it keep that palette even after being repacked into an RGBA sheet, and the
dither survives the ~3.5x downscale in battle. Boss sheets must be packed from
the full-frame RGBA re-export (`regenerate_spritesheet`, MAX frames, no
compression), whose frames carry tens of thousands of colours.

A runtime boss sheet passes only when the PNG is RGBA and every declared cell
has at least MIN_UNIQUE_COLORS distinct RGBA values.

usage: py -3 boss_sheet_color_gate.py <sheet.png> <columns> <rows> <frames> <cell_px>
"""

from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image

MIN_UNIQUE_COLORS = 2000


def reject_palette_source(path: Path) -> None:
    """Refuse a palette-mode AutoSprite export as a frame source."""
    with Image.open(path) as image:
        if image.mode != "RGBA":
            raise ValueError(
                f"{path}: source PNG mode {image.mode}; boss frames come only from the RGBA full-frame re-export"
            )


def check_source_frame(frame: Image.Image, label: str) -> None:
    """Refuse a picked source frame that carries a palette trace.

    Runs before any resize: a Lanczos downscale invents in-between colours, so
    a palette frame can clear the per-cell count after resampling while still
    showing its dither and banding.
    """
    data = np.ascontiguousarray(np.asarray(frame.convert("RGBA")))
    count = int(np.unique(data.view(np.uint32)).size)
    if count < MIN_UNIQUE_COLORS:
        raise ValueError(f"{label}: source frame has {count} unique colours (< {MIN_UNIQUE_COLORS}; palette export trace)")


def cell_color_counts(image: Image.Image, columns: int, rows: int, frames: int, cell: int) -> list[int]:
    data = np.ascontiguousarray(np.asarray(image.convert("RGBA")))
    if data.shape[0] != rows * cell or data.shape[1] != columns * cell:
        raise ValueError(f"sheet is {data.shape[1]}x{data.shape[0]}, declared grid needs {columns * cell}x{rows * cell}")
    counts = []
    for index in range(frames):
        row, col = divmod(index, columns)
        block = data[row * cell:(row + 1) * cell, col * cell:(col + 1) * cell]
        counts.append(int(np.unique(np.ascontiguousarray(block).view(np.uint32)).size))
    return counts


def check_image(image: Image.Image, columns: int, rows: int, frames: int, cell: int, label: str) -> list[str]:
    failures = []
    if image.mode != "RGBA":
        failures.append(f"{label}: mode {image.mode}, expected RGBA")
    for index, count in enumerate(cell_color_counts(image, columns, rows, frames, cell)):
        if count < MIN_UNIQUE_COLORS:
            failures.append(
                f"{label}: cell {index} has {count} unique colours (< {MIN_UNIQUE_COLORS}; palette export trace)"
            )
    return failures


def check_sheet(path: Path, columns: int, rows: int, frames: int, cell: int) -> list[str]:
    with Image.open(path) as image:
        failures = [] if image.format == "PNG" else [f"{path}: format {image.format}, expected PNG"]
        failures += check_image(image.copy(), columns, rows, frames, cell, str(path))
    return failures


def main() -> None:
    if len(sys.argv) != 6:
        raise SystemExit(__doc__)
    path = Path(sys.argv[1])
    columns, rows, frames, cell = (int(value) for value in sys.argv[2:6])
    failures = check_sheet(path, columns, rows, frames, cell)
    if failures:
        for failure in failures[:8]:
            print("COLOR_GATE_FAIL " + failure)
        if len(failures) > 8:
            print(f"COLOR_GATE_FAIL ... {len(failures) - 8} more")
        raise SystemExit(1)
    print(f"COLOR_GATE_OK {path.name} cells={frames}")


if __name__ == "__main__":
    main()
