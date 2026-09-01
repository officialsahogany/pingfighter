from __future__ import annotations

import hashlib
import json
import os
import subprocess
import sys
import tempfile
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageOps
from scipy import ndimage


BUNDLE_ROOT = Path(__file__).resolve().parents[1]
REPO_ROOT = Path(__file__).resolve().parents[4]

CHARACTER_ORIGINAL = (
    BUNDLE_ROOT / "source" / "taiji_elder_character_imagegen_c01_original.png"
)
SCENE_ORIGINAL = (
    BUNDLE_ROOT / "source" / "taiji_elder_dialogue_scene_imagegen_c01_original.png"
)
CHARACTER_CHROMA = (
    BUNDLE_ROOT / "source" / "taiji_elder_character_imagegen_c01_chroma_magenta.png"
)
CHARACTER_ALPHA = (
    BUNDLE_ROOT / "candidate" / "taiji_elder_character_imagegen_c01_alpha.png"
)
SCENE_CANDIDATE = (
    BUNDLE_ROOT / "candidate" / "taiji_elder_dialogue_scene_imagegen_c01_1696x954.png"
)
CURRENT_SCENE = (
    REPO_ROOT
    / "godot"
    / "assets"
    / "sprites"
    / "tower"
    / "noncombat"
    / "taiji_elder_dialogue_scene_imagegen_v1.png"
)
REFERENCE_SCREENSHOT = (
    BUNDLE_ROOT / "references" / "feedback18_image7_dialogue_scene_reference.png"
)
COMPARE_PREVIEW = BUNDLE_ROOT / "qa" / "taiji_elder_current_vs_c01.png"
DIALOGUE_PREVIEW = BUNDLE_ROOT / "qa" / "taiji_elder_c01_dialogue_layout_preview.png"
ALPHA_PREVIEW = BUNDLE_ROOT / "qa" / "taiji_elder_character_alpha_dark_light.png"
QA_REPORT = BUNDLE_ROOT / "qa" / "qa_report.json"

CHROMA_KEY_SCRIPT = (
    REPO_ROOT / ".claude" / "skills" / "sprite-generation" / "chroma_key.py"
)
FONT_PATH = REPO_ROOT / "godot" / "assets" / "fonts" / "NanumSquareB.ttf"
PANEL_PATH = (
    REPO_ROOT
    / "godot"
    / "assets"
    / "ui"
    / "npc_dialogue_chrome"
    / "npc_dialogue_panel_imagegen_v1.png"
)
NAMEPLATE_PATH = (
    REPO_ROOT
    / "godot"
    / "assets"
    / "ui"
    / "npc_dialogue_chrome"
    / "npc_dialogue_nameplate_imagegen_v1.png"
)
MARKER_PATH = (
    REPO_ROOT
    / "godot"
    / "assets"
    / "ui"
    / "npc_dialogue_chrome"
    / "npc_dialogue_advance_marker_imagegen_v1.png"
)

