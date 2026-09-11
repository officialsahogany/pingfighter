"""Report native Vulkan pixel comparisons and nearest-neighbor inspection crops.

Encoded sRGB Y'=0.2126R+0.7152G+0.0722B, matching the A-3 measurements.
The full 32x32 immediately-above patch extends beyond the top of the viewport;
report that fact separately rather than padding pixels or claiming that gate.
"""
import hashlib
import json
import pathlib
from PIL import Image, ImageDraw
import numpy as np

ROOT = pathlib.Path(__file__).resolve().parents[2]
EVIDENCE = ROOT / "docs/qa_evidence/ember_top_bar_chrome_stage_b"
CAPTURES = EVIDENCE / "captures"


def luma(image, rect):
    rgb = np.array(image.crop(rect).convert("RGB"), dtype=float)
    return float((rgb @ np.array([0.2126, 0.7152, 0.0722])).mean())


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


rows = []
for resolution in ["1920x1080", "760x750", "2560x1440"]:
    on = Image.open(CAPTURES / f"stage_currency_{resolution}.png").convert("RGB")
    off = Image.open(CAPTURES / f"stage_off_{resolution}.png").convert("RGB")
    metadata = json.loads((CAPTURES / f"regions_{resolution}.json").read_text())
    regions = metadata["stage_currency"]
    bx0, by0, bx1, by1 = regions["board"]
    # Left rail mid-body, outside flame sockets/rings/currency. Use the same
    # geometric point across sizes, selected before inspecting luminance.
    cells = regions["player"]["cells"]
    flame_left = min(cell[0] for cell in cells)
    body_scale = (by1 - by0) / 142.0
    field_left = (on.width - ((on.height - 2 * (by0 + by1)) * 760 / 750)) / 2
    cx = round((field_left + flame_left) / 2)
    cy = round((by0 + by1) / 2)
    body_rect = (cx - 16, cy - 16, cx + 16, cy + 16)
    above_requested = (cx - 16, cy - 48, cx + 16, cy - 16)
    above_available = (cx - 16, 0, cx + 16, max(0, cy - 16))
    body = luma(on, body_rect)
    underlay = luma(off, body_rect)
    above = luma(off, above_available)
    row = {"resolution": resolution, "body_rect": body_rect,
           "body_luma": body, "underlay_same_32x32_luma": underlay,
           "same_location_delta": body - underlay,
           "same_location_abs_ge_12": abs(body - underlay) >= 12,
           "above_32x32_requested": above_requested,
           "above_32x32_fits": above_requested[1] >= 0,
           "above_available_rect": above_available, "above_available_luma": above,
           "above_available_delta": body - above,
           "board_aspect": (bx1 - bx0) / (by1 - by0), "modulate": 1.0,
           "source_on_sha256": digest(CAPTURES / f"stage_currency_{resolution}.png"),
           "source_off_sha256": digest(CAPTURES / f"stage_off_{resolution}.png")}
    rows.append(row)
    for case in ["stage_currency", "compressed_8", "zero_settled"]:
        frame = Image.open(CAPTURES / f"{case}_{resolution}.png").convert("RGB")
        band = frame.crop((0, 0, frame.width, int(by1 + 14)))
        band.resize((band.width * 3, band.height * 3), Image.Resampling.NEAREST).save(EVIDENCE / f"zoom_{case}_{resolution}.png")
    marked = on.copy()
    draw = ImageDraw.Draw(marked)
    for rect, color in [(body_rect, "white"), (above_available, "cyan")]:
        draw.rectangle(rect, outline=color, width=1)
    for window in regions["windows"]:
        draw.rectangle(window, outline="#66ff99", width=1)
    if regions["plaque_count"]:
        draw.rectangle(regions["currency_well"], outline="#66ff99", width=1)
    marked.crop((0, 0, on.width, int(by1 + 20))).resize((on.width * 2, int(by1 + 20) * 2), Image.Resampling.NEAREST).save(EVIDENCE / f"measured_{resolution}.png")
    print(resolution, "body=%.3f underlay=%.3f delta=%.3f above_available=%.3f above_delta=%.3f" % (body, underlay, body-underlay, above, body-above))

(EVIDENCE / "pixel_measurements.json").write_text(json.dumps(rows, indent=2) + "\n")
print("EMBER_CHROME_PIXELS same_location_abs_ge_12=%s literal_above_32x32=OUT_OF_VIEWPORT" % all(r["same_location_abs_ge_12"] for r in rows))
