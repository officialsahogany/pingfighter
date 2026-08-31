from __future__ import annotations

import hashlib
import json
import statistics
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageEnhance, ImageFont


ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "source"
CANDIDATE = ROOT / "candidate"
QA = ROOT / "qa"

BACKGROUND = CANDIDATE / "campfire_background_imagegen_c01_1672x941.png"
BRAZIER = CANDIDATE / "campfire_brazier_imagegen_c01_512.png"
FLAME_SOURCE = SOURCE / "campfire_flame_autosprite_c01_source_sheet.png"

COLS = 4
ROWS = 4
FRAME_COUNT = 16
CELL = 256
FRAME_INTERVAL_MSEC = 80


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def rgba_delta(left: Image.Image, right: Image.Image) -> dict[str, float | int]:
    diff = ImageChops.difference(left.convert("RGBA"), right.convert("RGBA"))
    changed = 0
    absolute_sum = 0
    for pixel in diff.getdata():
        if pixel != (0, 0, 0, 0):
            changed += 1
        absolute_sum += sum(pixel)
    return {
        "changed_pixels": changed,
        "mean_abs_rgba_delta": absolute_sum / float(left.width * left.height * 4),
    }


def alpha_metrics(frame: Image.Image) -> dict[str, object]:
    alpha = frame.getchannel("A")
    bbox = alpha.getbbox()
    edge_pixels = 0
    weighted_x = 0
    weighted_y = 0
    alpha_sum = 0
    for y in range(frame.height):
        for x in range(frame.width):
            value = alpha.getpixel((x, y))
            if value <= 0:
                continue
            alpha_sum += value
            weighted_x += x * value
            weighted_y += y * value
            if x in (0, frame.width - 1) or y in (0, frame.height - 1):
                edge_pixels += 1
    centroid = [
        weighted_x / float(alpha_sum),
        weighted_y / float(alpha_sum),
    ] if alpha_sum else [0.0, 0.0]
    return {
        "alpha_bbox": list(bbox) if bbox else None,
        "alpha_edge_pixels": edge_pixels,
        "alpha_centroid": [round(centroid[0], 4), round(centroid[1], 4)],
        "nonempty": bool(bbox),
    }