TARGET_SCENE_SIZE = (1696, 954)
PREVIEW_SIZE = (2917, 1653)
BASE_VIEW_SIZE = (760.0, 750.0)
ALPHA_PAD = 24
MAGENTA = (255, 0, 255)


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for block in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def save_png(image: Image.Image, path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    image.save(path, "PNG", optimize=True)


def load_rgba(path: Path) -> Image.Image:
    if not path.is_file():
        raise SystemExit(f"missing input: {path}")
    return Image.open(path).convert("RGBA")


def resize_rgba(image: Image.Image, size: tuple[int, int]) -> Image.Image:
    return image.resize(size, Image.Resampling.LANCZOS)


def fit_cover(image: Image.Image, size: tuple[int, int]) -> Image.Image:
    source_ratio = image.width / image.height
    target_ratio = size[0] / size[1]
    if source_ratio > target_ratio:
        scaled_height = size[1]
        scaled_width = int(round(image.width * scaled_height / image.height))
    else:
        scaled_width = size[0]
        scaled_height = int(round(image.height * scaled_width / image.width))
    resized = resize_rgba(image, (scaled_width, scaled_height))
    x0 = (scaled_width - size[0]) // 2
    y0 = (scaled_height - size[1]) // 2
    return resized.crop((x0, y0, x0 + size[0], y0 + size[1]))


def alpha_bbox(image: Image.Image) -> list[int]:
    alpha = np.asarray(image.getchannel("A"), dtype=np.uint8)
    ys, xs = np.where(alpha > 16)
    if xs.size == 0 or ys.size == 0:
        raise SystemExit("candidate alpha is empty")
    return [int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1]


def edge_alpha_counts(image: Image.Image) -> dict[str, int]:
    alpha = np.asarray(image.getchannel("A"), dtype=np.uint8)
    return {
        "top": int(np.count_nonzero(alpha[0, :])),
        "right": int(np.count_nonzero(alpha[:, -1])),
        "bottom": int(np.count_nonzero(alpha[-1, :])),
        "left": int(np.count_nonzero(alpha[:, 0])),
    }


def visible_magenta_count(image: Image.Image) -> int:
    rgba = np.asarray(image, dtype=np.int16)
    dominance = np.minimum(rgba[:, :, 0], rgba[:, :, 2]) - rgba[:, :, 1]
    return int(np.count_nonzero((rgba[:, :, 3] > 32) & (dominance > 38)))


def exact_border_color(image: Image.Image, color: tuple[int, int, int]) -> bool:
    rgb = np.asarray(image.convert("RGB"), dtype=np.uint8)
    border = np.concatenate((rgb[0], rgb[-1], rgb[:, 0], rgb[:, -1]))
    return bool(np.all(border == np.asarray(color, dtype=np.uint8)))


def remove_character_magenta(image: Image.Image) -> tuple[Image.Image, int]:
    rgba = np.asarray(image, dtype=np.uint8).copy()
    rgb16 = rgba[:, :, :3].astype(np.int16)
    dominance = np.minimum(rgb16[:, :, 0], rgb16[:, :, 2]) - rgb16[:, :, 1]
    contaminated = (rgba[:, :, 3] > 32) & (dominance > 38)
    contaminated_count = int(np.count_nonzero(contaminated))
    if contaminated_count == 0:
        return image, 0

    yy, xx = np.indices(contaminated.shape)
    staff_accent = contaminated & (xx < int(round(image.width * 0.25)))
    if np.any(staff_accent):
        # The generator changed the staff's small teal/gold hanging charm to
        # purple. Return only those key-adjacent pixels to the established
        # dark-teal accessory family while preserving their luminance.
        value = rgba[:, :, :3].max(axis=2).astype(np.float32)
        rgba[staff_accent, 0] = np.clip(value[staff_accent] * 0.28, 0, 255).astype(np.uint8)
        rgba[staff_accent, 1] = np.clip(value[staff_accent] * 0.66, 0, 255).astype(np.uint8)
        rgba[staff_accent, 2] = np.clip(value[staff_accent] * 0.62, 0, 255).astype(np.uint8)

    edge_spill = contaminated & ~staff_accent
    if np.any(edge_spill):
        # Remaining components are thin magenta matte fragments in white-hair
        # gaps. Reuse the nearest opaque non-key body RGB and preserve alpha.
        good_body = (rgba[:, :, 3] >= 200) & ~contaminated
        if not np.any(good_body):
            raise SystemExit("no clean opaque body pixels available for despill")
        nearest = ndimage.distance_transform_edt(~good_body, return_indices=True)[1]
        rgba[edge_spill, :3] = rgba[
            nearest[0][edge_spill],
            nearest[1][edge_spill],
            :3,
        ]
    return Image.fromarray(rgba), contaminated_count


def run_chroma_key() -> tuple[Image.Image, int]:
    with tempfile.TemporaryDirectory(prefix="feedback18_taiji_chroma_") as temp_dir:
        keyed_path = Path(temp_dir) / "taiji_elder_character_keyed.png"
        result = subprocess.run(
            [
                sys.executable,
                str(CHROMA_KEY_SCRIPT),
                str(CHARACTER_ORIGINAL),
                str(keyed_path),
                "--key",
                "magenta",
                "--pad",
                str(ALPHA_PAD),
            ],
            check=True,
            capture_output=True,
            text=True,
        )
        if "wrote " not in result.stdout:
            raise SystemExit("canonical chroma-key script did not report a write")
        keyed = load_rgba(keyed_path)
    padded = ImageOps.expand(keyed, border=ALPHA_PAD, fill=(0, 0, 0, 0))
    padded, recolored_count = remove_character_magenta(padded)
    save_png(padded, CHARACTER_ALPHA)

    normalized = Image.new("RGBA", padded.size, (*MAGENTA, 255))
    normalized.alpha_composite(padded)
    if os.environ.get("FEEDBACK18_TAIJI_QA_CORRUPT_CHROMA_BORDER") == "1":
        normalized.putpixel((0, 0), (0, 0, 0, 255))
    save_png(normalized.convert("RGB"), CHARACTER_CHROMA)
    return padded, recolored_count


def build_scene_candidate() -> Image.Image:
    scene = resize_rgba(load_rgba(SCENE_ORIGINAL), TARGET_SCENE_SIZE).convert("RGB")
    save_png(scene, SCENE_CANDIDATE)
    return scene.convert("RGBA")


def build_alpha_preview(character_alpha: Image.Image) -> None:
    board = Image.new(
        "RGBA",
        (character_alpha.width * 2, character_alpha.height),
        (0, 0, 0, 0),
    )
    dark = Image.new("RGBA", character_alpha.size, (8, 14, 22, 255))
    light = Image.new("RGBA", character_alpha.size, (236, 225, 202, 255))
    dark.alpha_composite(character_alpha)
    light.alpha_composite(character_alpha)
    board.alpha_composite(dark, (0, 0))
    board.alpha_composite(light, (character_alpha.width, 0))
    save_png(board, ALPHA_PREVIEW)


def build_compare_preview(candidate_scene: Image.Image) -> None:
    current = load_rgba(CURRENT_SCENE).resize((848, 477), Image.Resampling.LANCZOS)
    candidate = candidate_scene.resize((848, 477), Image.Resampling.LANCZOS)
    board = Image.new("RGBA", (1712, 509), (6, 9, 14, 255))
    board.alpha_composite(current, (0, 32))
    board.alpha_composite(candidate, (864, 32))
    draw = ImageDraw.Draw(board)
    font = ImageFont.truetype(str(FONT_PATH), 23)
    draw.text((16, 4), "현행", font=font, fill=(239, 227, 182, 255))
    draw.text((880, 4), "C01 재작화 후보", font=font, fill=(239, 227, 182, 255))
    save_png(board, COMPARE_PREVIEW)


def scaled_rect(
    rect: tuple[float, float, float, float],
    view_size: tuple[int, int],
) -> tuple[int, int, int, int]:
    scale = min(view_size[0] / BASE_VIEW_SIZE[0], view_size[1] / BASE_VIEW_SIZE[1])
    offset_x = (view_size[0] - BASE_VIEW_SIZE[0] * scale) * 0.5
    offset_y = (view_size[1] - BASE_VIEW_SIZE[1] * scale) * 0.5
    x, y, width, height = rect
    return (
        int(round(offset_x + x * scale)),
        int(round(offset_y + y * scale)),
        int(round(width * scale)),
        int(round(height * scale)),
    )


def overlay_texture(canvas: Image.Image, path: Path, rect: tuple[int, int, int, int]) -> None:
    texture = resize_rgba(load_rgba(path), (rect[2], rect[3]))
    canvas.alpha_composite(texture, (rect[0], rect[1]))


def centered_text(
    draw: ImageDraw.ImageDraw,
    rect: tuple[int, int, int, int],
    text: str,
    font: ImageFont.FreeTypeFont,
    fill: tuple[int, int, int, int],
    stroke_width: int = 0,
    stroke_fill: tuple[int, int, int, int] = (0, 0, 0, 255),
) -> None:
    x, y, width, height = rect
    draw.text(
        (x + width * 0.5, y + height * 0.53),
        text,
        font=font,
        fill=fill,
        anchor="mm",
        stroke_width=stroke_width,
        stroke_fill=stroke_fill,
    )


def build_dialogue_preview(candidate_scene: Image.Image) -> dict[str, list[int]]:
    canvas = fit_cover(candidate_scene, PREVIEW_SIZE)
    panel_rect = scaled_rect((48.0, 520.0, 664.0, 170.0), PREVIEW_SIZE)
    nameplate_rect = scaled_rect((60.0, 480.0, 224.0, 58.0), PREVIEW_SIZE)
    marker_rect = scaled_rect((627.0, 640.0, 42.0, 42.0), PREVIEW_SIZE)
    body_rect = scaled_rect((76.0, 550.0, 608.0, 104.0), PREVIEW_SIZE)
    title_rect = scaled_rect((126.0, 28.0, 508.0, 60.0), PREVIEW_SIZE)

    overlay_texture(canvas, PANEL_PATH, panel_rect)
    overlay_texture(canvas, NAMEPLATE_PATH, nameplate_rect)
    overlay_texture(canvas, MARKER_PATH, marker_rect)

    scale = min(PREVIEW_SIZE[0] / BASE_VIEW_SIZE[0], PREVIEW_SIZE[1] / BASE_VIEW_SIZE[1])
    title_font = ImageFont.truetype(str(FONT_PATH), int(round(31.0 * scale)))
    name_font = ImageFont.truetype(str(FONT_PATH), int(round(24.0 * scale)))
    body_font = ImageFont.truetype(str(FONT_PATH), int(round(23.0 * scale)))
    draw = ImageDraw.Draw(canvas)
    centered_text(
        draw,
        title_rect,
        "태극노인",
        title_font,
        (239, 227, 182, 255),
        max(1, int(round(3.0 * scale))),
        (5, 6, 9, 235),
    )
    centered_text(draw, nameplate_rect, "태극노인", name_font, (255, 247, 219, 255))
    draw.text(
        (body_rect[0], body_rect[1] + int(round(8.0 * scale))),
        "내 나이가 여든이 넘었는데",
        font=body_font,
        fill=(255, 247, 219, 255),
        stroke_width=max(1, int(round(scale))),
        stroke_fill=(5, 6, 9, 230),
    )
    save_png(canvas, DIALOGUE_PREVIEW)
    return {
        "panel_rect": list(panel_rect),
        "nameplate_rect": list(nameplate_rect),
        "marker_rect": list(marker_rect),
        "body_rect": list(body_rect),
        "title_rect": list(title_rect),
    }


def background_preservation(candidate_scene: Image.Image) -> dict[str, float]:
    current = load_rgba(CURRENT_SCENE).resize(TARGET_SCENE_SIZE, Image.Resampling.LANCZOS)
    current_rgb = np.asarray(current.convert("RGB"), dtype=np.int16)
    candidate_rgb = np.asarray(candidate_scene.convert("RGB"), dtype=np.int16)
    difference = np.abs(current_rgb[:, 900:, :] - candidate_rgb[:, 900:, :])
    return {
        "right_region_x0": 900,
        "mean_abs_difference_0_255": round(float(difference.mean()), 6),
        "fraction_pixels_max_channel_difference_gt_8": round(
            float((difference.max(axis=2) > 8).mean()),
            6,
        ),
    }


def file_record(path: Path) -> dict[str, object]:
    image = Image.open(path)
    return {
        "path": path.relative_to(BUNDLE_ROOT).as_posix(),
        "size": [image.width, image.height],
        "mode": image.mode,
        "sha256": sha256(path),
    }


def main() -> int:
    for required in (
        CHARACTER_ORIGINAL,
        SCENE_ORIGINAL,
        CURRENT_SCENE,
        REFERENCE_SCREENSHOT,
        CHROMA_KEY_SCRIPT,
        FONT_PATH,
        PANEL_PATH,
        NAMEPLATE_PATH,
        MARKER_PATH,
    ):
        if not required.is_file():
            raise SystemExit(f"missing required input: {required}")

    character_alpha, recolored_magenta_count = run_chroma_key()
    candidate_scene = build_scene_candidate()
    build_alpha_preview(character_alpha)
    build_compare_preview(candidate_scene)
    layout_rects = build_dialogue_preview(candidate_scene)

    alpha_edges = edge_alpha_counts(character_alpha)
    magenta_spill = visible_magenta_count(character_alpha)
    normalized_border_exact = exact_border_color(load_rgba(CHARACTER_CHROMA), MAGENTA)
    preservation = background_preservation(candidate_scene)
    reference = Image.open(REFERENCE_SCREENSHOT)

    if any(alpha_edges.values()):
        raise SystemExit(f"candidate alpha touches an edge: {alpha_edges}")
    if magenta_spill != 0:
        raise SystemExit(f"visible magenta residue remains: {magenta_spill}")
    if not normalized_border_exact:
        raise SystemExit("normalized chroma source border is not exact #ff00ff")
    if candidate_scene.size != TARGET_SCENE_SIZE:
        raise SystemExit(f"scene candidate size mismatch: {candidate_scene.size}")
    if float(preservation["mean_abs_difference_0_255"]) > 3.0:
        raise SystemExit(f"right-side background drift is too high: {preservation}")

    report = {
        "candidate_id": "feedback18_taiji_illust_restyle_c01",
        "status": "approval_pending",
        "runtime_wiring": False,
        "promotion_allowed": False,
        "generation_route": "built-in imagegen still illustration",
        "chroma_cleanup": ".claude/skills/sprite-generation/chroma_key.py --key magenta --pad 24, then 24px transparent safety pad",
        "key_color": "#ff00ff",
        "character_alpha_bbox": alpha_bbox(character_alpha),
        "character_alpha_edge_counts": alpha_edges,
        "visible_magenta_count_alpha_gt_32": magenta_spill,
        "postprocess_magenta_dominant_pixels_recolored": recolored_magenta_count,
        "normalized_chroma_border_exact": normalized_border_exact,
        "intentional_crop_note": "The robe continues beyond the dialogue-scene bottom; the isolated master is safety-padded and must be placed below the viewport crop on promotion.",
        "background_preservation": preservation,
        "reference_screenshot_size": [reference.width, reference.height],
        "dialogue_preview_rects": layout_rects,
        "files": [
            file_record(CHARACTER_ORIGINAL),
            file_record(CHARACTER_CHROMA),
            file_record(CHARACTER_ALPHA),
            file_record(SCENE_ORIGINAL),
            file_record(SCENE_CANDIDATE),
            file_record(COMPARE_PREVIEW),
            file_record(DIALOGUE_PREVIEW),
            file_record(ALPHA_PREVIEW),
            file_record(REFERENCE_SCREENSHOT),
        ],
    }
    QA_REPORT.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    print(
        "feedback18_taiji_illust_candidate_qa: "
        f"character={character_alpha.width}x{character_alpha.height} "
        f"scene={candidate_scene.width}x{candidate_scene.height}"
    )
    print(
        "feedback18_taiji_illust_candidate_qa: "
        f"chroma_border=exact alpha_edges=clean visible_magenta={magenta_spill}"
    )
    print(
        "feedback18_taiji_illust_candidate_qa: "
        f"background_right_mae={preservation['mean_abs_difference_0_255']} "
        "dialogue_layout_preview=1"
    )
    print(
        "feedback18_taiji_illust_candidate_qa: "
        "approval_required=1 runtime_wiring=0 promotion=blocked"
    )
    print("feedback18_taiji_illust_candidate_qa: ok")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
