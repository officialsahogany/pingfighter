from __future__ import annotations

import hashlib
import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageEnhance, ImageFilter, ImageFont


ROOT = Path(__file__).resolve().parents[1]
REPO_ROOT = ROOT.parents[2]
SOURCE = ROOT / "source" / "guardian_hatch_modal_chrome_imagegen_c02_rev1_source.png"
CANDIDATE = ROOT / "candidate" / "guardian_hatch_modal_chrome_imagegen_c02_rev1.png"
PREVIOUS_CANDIDATE = ROOT / "candidate" / "guardian_hatch_modal_chrome_imagegen_c01.png"
REFERENCE = ROOT / "references" / "guardian_replace_absorb_choice_before.png"
PRIMARY = ROOT / "references" / "hwangyeok_unified_button_primary_idle_v1.png"
SECONDARY = ROOT / "references" / "hwangyeok_unified_button_secondary_idle_v1.png"
NEKURING_ART = REPO_ROOT / "godot" / "assets" / "sprites" / "lingpet" / "nekuring_cutin_art.png"
FONT_PATH = REPO_ROOT / "godot" / "assets" / "fonts" / "NanumSquareB.ttf"

NORMAL_PREVIEW = ROOT / "qa" / "guardian_hatch_modal_candidate_rev1_760x750.png"
LONG_PREVIEW = ROOT / "qa" / "guardian_hatch_modal_candidate_rev1_long_strings_760x750.png"
COMPARISON = ROOT / "qa" / "guardian_hatch_modal_before_vs_candidate_rev1_1520x750.png"
STRING_COMPARISON = ROOT / "qa" / "guardian_hatch_modal_rev1_normal_vs_long_1520x750.png"
REPORT = ROOT / "qa" / "qa_report_rev1.json"

PANEL_MAX_SIZE = (670, 305)
PANEL_POS = (45, 205)
BUTTON_SIZE = (232, 63)
LEFT_BUTTON_POS = (102, 436)
RIGHT_BUTTON_POS = (426, 436)

# UI-009 measured safe windows on the 760x750 approval preview.
HEADER_TITLE_RECT = (112, 272, 334, 300)
HEADER_SUBTITLE_RECT = (112, 299, 334, 324)
CARD_RECT = (126, 330, 634, 422)
CARD_NAME_RECT = (225, 338, 615, 367)
CARD_SKILL_RECT = (225, 367, 615, 397)
LEFT_TITLE_RECT = (112, 440, 324, 463)
LEFT_DESC_RECT = (112, 462, 324, 481)
LEFT_VALUE_RECT = (112, 480, 324, 498)
RIGHT_TITLE_RECT = (436, 440, 648, 463)
RIGHT_DESC_RECT = (436, 470, 648, 492)
ESC_HINT_RECT = (565, 497, 665, 511)
EGG_DECORATION_RECT = (340, 205, 421, 299)
CENTER_TASSEL_RECT = (335, 433, 425, 510)
LEFT_BUTTON_RECT = (*LEFT_BUTTON_POS, LEFT_BUTTON_POS[0] + BUTTON_SIZE[0], LEFT_BUTTON_POS[1] + BUTTON_SIZE[1])
RIGHT_BUTTON_RECT = (*RIGHT_BUTTON_POS, RIGHT_BUTTON_POS[0] + BUTTON_SIZE[0], RIGHT_BUTTON_POS[1] + BUTTON_SIZE[1])

SOURCE_WINDOWS = {
    "header_left_safe": [150, 175, 690, 292],
    "main_content": [115, 308, 1560, 590],
    "left_button_mount": [130, 600, 730, 703],
    "right_button_mount": [950, 600, 1540, 703],
    "center_tassel_exclusion": [730, 575, 950, 752],
}

NORMAL_CASE = {
    "incoming_guardian": "라호세트",
    "incoming_skill": "황사진옥",
    "current_guardian": "마리보",
    "portrait": "production_reference",
}
LONG_CASE = {
    "incoming_guardian": "네쿠링",
    "incoming_skill": "백골궁수진",
    "current_guardian": "파루키라스",
    "portrait": "nekuring_catalog_art",
}


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def font(size: int) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(str(FONT_PATH), size)


def intersects(a: tuple[int, int, int, int], b: tuple[int, int, int, int]) -> bool:
    return a[0] < b[2] and a[2] > b[0] and a[1] < b[3] and a[3] > b[1]


