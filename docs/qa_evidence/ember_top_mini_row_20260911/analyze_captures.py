from pathlib import Path
import hashlib
import json
from PIL import Image, ImageChops
import argparse
import math
import statistics

root = Path(__file__).parent
parser = argparse.ArgumentParser()
parser.add_argument("--captures", type=Path, default=root / "rev1" / "captures")
parser.add_argument("--output", type=Path, default=root / "rev1" / "pixel_receipt.json")
args = parser.parse_args()
directory = args.captures


def column_peaks(path, bounds):
    """Rec.709 luma on saved 8-bit RGB; no gamma linearization.

    Return the maximum over y for each integer x column of the cell crop.
    The crop is tied to production slot geometry, never a hand-picked bright pixel.
    """
    image = Image.open(path).convert("RGB")
    left, top, right, bottom = bounds
    crop = image.crop((max(0, math.ceil(left)), max(0, math.floor(top)),
                       min(image.width, math.floor(right)), min(image.height, math.ceil(bottom))))
    pixels = crop.load()
    return [round(max(0.2126 * pixels[x, y][0] + 0.7152 * pixels[x, y][1] +
                      0.0722 * pixels[x, y][2] for y in range(crop.height)), 2)
            for x in range(crop.width)]


def measure(path, regions, background):
    player = regions["player"]
    cells = player["cells"]
    peaks = [column_peaks(path, bounds) for bounds in cells]
    cell_maxima = [max(columns) for columns in peaks]
    compressed = player["maximum"] > 10
    icon_slots = 9 if compressed else player["maximum"]
    live = min(player["current"], icon_slots)
    lit_peak = statistics.median(cell_maxima[:live])
    empty = cell_maxima[live:icon_slots]
    background_peaks = [max(column_peaks(background, bounds)) for bounds in cells]
    center_x, center_y = player["number_center"]
    font_size = player["font_size"]
    width = font_size * (3 if compressed else 0.7)
    number_peak = max(column_peaks(path, [center_x - width / 2, center_y - font_size * 0.7,
                                         center_x + width / 2, center_y + font_size * 0.7]))
    return {"lit_peak_median": lit_peak, "empty_peaks": empty,
            "empty_ratios": [round(value / lit_peak, 4) for value in empty],
            "empty_background_deltas": [round(cell_maxima[i] - background_peaks[i], 2)
                                         for i in range(live, icon_slots)],
            "chip_peak": cell_maxima[-1] if compressed else None,
            "chip_background_delta": round(cell_maxima[-1] - background_peaks[-1], 2) if compressed else None,
            "number_peak": number_peak, "background_peak": max(background_peaks),
            "cell_column_maxima": peaks}


rows = []
for resolution in ("760x750", "2020x1246", "760x400"):
    names = [f"row_off_{resolution}.png", f"static_7_3_{resolution}.png", f"static_repeat_{resolution}.png"]
    assert all((directory / name).exists() for name in names), "all three resolutions are required"
    before, after, repeated = [Image.open(directory / name).convert("RGB") for name in names]
    diff = ImageChops.difference(before, after)
    changed = sum(1 for px in diff.getdata() if px != (0, 0, 0))
    assert changed > 0, "row toggle must affect pixels"
    assert after.tobytes() == repeated.tobytes(), "static pixels must be identical"
    metadata = json.loads((root / "rev1" / "captures" / f"regions_{resolution}.json").read_text(encoding="utf-8"))
    measurements = {}
    for case in ("compressed_8", "partial_4_7"):
        current = directory / f"{case}_{resolution}.png"
        assert current.exists(), "partial states are mandatory"
        values = measure(current, metadata[case], directory / names[0])
        previous = root / "captures" / current.name
        if previous.exists():
            values["before"] = measure(previous, metadata[case], root / "captures" / names[0])
        measurements[case] = values
        assert values["empty_peaks"], "empty socket sampling must not be vacuous"
        assert all(delta >= 45 for delta in values["empty_background_deltas"]), f"{resolution}/{case}: empty socket contrast below +45: {values['empty_background_deltas']}"
        assert all(0.40 <= ratio <= 0.55 for ratio in values["empty_ratios"]), f"{resolution}/{case}: empty socket outside 40-55%: {values['empty_ratios']}"
        if case == "compressed_8":
            assert values["chip_background_delta"] >= 45, f"{resolution}: compressed cell is not legible"
        assert values["number_peak"] <= 175, f"{resolution}: secondary count remains too bright"
        print(f"PIXEL {resolution} {case} lit={values['lit_peak_median']:.2f} empty={values['empty_peaks']} ratios={values['empty_ratios']} chip={values['chip_peak']} number={values['number_peak']:.2f}")
    rows.append({"resolution": resolution, "changed_pixels": changed, "changed_bbox": diff.getbbox(), "static_repeat_equal": True,
        "measurements": measurements,
        "sha256": {path.name: hashlib.sha256(path.read_bytes()).hexdigest() for path in sorted(directory.glob(f"*_{resolution}.png"))}})
args.output.write_text(json.dumps(rows, indent=2) + "\n", encoding="utf-8")
print("ember_top_mini_row_pixel_analysis: ok resolutions=3 partial_states=6")
