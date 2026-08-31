from __future__ import annotations

import hashlib
import json
import math
import shutil
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw


ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "source"
CANDIDATE = ROOT / "candidate"
QA = ROOT / "qa"

BACKGROUND_SOURCE = SOURCE / "campfire_background_imagegen_c01_raw.png"
BODY_SOURCE = SOURCE / "campfire_body_imagegen_c01_raw.png"
WISP_SOURCES = {
    "cyan": SOURCE / "campfire_wisp_cyan_imagegen_c01_raw.png",
    "violet": SOURCE / "campfire_wisp_violet_imagegen_c01_raw.png",
    "jade": SOURCE / "campfire_wisp_jade_imagegen_c01_raw.png",
}
FLAME_SOURCE = SOURCE / "campfire_five_color_flame_loop_autosprite_c01_sheet.png"

BACKGROUND_OUT = CANDIDATE / "campfire_background_imagegen_c01_760x750.png"
BODY_OUT = CANDIDATE / "campfire_body_unlit_imagegen_c01_512.png"
WISP_OUTS = {
    name: CANDIDATE / f"campfire_ignition_wisp_{name}_imagegen_c01_256.png"
    for name in WISP_SOURCES
}
FLAME_OUT = CANDIDATE / "campfire_five_color_flame_loop_autosprite_c01_4x4_16f_256.png"

CANVAS_SIZE = (760, 750)
FIRE_RECT = (294, 232, 172, 172)
FLAME_CELL = 256
FLAME_COLS = 4
FLAME_ROWS = 4
FLAME_FRAMES = 16


def _sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def _cover_resize(image: Image.Image, size: tuple[int, int]) -> Image.Image:
    source_ratio = image.width / image.height
    target_ratio = size[0] / size[1]
    if source_ratio > target_ratio:
        crop_width = int(round(image.height * target_ratio))
        left = (image.width - crop_width) // 2
        image = image.crop((left, 0, left + crop_width, image.height))
    else:
        crop_height = int(round(image.width / target_ratio))
        top = (image.height - crop_height) // 2
        image = image.crop((0, top, image.width, top + crop_height))
    return image.resize(size, Image.Resampling.LANCZOS)


def _premultiplied_resize(image: Image.Image, size: tuple[int, int]) -> Image.Image:
    rgba = np.asarray(image.convert("RGBA"), dtype=np.float32)
    alpha = rgba[..., 3:4] / 255.0
    premultiplied = np.concatenate((rgba[..., :3] * alpha, rgba[..., 3:4]), axis=2)
    channels = []
    for channel_index in range(4):
        channel = Image.fromarray(
            np.clip(premultiplied[..., channel_index], 0.0, 255.0).astype(np.uint8)
        )
        channels.append(
            np.asarray(channel.resize(size, Image.Resampling.LANCZOS), dtype=np.float32)
        )
    resized_alpha = channels[3]
    divisor = np.maximum(resized_alpha / 255.0, 1.0 / 255.0)
    rgb = np.stack(channels[:3], axis=2) / divisor[..., None]
    result = np.concatenate((np.clip(rgb, 0.0, 255.0), resized_alpha[..., None]), axis=2)
    result[resized_alpha <= 0.0, :3] = 0.0
    return Image.fromarray(result.astype(np.uint8))


def _clear_edge_alpha(image: Image.Image) -> Image.Image:
    rgba = np.array(image.convert("RGBA"), dtype=np.uint8, copy=True)
    rgba[0, :, :] = 0
    rgba[-1, :, :] = 0
    rgba[:, 0, :] = 0
    rgba[:, -1, :] = 0
    return Image.fromarray(rgba)


def _alpha_metrics(image: Image.Image) -> dict[str, object]:
    alpha = np.asarray(image.convert("RGBA"), dtype=np.uint8)[..., 3]
    nonzero = alpha > 0
    ys, xs = np.nonzero(nonzero)
    bbox = None
    if xs.size:
        bbox = [int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1]
    edge_count = int(
        np.count_nonzero(alpha[0, :])
        + np.count_nonzero(alpha[-1, :])
        + np.count_nonzero(alpha[:, 0])
        + np.count_nonzero(alpha[:, -1])
    )
    return {
        "size": [image.width, image.height],
        "alpha_bbox_xyxy_exclusive": bbox,
        "nonzero_alpha_pixels": int(np.count_nonzero(nonzero)),
        "nonzero_edge_alpha_count": edge_count,
    }


