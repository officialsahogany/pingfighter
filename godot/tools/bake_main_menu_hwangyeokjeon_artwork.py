from __future__ import annotations

import argparse
import hashlib
import json
import random
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont


CANVAS_SIZE = (1920, 1080)
TITLE_TEXT = "환격전"
TITLE_SEAL_TEXT = "幻擊戰"
SEED = 0x4857414E
POLISH_ROUND = "MI-C+MI-D"
TITLE_STYLE = "ink_gold_hybrid_v4"
TITLE_SEAL_STYLE = "red_brown_plaque"
TITLE_SCALE = 0.82
TITLE_SEAL_SCALE = 0.75
TITLE_STROKE_SCALE = 0.70
TITLE_EROSION_KERNEL = 7
TITLE_FONT_SIZE = 200
TITLE_POSITIONS = [(700, 34, -4.0), (878, 18, 1.6), (1054, 34, -2.6)]
FOG_EDGE_MAX_ALPHA = 30
FOG_LOWER_GATE_MAX_ALPHA = 26
MOOD_REFERENCE = "docs/art_candidates/main_menu_ink_plate/references/hwangyeokjeon_ink_cloud_user_source_2048.jpg"
PLATE_PAPER_SOURCE = "docs/art_candidates/main_menu_ink_plate/candidate/mi_b_v3/plate_paper_1920x1080.png"
PLATE_INK_SOURCE = "docs/art_candidates/main_menu_ink_plate/candidate/mi_b_v3/plate_distant_ink_1920x1080.png"
INK_CLOUD_SOURCE = "docs/art_candidates/main_menu_ink_plate/candidate/ink_cloud_motif_alpha_2048.png"
TITLE_SOURCE = "docs/references/main_menu_hwangyeokjeon_lockup_hybrid_v4_alpha.png"
TITLE_TARGET_BOX = (688, 58, 1232, 284)
ENVIRONMENT_LAYERS = [
    "hanji_paper_fibers",
    "distant_ink_mountains",
    "lower_ink_mist",
    "authored_auspicious_ink_cloud",
]
FRAME_INSET_PX = 18
FRAME_LINE_WIDTH_PX = 2
FOG_TEXTURE_SIZE = (960, 540)


def _repo_root() -> Path:
    return Path(__file__).resolve().parents[2]


def _load_font(size: int, *, seal: bool = False) -> tuple[ImageFont.FreeTypeFont, str]:
    system_collection = Path(r"C:\Windows\Fonts\batang.ttc")
    if system_collection.is_file():
        face_index = 0 if seal else 2
        face_name = "Batang" if seal else "Gungsuh"
        return ImageFont.truetype(str(system_collection), size=size, index=face_index), f"{system_collection}#{face_name}"
    fallback = _repo_root() / "font" / "HCRBatang-Bold.ttf"
    if not fallback.is_file():
        raise FileNotFoundError("No Korean title font is available")
    return ImageFont.truetype(str(fallback), size=size), str(fallback)


def _shift_mask(mask: Image.Image, dx: int, dy: int) -> Image.Image:
    shifted = Image.new("L", mask.size, 0)
    shifted.paste(mask, (dx, dy))
    return shifted


def _render_rotated_character(
    character: str,
    font: ImageFont.FreeTypeFont,
    rotation_deg: float,
    stroke_width: int = 2,
) -> Image.Image:
    probe = Image.new("L", (512, 512), 0)
    probe_draw = ImageDraw.Draw(probe)
    bbox = probe_draw.textbbox((0, 0), character, font=font, stroke_width=stroke_width)
    width = bbox[2] - bbox[0] + 64
    height = bbox[3] - bbox[1] + 64
    glyph = Image.new("L", (width, height), 0)
    glyph_draw = ImageDraw.Draw(glyph)
    glyph_draw.text(
        (32 - bbox[0], 32 - bbox[1]),
        character,
        font=font,
        fill=255,
        stroke_width=stroke_width,
        stroke_fill=255,
    )
    return glyph.rotate(rotation_deg, resample=Image.Resampling.BICUBIC, expand=True)


