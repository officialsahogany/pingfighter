from __future__ import annotations

import hashlib
import json
from pathlib import Path

import numpy as np
from PIL import Image


ROOT = Path(__file__).resolve().parents[1]
SOURCE_DIR = ROOT / "source"
CANDIDATE_DIR = ROOT / "candidate"
QA_DIR = ROOT / "qa"
REFERENCE_DIR = ROOT / "references"
REPO_ROOT = ROOT.parents[2]

BACKGROUND_SOURCE = SOURCE_DIR / "training_ui_background_imagegen_c01_source.png"
CHROME_SOURCE = SOURCE_DIR / "training_ui_chrome_imagegen_c01_alpha_full.png"
LAYOUT_REFERENCE = REFERENCE_DIR / "image14_training_layout_reference.png"
CARD_REFERENCE = REFERENCE_DIR / "image9_bicheonbo_current_card_reference.png"
UNIFIED_BUTTON_ATLAS = (
    REPO_ROOT
    / "images"
    / "art_candidates"
    / "feedback16_q3_unified_buttons"
    / "candidate_a_approved_normalized_3x2.png"
)

BACKGROUND_CANDIDATE = CANDIDATE_DIR / "training_ui_background_imagegen_c01_1254.png"
CARD_CANDIDATE = CANDIDATE_DIR / "training_ui_card_chrome_imagegen_c01.png"
STAGE_CANDIDATE = CANDIDATE_DIR / "training_ui_stage_panel_imagegen_c01.png"
STATS_CANDIDATE = CANDIDATE_DIR / "training_ui_stats_panel_imagegen_c01.png"
PREVIEW = QA_DIR / "training_ui_candidate_preview_1254.png"
COMPARISON = QA_DIR / "training_ui_reference_vs_candidate_2508x1254.png"
CARD_COMPARISON = QA_DIR / "training_ui_bicheonbo_vs_candidate_card.png"
BEFORE_RUNTIME = QA_DIR / "training_ui_before_runtime_vulkan_2020x1246.png"
BEFORE_COMPARISON = QA_DIR / "training_ui_before_runtime_vs_candidate_2508x1254.png"
REPORT = QA_DIR / "qa_report.json"

SOURCE_SIZE = (1254, 1254)
BASE_VIEW_SIZE = (760.0, 750.0)
TARGET_RECTS = {
    "card_grid": (52.0, 150.0, 245.0, 476.0),
    "stage": (312.0, 150.0, 405.0, 210.0),
    "stats": (312.0, 372.0, 405.0, 254.0),
    "end_work": (246.0, 638.0, 268.0, 40.0),
}
CARD_ROW_GAP = 6.0

# Broad, disjoint search windows around the six intended generated modules.
# The exact alpha bbox is measured inside each window on every rebuild.
COMPONENT_SEARCH_RECTS = {
    "card_1": (0, 70, 610, 355),
    "card_2": (0, 355, 610, 595),
    "card_3": (0, 595, 610, 835),
    "card_4": (0, 835, 610, 1080),
    "stage": (590, 120, 1254, 595),
    "stats": (590, 595, 1254, 1080),
}


def _sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def _alpha_bbox_in_search(
    image: Image.Image,
    search_rect: tuple[int, int, int, int],
    threshold: int = 32,
) -> tuple[int, int, int, int]:
    rgba = np.asarray(image.convert("RGBA"), dtype=np.uint8)
    x0, y0, x1, y1 = search_rect
    alpha = rgba[y0:y1, x0:x1, 3]
    ys, xs = np.where(alpha > threshold)
    if xs.size == 0 or ys.size == 0:
        raise RuntimeError(f"no alpha component in search rect {search_rect}")
    return (
        x0 + int(xs.min()),
        y0 + int(ys.min()),
        x0 + int(xs.max()) + 1,
        y0 + int(ys.max()) + 1,
    )


def _grow_bbox(
    bbox: tuple[int, int, int, int],
    pad: int,
    size: tuple[int, int],
) -> tuple[int, int, int, int]:
    x0, y0, x1, y1 = bbox
    return (
        max(0, x0 - pad),
        max(0, y0 - pad),
        min(size[0], x1 + pad),
        min(size[1], y1 + pad),
    )


