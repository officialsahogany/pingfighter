from __future__ import annotations

import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageEnhance, ImageFilter

import build_rev1_review_artifacts as shared


ROOT = Path(__file__).resolve().parents[1]
REPO_ROOT = ROOT.parents[2]
SOURCE = ROOT / "source" / "guardian_hatch_modal_chrome_imagegen_c03_rev2_source.png"
CANDIDATE = ROOT / "candidate" / "guardian_hatch_modal_chrome_imagegen_c03_rev2.png"
REFERENCE = ROOT / "references" / "guardian_replace_absorb_choice_before.png"
PRIMARY = ROOT / "references" / "hwangyeok_unified_button_primary_idle_v1.png"
SECONDARY = ROOT / "references" / "hwangyeok_unified_button_secondary_idle_v1.png"
NEKURING_ART = REPO_ROOT / "godot" / "assets" / "sprites" / "lingpet" / "nekuring_cutin_art.png"

NORMAL_PREVIEW = ROOT / "qa" / "guardian_hatch_modal_candidate_rev2_760x750.png"
LONG_PREVIEW = ROOT / "qa" / "guardian_hatch_modal_candidate_rev2_long_strings_760x750.png"
COMPARISON = ROOT / "qa" / "guardian_hatch_modal_before_vs_candidate_rev2_1520x750.png"
LONG_COMPARISON = ROOT / "qa" / "guardian_hatch_modal_before_vs_candidate_rev2_long_strings_1520x750.png"
STRING_COMPARISON = ROOT / "qa" / "guardian_hatch_modal_rev2_normal_vs_long_1520x750.png"
REPORT = ROOT / "qa" / "qa_report_rev2.json"

PANEL_MAX_SIZE = (670, 330)
PANEL_EXPECTED_SIZE = (670, 327)
PANEL_POS = (45, 190)
BUTTON_SIZE = (232, 63)
LEFT_BUTTON_POS = (103, 438)
RIGHT_BUTTON_POS = (425, 438)

# UI-009 source-space title window. It excludes the gold inner border and every
# egg, vine, pillar, jewel, and tassel pixel. The preview rect is its measured
# 670 px-wide placement transform, rounded inward to retain a safety margin.
TITLE_BAND_SOURCE_RECT = (165, 220, 1507, 390)
TITLE_BAND_PREVIEW_RECT = (112, 279, 648, 345)
HEADER_TITLE_RECT = (118, 280, 356, 312)
HEADER_SUBTITLE_RECT = (118, 313, 356, 340)
CARD_RECT = (118, 359, 642, 433)
CARD_NAME_RECT = (225, 361, 620, 391)
CARD_SKILL_RECT = (225, 391, 620, 422)
LEFT_TITLE_RECT = (112, 441, 326, 470)
LEFT_DESC_RECT = (112, 468, 326, 490)
LEFT_VALUE_RECT = (112, 487, 326, 506)
RIGHT_TITLE_RECT = (434, 441, 648, 470)
RIGHT_DESC_RECT = (434, 474, 648, 499)
ESC_HINT_RECT = (558, 502, 650, 516)
EGG_DECORATION_RECT = (328, 190, 432, 278)
CENTER_TASSEL_RECT = (336, 447, 424, 517)
LEFT_ORNAMENT_RECT = (45, 245, 103, 517)
RIGHT_ORNAMENT_RECT = (657, 245, 715, 517)
LEFT_BUTTON_RECT = (*LEFT_BUTTON_POS, LEFT_BUTTON_POS[0] + BUTTON_SIZE[0], LEFT_BUTTON_POS[1] + BUTTON_SIZE[1])
RIGHT_BUTTON_RECT = (*RIGHT_BUTTON_POS, RIGHT_BUTTON_POS[0] + BUTTON_SIZE[0], RIGHT_BUTTON_POS[1] + BUTTON_SIZE[1])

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

# Tight crops around production-Vulkan text. A luminance >150 mask captures
# the antialiased visible glyphs while excluding each dark panel background.
BEFORE_TEXT_REGIONS = {
    "guardian_name": (240, 272, 335, 305),
    "replace_label": (145, 410, 205, 451),
    "absorb_label": (410, 410, 468, 451),
    "replace_desc": (145, 455, 280, 482),
    "absorb_desc": (408, 455, 530, 482),
    "skill_row": (145, 482, 215, 508),
}


