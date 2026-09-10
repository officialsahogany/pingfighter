"""Export generated MI-B art to the handoff's exact layer/color/layout contract."""
from pathlib import Path
import hashlib
import json

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
SIZE = (1920, 1080)
PAPER_LOW = np.array([242, 237, 225], dtype=np.float32)
PAPER_HIGH = np.array([250, 246, 236], dtype=np.float32)


def layer_issues(im):
    if im.mode != "RGBA":
        return ["Requires actual RGBA; painted checkerboard/RGB is not transparency."]
    a = np.asarray(im)
    issues = []
    if im.size != SIZE:
        issues.append("Wrong final dimensions")
    if np.any(a[:811, :, 3]):
        issues.append("Ink enters reserved upper/title/central area")
    if a[:, :, 3].max() > 89:
        issues.append("Alpha exceeds 35 percent")
    rgb = a[:, :, :3][a[:, :, 3] > 0]
    if len(rgb) == 0:
        issues.append("Empty ink layer")
    elif rgb.min() < 26 or rgb.max() > 74 or np.any(np.ptp(rgb.astype(int), axis=1)):
        issues.append("Pigment must be neutral #1A1A1A through #4A4A4A")
    return issues


def main():
    src = ROOT / "source"
    out = ROOT / "candidate"
    qa = ROOT / "qa"
    # Preserve generated fiber structure. Apply one monotonic palette ramp,
    # rather than painting a replacement paper texture or adding any objects.
    paper_source = Image.open(src / "plate_paper_imagegen_v2_1672x941.png")
    paper_resized = paper_source.convert("RGB").resize(SIZE, Image.Resampling.LANCZOS)
    luma = np.asarray(paper_resized.convert("L"), dtype=np.float32)
    lo, hi = float(luma.min()), float(luma.max())
    tone = (luma - lo) / (hi - lo)
    paper_rgb = np.rint(PAPER_LOW + tone[:, :, None] * (PAPER_HIGH - PAPER_LOW)).astype(np.uint8)
    paper = Image.fromarray(paper_rgb)

    # Use genuine generated alpha from v1. V2 has a painted checkerboard and
    # must never be used as a source. Reframe the bottom ink band into y825+;
    # this preserves the full generated mountain silhouettes below the safe
    # source crop y680. The exact source crop and final placement are recorded.
    ink_source = Image.open(src / "plate_distant_ink_imagegen_v1_1672x941.png")
    assert ink_source.mode == "RGBA"
    source_box = (0, 680, 1672, 941)
    band = ink_source.crop(source_box).resize((1920, 255), Image.Resampling.LANCZOS)
    band_array = np.asarray(band, dtype=np.float32)
    original_alpha = band_array[:, :, 3] / 255.0
    # White is not ink. Fold generated pigment density into the ORIGINAL alpha,
    # then export neutral charcoal straight RGB plus continuous wash alpha.
    # Original transparent pixels remain transparent; no inferred checker mask.
    luminance = (band_array[:, :, :3] * np.array([0.2126, 0.7152, 0.0722])).sum(2)
    density = original_alpha * np.clip((255.0 - luminance) / (255.0 - 50.0), 0.0, 1.0)
    # Keep all wash gradations, normalize strongest pigment to 89/255=34.902%.
    band_alpha = np.rint(89.0 * density / density.max()).astype(np.uint8)
    ink_array = np.full((1080, 1920, 4), 50, dtype=np.uint8)
    ink_array[:, :, 3] = 0
    ink_array[825:, :, 3] = band_alpha
    ink = Image.fromarray(ink_array)
    composite = Image.alpha_composite(paper.convert("RGBA"), ink).convert("RGB")
    assert not layer_issues(ink), layer_issues(ink)
    assert paper.mode == "RGB" and paper.size == SIZE
    assert np.all(paper_rgb >= PAPER_LOW) and np.all(paper_rgb <= PAPER_HIGH)
    composite_rgb = np.asarray(composite)
    assert np.array_equal(composite_rgb[:811], paper_rgb[:811])

    assets = {
        "plate_paper_1920x1080.png": paper,
        "plate_distant_ink_1920x1080.png": ink,
        "plate_composite_preview_1920x1080.png": composite,
    }
    for name, im in assets.items():
        im.save(out / name)
    paper.save(qa / "mi_b_plate_paper_1920x1080.png")
    composite.save(qa / "mi_b_plate_composite_1920x1080.png")
    flat_cream = Image.new("RGBA", SIZE, "#F7F2E7")
    Image.alpha_composite(flat_cream, ink).convert("RGB").save(qa / "mi_b_distant_ink_on_cream_1920x1080.png")

    # QA guides are a separate image; clean deliverables contain no UI or text.
    guides = composite.copy()
    draw = ImageDraw.Draw(guides)
    draw.rectangle((688, 58, 1232, 284), outline="#587580", width=2)
    draw.text((698, 68), "TITLE SAFE: x688..1232 / y58..284", fill="#587580")
    draw.rectangle((0, 480, 1919, 810), outline="#587580", width=2)
    draw.text((24, 492), "CLOUD MOTIF SAFE: y480..810 | INK ALPHA = 0", fill="#587580")
    draw.line((0, 825, 1919, 825), fill="#587580", width=2)
    draw.text((24, 837), "DISTANT INK BAND: y825..1079", fill="#587580")
    guides.save(qa / "mi_b_safe_regions_1920x1080.png")

    # Readability comparison: all three requested layers, same scale, QA only.
    sheet = Image.new("RGB", (1920, 400), "#23282D")
    labels = ("PAPER | RGB", "DISTANT INK | RGBA ON CREAM", "COMPOSITE | RGB")
    views = (paper, Image.alpha_composite(flat_cream, ink).convert("RGB"), composite)
    draw = ImageDraw.Draw(sheet)
    for i, (label, im) in enumerate(zip(labels, views)):
        draw.text((i * 640 + 16, 12), label, fill="white")
        sheet.paste(im.resize((640, 360), Image.Resampling.LANCZOS), (i * 640, 40))
    sheet.save(qa / "mi_b_three_layer_contact_sheet.png")

    # Deliberate invalid inputs demonstrate that the pixel guards reject both
    # baked checkerboard and a central-band intrusion; candidates stay untouched.
    rejected = Image.open(src / "plate_distant_ink_imagegen_v2_rejected_checkerboard.png")
    rejected_issues = layer_issues(rejected)
    assert rejected_issues
    bad = ink_array.copy()
    bad[600, 960, 3] = 70
    intrusion_issues = layer_issues(Image.fromarray(bad))
    assert "Ink enters reserved upper/title/central area" in intrusion_issues

    alpha = ink_array[:, :, 3]
    title = paper_rgb[58:285, 688:1233]
    middle = paper_rgb[480:811]
    metrics = {
        "status": "MI-B candidate pixel checks PASS; not a runtime render signoff",
        "paper_source_size": list(paper_source.size),
        "ink_source_size": list(ink_source.size),
        "ink_source_crop_exclusive": list(source_box),
        "ink_export_band_size": [1920, 255],
        "ink_export_band_origin": [0, 825],
        "paper_luma_input_range": [lo, hi],
        "paper_rgb_min": paper_rgb.min((0, 1)).tolist(),
        "paper_rgb_max": paper_rgb.max((0, 1)).tolist(),
        "paper_title_rgb_std": title.std((0, 1)).round(4).tolist(),
        "paper_central_rgb_std": middle.std((0, 1)).round(4).tolist(),
        "ink_rgb": [50, 50, 50],
        "ink_alpha_levels": int(np.unique(alpha).size),
        "ink_max_alpha": int(alpha.max()),
        "ink_max_opacity": float(alpha.max() / 255.0),
        "ink_alpha_bbox_exclusive": list(ink.getbbox()),
        "ink_title_nonzero_alpha": int(np.count_nonzero(alpha[58:285, 688:1233])),
        "ink_central_nonzero_alpha": int(np.count_nonzero(alpha[480:811])),
        "ink_above_y811_nonzero_alpha": int(np.count_nonzero(alpha[:811])),
        "composite_matches_paper_in_reserved_regions": True,
        "rejected_checkerboard_countercheck": rejected_issues,
        "in_memory_central_intrusion_countercheck": intrusion_issues,
        "assets": {
            name: {"size": list(im.size), "mode": im.mode,
                   "sha256": hashlib.sha256((out / name).read_bytes()).hexdigest()}
            for name, im in assets.items()
        },
        "source_sha256": {
            name: hashlib.sha256((src / name).read_bytes()).hexdigest()
            for name in ("plate_paper_imagegen_v2_1672x941.png", "plate_distant_ink_imagegen_v1_1672x941.png")
        },
    }
    (qa / "mi_b_metrics.json").write_text(json.dumps(metrics, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(metrics, indent=2))
    print("MI-B export / reserved regions / palette / alpha: PASS")
    print("MI-B baked-checkerboard and central-intrusion counterchecks: EXPECTED RED detected")


if __name__ == "__main__":
    main()