def _build_title_mask(font: ImageFont.FreeTypeFont) -> Image.Image:
    mask = Image.new("L", CANVAS_SIZE, 0)
    for character, (x, y, rotation) in zip(TITLE_TEXT, TITLE_POSITIONS):
        glyph = _render_rotated_character(character, font, rotation, stroke_width=2)
        mask.paste(ImageChops.lighter(mask.crop((x, y, x + glyph.width, y + glyph.height)), glyph), (x, y))
    # R7 v3 keeps the R6 footprint while eroding the calligraphic body into a
    # sharper, roughly 30% lighter stroke skeleton.
    return mask.filter(ImageFilter.MinFilter(TITLE_EROSION_KERNEL))


def _vertical_gradient(size: tuple[int, int], top: tuple[int, int, int], bottom: tuple[int, int, int]) -> Image.Image:
    image = Image.new("RGB", size)
    draw = ImageDraw.Draw(image)
    height = max(size[1] - 1, 1)
    for y in range(size[1]):
        t = y / height
        color = tuple(round(top[index] + (bottom[index] - top[index]) * t) for index in range(3))
        draw.line((0, y, size[0], y), fill=color)
    return image


def _apply_mask_color(layer: Image.Image, color: tuple[int, int, int, int], mask: Image.Image) -> None:
    fill = Image.new("RGBA", layer.size, color)
    fill.putalpha(ImageChops.multiply(mask, Image.new("L", layer.size, color[3])))
    layer.alpha_composite(fill)


def _build_title_layer() -> tuple[Image.Image, str]:
    source_path = _repo_root() / TITLE_SOURCE
    if not source_path.is_file():
        raise FileNotFoundError(f"Missing hybrid title source: {source_path}")
    source = Image.open(source_path).convert("RGBA")
    source_bbox = source.getchannel("A").getbbox()
    if source_bbox is None:
        raise ValueError(f"Hybrid title source has no visible pixels: {source_path}")
    source = source.crop(source_bbox)

    target_width = TITLE_TARGET_BOX[2] - TITLE_TARGET_BOX[0]
    target_height = TITLE_TARGET_BOX[3] - TITLE_TARGET_BOX[1]
    scale = min(target_width / source.width, target_height / source.height)
    fitted_size = (max(1, round(source.width * scale)), max(1, round(source.height * scale)))
    source = source.resize(fitted_size, Image.Resampling.LANCZOS)
    title_x = TITLE_TARGET_BOX[0] + (target_width - source.width) // 2
    title_y = TITLE_TARGET_BOX[1] + (target_height - source.height) // 2

    layer = Image.new("RGBA", CANVAS_SIZE, (0, 0, 0, 0))

    source_mask = Image.new("L", CANVAS_SIZE, 0)
    source_mask.paste(source.getchannel("A"), (title_x, title_y))
    shadow = _shift_mask(source_mask.filter(ImageFilter.GaussianBlur(5)), 3, 6)
    _apply_mask_color(layer, (0, 0, 0, 116), shadow)
    layer.alpha_composite(source, (title_x, title_y))

    _draw_title_seal(layer)
    return layer, f"imagegen-source:{TITLE_SOURCE}"


def _draw_title_seal(layer: Image.Image) -> None:
    seal_font, _ = _load_font(25, seal=True)
    draw = ImageDraw.Draw(layer)
    rect = (1268, 70, 1326, 185)
    draw.rectangle(rect, fill=(55, 23, 18, 246), outline=(172, 119, 62, 238), width=2)
    draw.rectangle((1273, 75, 1321, 180), outline=(112, 63, 38, 246), width=2)
    draw.rectangle((1277, 79, 1317, 176), outline=(213, 164, 91, 172), width=1)
    for x, y in ((1274, 76), (1320, 76), (1274, 179), (1320, 179)):
        draw.ellipse((x - 1, y - 1, x + 1, y + 1), fill=(220, 169, 92, 210))
    y = 82
    for character in TITLE_SEAL_TEXT:
        bbox = draw.textbbox((0, 0), character, font=seal_font)
        x = 1297 - (bbox[2] - bbox[0]) // 2 - bbox[0]
        draw.text((x, y - bbox[1]), character, font=seal_font, fill=(222, 184, 113, 248))
        y += 27