def measure_before_text(image: Image.Image) -> dict[str, dict[str, object]]:
    measurements: dict[str, dict[str, object]] = {}
    for name, region in BEFORE_TEXT_REGIONS.items():
        crop = image.crop(region).convert("L")
        mask = crop.point(lambda value: 255 if value > 150 else 0)
        relative_bbox = mask.getbbox()
        if relative_bbox is None:
            raise RuntimeError(f"no BEFORE text pixels found for {name}")
        bbox = (
            region[0] + relative_bbox[0],
            region[1] + relative_bbox[1],
            region[0] + relative_bbox[2],
            region[1] + relative_bbox[3],
        )
        measurements[name] = {
            "crop_rect": list(region),
            "luminance_threshold": 150,
            "bbox": list(bbox),
            "pixel_height": bbox[3] - bbox[1],
        }
    return measurements


def build_preview(case: dict[str, str]) -> tuple[Image.Image, dict[str, object]]:
    before = Image.open(REFERENCE).convert("RGBA")
    backdrop = ImageEnhance.Brightness(before.filter(ImageFilter.GaussianBlur(9))).enhance(0.25)

    chrome = Image.open(CANDIDATE).convert("RGBA")
    chrome.thumbnail(PANEL_MAX_SIZE, Image.Resampling.LANCZOS)
    if chrome.size != PANEL_EXPECTED_SIZE:
        raise RuntimeError(f"unexpected rev2 panel fit: {chrome.size}")
    backdrop.alpha_composite(chrome, PANEL_POS)

    draw = ImageDraw.Draw(backdrop, "RGBA")
    receipts: dict[str, dict[str, object]] = {}
    receipts["title"] = shared.draw_text_fit(
        draw, HEADER_TITLE_RECT, "새 수호령 부화", 25, 22, (255, 229, 160, 255)
    )
    receipts["subtitle"] = shared.draw_text_fit(
        draw, HEADER_SUBTITLE_RECT, "동행 방식을 선택하세요", 15, 13, (190, 224, 220, 255)
    )

    draw.rounded_rectangle(CARD_RECT, radius=6, fill=(4, 18, 19, 218), outline=(202, 160, 71, 238), width=2)
    draw.line((218, 363, 218, 428), fill=(83, 184, 166, 220), width=1)
    if case["portrait"] == "production_reference":
        portrait = before.crop((120, 268, 226, 359)).resize((66, 66), Image.Resampling.LANCZOS)
    else:
        portrait = shared.prepare_catalog_portrait(NEKURING_ART, (66, 66))
    backdrop.alpha_composite(portrait, (143, 363))
    receipts["incoming_guardian"] = shared.draw_text_fit(
        draw, CARD_NAME_RECT, case["incoming_guardian"], 24, 24, (255, 221, 148, 255)
    )
    receipts["incoming_skill"] = shared.draw_text_fit(
        draw, CARD_SKILL_RECT, case["incoming_skill"], 17, 17, (185, 221, 218, 255)
    )

    secondary = Image.open(SECONDARY).convert("RGBA").resize(BUTTON_SIZE, Image.Resampling.LANCZOS)
    primary = Image.open(PRIMARY).convert("RGBA").resize(BUTTON_SIZE, Image.Resampling.LANCZOS)
    backdrop.alpha_composite(secondary, LEFT_BUTTON_POS)
    backdrop.alpha_composite(primary, RIGHT_BUTTON_POS)
    receipts["replace_title"] = shared.centered_label(
        draw, 219, LEFT_TITLE_RECT, "교체", 24, 24, (248, 237, 209, 255)
    )
    receipts["replace_desc"] = shared.centered_label(
        draw, 219, LEFT_DESC_RECT, "현재 수호령과 교체", 15, 15, (213, 218, 207, 255)
    )
    receipts["replace_value"] = shared.centered_label(
        draw, 219, LEFT_VALUE_RECT, case["current_guardian"], 14, 14, (255, 218, 154, 255)
    )
    receipts["absorb_title"] = shared.centered_label(
        draw, 541, RIGHT_TITLE_RECT, "흡수", 24, 24, (248, 237, 209, 255)
    )
    receipts["absorb_desc"] = shared.centered_label(
        draw, 541, RIGHT_DESC_RECT, "수호령강화 최대 5회", 15, 15, (213, 232, 218, 255)
    )
    receipts["esc_hint"] = shared.draw_text_fit(
        draw, ESC_HINT_RECT, "ESC: 흡수", 9, 8, (176, 207, 213, 255), "right"
    )

    for name, receipt in receipts.items():
        if not bool(receipt["fits"]):
            raise RuntimeError(f"{name} text escaped its measured window: {receipt}")
    if not shared.contains(TITLE_BAND_PREVIEW_RECT, tuple(receipts["title"]["bbox"])):
        raise RuntimeError("title escaped the dedicated title band")
    if not shared.contains(TITLE_BAND_PREVIEW_RECT, tuple(receipts["subtitle"]["bbox"])):
        raise RuntimeError("subtitle escaped the dedicated title band")
    if shared.intersects(tuple(receipts["title"]["bbox"]), EGG_DECORATION_RECT):
        raise RuntimeError("title overlaps the raised egg decoration")
    if shared.intersects(tuple(receipts["subtitle"]["bbox"]), EGG_DECORATION_RECT):
        raise RuntimeError("subtitle overlaps the raised egg decoration")
    if shared.intersects(LEFT_BUTTON_RECT, CENTER_TASSEL_RECT) or shared.intersects(RIGHT_BUTTON_RECT, CENTER_TASSEL_RECT):
        raise RuntimeError("UI-007 button overlaps the center tassel exclusion")
    for content_rect in (TITLE_BAND_PREVIEW_RECT, CARD_RECT, LEFT_BUTTON_RECT, RIGHT_BUTTON_RECT):
        if shared.intersects(content_rect, LEFT_ORNAMENT_RECT) or shared.intersects(content_rect, RIGHT_ORNAMENT_RECT):
            raise RuntimeError(f"side ornament consumes content width: {content_rect}")
    panel_rect = (PANEL_POS[0], PANEL_POS[1], PANEL_POS[0] + chrome.width, PANEL_POS[1] + chrome.height)
    if not shared.contains(panel_rect, ESC_HINT_RECT):
        raise RuntimeError("ESC hint is outside the frame")

    layout = {
        "strings": {key: case[key] for key in ("incoming_guardian", "incoming_skill", "current_guardian")},
        "text_receipts": receipts,
        "panel_rect": list(panel_rect),
        "title_band_source_rect": list(TITLE_BAND_SOURCE_RECT),
        "title_band_preview_rect": list(TITLE_BAND_PREVIEW_RECT),
        "egg_decoration_exclusion": list(EGG_DECORATION_RECT),
        "center_tassel_exclusion": list(CENTER_TASSEL_RECT),
        "left_ornament_exclusion": list(LEFT_ORNAMENT_RECT),
        "right_ornament_exclusion": list(RIGHT_ORNAMENT_RECT),
        "left_button_rect": list(LEFT_BUTTON_RECT),
        "right_button_rect": list(RIGHT_BUTTON_RECT),
        "button_baseline_equal": LEFT_BUTTON_POS[1] == RIGHT_BUTTON_POS[1],
        "title_inside_dedicated_band": shared.contains(TITLE_BAND_PREVIEW_RECT, tuple(receipts["title"]["bbox"])),
        "subtitle_inside_dedicated_band": shared.contains(TITLE_BAND_PREVIEW_RECT, tuple(receipts["subtitle"]["bbox"])),
        "title_overlaps_egg": shared.intersects(tuple(receipts["title"]["bbox"]), EGG_DECORATION_RECT),
        "subtitle_overlaps_egg": shared.intersects(tuple(receipts["subtitle"]["bbox"]), EGG_DECORATION_RECT),
        "left_button_overlaps_tassel": shared.intersects(LEFT_BUTTON_RECT, CENTER_TASSEL_RECT),
        "right_button_overlaps_tassel": shared.intersects(RIGHT_BUTTON_RECT, CENTER_TASSEL_RECT),
        "esc_hint_inside_frame": shared.contains(panel_rect, ESC_HINT_RECT),
    }
    return backdrop, layout


