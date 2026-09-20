"""Measure and render QA evidence for the Stage 3 center seal statue candidates.

Run from the repository root with ``py -3 qa/measure_stage3_center_seal.py``.
The script only reads the two candidates and the two supplied procedural renders;
it writes numerical measurements and review previews beside this file.
"""

from __future__ import annotations

import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont


ROOT = Path(__file__).resolve().parents[1]
QA = ROOT / "qa"
ASSETS = {
    "sealed": ROOT / "stage3_center_seal_statue_sealed_imagegen_v1.png",
    "awakened": ROOT / "stage3_center_seal_statue_awakened_imagegen_v1.png",
}
PROCEDURAL = {
    "sealed": ROOT / "reference/current_procedural_sealed_state.png",
    "awakened": ROOT / "reference/current_procedural_awakened_state.png",
}


def font(size: int):
    for path in (
        r"C:\Windows\Fonts\arial.ttf",
        r"C:\Windows\Fonts\segoeui.ttf",
    ):
        if Path(path).exists():
            return ImageFont.truetype(path, size)
    return ImageFont.load_default()


def alpha_metrics(image: Image.Image) -> dict:
    rgba = np.asarray(image.convert("RGBA"), dtype=np.uint8)
    alpha = rgba[:, :, 3]
    rgb = rgba[:, :, :3]
    visible = alpha > 8
    opaque = alpha >= 250
    ys, xs = np.where(visible)
    oy, ox = np.where(opaque)
    semi = (alpha > 0) & (alpha < 255)
    occupied = np.pad(visible, 1, mode="constant")
    interior = (
        occupied[1:-1, :-2]
        & occupied[1:-1, 2:]
        & occupied[:-2, 1:-1]
        & occupied[2:, 1:-1]
    )
    edge_semi = semi & ~interior
    rgb_residue = (alpha == 0) & (rgb.max(axis=2) > 0)
    return {
        "size_px": [image.width, image.height],
        "visible_bbox_alpha_gt_8": [int(xs.min()), int(ys.min()), int(xs.max()), int(ys.max())],
        "opaque_bbox_alpha_ge_250": [int(ox.min()), int(oy.min()), int(ox.max()), int(oy.max())],
        "visible_pixel_count_alpha_gt_8": int(visible.sum()),
        "semi_transparent_pixel_count": int(semi.sum()),
        "edge_semi_transparent_pixel_count": int(edge_semi.sum()),
        "transparent_rgb_residue_pixel_count": int(rgb_residue.sum()),
        "transparent_rgb_residue_max_channel": int(rgb[rgb_residue].max()) if rgb_residue.any() else 0,
        "corner_alpha_max_20px": [
            int(alpha[:20, :20].max()),
            int(alpha[:20, -20:].max()),
            int(alpha[-20:, :20].max()),
            int(alpha[-20:, -20:].max()),
        ],
    }


def on_background(image: Image.Image, color: tuple[int, int, int], size: tuple[int, int]) -> Image.Image:
    bg = Image.new("RGBA", size, (*color, 255))
    subject = image.convert("RGBA")
    scale = min((size[1] - 80) / subject.height, (size[0] // 2 - 80) / subject.width)
    subject = subject.resize((round(subject.width * scale), round(subject.height * scale)), Image.Resampling.LANCZOS)
    return subject, bg


def make_background_preview(name: str, color: tuple[int, int, int], output: Path) -> None:
    canvas = Image.new("RGBA", (2100, 1120), (*color, 255))
    draw = ImageDraw.Draw(canvas)
    text_color = (240, 236, 224, 230) if sum(color) < 330 else (45, 43, 40, 230)
    for index, state in enumerate(("sealed", "awakened")):
        image = Image.open(ASSETS[state]).convert("RGBA")
        scale = min(500 / image.width, 1010 / image.height)
        image = image.resize((round(image.width * scale), round(image.height * scale)), Image.Resampling.LANCZOS)
        x = 525 * index + (525 - image.width) // 2
        y = (1120 - image.height) // 2
        canvas.alpha_composite(image, (x, y))
        draw.text((x + 8, 18), f"{state} candidate", fill=text_color, font=font(26))
    canvas.convert("RGB").save(output, optimize=True)


def make_contact_sheet(output: Path) -> None:
    labels = ("sealed candidate", "sealed procedural", "awakened candidate", "awakened procedural")
    items = (ASSETS["sealed"], PROCEDURAL["sealed"], ASSETS["awakened"], PROCEDURAL["awakened"])
    canvas = Image.new("RGBA", (4 * 150, 178), (34, 39, 45, 255))
    draw = ImageDraw.Draw(canvas)
    for index, (label, path) in enumerate(zip(labels, items)):
        image = Image.open(path).convert("RGBA")
        image.thumbnail((100, 100), Image.Resampling.LANCZOS)
        x = index * 150 + (150 - image.width) // 2
        y = 32 + (100 - image.height) // 2
        canvas.alpha_composite(image, (x, y))
        draw.text((index * 150 + 8, 8), label, fill=(240, 236, 224, 255), font=font(15))
    canvas.convert("RGB").save(output, optimize=True)


def main() -> None:
    QA.mkdir(exist_ok=True)
    measurements = {
        "coordinate_space": "source pixels in the delivered 1024x1024 PNG",
        "measurement_method": "visible/opaque bounds are computed from alpha; feature anchors are 1x source-pixel visual anchors recorded after the fixed-canvas edit pair was generated",
        "files": {},
        "anchors": {
            "head_circle": {"center": [512, 461], "radius_x": 220, "radius_y": 155, "basis": "dominant face oval, excluding upright ears and seated body"},
            "eyes_awakened": {
                "left_center": [407, 476], "right_center": [615, 476],
                "left_size": [103, 53], "right_size": [103, 53],
                "basis": "pale amber eye-surface bounds, B only; no pupils baked",
            },
            "muzzle_center": [512, 535],
            "nose_center": [512, 526],
            "crown_coin_center": [512, 245],
            "crown_coin_radius": 53,
            "collar_bell_center": [512, 702],
            "sealed_tail_root": [706, 650],
        },
    }
    for state, path in ASSETS.items():
        measurements["files"][path.name] = alpha_metrics(Image.open(path))
    (ROOT / "measurements.json").write_text(json.dumps(measurements, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    make_background_preview("dark", (22, 29, 38), QA / "preview_dark.png")
    make_background_preview("light", (235, 229, 213), QA / "preview_light.png")
    make_contact_sheet(QA / "review_100px_contact_sheet.png")
    print(json.dumps(measurements, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