def _premultiplied_resize(image: Image.Image, size: tuple[int, int]) -> Image.Image:
    rgba = np.asarray(image.convert("RGBA"), dtype=np.float32) / 255.0
    alpha = rgba[:, :, 3]
    premultiplied = rgba[:, :, :3] * alpha[:, :, None]

    resized_alpha = np.asarray(
        Image.fromarray(np.uint8(np.clip(alpha * 255.0, 0, 255))).resize(
            size,
            Image.Resampling.LANCZOS,
        ),
        dtype=np.float32,
    ) / 255.0
    resized_premultiplied = np.empty((size[1], size[0], 3), dtype=np.float32)
    for channel in range(3):
        resized_premultiplied[:, :, channel] = np.asarray(
            Image.fromarray(
                np.uint8(np.clip(premultiplied[:, :, channel] * 255.0, 0, 255))
            ).resize(size, Image.Resampling.LANCZOS),
            dtype=np.float32,
        ) / 255.0

    safe_alpha = np.maximum(resized_alpha[:, :, None], 1.0 / 255.0)
    rgb = np.where(
        resized_alpha[:, :, None] > 0.0,
        resized_premultiplied / safe_alpha,
        0.0,
    )
    output = np.concatenate([rgb, resized_alpha[:, :, None]], axis=2)
    return Image.fromarray(np.uint8(np.clip(output * 255.0, 0, 255)))


def _scaled_runtime_rect(rect: tuple[float, float, float, float]) -> tuple[int, int, int, int]:
    x, y, width, height = rect
    sx = SOURCE_SIZE[0] / BASE_VIEW_SIZE[0]
    sy = SOURCE_SIZE[1] / BASE_VIEW_SIZE[1]
    return (
        int(round(x * sx)),
        int(round(y * sy)),
        int(round(width * sx)),
        int(round(height * sy)),
    )


def _alpha_composite_fitted(
    canvas: Image.Image,
    asset: Image.Image,
    target_rect: tuple[int, int, int, int],
) -> None:
    x, y, width, height = target_rect
    resized = _premultiplied_resize(asset, (width, height))
    canvas.alpha_composite(resized, (x, y))