def checker(size: tuple[int, int], tile: int = 16) -> Image.Image:
    image = Image.new("RGBA", size, (17, 27, 46, 255))
    draw = ImageDraw.Draw(image)
    colors = ((25, 39, 63, 255), (36, 52, 79, 255))
    for y in range(0, size[1], tile):
        for x in range(0, size[0], tile):
            draw.rectangle(
                (x, y, min(size[0] - 1, x + tile - 1), min(size[1] - 1, y + tile - 1)),
                fill=colors[((x // tile) + (y // tile)) % 2],
            )
    return image


def labeled_panel(frame: Image.Image, label: str) -> Image.Image:
    panel = checker((CELL + 16, CELL + 36))
    panel.alpha_composite(frame, (8, 24))
    draw = ImageDraw.Draw(panel)
    draw.rectangle((0, 0, panel.width - 1, panel.height - 1), outline=(190, 142, 61, 255), width=2)
    draw.text((8, 6), label, font=ImageFont.load_default(), fill=(255, 226, 160, 255))
    return panel


def main() -> None:
    QA.mkdir(parents=True, exist_ok=True)

    background = Image.open(BACKGROUND).convert("RGB")
    brazier = Image.open(BRAZIER).convert("RGBA")
    sheet = Image.open(FLAME_SOURCE).convert("RGBA")
    if sheet.size != (COLS * CELL, ROWS * CELL):
        raise SystemExit(f"unexpected sheet size: {sheet.size}")

    frames: list[Image.Image] = []
    frame_metrics: list[dict[str, object]] = []
    for index in range(FRAME_COUNT):
        col = index % COLS
        row = index // COLS
        frame = sheet.crop((col * CELL, row * CELL, (col + 1) * CELL, (row + 1) * CELL))
        frames.append(frame)
        frame_metrics.append({"index": index, **alpha_metrics(frame)})

    adjacent_deltas: list[dict[str, object]] = []
    for index in range(FRAME_COUNT - 1):
        adjacent_deltas.append({
            "from": index,
            "to": index + 1,
            **rgba_delta(frames[index], frames[index + 1]),
        })
    seam_delta = {"from": 15, "to": 0, **rgba_delta(frames[15], frames[0])}

    centers = [entry["alpha_centroid"] for entry in frame_metrics]
    center_x = [float(value[0]) for value in centers]
    center_y = [float(value[1]) for value in centers]
    edge_total = sum(int(entry["alpha_edge_pixels"]) for entry in frame_metrics)
    changed_values = [int(entry["changed_pixels"]) for entry in adjacent_deltas]

    frames[0].save(QA / "flame_frame_00.png")
    frames[1].save(QA / "flame_frame_01.png")
    frames[15].save(QA / "flame_frame_15.png")

    gap = 8
    header = 24
    contact = checker((COLS * CELL + (COLS + 1) * gap, ROWS * CELL + (ROWS + 1) * gap + header))
    contact_draw = ImageDraw.Draw(contact)
    contact_draw.text((gap, 6), "AutoSprite C01 / 4x4 / 16f / row-major", font=ImageFont.load_default(), fill=(255, 226, 160, 255))
    for index, frame in enumerate(frames):
        x = gap + (index % COLS) * (CELL + gap)
        y = header + gap + (index // COLS) * (CELL + gap)
        contact.alpha_composite(frame, (x, y))
        contact_draw.rectangle((x, y, x + CELL - 1, y + CELL - 1), outline=(190, 142, 61, 255), width=2)
        contact_draw.text((x + 6, y + 6), f"{index:02d}", font=ImageFont.load_default(), fill=(255, 240, 205, 255))
    contact.save(QA / "flame_contact_sheet_4x4_16f.png")

    proof = Image.new("RGBA", (3 * (CELL + 16), CELL + 36), (8, 16, 31, 255))
    proof.alpha_composite(labeled_panel(frames[0], "frame 00"), (0, 0))
    proof.alpha_composite(labeled_panel(frames[1], "frame 01"), (CELL + 16, 0))
    raw_diff = ImageChops.difference(frames[0], frames[1])
    bright_diff = ImageEnhance.Brightness(raw_diff).enhance(4.0)
    proof.alpha_composite(labeled_panel(bright_diff, "difference x4"), (2 * (CELL + 16), 0))
    proof.save(QA / "flame_sequential_frames_00_01_difference.png")

    gif_frames: list[Image.Image] = []
    for frame in frames:
        preview = checker((CELL, CELL), 16)
        preview.alpha_composite(frame)
        gif_frames.append(preview.convert("P", palette=Image.Palette.ADAPTIVE, colors=255))
    gif_frames[0].save(
        QA / "campfire_flame_loop_c01.gif",
        save_all=True,
        append_images=gif_frames[1:],
        duration=FRAME_INTERVAL_MSEC,
        loop=0,
        disposal=2,
        optimize=False,
    )

    object_size = 380
    flame_size = 190
    object_center = (background.width // 2, round(background.height * 0.42))
    object_xy = (object_center[0] - object_size // 2, object_center[1] - object_size // 2)
    flame_xy = (object_center[0] - flame_size // 2, object_center[1] - 160)
    composite_paths: list[Path] = []
    composites: list[Image.Image] = []
    for index in (0, 1):
        composite = background.convert("RGBA")
        composite.alpha_composite(brazier.resize((object_size, object_size), Image.Resampling.LANCZOS), object_xy)
        composite.alpha_composite(frames[index].resize((flame_size, flame_size), Image.Resampling.LANCZOS), flame_xy)
        path = QA / f"campfire_candidate_composite_frame_{index:02d}.png"
        composite.save(path)
        composite_paths.append(path)
        composites.append(composite)

    composite_delta = rgba_delta(composites[0], composites[1])
    flame_rect = (flame_xy[0], flame_xy[1], flame_xy[0] + flame_size, flame_xy[1] + flame_size)
    outside_left = composites[0].copy()
    outside_right = composites[1].copy()
    ImageDraw.Draw(outside_left).rectangle(flame_rect, fill=(0, 0, 0, 0))
    ImageDraw.Draw(outside_right).rectangle(flame_rect, fill=(0, 0, 0, 0))
    outside_delta = rgba_delta(outside_left, outside_right)

    report = {
        "candidate_status": "NOT_PROMOTED_APPROVAL_REQUIRED",
        "background": {
            "path": str(BACKGROUND.relative_to(ROOT)).replace("\\", "/"),
            "size": list(background.size),
            "mode": background.mode,
            "sha256": sha256(BACKGROUND),
        },
        "brazier": {
            "path": str(BRAZIER.relative_to(ROOT)).replace("\\", "/"),
            "size": list(brazier.size),
            "mode": brazier.mode,
            "sha256": sha256(BRAZIER),
            **alpha_metrics(brazier),
        },
        "flame": {
            "source_path": str(FLAME_SOURCE.relative_to(ROOT)).replace("\\", "/"),
            "size": list(sheet.size),
            "mode": sheet.mode,
            "sha256": sha256(FLAME_SOURCE),
            "columns": COLS,
            "rows": ROWS,
            "frame_count": FRAME_COUNT,
            "cell_size": [CELL, CELL],
            "read_order": "left_to_right_top_to_bottom",
            "frame_interval_msec": FRAME_INTERVAL_MSEC,
            "loop_duration_msec": FRAME_INTERVAL_MSEC * FRAME_COUNT,
            "nonempty_frame_count": sum(1 for entry in frame_metrics if bool(entry["nonempty"])),
            "alpha_edge_pixels_total": edge_total,
            "centroid_x_span_px": round(max(center_x) - min(center_x), 4),
            "centroid_y_span_px": round(max(center_y) - min(center_y), 4),
            "frame_metrics": frame_metrics,
            "adjacent_deltas": adjacent_deltas,
            "adjacent_changed_pixels_min": min(changed_values),
            "adjacent_changed_pixels_median": statistics.median(changed_values),
            "seam_delta_15_to_0": seam_delta,
        },
        "runtime_composite_proof": {
            "frame_00": str(composite_paths[0].relative_to(ROOT)).replace("\\", "/"),
            "frame_01": str(composite_paths[1].relative_to(ROOT)).replace("\\", "/"),
            "flame_rect": list(flame_rect),
            "changed_pixels_total": composite_delta["changed_pixels"],
            "changed_pixels_outside_flame_rect": outside_delta["changed_pixels"],
        },
        "checks": {
            "exact_4x4_16f": sheet.size == (1024, 1024) and len(frames) == 16,
            "all_frames_nonempty": all(bool(entry["nonempty"]) for entry in frame_metrics),
            "all_cell_edges_transparent": edge_total == 0,
            "all_adjacent_frames_different": min(changed_values) > 0,
            "seam_frames_different": int(seam_delta["changed_pixels"]) > 0,
            "composite_change_local_to_flame": int(outside_delta["changed_pixels"]) == 0,
        },
    }
    print(json.dumps(report, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