def _draw_frame_corner(draw: ImageDraw.ImageDraw, x: int, y: int, sx: int, sy: int) -> None:
    gold = (176, 141, 87, 190)
    dim_gold = (126, 96, 53, 142)
    points = [
        (x, y + sy * 54),
        (x, y),
        (x + sx * 54, y),
        (x + sx * 54, y + sy * 9),
        (x + sx * 33, y + sy * 9),
        (x + sx * 33, y + sy * 20),
        (x + sx * 44, y + sy * 20),
    ]
    draw.line(points, fill=gold, width=2, joint="curve")
    draw.line(
        [
            (x + sx * 8, y + sy * 43),
            (x + sx * 8, y + sy * 8),
            (x + sx * 43, y + sy * 8),
        ],
        fill=dim_gold,
        width=1,
    )
    draw.rectangle(
        (x + sx * 13 - 2, y + sy * 13 - 2, x + sx * 13 + 2, y + sy * 13 + 2),
        outline=gold,
        width=1,
    )


def _build_gold_frame_layer() -> Image.Image:
    layer = Image.new("RGBA", CANVAS_SIZE, (0, 0, 0, 0))
    draw = ImageDraw.Draw(layer)
    left = FRAME_INSET_PX
    top = FRAME_INSET_PX
    right = CANVAS_SIZE[0] - FRAME_INSET_PX - 1
    bottom = CANVAS_SIZE[1] - FRAME_INSET_PX - 1
    draw.rectangle((left, top, right, bottom), outline=(176, 141, 87, 154), width=FRAME_LINE_WIDTH_PX)
    draw.rectangle((left + 5, top + 5, right - 5, bottom - 5), outline=(105, 80, 45, 92), width=1)
    _draw_frame_corner(draw, left, top, 1, 1)
    _draw_frame_corner(draw, right, top, -1, 1)
    _draw_frame_corner(draw, left, bottom, 1, -1)
    _draw_frame_corner(draw, right, bottom, -1, -1)
    return layer


def _smoothstep01(value: float) -> float:
    amount = max(0.0, min(1.0, value))
    return amount * amount * (3.0 - 2.0 * amount)


def _build_fog_noise() -> Image.Image:
    rng = random.Random(SEED ^ 0xF06)
    low_size = (120, 68)
    noise = Image.new("L", low_size)
    noise.putdata([rng.randrange(148, 256) for _ in range(low_size[0] * low_size[1])])
    return noise.resize(CANVAS_SIZE, Image.Resampling.BICUBIC).filter(ImageFilter.GaussianBlur(18))


def _build_fog_alpha(kind: str) -> Image.Image:
    width, height = FOG_TEXTURE_SIZE
    seed_offset = {"left": 0x11, "right": 0x29, "lower": 0x47}[kind]
    rng = random.Random(SEED ^ 0xF061 ^ seed_offset)
    octave_specs = [(15, 9, 0.52), (30, 17, 0.31), (60, 34, 0.17)]
    noise: Image.Image | None = None
    for octave_width, octave_height, weight in octave_specs:
        octave = Image.new("L", (octave_width, octave_height))
        octave.putdata([rng.randrange(0, 256) for _ in range(octave_width * octave_height)])
        octave = octave.resize(FOG_TEXTURE_SIZE, Image.Resampling.BICUBIC)
        weighted = octave.point(lambda value, scale=weight: round(value * scale))
        noise = weighted if noise is None else ImageChops.add(noise, weighted)
    assert noise is not None
    noise = noise.filter(ImageFilter.GaussianBlur(7))

    spatial = Image.new("L", FOG_TEXTURE_SIZE, 0)
    spatial_pixels = []
    for y in range(height):
        y_norm = y / max(height - 1, 1)
        for x in range(width):
            x_norm = x / max(width - 1, 1)
            if kind == "left":
                side = _smoothstep01((0.66 - x_norm) / 0.66)
                vertical = _smoothstep01((y_norm - 0.62) / 0.26) * (1.0 - _smoothstep01((y_norm - 0.96) / 0.04))
                shape = side * vertical
            elif kind == "right":
                side = _smoothstep01((x_norm - 0.34) / 0.66)
                vertical = _smoothstep01((y_norm - 0.64) / 0.24) * (1.0 - _smoothstep01((y_norm - 0.96) / 0.04))
                shape = side * vertical
            else:
                vertical = _smoothstep01((y_norm - 0.76) / 0.24)
                center_soften = 0.76 + 0.24 * abs(x_norm - 0.5) * 2.0
                shape = vertical * center_soften
            spatial_pixels.append(round(255 * max(0.0, min(1.0, shape))))
    spatial.putdata(spatial_pixels)

    alpha = ImageChops.multiply(noise, spatial)
    max_alpha = {"left": 92, "right": 86, "lower": 104}[kind]
    alpha = alpha.point(lambda value: round(max(0, value - 34) * max_alpha / 221.0))
    alpha = alpha.filter(ImageFilter.GaussianBlur(4))
    return alpha