def contains(outer: tuple[int, int, int, int], inner: tuple[int, int, int, int]) -> bool:
    return (
        inner[0] >= outer[0]
        and inner[1] >= outer[1]
        and inner[2] <= outer[2]
        and inner[3] <= outer[3]
    )


def draw_text_fit(
    draw: ImageDraw.ImageDraw,
    rect: tuple[int, int, int, int],
    text: str,
    max_size: int,
    min_size: int,
    fill: tuple[int, int, int, int],
    align: str = "left",
    stroke_width: int = 1,
) -> dict[str, object]:
    chosen = font(min_size)
    measured = draw.textbbox((0, 0), text, font=chosen, stroke_width=stroke_width)
    for size in range(max_size, min_size - 1, -1):
        candidate_font = font(size)
        candidate_bbox = draw.textbbox((0, 0), text, font=candidate_font, stroke_width=stroke_width)
        width = candidate_bbox[2] - candidate_bbox[0]
        height = candidate_bbox[3] - candidate_bbox[1]
        if width <= rect[2] - rect[0] and height <= rect[3] - rect[1]:
            chosen = candidate_font
            measured = candidate_bbox
            break
    width = measured[2] - measured[0]
    height = measured[3] - measured[1]
    if align == "center":
        x = rect[0] + ((rect[2] - rect[0]) - width) // 2 - measured[0]
    elif align == "right":
        x = rect[2] - width - measured[0]
    else:
        x = rect[0] - measured[0]
    y = rect[1] + ((rect[3] - rect[1]) - height) // 2 - measured[1]
    draw.text(
        (x, y),
        text,
        font=chosen,
        fill=fill,
        stroke_width=stroke_width,
        stroke_fill=(10, 7, 4, 235),
    )
    actual_bbox = draw.textbbox((x, y), text, font=chosen, stroke_width=stroke_width)
    return {
        "text": text,
        "font_size": chosen.size,
        "target_rect": list(rect),
        "bbox": list(actual_bbox),
        "fits": contains(rect, actual_bbox),
    }


def centered_label(
    draw: ImageDraw.ImageDraw,
    center_x: int,
    rect: tuple[int, int, int, int],
    text: str,
    max_size: int,
    min_size: int,
    fill: tuple[int, int, int, int],
) -> dict[str, object]:
    if rect[0] + rect[2] != center_x * 2:
        raise RuntimeError(f"target rect is not centered at {center_x}: {rect}")
    return draw_text_fit(draw, rect, text, max_size, min_size, fill, "center")


