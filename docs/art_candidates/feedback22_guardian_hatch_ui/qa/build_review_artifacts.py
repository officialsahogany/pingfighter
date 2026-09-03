from __future__ import annotations

import hashlib
import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageEnhance, ImageFilter, ImageFont


ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "source" / "guardian_hatch_modal_chrome_imagegen_c01_source.png"
CANDIDATE = ROOT / "candidate" / "guardian_hatch_modal_chrome_imagegen_c01.png"
REFERENCE = ROOT / "references" / "guardian_replace_absorb_choice_before.png"
PRIMARY = ROOT / "references" / "hwangyeok_unified_button_primary_idle_v1.png"
SECONDARY = ROOT / "references" / "hwangyeok_unified_button_secondary_idle_v1.png"
PREVIEW = ROOT / "qa" / "guardian_hatch_modal_candidate_preview_760x750.png"
COMPARISON = ROOT / "qa" / "guardian_hatch_modal_before_vs_candidate_1520x750.png"
REPORT = ROOT / "qa" / "qa_report.json"
FONT_PATH = ROOT.parents[2] / "godot" / "assets" / "fonts" / "NanumSquareB.ttf"
BUTTON_SIZE = (232, 63)


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def font(size: int) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(str(FONT_PATH), size)


def centered_text(
    draw: ImageDraw.ImageDraw,
    center_x: int,
    y: int,
    text: str,
    text_font: ImageFont.FreeTypeFont,
    fill: tuple[int, int, int, int],
    stroke_width: int = 1,
) -> None:
    bbox = draw.textbbox((0, 0), text, font=text_font, stroke_width=stroke_width)
    width = bbox[2] - bbox[0]
    draw.text(
        (center_x - width // 2, y),
        text,
        font=text_font,
        fill=fill,
        stroke_width=stroke_width,
        stroke_fill=(12, 8, 5, 230),
    )


def build_preview() -> Image.Image:
    before = Image.open(REFERENCE).convert("RGBA")
    backdrop = before.filter(ImageFilter.GaussianBlur(9))
    backdrop = ImageEnhance.Brightness(backdrop).enhance(0.28)

    chrome = Image.open(CANDIDATE).convert("RGBA")
    chrome.thumbnail((650, 410), Image.Resampling.LANCZOS)
    chrome_pos = ((760 - chrome.width) // 2, 170)
    backdrop.alpha_composite(chrome, chrome_pos)

    draw = ImageDraw.Draw(backdrop, "RGBA")
    centered_text(draw, 380, 256, "새 수호령 부화", font(24), (255, 229, 160, 255), 2)
    centered_text(draw, 380, 289, "동행 방식을 선택하세요.", font(15), (190, 224, 220, 255), 1)

    # Reuse the live guardian portrait from the production-path reference capture.
    portrait = before.crop((120, 268, 226, 359)).resize((78, 68), Image.Resampling.LANCZOS)
    draw.rounded_rectangle((164, 314, 596, 397), radius=6, fill=(4, 18, 19, 210), outline=(202, 160, 71, 235), width=2)
    backdrop.alpha_composite(portrait, (176, 322))
    draw.text((270, 324), "라호세트", font=font(20), fill=(255, 221, 148, 255), stroke_width=1, stroke_fill=(8, 8, 5, 230))
    draw.text((270, 354), "모래감옥", font=font(14), fill=(185, 221, 218, 255), stroke_width=1, stroke_fill=(8, 8, 5, 230))

    secondary = Image.open(SECONDARY).convert("RGBA").resize(BUTTON_SIZE, Image.Resampling.LANCZOS)
    primary = Image.open(PRIMARY).convert("RGBA").resize(BUTTON_SIZE, Image.Resampling.LANCZOS)
    backdrop.alpha_composite(secondary, (132, 437))
    backdrop.alpha_composite(primary, (396, 437))
    centered_text(draw, 248, 449, "교체", font(20), (248, 237, 209, 255), 1)
    centered_text(draw, 512, 449, "흡수", font(20), (248, 237, 209, 255), 1)
    centered_text(draw, 248, 479, "현재 수호령과 교체", font(11), (213, 218, 207, 255), 1)
    centered_text(draw, 512, 479, "수호령강화 최대 5회", font(11), (213, 232, 218, 255), 1)

    draw.rounded_rectangle((245, 610, 515, 642), radius=6, fill=(4, 8, 10, 205), outline=(90, 122, 118, 180), width=1)
    centered_text(draw, 380, 617, "승인 후보 · 런타임 미연결", font(12), (179, 210, 205, 255), 1)
    return backdrop


def main() -> None:
    image = Image.open(CANDIDATE).convert("RGBA")
    alpha = image.getchannel("A")
    corners = [
        image.getpixel((0, 0))[3],
        image.getpixel((image.width - 1, 0))[3],
        image.getpixel((0, image.height - 1))[3],
        image.getpixel((image.width - 1, image.height - 1))[3],
    ]
    if any(value != 0 for value in corners):
        raise RuntimeError(f"candidate corners must be transparent: {corners}")

    preview = build_preview()
    preview.save(PREVIEW)

    before = Image.open(REFERENCE).convert("RGBA")
    comparison = Image.new("RGBA", (1520, 750), (6, 8, 10, 255))
    comparison.alpha_composite(before, (0, 0))
    comparison.alpha_composite(preview, (760, 0))
    label_draw = ImageDraw.Draw(comparison, "RGBA")
    label_draw.rectangle((0, 0, 760, 34), fill=(0, 0, 0, 205))
    label_draw.rectangle((760, 0, 1520, 34), fill=(0, 0, 0, 205))
    centered_text(label_draw, 380, 7, "BEFORE · production Vulkan", font(14), (230, 230, 230, 255), 1)
    centered_text(label_draw, 1140, 7, "CANDIDATE · approval preview", font(14), (230, 230, 230, 255), 1)
    comparison.save(COMPARISON)

    REPORT.write_text(
        json.dumps(
            {
                "approval_state": "pending",
                "runtime_wiring": False,
                "source_sha256": sha256(SOURCE),
                "candidate_sha256": sha256(CANDIDATE),
                "candidate_size": list(image.size),
                "alpha_bbox": list(alpha.getbbox() or ()),
                "corner_alpha": corners,
                "preview_size": list(preview.size),
                "ui007": {
                    "primary_sha256": sha256(PRIMARY),
                    "secondary_sha256": sha256(SECONDARY),
                    "preview_button_size": list(BUTTON_SIZE),
                },
            },
            ensure_ascii=False,
            indent=2,
        )
        + "\n",
        encoding="utf-8",
    )
    print(f"ok candidate={image.size} alpha_bbox={alpha.getbbox()} corners={corners}")


if __name__ == "__main__":
    main()