def _build_moving_fog_layer(kind: str) -> Image.Image:
    color = {
        "left": (46, 48, 50),
        "right": (49, 51, 53),
        "lower": (52, 53, 54),
    }[kind]
    layer = Image.new("RGBA", FOG_TEXTURE_SIZE, (*color, 0))
    layer.putalpha(_build_fog_alpha(kind))
    return layer


def _apply_r6_fog_pass(plate: Image.Image) -> Image.Image:
    base = plate.convert("RGBA")
    width, height = CANVAS_SIZE
    edge_x = Image.new("L", CANVAS_SIZE, 0)
    edge_x_draw = ImageDraw.Draw(edge_x)
    for x in range(width):
        normalized = abs((x + 0.5) - width * 0.5) / (width * 0.5)
        strength = _smoothstep01((normalized - 0.61) / 0.39)
        edge_x_draw.line((x, 0, x, height), fill=round(255 * strength))
    lower_y = Image.new("L", CANVAS_SIZE, 0)
    lower_y_draw = ImageDraw.Draw(lower_y)
    for y in range(height):
        strength = _smoothstep01((y - height * 0.24) / (height * 0.68))
        lower_y_draw.line((0, y, width, y), fill=round(255 * strength))
    noise = _build_fog_noise()
    edge_alpha = ImageChops.multiply(ImageChops.multiply(edge_x, lower_y), noise)
    edge_alpha = edge_alpha.point(lambda value: round(value * FOG_EDGE_MAX_ALPHA / 255.0))
    edge_fog = Image.new("RGBA", CANVAS_SIZE, (92, 116, 132, 0))
    edge_fog.putalpha(edge_alpha)
    base.alpha_composite(edge_fog)

    bottom_y = Image.new("L", CANVAS_SIZE, 0)
    bottom_y_draw = ImageDraw.Draw(bottom_y)
    for y in range(height):
        strength = _smoothstep01((y - height * 0.69) / (height * 0.31))
        bottom_y_draw.line((0, y, width, y), fill=round(255 * strength))
    bottom_alpha = ImageChops.multiply(bottom_y, noise)
    bottom_alpha = bottom_alpha.point(lambda value: round(value * FOG_LOWER_GATE_MAX_ALPHA / 255.0))
    bottom_fog = Image.new("RGBA", CANVAS_SIZE, (112, 136, 150, 0))
    bottom_fog.putalpha(bottom_alpha)
    base.alpha_composite(bottom_fog)
    return base


def _sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest().upper()


def _prepare_plate(plate: Image.Image) -> Image.Image:
    if plate.size == CANVAS_SIZE:
        return plate.convert("RGBA")
    # The built-in image edit preserves the reference's native 1672x941 canvas.
    # Its aspect differs from 16:9 by less than 0.1%, so an exact Lanczos resize
    # avoids a crop that could move the locked moon, lanterns, or roof tips.
    return plate.convert("RGBA").resize(CANVAS_SIZE, Image.Resampling.LANCZOS)


def _ink_cloud_contract() -> dict:
    # The landed manifest is the placement authority for plate, mask and seals.
    path = _repo_root() / "godot/assets/ui/main_menu/main_menu_hwangyeokjeon_artwork_manifest.json"
    return json.loads(path.read_text(encoding="utf-8"))["ink_cloud"]


def _fit_ink_cloud(motif_path: Path, cloud: dict) -> Image.Image:
    motif = Image.open(motif_path).convert("RGBA")
    bbox = tuple(cloud["source_bbox"])
    if motif.size != (2048, 2048) or motif.getchannel("A").getbbox() != bbox:
        raise ValueError("Authored cloud alpha/crop differs from the approved MI-A source")
    if cloud["resample"] != "lanczos" or _sha256(motif_path) != cloud["sha256"]:
        raise ValueError("Cloud source/resampling differs from the landed manifest")
    return motif.crop(bbox).resize(tuple(cloud["target_rect"][2:]), Image.Resampling.LANCZOS)