def _contain_on_canvas(image: Image.Image, size: tuple[int, int]) -> Image.Image:
    source = image.convert("RGBA")
    scale = min(size[0] / source.width, size[1] / source.height)
    fitted_size = (
        max(1, int(round(source.width * scale))),
        max(1, int(round(source.height * scale))),
    )
    fitted = source.resize(fitted_size, Image.Resampling.LANCZOS)
    canvas = Image.new("RGBA", size, (24, 18, 13, 255))
    canvas.alpha_composite(
        fitted,
        ((size[0] - fitted.width) // 2, (size[1] - fitted.height) // 2),
    )
    return canvas


def _asset_metrics(path: Path) -> dict[str, object]:
    image = Image.open(path).convert("RGBA")
    alpha = np.asarray(image, dtype=np.uint8)[:, :, 3]
    ys, xs = np.where(alpha > 32)
    bbox = [
        int(xs.min()),
        int(ys.min()),
        int(xs.max()) + 1,
        int(ys.max()) + 1,
    ]
    corners = [
        int(alpha[0, 0]),
        int(alpha[0, -1]),
        int(alpha[-1, 0]),
        int(alpha[-1, -1]),
    ]
    rgba = np.asarray(image, dtype=np.uint8)
    green_dominance = (
        rgba[:, :, 1].astype(np.int16)
        - np.maximum(rgba[:, :, 0], rgba[:, :, 2]).astype(np.int16)
    )
    strong_green = (
        (rgba[:, :, 1] > 180)
        & (green_dominance > 80)
        & (rgba[:, :, 3] > 32)
    )
    return {
        "path": path.relative_to(ROOT).as_posix(),
        "size": [image.width, image.height],
        "alpha_bbox_xyxy_exclusive": bbox,
        "corner_alpha": corners,
        "opaque_edge_pixels": int(
            np.count_nonzero(alpha[0, :] > 32)
            + np.count_nonzero(alpha[-1, :] > 32)
            + np.count_nonzero(alpha[:, 0] > 32)
            + np.count_nonzero(alpha[:, -1] > 32)
        ),
        "strong_green_pixels_alpha_gt_32": int(np.count_nonzero(strong_green)),
        "sha256": _sha256(path),
    }


def main() -> int:
    for required in (
        BACKGROUND_SOURCE,
        CHROME_SOURCE,
        LAYOUT_REFERENCE,
        CARD_REFERENCE,
        UNIFIED_BUTTON_ATLAS,
        BEFORE_RUNTIME,
    ):
        if not required.is_file():
            raise SystemExit(f"missing required input: {required}")

    CANDIDATE_DIR.mkdir(parents=True, exist_ok=True)
    QA_DIR.mkdir(parents=True, exist_ok=True)

    background = Image.open(BACKGROUND_SOURCE).convert("RGBA")
    if background.size != SOURCE_SIZE:
        raise SystemExit(f"unexpected background size: {background.size}")
    background.save(BACKGROUND_CANDIDATE, "PNG", optimize=True)

    chrome = Image.open(CHROME_SOURCE).convert("RGBA")
    if chrome.size != SOURCE_SIZE:
        raise SystemExit(f"unexpected chrome source size: {chrome.size}")

    measured_bboxes = {
        name: _alpha_bbox_in_search(chrome, rect)
        for name, rect in COMPONENT_SEARCH_RECTS.items()
    }
    component_paths = {
        "card": CARD_CANDIDATE,
        "stage": STAGE_CANDIDATE,
        "stats": STATS_CANDIDATE,
    }
    source_names = {"card": "card_1", "stage": "stage", "stats": "stats"}
    for component_name, output_path in component_paths.items():
        bbox = _grow_bbox(measured_bboxes[source_names[component_name]], 12, chrome.size)
        chrome.crop(bbox).save(output_path, "PNG", optimize=True)

    preview = background.copy()
    card = Image.open(CARD_CANDIDATE).convert("RGBA")
    stage = Image.open(STAGE_CANDIDATE).convert("RGBA")
    stats = Image.open(STATS_CANDIDATE).convert("RGBA")
    card_grid = TARGET_RECTS["card_grid"]
    card_height = (card_grid[3] - CARD_ROW_GAP * 3.0) / 4.0
    for row in range(4):
        _alpha_composite_fitted(
            preview,
            card,
            _scaled_runtime_rect(
                (
                    card_grid[0],
                    card_grid[1] + row * (card_height + CARD_ROW_GAP),
                    card_grid[2],
                    card_height,
                )
            ),
        )
    _alpha_composite_fitted(preview, stage, _scaled_runtime_rect(TARGET_RECTS["stage"]))
    _alpha_composite_fitted(preview, stats, _scaled_runtime_rect(TARGET_RECTS["stats"]))

    atlas = Image.open(UNIFIED_BUTTON_ATLAS).convert("RGBA")
    if atlas.size != (1200, 216):
        raise SystemExit(f"unexpected unified button atlas size: {atlas.size}")
    primary_idle = atlas.crop((0, 108, 400, 216))
    _alpha_composite_fitted(
        preview,
        primary_idle,
        _scaled_runtime_rect(TARGET_RECTS["end_work"]),
    )
    preview.save(PREVIEW, "PNG", optimize=True)

    layout_reference = Image.open(LAYOUT_REFERENCE).convert("RGBA")
    if layout_reference.size != SOURCE_SIZE:
        layout_reference = layout_reference.resize(SOURCE_SIZE, Image.Resampling.LANCZOS)
    comparison = Image.new("RGBA", (SOURCE_SIZE[0] * 2, SOURCE_SIZE[1]), (19, 14, 10, 255))
    comparison.alpha_composite(layout_reference, (0, 0))
    comparison.alpha_composite(preview, (SOURCE_SIZE[0], 0))
    comparison.save(COMPARISON, "PNG", optimize=True)

    card_reference = Image.open(CARD_REFERENCE).convert("RGBA")
    card_preview = _premultiplied_resize(card, card_reference.size)
    card_board = Image.new(
        "RGBA",
        (card_reference.width * 2, card_reference.height),
        (25, 18, 12, 255),
    )
    card_board.alpha_composite(card_reference, (0, 0))
    card_board.alpha_composite(card_preview, (card_reference.width, 0))
    card_board.save(CARD_COMPARISON, "PNG", optimize=True)

    before_runtime = Image.open(BEFORE_RUNTIME).convert("RGBA")
    before_board = Image.new(
        "RGBA",
        (SOURCE_SIZE[0] * 2, SOURCE_SIZE[1]),
        (19, 14, 10, 255),
    )
    before_board.alpha_composite(_contain_on_canvas(before_runtime, SOURCE_SIZE), (0, 0))
    before_board.alpha_composite(preview, (SOURCE_SIZE[0], 0))
    before_board.save(BEFORE_COMPARISON, "PNG", optimize=True)

    component_metrics = {
        name: _asset_metrics(path)
        for name, path in component_paths.items()
    }
    for name, metrics in component_metrics.items():
        if any(metrics["corner_alpha"]):
            raise SystemExit(f"{name} candidate has nontransparent corners")
        if int(metrics["opaque_edge_pixels"]) != 0:
            raise SystemExit(f"{name} candidate touches an image edge")
        if int(metrics["strong_green_pixels_alpha_gt_32"]) != 0:
            raise SystemExit(f"{name} candidate retains chroma spill")

    report = {
        "candidate_id": "feedback17_training_ui_c01",
        "approval_required": True,
        "runtime_wiring": False,
        "generated_buttons": 0,
        "ui007_reuse": {
            "asset_id": "hwangyeok_unified_button_v1",
            "preview_state": "primary_idle",
            "atlas_path": UNIFIED_BUTTON_ATLAS.relative_to(REPO_ROOT).as_posix(),
            "atlas_sha256": _sha256(UNIFIED_BUTTON_ATLAS),
        },
        "source": {
            "background": {
                "path": BACKGROUND_SOURCE.relative_to(ROOT).as_posix(),
                "size": list(background.size),
                "sha256": _sha256(BACKGROUND_SOURCE),
            },
            "chrome": {
                "path": CHROME_SOURCE.relative_to(ROOT).as_posix(),
                "size": list(chrome.size),
                "sha256": _sha256(CHROME_SOURCE),
                "measured_component_bboxes_xyxy_exclusive": {
                    name: list(bbox) for name, bbox in measured_bboxes.items()
                },
            },
        },
        "components": component_metrics,
        "runtime_layout_reference": {
            "base_view_size": [760, 750],
            "target_rects_xywh": {name: list(rect) for name, rect in TARGET_RECTS.items()},
            "card_rows": 4,
            "card_row_gap": CARD_ROW_GAP,
            "preview_policy": "independent X/Y fit to existing immutable production rects",
        },
        "previews": [
            PREVIEW.relative_to(ROOT).as_posix(),
            COMPARISON.relative_to(ROOT).as_posix(),
            CARD_COMPARISON.relative_to(ROOT).as_posix(),
            BEFORE_COMPARISON.relative_to(ROOT).as_posix(),
        ],
        "before_runtime_vulkan": {
            "path": BEFORE_RUNTIME.relative_to(ROOT).as_posix(),
            "size": list(before_runtime.size),
            "sha256": _sha256(BEFORE_RUNTIME),
            "wrapper": "godot/tools/run_tower_training_relayout_visual_qa.ps1",
            "terminal": "Tower training relayout Vulkan visual QA passed.",
        },
    }
    REPORT.write_text(
        json.dumps(report, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )

    print("feedback17_training_ui_candidate_qa: components=3 previews=4 runtime_before=1")
    print("feedback17_training_ui_candidate_qa: alpha_edges=clean chroma_spill=0")
    print("feedback17_training_ui_candidate_qa: ui007_reuse=1 generated_buttons=0")
    print("feedback17_training_ui_candidate_qa: approval_required=1 runtime_wiring=0")
    print("feedback17_training_ui_candidate_qa: ok")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
