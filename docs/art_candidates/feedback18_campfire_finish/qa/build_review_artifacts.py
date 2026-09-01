from __future__ import annotations

import hashlib
import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw


ROOT = Path(__file__).resolve().parents[1]
REPO = ROOT.parents[2]
CANDIDATE = (
    ROOT
    / "candidate"
    / "campfire_five_color_flame_loop_autosprite_ba_c01_4x4_16f_256.png"
)
BODY = (
    REPO
    / "godot"
    / "assets"
    / "sprites"
    / "tower"
    / "noncombat"
    / "campfire_presentation"
    / "campfire_body_unlit_imagegen_v1.png"
)
BACKGROUND = (
    REPO
    / "godot"
    / "assets"
    / "sprites"
    / "tower"
    / "noncombat"
    / "campfire_presentation"
    / "campfire_scene_background_imagegen_v1.png"
)
QA = ROOT / "qa"

CELL = 256
FRAME_COUNT = 16
ALPHA_THRESHOLD = 8
RGBA_DELTA_THRESHOLD = 8
BODY_DRAW_SIZE = 190
FLAME_DRAW_SIZE = 104
FIRE_CENTER = (380.0, 318.0)
BODY_SOURCE_SIZE = 512.0
BRAZIER_RIM_BAND_SOURCE_Y = (205.0, 220.0)


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def frames(sheet: Image.Image) -> list[Image.Image]:
    return [
        sheet.crop(
            (
                (index % 4) * CELL,
                (index // 4) * CELL,
                (index % 4 + 1) * CELL,
                (index // 4 + 1) * CELL,
            )
        )
        for index in range(FRAME_COUNT)
    ]


def checkerboard(size: tuple[int, int], cell: int = 16) -> Image.Image:
    image = Image.new("RGBA", size, (22, 31, 48, 255))
    draw = ImageDraw.Draw(image)
    colors = ((22, 31, 48, 255), (35, 48, 70, 255))
    for y in range(0, size[1], cell):
        for x in range(0, size[0], cell):
            draw.rectangle(
                (x, y, min(size[0] - 1, x + cell - 1), min(size[1] - 1, y + cell - 1)),
                fill=colors[(x // cell + y // cell) % 2],
            )
    return image


def measure(frame_images: list[Image.Image]) -> dict[str, object]:
    arrays = [np.asarray(frame.convert("RGBA"), dtype=np.int16) for frame in frame_images]
    bboxes: list[list[int]] = []
    alpha_counts: list[int] = []
    edge_alpha_counts: list[int] = []
    pair_metrics: list[dict[str, int]] = []

    for array in arrays:
        mask = array[..., 3] > ALPHA_THRESHOLD
        ys, xs = np.nonzero(mask)
        bboxes.append([int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1])
        alpha_counts.append(int(np.count_nonzero(mask)))
        edge_alpha_counts.append(
            int(
                np.count_nonzero(mask[0, :])
                + np.count_nonzero(mask[-1, :])
                + np.count_nonzero(mask[:, 0])
                + np.count_nonzero(mask[:, -1])
            )
        )

    for index, first in enumerate(arrays):
        second = arrays[(index + 1) % FRAME_COUNT]
        changed = np.max(np.abs(first - second), axis=2) > RGBA_DELTA_THRESHOLD
        first_alpha = first[..., 3] > ALPHA_THRESHOLD
        second_alpha = second[..., 3] > ALPHA_THRESHOLD
        alpha_xor = first_alpha ^ second_alpha
        union = first_alpha | second_alpha
        ys, xs = np.nonzero(union)
        left = int(xs.min())
        right = int(xs.max()) + 1
        top = int(ys.min())
        bottom = int(ys.max()) + 1
        band = max(12, int(min(right - left, bottom - top) * 0.14))
        masks: dict[str, np.ndarray] = {}
        masks["top"] = np.zeros_like(union)
        masks["top"][top : min(bottom, top + band), left:right] = True
        masks["bottom"] = np.zeros_like(union)
        masks["bottom"][max(top, bottom - band) : bottom, left:right] = True
        masks["left"] = np.zeros_like(union)
        masks["left"][top:bottom, left : min(right, left + band)] = True
        masks["right"] = np.zeros_like(union)
        masks["right"][top:bottom, max(left, right - band) : right] = True
        outer_band = masks["top"] | masks["bottom"] | masks["left"] | masks["right"]
        pair_metrics.append(
            {
                "pair_from": index,
                "pair_to": (index + 1) % FRAME_COUNT,
                "changed_rgba_pixels": int(np.count_nonzero(changed)),
                "alpha_xor_pixels": int(np.count_nonzero(alpha_xor)),
                "outer_band_changed_pixels": int(np.count_nonzero(changed & outer_band)),
                "top_alpha_xor_pixels": int(np.count_nonzero(alpha_xor & masks["top"])),
                "bottom_alpha_xor_pixels": int(np.count_nonzero(alpha_xor & masks["bottom"])),
                "left_alpha_xor_pixels": int(np.count_nonzero(alpha_xor & masks["left"])),
                "right_alpha_xor_pixels": int(np.count_nonzero(alpha_xor & masks["right"])),
            }
        )

    minimums = {
        key: min(pair[key] for pair in pair_metrics)
        for key in (
            "changed_rgba_pixels",
            "alpha_xor_pixels",
            "outer_band_changed_pixels",
            "top_alpha_xor_pixels",
            "bottom_alpha_xor_pixels",
            "left_alpha_xor_pixels",
            "right_alpha_xor_pixels",
        )
    }
    bbox_spans = [max(box[i] for box in bboxes) - min(box[i] for box in bboxes) for i in range(4)]
    return {
        "frame_alpha_bboxes_xyxy_exclusive": bboxes,
        "frame_alpha_pixel_counts": alpha_counts,
        "frame_edge_alpha_counts": edge_alpha_counts,
        "bbox_edge_spans": bbox_spans,
        "pair_metrics": pair_metrics,
        "minimum_pair_metrics": minimums,
    }


def paste_center(canvas: Image.Image, layer: Image.Image, center: tuple[float, float]) -> None:
    canvas.alpha_composite(
        layer,
        (int(round(center[0] - layer.width * 0.5)), int(round(center[1] - layer.height * 0.5))),
    )


def build_contact_sheet(frame_images: list[Image.Image]) -> None:
    cell = 272
    contact = checkerboard((cell * 4, cell * 4))
    draw = ImageDraw.Draw(contact)
    for index, frame in enumerate(frame_images):
        x = index % 4 * cell
        y = index // 4 * cell
        contact.alpha_composite(frame, (x + 8, y + 8))
        draw.rectangle((x + 1, y + 1, x + cell - 2, y + cell - 2), outline=(230, 174, 54, 255), width=2)
        draw.text((x + 8, y + 5), f"{index:02d}", fill=(255, 239, 190, 255))
    contact.convert("RGB").save(QA / "five_color_flame_contact_sheet_4x4_16f.png")


def build_anchor_preview(frame_images: list[Image.Image]) -> float:
    background = Image.open(BACKGROUND).convert("RGBA")
    body = Image.open(BODY).convert("RGBA").resize((BODY_DRAW_SIZE, BODY_DRAW_SIZE), Image.Resampling.LANCZOS)
    body_top = FIRE_CENTER[1] - BODY_DRAW_SIZE * 0.5
    rim_center_source_y = sum(BRAZIER_RIM_BAND_SOURCE_Y) * 0.5
    flame_bottom_y = body_top + rim_center_source_y / BODY_SOURCE_SIZE * BODY_DRAW_SIZE
    flame_center = (FIRE_CENTER[0], flame_bottom_y - FLAME_DRAW_SIZE * 0.5)

    preview = background.copy()
    paste_center(preview, body, FIRE_CENTER)
    flame = frame_images[8].resize((FLAME_DRAW_SIZE, FLAME_DRAW_SIZE), Image.Resampling.LANCZOS)
    paste_center(preview, flame, flame_center)
    preview.convert("RGB").save(QA / "campfire_ba_anchor_candidate_760x750.png")

    strip = Image.new("RGB", (760, 190), (6, 12, 22))
    for panel, frame_index in enumerate((0, 4, 8, 12)):
        panel_image = Image.new("RGBA", (190, 190), (6, 12, 22, 255))
        paste_center(panel_image, body, (95.0, 95.0))
        panel_flame = frame_images[frame_index].resize(
            (FLAME_DRAW_SIZE, FLAME_DRAW_SIZE), Image.Resampling.LANCZOS
        )
        local_flame_bottom = 95.0 - BODY_DRAW_SIZE * 0.5 + rim_center_source_y / BODY_SOURCE_SIZE * BODY_DRAW_SIZE
        paste_center(panel_image, panel_flame, (95.0, local_flame_bottom - FLAME_DRAW_SIZE * 0.5))
        strip.paste(panel_image.convert("RGB"), (panel * 190, 0))
    strip.save(QA / "campfire_ba_loop_strip_00_04_08_12.png")
    return flame_bottom_y


def main() -> None:
    QA.mkdir(parents=True, exist_ok=True)
    sheet = Image.open(CANDIDATE).convert("RGBA")
    if sheet.size != (1024, 1024):
        raise ValueError(f"unexpected AutoSprite sheet size: {sheet.size}")
    frame_images = frames(sheet)
    metrics = measure(frame_images)
    build_contact_sheet(frame_images)
    frame_images[0].save(
        QA / "five_color_flame_loop_ba_c01.gif",
        save_all=True,
        append_images=frame_images[1:],
        duration=80,
        loop=0,
        disposal=2,
    )
    flame_bottom_y = build_anchor_preview(frame_images)
    report = {
        "approval_status": "CANDIDATE_ONLY_NOT_PROMOTED",
        "generator": "AutoSprite",
        "asset_id": "cmthoz2dx000du6wjp7rcavfg",
        "animation_job_id": "wf_818a3f0b-b0ac-45a1-8123-0a93e33ddf13",
        "spritesheet_id": "cmthy0vr3000flaem4dwivfos",
        "candidate_path": str(CANDIDATE.relative_to(ROOT)).replace("\\", "/"),
        "candidate_sha256": sha256(CANDIDATE),
        "sheet_size": list(sheet.size),
        "grid": [4, 4],
        "frame_count": FRAME_COUNT,
        "cell_size": [CELL, CELL],
        "cadence_seconds": 0.08,
        "measured_flame_bottom_y_at_760x750": flame_bottom_y,
        **metrics,
    }
    (QA / "qa_report.json").write_text(
        json.dumps(report, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )


if __name__ == "__main__":
    main()