def _save_ink_cloud_mask(motif_path: Path, output_dir: Path) -> None:
    cloud = _ink_cloud_contract()
    fitted = _fit_ink_cloud(motif_path, cloud)
    output_dir.mkdir(parents=True, exist_ok=True)
    fitted.save(output_dir / "main_menu_ink_cloud_mask.png", optimize=True)
    x, y, width, height = cloud["target_rect"]
    # Exportable resource: no runtime dependency on docs/ or raw JSON inclusion.
    data = (
        '[gd_resource type="Resource" format=3]\n\n[resource]\n'
        f'metadata/target_rect = Rect2({x}, {y}, {width}, {height})\n'
        f'metadata/canvas_size = Vector2({CANVAS_SIZE[0]}, {CANVAS_SIZE[1]})\n'
        f'metadata/source_sha256 = "{cloud["sha256"]}"\n'
        'metadata/mask_path = "res://assets/ui/main_menu/main_menu_ink_cloud_mask.png"\n'
    )
    (output_dir / "main_menu_ink_cloud_mask.tres").write_text(data, encoding="utf-8")
    print(f"ink_cloud_mask: ok target_rect={cloud['target_rect']} channel=alpha")


def _compose_ink_plate(paper_path: Path, distant_ink_path: Path, motif_path: Path) -> Image.Image:
    paper = Image.open(paper_path).convert("RGBA")
    distant_ink = Image.open(distant_ink_path).convert("RGBA")
    if paper.size != CANVAS_SIZE or distant_ink.size != CANVAS_SIZE:
        raise ValueError("Approved MI-B v3 layers must both be exactly 1920x1080")
    cloud = _ink_cloud_contract()
    x, y = cloud["target_rect"][:2]
    fitted = _fit_ink_cloud(motif_path, cloud)
    plate = Image.alpha_composite(paper, distant_ink)
    plate.alpha_composite(fitted, (x, y))
    # MI-C: the approved paper/ink recipe is the base. The legacy R6 additive
    # fog pass must not touch it; MI-D moving ink mist is a separate layer.
    return plate