def build_height_table(
    before: dict[str, dict[str, object]],
    rev2_receipts: dict[str, dict[str, object]],
) -> list[dict[str, object]]:
    rows = [
        ("guardian_name", "수호령 이름", "incoming_guardian", (255, 221, 148)),
        ("replace_label", "교체 라벨", "replace_title", (248, 237, 209)),
        ("absorb_label", "흡수 라벨", "absorb_title", (248, 237, 209)),
        ("replace_desc", "교체 설명", "replace_desc", (213, 218, 207)),
        ("absorb_desc", "흡수 설명", "absorb_desc", (213, 232, 218)),
        ("skill_row", "마리보 행", "replace_value", (255, 218, 154)),
    ]
    result: list[dict[str, object]] = []
    for before_key, label, receipt_key, fill in rows:
        before_height = int(before[before_key]["pixel_height"])
        receipt = rev2_receipts[receipt_key]
        probe = Image.new("RGB", (800, 100), (0, 0, 0))
        probe_draw = ImageDraw.Draw(probe)
        probe_draw.text(
            (10, 10),
            str(receipt["text"]),
            font=shared.font(int(receipt["font_size"])),
            fill=fill,
            stroke_width=1,
            stroke_fill=(10, 7, 4),
        )
        rev2_bbox = probe.convert("L").point(lambda value: 255 if value > 150 else 0).getbbox()
        if rev2_bbox is None:
            raise RuntimeError(f"no rev2 text pixels found for {receipt_key}")
        rev2_height = rev2_bbox[3] - rev2_bbox[1]
        result.append(
            {
                "id": before_key,
                "label": label,
                "before_pixel_height": before_height,
                "rev2_pixel_height": rev2_height,
                "rev2_font_size": int(receipt["font_size"]),
                "rev2_probe_bbox": list(rev2_bbox),
                "change_percent": round(100.0 * (rev2_height - before_height) / before_height, 2),
                "passes_before_floor": rev2_height >= before_height,
            }
        )
    return result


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
    visible_magenta = shared.count_visible_magenta(candidate)
    if visible_magenta != 0:
        raise RuntimeError(f"candidate retains {visible_magenta} visible magenta pixels")

    normal, normal_layout = build_preview(NORMAL_CASE)
    long_case, long_layout = build_preview(LONG_CASE)
    normal.save(NORMAL_PREVIEW)
    long_case.save(LONG_PREVIEW)

    before_image = Image.open(REFERENCE).convert("RGBA")
    comparison = Image.new("RGBA", (1520, 750), (6, 8, 10, 255))
    comparison.alpha_composite(before_image, (0, 0))
    comparison.alpha_composite(normal, (760, 0))
    shared.add_comparison_labels(comparison, "BEFORE · production Vulkan", "CANDIDATE rev2 · approval preview")
    comparison.save(COMPARISON)

    long_comparison = Image.new("RGBA", (1520, 750), (6, 8, 10, 255))
    long_comparison.alpha_composite(before_image, (0, 0))
    long_comparison.alpha_composite(long_case, (760, 0))
    shared.add_comparison_labels(long_comparison, "BEFORE · production Vulkan", "CANDIDATE rev2 · long catalog strings")
    long_comparison.save(LONG_COMPARISON)

    string_comparison = Image.new("RGBA", (1520, 750), (6, 8, 10, 255))
    string_comparison.alpha_composite(normal, (0, 0))
    string_comparison.alpha_composite(long_case, (760, 0))
    shared.add_comparison_labels(string_comparison, "rev2 · normal production strings", "rev2 · long catalog strings")
    string_comparison.save(STRING_COMPARISON)

    before_text = measure_before_text(before_image)
    height_table = build_height_table(before_text, normal_layout["text_receipts"])
    failures = [row for row in height_table if not bool(row["passes_before_floor"])]
    if failures:
        raise RuntimeError(f"rev2 text height fell below BEFORE: {failures}")

    REPORT.write_text(
        json.dumps(
            {
                "revision": "rev2",
                "approval_state": "pending",
                "runtime_wiring": False,
                "source_sha256": shared.sha256(SOURCE),
                "candidate_sha256": shared.sha256(CANDIDATE),
                "candidate_size": list(candidate.size),
                "candidate_aspect": round(candidate.width / candidate.height, 4),
                "preview_panel_size": list(PANEL_EXPECTED_SIZE),
                "rev1_preview_panel_height": 305,
                "rev2_preview_panel_height": PANEL_EXPECTED_SIZE[1],
                "preview_height_change_from_rev1_percent": round(100.0 * (PANEL_EXPECTED_SIZE[1] - 305) / 305.0, 2),
                "alpha_bbox": list(alpha.getbbox() or ()),
                "corner_alpha": corners,
                "visible_magenta_pixels": visible_magenta,
                "title_band_source_rect": list(TITLE_BAND_SOURCE_RECT),
                "title_band_preview_rect": list(TITLE_BAND_PREVIEW_RECT),
                "text_height_measurement_method": "tight BEFORE crop and isolated rev2 glyph probe; both use grayscale luminance > 150 visible-pixel bbox",
                "before_text_measurements": before_text,
                "text_height_comparison": height_table,
                "all_text_heights_at_or_above_before": not failures,
                "ui007": {
                    "primary_sha256": shared.sha256(PRIMARY),
                    "secondary_sha256": shared.sha256(SECONDARY),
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
    metric_summary = ", ".join(
        f"{row['id']}={row['before_pixel_height']}->{row['rev2_pixel_height']}px" for row in height_table
    )
    print(
        "ok",
        f"candidate={candidate.size}",
        f"aspect={candidate.width / candidate.height:.4f}",
        f"alpha_bbox={alpha.getbbox()}",
        f"corners={corners}",
        f"visible_magenta={visible_magenta}",
        f"title_band={TITLE_BAND_PREVIEW_RECT}",
        metric_summary,
    )


if __name__ == "__main__":
    main()
