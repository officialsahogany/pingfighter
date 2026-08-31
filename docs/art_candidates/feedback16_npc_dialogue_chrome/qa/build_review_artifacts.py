from __future__ import annotations

import hashlib
import json
import shutil
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont


ROOT = Path(__file__).resolve().parents[1]
SOURCE_DIR = ROOT / "source"
CANDIDATE_DIR = ROOT / "candidate"
QA_DIR = ROOT / "qa"

PANEL_ALPHA = SOURCE_DIR / "npc_dialogue_panel_imagegen_c01_alpha.png"
NAMEPLATE_SOURCE = SOURCE_DIR / "npc_dialogue_nameplate_imagegen_c01_source.png"
MARKER_SOURCE = SOURCE_DIR / "npc_dialogue_advance_marker_imagegen_c01_source.png"

PANEL_CANDIDATE = CANDIDATE_DIR / "npc_dialogue_panel_imagegen_c01.png"
NAMEPLATE_CANDIDATE = CANDIDATE_DIR / "npc_dialogue_nameplate_imagegen_c01_768.png"
MARKER_CANDIDATE = CANDIDATE_DIR / "npc_dialogue_advance_marker_imagegen_c01_256.png"

VIEW_SIZE = (760, 750)
PANEL_TARGET_RECT = (48, 520, 664, 170)
NAMEPLATE_TARGET_RECT = (60, 480, 224, 58)
MARKER_TARGET_RECT = (627, 640, 42, 42)
LIVE_NAME_RECT = (72, 488, 190, 48)
LIVE_BODY_RECT = (76, 550, 608, 104)
LIVE_PROMPT_RECT = (620, 648, 56, 28)


def _sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def _alpha_bbox(image: Image.Image) -> tuple[int, int, int, int]:
    bbox = image.getchannel("A").getbbox()
    if bbox is None:
        raise RuntimeError("image contains no nontransparent pixels")
    return bbox


def _expanded_crop(image: Image.Image, pad: int) -> Image.Image:
    left, top, right, bottom = _alpha_bbox(image)
    return image.crop(
        (
            max(0, left - pad),
            max(0, top - pad),
            min(image.width, right + pad),
            min(image.height, bottom + pad),
        )
    )


def _premultiplied_resize(image: Image.Image, size: tuple[int, int]) -> Image.Image:
    return image.convert("RGBa").resize(size, Image.Resampling.LANCZOS).convert("RGBA")


def _fit_width(image: Image.Image, width: int) -> Image.Image:
    height = max(1, round(image.height * width / image.width))
    return _premultiplied_resize(image, (width, height))