def _save_artwork(plate_path: Path, distant_ink_path: Path, motif_path: Path, output_dir: Path) -> None:
    output_dir.mkdir(parents=True, exist_ok=True)

    base = _compose_ink_plate(plate_path, distant_ink_path, motif_path)
    title_layer, title_font = _build_title_layer()
    banner_layer = Image.new("RGBA", CANVAS_SIZE, (0, 0, 0, 0))
    frame_layer = _build_gold_frame_layer()
    baked = Image.alpha_composite(Image.alpha_composite(base, frame_layer), title_layer).convert("RGB")

    base_path = output_dir / "lingpia_main_menu_bg_no_logo.png"
    title_path = output_dir / "main_menu_hwangyeokjeon_title_lockup_a.png"
    banner_path = output_dir / "main_menu_hwangyeokjeon_banner_text_layer.png"
    frame_path = output_dir / "main_menu_hwangyeokjeon_gold_frame_layer.png"
    baked_path = output_dir / "lingpia_main_menu_bg_logo.png"
    fog_left_path = output_dir / "main_menu_fog_left.png"
    fog_right_path = output_dir / "main_menu_fog_right.png"
    fog_lower_path = output_dir / "main_menu_fog_lower.png"
    manifest_path = output_dir / "main_menu_hwangyeokjeon_artwork_manifest.json"

    base.convert("RGB").save(base_path, optimize=True)
    title_layer.save(title_path, optimize=True)
    banner_layer.save(banner_path, optimize=True)
    frame_layer.save(frame_path, optimize=True)
    baked.save(baked_path, optimize=True)
    _build_moving_fog_layer("left").save(fog_left_path, optimize=True)
    _build_moving_fog_layer("right").save(fog_right_path, optimize=True)
    _build_moving_fog_layer("lower").save(fog_lower_path, optimize=True)

    try:
        plate_source = plate_path.relative_to(_repo_root()).as_posix()
    except ValueError:
        plate_source = str(plate_path)

    manifest = {
        "schema_version": 8,
        "polish_round": POLISH_ROUND,
        "title_style": TITLE_STYLE,
        "title_seal_style": TITLE_SEAL_STYLE,
        "title_scale": TITLE_SCALE,
        "title_seal_scale": TITLE_SEAL_SCALE,
        "title_stroke_scale": TITLE_STROKE_SCALE,
        "title_source": TITLE_SOURCE,
        "title_source_sha256": _sha256(_repo_root() / TITLE_SOURCE),
        "title_target_box": list(TITLE_TARGET_BOX),
        "mood_reference": MOOD_REFERENCE,
        "mood_reference_sha256": _sha256(_repo_root() / MOOD_REFERENCE),
        "environment_layers": ENVIRONMENT_LAYERS,
        "gold_frame": {
            "inset_px": FRAME_INSET_PX,
            "line_width_px": FRAME_LINE_WIDTH_PX,
            "corner_style": "geometric_meander",
        },
        "canvas_size": list(CANVAS_SIZE),
        "plate_source": plate_source,
        "plate_sha256": _sha256(plate_path),
        "plate_layers": [
            {"id": "paper", "source": plate_source, "sha256": _sha256(plate_path)},
            {"id": "distant_ink", "source": distant_ink_path.relative_to(_repo_root()).as_posix(), "sha256": _sha256(distant_ink_path)},
        ],
        "ink_cloud": {
            "source": motif_path.relative_to(_repo_root()).as_posix(),
            "sha256": _sha256(motif_path),
            "source_bbox": _ink_cloud_contract()["source_bbox"],
            "target_rect": _ink_cloud_contract()["target_rect"],
            "resample": "lanczos",
        },
        "composition_order": ["paper", "distant_ink", "ink_cloud", "gold_frame", "title"],
        "static_fog_pass": "disabled_for_hanji",
        "moving_fog_style": "lower_ink_wash",
        "banner_text_mode": "none",
        "runtime_banner_layer": False,
        "font_primary": title_font,
        "random_seed": SEED,
        "title": TITLE_TEXT,
        "title_seal": TITLE_SEAL_TEXT,
        "banner_surface_integration": {
            "method": "approved_hanji_ink_composite",
            "lettering": False,
            "stamp": False,
        },
        "moving_fog_layers": [
            {"id": "left", "asset": fog_left_path.name, "period_sec": 43.0, "max_drift_px_1920": 18.0},
            {"id": "right", "asset": fog_right_path.name, "period_sec": 51.0, "max_drift_px_1920": 15.0},
            {"id": "lower", "asset": fog_lower_path.name, "period_sec": 61.0, "max_drift_px_1920": 22.0},
        ],
        "outputs": {
            "base": base_path.name,
            "title_layer": title_path.name,
            "gold_frame_layer": frame_path.name,
            "baked": baked_path.name,
            "fog_left": fog_left_path.name,
            "fog_right": fog_right_path.name,
            "fog_lower": fog_lower_path.name,
        },
        "compatibility_layers": {"retired_banner_layer": banner_path.name},
    }
    manifest_path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    _save_ink_cloud_mask(motif_path, output_dir)
    print(f"bake_main_menu_hwangyeokjeon_artwork: ok output={output_dir}")


def main() -> None:
    root = _repo_root()
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--plate",
        type=Path,
        default=root / PLATE_PAPER_SOURCE,
    )
    parser.add_argument("--distant-ink", type=Path, default=root / PLATE_INK_SOURCE)
    parser.add_argument("--motif", type=Path, default=root / INK_CLOUD_SOURCE)
    parser.add_argument(
        "--output-dir",
        type=Path,
        default=root / "godot" / "assets" / "ui" / "main_menu",
    )
    parser.add_argument("--ink-cloud-mask-only", action="store_true")
    args = parser.parse_args()
    if args.ink_cloud_mask_only:
        _save_ink_cloud_mask(args.motif.resolve(), args.output_dir.resolve())
        return
    _save_artwork(args.plate.resolve(), args.distant_ink.resolve(), args.motif.resolve(), args.output_dir.resolve())


if __name__ == "__main__":
    main()