def _checkerboard(size: tuple[int, int], cell: int = 16) -> Image.Image:
    image = Image.new("RGBA", size, (25, 37, 57, 255))
    draw = ImageDraw.Draw(image)
    colors = ((25, 37, 57, 255), (37, 52, 78, 255))
    for y in range(0, size[1], cell):
        for x in range(0, size[0], cell):
            draw.rectangle(
                (x, y, min(x + cell - 1, size[0] - 1), min(y + cell - 1, size[1] - 1)),
                fill=colors[((x // cell) + (y // cell)) % 2],
            )
    return image


def _fit_layer(image: Image.Image, size: tuple[int, int]) -> Image.Image:
    return _premultiplied_resize(image.convert("RGBA"), size)


def _paste_center(canvas: Image.Image, layer: Image.Image, center: tuple[float, float]) -> None:
    x = int(round(center[0] - layer.width * 0.5))
    y = int(round(center[1] - layer.height * 0.5))
    canvas.alpha_composite(layer, (x, y))


def _flame_frames(sheet: Image.Image) -> list[Image.Image]:
    frames: list[Image.Image] = []
    for index in range(FLAME_FRAMES):
        x = (index % FLAME_COLS) * FLAME_CELL
        y = (index // FLAME_COLS) * FLAME_CELL
        frames.append(sheet.crop((x, y, x + FLAME_CELL, y + FLAME_CELL)))
    return frames


def _frame_metrics(frames: list[Image.Image]) -> dict[str, object]:
    arrays = [np.asarray(frame.convert("RGBA"), dtype=np.int16) for frame in frames]
    alpha_metrics = [_alpha_metrics(frame) for frame in frames]
    centers: list[tuple[float, float]] = []
    for array in arrays:
        alpha = array[..., 3]
        ys, xs = np.nonzero(alpha > 0)
        centers.append((float(xs.mean()), float(ys.mean())))
    changed_pixels: list[int] = []
    mean_abs_differences: list[float] = []
    for index in range(len(arrays)):
        next_index = (index + 1) % len(arrays)
        delta = np.abs(arrays[index] - arrays[next_index])
        changed_pixels.append(int(np.count_nonzero(np.any(delta > 0, axis=2))))
        mean_abs_differences.append(float(delta.mean()))
    adjacent = changed_pixels[:-1]
    adjacent_median = float(np.median(adjacent))
    seam_ratio = changed_pixels[-1] / adjacent_median if adjacent_median > 0.0 else math.inf
    return {
        "all_frames_nonempty": all(int(m["nonzero_alpha_pixels"]) > 0 for m in alpha_metrics),
        "per_frame_edge_alpha_counts": [int(m["nonzero_edge_alpha_count"]) for m in alpha_metrics],
        "frame_center_span_px": [
            max(center[0] for center in centers) - min(center[0] for center in centers),
            max(center[1] for center in centers) - min(center[1] for center in centers),
        ],
        "adjacent_changed_pixel_counts": changed_pixels,
        "adjacent_mean_abs_rgba_differences": mean_abs_differences,
        "minimum_adjacent_changed_pixels": min(adjacent),
        "median_adjacent_changed_pixels": adjacent_median,
        "loop_seam_changed_pixels": changed_pixels[-1],
        "loop_seam_to_adjacent_median_ratio": seam_ratio,
    }


def _build_contact_sheet(frames: list[Image.Image]) -> None:
    cell = 272
    contact = _checkerboard((cell * 4, cell * 4), 16)
    draw = ImageDraw.Draw(contact)
    for index, frame in enumerate(frames):
        x = (index % 4) * cell
        y = (index // 4) * cell
        contact.alpha_composite(frame, (x + 8, y + 8))
        draw.rectangle((x + 1, y + 1, x + cell - 2, y + cell - 2), outline=(208, 154, 45, 255), width=2)
        draw.text((x + 8, y + 5), f"{index:02d}", fill=(255, 235, 170, 255))
    contact.convert("RGB").save(QA / "five_color_flame_contact_sheet_4x4_16f.png")


def _build_composites(
    background: Image.Image,
    body: Image.Image,
    wisps: dict[str, Image.Image],
    frames: list[Image.Image],
) -> None:
    fire_center = (FIRE_RECT[0] + FIRE_RECT[2] * 0.5, FIRE_RECT[1] + FIRE_RECT[3] * 0.5)
    body_layer = _fit_layer(body, (190, 190))

    dormant = background.convert("RGBA")
    _paste_center(dormant, body_layer, fire_center)
    dormant.convert("RGB").save(QA / "state_01_dormant_760x750.png")

    ignition = background.convert("RGBA")
    _paste_center(ignition, body_layer, fire_center)
    starts = {
        "cyan": (220.0, 330.0),
        "violet": (545.0, 320.0),
        "jade": (380.0, 160.0),
    }
    progress = 0.58
    for name, start in starts.items():
        center = (
            start[0] + (fire_center[0] - start[0]) * progress,
            start[1] + (fire_center[1] - start[1]) * progress,
        )
        wisp_layer = _fit_layer(wisps[name], (72, 72))
        wisp_layer.putalpha(wisp_layer.getchannel("A").point(lambda value: int(value * 0.92)))
        _paste_center(ignition, wisp_layer, center)
    ignition.convert("RGB").save(QA / "state_02_click_ignition_760x750.png")

    loop = background.convert("RGBA")
    _paste_center(loop, body_layer, fire_center)
    flame_layer = _fit_layer(frames[0], (116, 116))
    _paste_center(loop, flame_layer, (fire_center[0], fire_center[1] - 22.0))
    loop.convert("RGB").save(QA / "state_03_five_color_loop_760x750.png")


def main() -> None:
    CANDIDATE.mkdir(parents=True, exist_ok=True)
    QA.mkdir(parents=True, exist_ok=True)

    background = _cover_resize(Image.open(BACKGROUND_SOURCE).convert("RGB"), CANVAS_SIZE)
    background.save(BACKGROUND_OUT, optimize=True)

    body = _clear_edge_alpha(
        _premultiplied_resize(Image.open(BODY_SOURCE).convert("RGBA"), (512, 512))
    )
    body.save(BODY_OUT, optimize=True)

    wisps: dict[str, Image.Image] = {}
    for name, source_path in WISP_SOURCES.items():
        wisp = _premultiplied_resize(Image.open(source_path).convert("RGBA"), (256, 256))
        wisp.save(WISP_OUTS[name], optimize=True)
        wisps[name] = wisp

    source_sheet = Image.open(FLAME_SOURCE).convert("RGBA")
    if source_sheet.size != (1024, 1024):
        raise ValueError(f"unexpected AutoSprite sheet size: {source_sheet.size}")
    shutil.copy2(FLAME_SOURCE, FLAME_OUT)
    frames = _flame_frames(source_sheet)
    _build_contact_sheet(frames)
    frames[0].save(
        QA / "five_color_flame_loop_c01.gif",
        save_all=True,
        append_images=frames[1:],
        duration=80,
        loop=0,
        disposal=2,
    )
    _build_composites(background, body, wisps, frames)

    report = {
        "approval_status": "candidate_only_not_promoted",
        "background": {
            "path": str(BACKGROUND_OUT.relative_to(ROOT)).replace("\\", "/"),
            "size": list(background.size),
            "mode": background.mode,
            "opaque": True,
            "sha256": _sha256(BACKGROUND_OUT),
        },
        "body": {
            "path": str(BODY_OUT.relative_to(ROOT)).replace("\\", "/"),
            **_alpha_metrics(body),
            "sha256": _sha256(BODY_OUT),
        },
        "wisps": {
            name: {
                "path": str(WISP_OUTS[name].relative_to(ROOT)).replace("\\", "/"),
                **_alpha_metrics(image),
                "sha256": _sha256(WISP_OUTS[name]),
            }
            for name, image in wisps.items()
        },
        "flame_loop": {
            "path": str(FLAME_OUT.relative_to(ROOT)).replace("\\", "/"),
            "size": list(source_sheet.size),
            "grid": [FLAME_COLS, FLAME_ROWS],
            "frames": FLAME_FRAMES,
            "cell_size": [FLAME_CELL, FLAME_CELL],
            "cadence_seconds": 0.08,
            "blend": "normal_alpha",
            "sha256": _sha256(FLAME_OUT),
            **_frame_metrics(frames),
        },
        "review_states": [
            "qa/state_01_dormant_760x750.png",
            "qa/state_02_click_ignition_760x750.png",
            "qa/state_03_five_color_loop_760x750.png",
        ],
    }
    (QA / "qa_report.json").write_text(
        json.dumps(report, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )


if __name__ == "__main__":
    main()