def prepare_catalog_portrait(path: Path, size: tuple[int, int]) -> Image.Image:
    image = Image.open(path).convert("RGBA")
    alpha_bbox = image.getchannel("A").getbbox()
    if alpha_bbox:
        image = image.crop(alpha_bbox)
    image.thumbnail(size, Image.Resampling.LANCZOS)
    canvas = Image.new("RGBA", size, (0, 0, 0, 0))
    canvas.alpha_composite(image, ((size[0] - image.width) // 2, (size[1] - image.height) // 2))
    return canvas


def build_preview(case: dict[str, str]) -> tuple[Image.Image, dict[str, object]]:
    before = Image.open(REFERENCE).convert("RGBA")
    backdrop = ImageEnhance.Brightness(before.filter(ImageFilter.GaussianBlur(9))).enhance(0.25)

    chrome = Image.open(CANDIDATE).convert("RGBA")
    chrome.thumbnail(PANEL_MAX_SIZE, Image.Resampling.LANCZOS)
    if chrome.size != PANEL_MAX_SIZE:
        raise RuntimeError(f"unexpected rev1 panel fit: {chrome.size}")
    backdrop.alpha_composite(chrome, PANEL_POS)

    draw = ImageDraw.Draw(backdrop, "RGBA")
    receipts: dict[str, object] = {}
    receipts["title"] = draw_text_fit(
        draw,
        HEADER_TITLE_RECT,
        "새 수호령 부화",
        22,
        18,
        (255, 229, 160, 255),
    )
    receipts["subtitle"] = draw_text_fit(
        draw,
        HEADER_SUBTITLE_RECT,
        "동행 방식을 선택하세요",
        13,
        11,
        (190, 224, 220, 255),
    )

    draw.rounded_rectangle(CARD_RECT, radius=6, fill=(4, 18, 19, 218), outline=(202, 160, 71, 238), width=2)
    draw.line((218, 338, 218, 414), fill=(83, 184, 166, 220), width=1)
    if case["portrait"] == "production_reference":
        portrait = before.crop((120, 268, 226, 359)).resize((70, 70), Image.Resampling.LANCZOS)
    else:
        portrait = prepare_catalog_portrait(NEKURING_ART, (70, 70))
    backdrop.alpha_composite(portrait, (140, 341))
    receipts["incoming_guardian"] = draw_text_fit(
        draw,
        CARD_NAME_RECT,
        case["incoming_guardian"],
        19,
        15,
        (255, 221, 148, 255),
    )
    receipts["incoming_skill"] = draw_text_fit(
        draw,
        CARD_SKILL_RECT,
        case["incoming_skill"],
        14,
        11,
        (185, 221, 218, 255),
    )

    secondary = Image.open(SECONDARY).convert("RGBA").resize(BUTTON_SIZE, Image.Resampling.LANCZOS)
    primary = Image.open(PRIMARY).convert("RGBA").resize(BUTTON_SIZE, Image.Resampling.LANCZOS)
    backdrop.alpha_composite(secondary, LEFT_BUTTON_POS)
    backdrop.alpha_composite(primary, RIGHT_BUTTON_POS)
    receipts["replace_title"] = centered_label(draw, 218, LEFT_TITLE_RECT, "교체", 18, 15, (248, 237, 209, 255))
    receipts["replace_desc"] = centered_label(draw, 218, LEFT_DESC_RECT, "현재 수호령과 교체", 10, 8, (213, 218, 207, 255))
    receipts["replace_value"] = centered_label(draw, 218, LEFT_VALUE_RECT, case["current_guardian"], 10, 8, (255, 218, 154, 255))
    receipts["absorb_title"] = centered_label(draw, 542, RIGHT_TITLE_RECT, "흡수", 18, 15, (248, 237, 209, 255))
    receipts["absorb_desc"] = centered_label(draw, 542, RIGHT_DESC_RECT, "수호령강화 최대 5회", 11, 8, (213, 232, 218, 255))
    receipts["esc_hint"] = draw_text_fit(draw, ESC_HINT_RECT, "ESC: 흡수", 10, 8, (176, 207, 213, 255), "right")

    for name, receipt in receipts.items():
        if not bool(receipt["fits"]):
            raise RuntimeError(f"{name} text escaped its measured window: {receipt}")
    if intersects(tuple(receipts["title"]["bbox"]), EGG_DECORATION_RECT):
        raise RuntimeError("title overlaps the egg decoration exclusion")
    if intersects(LEFT_BUTTON_RECT, CENTER_TASSEL_RECT) or intersects(RIGHT_BUTTON_RECT, CENTER_TASSEL_RECT):
        raise RuntimeError("UI-007 button overlaps the center tassel exclusion")
    if LEFT_BUTTON_POS[1] != RIGHT_BUTTON_POS[1]:
        raise RuntimeError("UI-007 button baselines differ")

    layout = {
        "strings": {key: case[key] for key in ("incoming_guardian", "incoming_skill", "current_guardian")},
        "text_receipts": receipts,
        "panel_rect": [PANEL_POS[0], PANEL_POS[1], PANEL_POS[0] + chrome.width, PANEL_POS[1] + chrome.height],
        "egg_decoration_exclusion": list(EGG_DECORATION_RECT),
        "center_tassel_exclusion": list(CENTER_TASSEL_RECT),
        "left_button_rect": list(LEFT_BUTTON_RECT),
        "right_button_rect": list(RIGHT_BUTTON_RECT),
        "button_baseline_equal": LEFT_BUTTON_POS[1] == RIGHT_BUTTON_POS[1],
        "title_overlaps_egg": intersects(tuple(receipts["title"]["bbox"]), EGG_DECORATION_RECT),
        "left_button_overlaps_tassel": intersects(LEFT_BUTTON_RECT, CENTER_TASSEL_RECT),
        "right_button_overlaps_tassel": intersects(RIGHT_BUTTON_RECT, CENTER_TASSEL_RECT),
    }
    return backdrop, layout


def add_comparison_labels(image: Image.Image, left: str, right: str) -> None:
    draw = ImageDraw.Draw(image, "RGBA")
    draw.rectangle((0, 0, 760, 34), fill=(0, 0, 0, 210))
    draw.rectangle((760, 0, 1520, 34), fill=(0, 0, 0, 210))
    draw_text_fit(draw, (20, 4, 740, 31), left, 14, 12, (230, 230, 230, 255), "center")
    draw_text_fit(draw, (780, 4, 1500, 31), right, 14, 12, (230, 230, 230, 255), "center")


def count_visible_magenta(image: Image.Image) -> int:
    count = 0
    for r, g, b, a in image.convert("RGBA").getdata():
        if a > 16 and r > 225 and b > 225 and g < 35:
            count += 1
    return count


def main() -> None:
    candidate = Image.open(CANDIDATE).convert("RGBA")
    alpha = candidate.getchannel("A")
    corners = [
        candidate.getpixel((0, 0))[3],
        candidate.getpixel((candidate.width - 1, 0))[3],
        candidate.getpixel((0, candidate.height - 1))[3],
        candidate.getpixel((candidate.width - 1, candidate.height - 1))[3],
    ]
    if any(value != 0 for value in corners):
        raise RuntimeError(f"candidate corners must be transparent: {corners}")
    visible_magenta = count_visible_magenta(candidate)
    if visible_magenta != 0:
        raise RuntimeError(f"candidate retains {visible_magenta} visible magenta pixels")

    normal, normal_layout = build_preview(NORMAL_CASE)
    long_case, long_layout = build_preview(LONG_CASE)
    normal.save(NORMAL_PREVIEW)
    long_case.save(LONG_PREVIEW)

    before = Image.open(REFERENCE).convert("RGBA")
    comparison = Image.new("RGBA", (1520, 750), (6, 8, 10, 255))
    comparison.alpha_composite(before, (0, 0))
    comparison.alpha_composite(normal, (760, 0))
    add_comparison_labels(comparison, "BEFORE · production Vulkan", "CANDIDATE rev1 · approval preview")
    comparison.save(COMPARISON)

    string_comparison = Image.new("RGBA", (1520, 750), (6, 8, 10, 255))
    string_comparison.alpha_composite(normal, (0, 0))
    string_comparison.alpha_composite(long_case, (760, 0))
    add_comparison_labels(string_comparison, "rev1 · normal production strings", "rev1 · long catalog strings")
    string_comparison.save(STRING_COMPARISON)

    previous = Image.open(PREVIOUS_CANDIDATE)
    preview_height_reduction = 100.0 * (410 - PANEL_MAX_SIZE[1]) / 410.0
    REPORT.write_text(
        json.dumps(
            {
                "revision": "rev1",
                "approval_state": "pending",
                "runtime_wiring": False,
                "selected_density_option": "a_shorten_frame",
                "source_sha256": sha256(SOURCE),
                "candidate_sha256": sha256(CANDIDATE),
                "candidate_size": list(candidate.size),
                "candidate_aspect": round(candidate.width / candidate.height, 4),
                "previous_candidate_size": list(previous.size),
                "previous_preview_panel_height": 410,
                "rev1_preview_panel_height": PANEL_MAX_SIZE[1],
                "preview_height_reduction_percent": round(preview_height_reduction, 2),
                "alpha_bbox": list(alpha.getbbox() or ()),
                "corner_alpha": corners,
                "visible_magenta_pixels": visible_magenta,
                "source_windows": SOURCE_WINDOWS,
                "preview_windows": {
                    "header_title": list(HEADER_TITLE_RECT),
                    "header_subtitle": list(HEADER_SUBTITLE_RECT),
                    "card": list(CARD_RECT),
                    "esc_hint": list(ESC_HINT_RECT),
                },
                "ui007": {
                    "primary_sha256": sha256(PRIMARY),
                    "secondary_sha256": sha256(SECONDARY),
                    "button_size": list(BUTTON_SIZE),
                    "same_baseline": True,
                },
                "normal_case": normal_layout,
                "long_string_case": long_layout,
            },
            ensure_ascii=False,
            indent=2,
        )
        + "\n",
        encoding="utf-8",
    )
    print(
        "ok",
        f"candidate={candidate.size}",
        f"aspect={candidate.width / candidate.height:.4f}",
        f"alpha_bbox={alpha.getbbox()}",
        f"corners={corners}",
        f"visible_magenta={visible_magenta}",
        f"preview_height_reduction={preview_height_reduction:.2f}%",
    )


if __name__ == "__main__":
    main()