def _fit_centered_canvas(
    image: Image.Image,
    size: tuple[int, int],
    padding: int,
) -> Image.Image:
    inner_width = max(1, size[0] - padding * 2)
    inner_height = max(1, size[1] - padding * 2)
    scale = min(inner_width / image.width, inner_height / image.height)
    fitted = _premultiplied_resize(
        image,
        (max(1, round(image.width * scale)), max(1, round(image.height * scale))),
    )
    canvas = Image.new("RGBA", size, (0, 0, 0, 0))
    canvas.alpha_composite(
        fitted,
        ((size[0] - fitted.width) // 2, (size[1] - fitted.height) // 2),
    )
    return canvas


def _edge_alpha_pixels(image: Image.Image) -> int:
    alpha = image.getchannel("A")
    pixels = alpha.load()
    count = 0
    for x in range(image.width):
        count += int(pixels[x, 0] > 0)
        count += int(pixels[x, image.height - 1] > 0)
    for y in range(1, image.height - 1):
        count += int(pixels[0, y] > 0)
        count += int(pixels[image.width - 1, y] > 0)
    return count


def _green_spill_pixels(image: Image.Image) -> int:
    count = 0
    for red, green, blue, alpha in image.getdata():
        if alpha > 32 and green > red + 55 and green > blue + 55:
            count += 1
    return count


def _image_report(path: Path) -> dict[str, object]:
    image = Image.open(path).convert("RGBA")
    bbox = _alpha_bbox(image)
    corners = [
        image.getpixel((0, 0))[3],
        image.getpixel((image.width - 1, 0))[3],
        image.getpixel((0, image.height - 1))[3],
        image.getpixel((image.width - 1, image.height - 1))[3],
    ]
    return {
        "path": path.relative_to(ROOT).as_posix(),
        "size": [image.width, image.height],
        "mode": "RGBA",
        "sha256": _sha256(path),
        "alpha_bbox": list(bbox),
        "alpha_margins": [
            bbox[0],
            bbox[1],
            image.width - bbox[2],
            image.height - bbox[3],
        ],
        "corner_alpha": corners,
        "edge_alpha_pixels": _edge_alpha_pixels(image),
        "green_spill_alpha_gt_32_pixels": _green_spill_pixels(image),
    }


def _font(size: int) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    candidates = [
        Path("C:/Windows/Fonts/malgun.ttf"),
        Path("C:/Windows/Fonts/malgunbd.ttf"),
        Path("C:/Windows/Fonts/gulim.ttc"),
    ]
    for path in candidates:
        if path.exists():
            return ImageFont.truetype(str(path), size=size)
    return ImageFont.load_default()


def _centered_text(
    draw: ImageDraw.ImageDraw,
    rect: tuple[int, int, int, int],
    text: str,
    font: ImageFont.FreeTypeFont | ImageFont.ImageFont,
    fill: tuple[int, int, int, int],
) -> None:
    left, top, width, height = rect
    bbox = draw.textbbox((0, 0), text, font=font)
    text_width = bbox[2] - bbox[0]
    text_height = bbox[3] - bbox[1]
    draw.text(
        (
            left + (width - text_width) / 2 - bbox[0],
            top + (height - text_height) / 2 - bbox[1],
        ),
        text,
        font=font,
        fill=fill,
    )


def _review_background(accent: tuple[int, int, int]) -> Image.Image:
    canvas = Image.new("RGBA", VIEW_SIZE, (3, 8, 14, 255))
    pixels = canvas.load()
    for y in range(VIEW_SIZE[1]):
        blend = y / max(1, VIEW_SIZE[1] - 1)
        for x in range(VIEW_SIZE[0]):
            radial = max(0.0, 1.0 - (((x - 380) / 470) ** 2 + ((y - 300) / 440) ** 2))
            pixels[x, y] = (
                round(3 + accent[0] * radial * 0.12 + 3 * blend),
                round(8 + accent[1] * radial * 0.12 + 4 * blend),
                round(14 + accent[2] * radial * 0.12 + 5 * blend),
                255,
            )
    return canvas


def _build_preview(
    output_name: str,
    speaker_name: str,
    body_text: str,
    show_nameplate: bool,
    show_marker: bool,
    accent: tuple[int, int, int],
) -> None:
    canvas = _review_background(accent)
    panel = _premultiplied_resize(
        Image.open(PANEL_CANDIDATE).convert("RGBA"),
        (PANEL_TARGET_RECT[2], PANEL_TARGET_RECT[3]),
    )
    canvas.alpha_composite(panel, (PANEL_TARGET_RECT[0], PANEL_TARGET_RECT[1]))

    if show_nameplate:
        nameplate = _premultiplied_resize(
            Image.open(NAMEPLATE_CANDIDATE).convert("RGBA"),
            (NAMEPLATE_TARGET_RECT[2], NAMEPLATE_TARGET_RECT[3]),
        )
        canvas.alpha_composite(
            nameplate,
            (NAMEPLATE_TARGET_RECT[0], NAMEPLATE_TARGET_RECT[1]),
        )

    if show_marker:
        marker = _premultiplied_resize(
            Image.open(MARKER_CANDIDATE).convert("RGBA"),
            (MARKER_TARGET_RECT[2], MARKER_TARGET_RECT[3]),
        )
        canvas.alpha_composite(marker, (MARKER_TARGET_RECT[0], MARKER_TARGET_RECT[1]))

    draw = ImageDraw.Draw(canvas)
    draw.text(
        (18, 16),
        "아트 후보 미리보기 · 런타임 캡처 아님",
        font=_font(17),
        fill=(210, 196, 150, 230),
    )
    if show_nameplate:
        _centered_text(
            draw,
            LIVE_NAME_RECT,
            speaker_name,
            _font(22),
            (245, 233, 190, 255),
        )
    draw.text(
        (LIVE_BODY_RECT[0], LIVE_BODY_RECT[1]),
        body_text,
        font=_font(20),
        fill=(255, 248, 226, 255),
    )
    canvas.convert("RGB").save(QA_DIR / output_name, optimize=True)


def main() -> None:
    CANDIDATE_DIR.mkdir(parents=True, exist_ok=True)
    QA_DIR.mkdir(parents=True, exist_ok=True)

    shutil.copyfile(PANEL_ALPHA, PANEL_CANDIDATE)

    nameplate = _expanded_crop(Image.open(NAMEPLATE_SOURCE).convert("RGBA"), 16)
    _fit_centered_canvas(nameplate, (768, 304), 16).save(
        NAMEPLATE_CANDIDATE,
        optimize=True,
    )

    marker = _expanded_crop(Image.open(MARKER_SOURCE).convert("RGBA"), 24)
    square_size = max(marker.width, marker.height)
    square = Image.new("RGBA", (square_size, square_size), (0, 0, 0, 0))
    square.alpha_composite(
        marker,
        ((square_size - marker.width) // 2, (square_size - marker.height) // 2),
    )
    _premultiplied_resize(square, (256, 256)).save(MARKER_CANDIDATE, optimize=True)

    _build_preview(
        "taiji_typing_candidate_preview_760x750.png",
        "태극노인",
        "집안 대대로 내려오는 무공을",
        True,
        False,
        (34, 43, 58),
    )
    _build_preview(
        "taiji_revealed_candidate_preview_760x750.png",
        "태극노인",
        "집안 대대로 내려오는 무공을 전수할 제자도 자식도 없으니..",
        True,
        True,
        (34, 43, 58),
    )
    _build_preview(
        "campfire_revealed_candidate_preview_760x750.png",
        "",
        "평범한 모닥불은 아닌 듯 하다",
        False,
        True,
        (45, 25, 14),
    )

    report = {
        "schema_version": 1,
        "candidate_id": "feedback16_npc_dialogue_chrome_c01",
        "status": "NOT_PROMOTED_APPROVAL_REQUIRED",
        "candidate_components": {
            "panel": _image_report(PANEL_CANDIDATE),
            "nameplate": _image_report(NAMEPLATE_CANDIDATE),
            "advance_marker": _image_report(MARKER_CANDIDATE),
        },
        "layout_handoff_760x750": {
            "panel_target_rect": list(PANEL_TARGET_RECT),
            "nameplate_target_rect": list(NAMEPLATE_TARGET_RECT),
            "advance_marker_target_rect": list(MARKER_TARGET_RECT),
            "current_live_name_rect": list(LIVE_NAME_RECT),
            "current_live_body_rect": list(LIVE_BODY_RECT),
            "current_live_prompt_rect": list(LIVE_PROMPT_RECT),
            "panel_source_slice_margin_proposal": [160, 80, 160, 80],
            "panel_placement": "nine_patch_or_independent_xy_fit",
        },
        "conditional_contract": {
            "taiji_typing": ["panel", "nameplate"],
            "taiji_revealed": ["panel", "nameplate", "advance_marker"],
            "campfire_typing": ["panel"],
            "campfire_revealed": ["panel", "advance_marker"],
        },
        "qa_previews": [
            "qa/taiji_typing_candidate_preview_760x750.png",
            "qa/taiji_revealed_candidate_preview_760x750.png",
            "qa/campfire_revealed_candidate_preview_760x750.png",
        ],
        "preview_scope": "art review composites only; not Godot runtime captures",
    }
    (QA_DIR / "qa_report.json").write_text(
        json.dumps(report, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )

    failures: list[str] = []
    for component_name, component in report["candidate_components"].items():
        if component["corner_alpha"] != [0, 0, 0, 0]:
            failures.append(f"{component_name}: nontransparent corner")
        if component["edge_alpha_pixels"] != 0:
            failures.append(f"{component_name}: alpha touches image edge")
        if component["green_spill_alpha_gt_32_pixels"] != 0:
            failures.append(f"{component_name}: chroma spill remains")
    if failures:
        raise RuntimeError("; ".join(failures))

    print("feedback16_npc_dialogue_chrome_candidate_qa: components=3 previews=3")
    print("feedback16_npc_dialogue_chrome_candidate_qa: alpha_edges=clean chroma_spill=0")
    print("feedback16_npc_dialogue_chrome_candidate_qa: approval_required=1 runtime_wiring=0")
    print("feedback16_npc_dialogue_chrome_candidate_qa: ok")


if __name__ == "__main__":
    main()
