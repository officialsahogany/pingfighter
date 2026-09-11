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
parser.add_argument("--before", type=Path, help="Captures from the unchanged baseline with its own regions JSON")
parser.add_argument("--output", type=Path, default=root / "rev1" / "pixel_receipt.json")
args = parser.parse_args()
directory = args.captures


def column_peaks(path, bounds):
    """RGB arithmetic mean on saved 8-bit pixels, per Batch 4 acceptance.

    Return the maximum over y for each integer x column of the cell crop.
    The crop is tied to production slot geometry, never a hand-picked bright pixel.
    """
    image = Image.open(path).convert("RGB")
    left, top, right, bottom = bounds
    crop = image.crop((max(0, math.ceil(left)), max(0, math.floor(top)),
                       min(image.width, math.floor(right)), min(image.height, math.ceil(bottom))))
    pixels = crop.load()
    return [round(max(sum(pixels[x, y]) / 3.0 for y in range(crop.height)), 2)
            for x in range(crop.width)]


def measure(path, regions, background):
    player = regions["player"]
    cells = player["cells"]
    peaks = [column_peaks(path, bounds) for bounds in cells]
    cell_maxima = [max(columns) for columns in peaks]
    icon_slots = player.get("icon_slots", 9 if player["maximum"] > 10 else player["maximum"])
    live = min(player["current"], icon_slots)
    lit_peak = statistics.median(cell_maxima[:live])
    empty = cell_maxima[live:icon_slots]
    background_peaks = [max(column_peaks(background, bounds)) for bounds in cells]
    # Existing metadata encodes each cell as center.y + [-0.72, +0.75] * height.
    # Socket geometry starts at center.y + 0.2225 * height. Stop at +0.20,
    # rounding inward so neither the socket nor its raster edge can pass this gate.
    silhouette_profiles = []
    silhouette_backgrounds = []
    image = Image.open(path).convert("RGB")
    background_image = Image.open(background).convert("RGB")
    for bounds in cells[live:icon_slots]:
        left, top, right, bottom = bounds
        height = (bottom - top) / 1.47
        center_y = top + height * 0.72
        box = (max(0, math.ceil(left)), max(0, math.ceil(top)),
               min(image.width, math.floor(right)), math.floor(center_y + height * 0.20))
        assert box[2] > box[0] and box[3] > box[1], "nonempty silhouette region required"
        profiles = []
        for source in (image, background_image):
            pixels = source.load()
            profiles.append([round(max(sum(pixels[x, y]) / 3.0
                                       for x in range(box[0], box[2])), 2)
                             for y in range(box[1], box[3])])
        silhouette_profiles.append({"bounds": box, "row_maxima": profiles[0]})
        silhouette_backgrounds.append(max(profiles[1]))
    silhouette_peaks = [max(profile["row_maxima"]) for profile in silhouette_profiles]
    return {"lit_peak_median": lit_peak, "empty_peaks": empty,
            "silhouette_profiles": silhouette_profiles,
            "silhouette_peaks": silhouette_peaks,
            "silhouette_background_deltas": [round(peak - bg, 2) for peak, bg in
                                               zip(silhouette_peaks, silhouette_backgrounds)],
            "empty_ratios": [round(value / lit_peak, 4) for value in empty],
            "empty_background_deltas": [round(cell_maxima[i] - background_peaks[i], 2)
                                         for i in range(live, icon_slots)],
            "background_peak": max(background_peaks), "sampled_slots": icon_slots,
            "cell_column_maxima": peaks}


rows = []
failures = []
for resolution in ("760x750", "2020x1246", "760x400"):
    names = [f"row_off_{resolution}.png", f"static_7_3_{resolution}.png", f"static_repeat_{resolution}.png"]
    assert all((directory / name).exists() for name in names), "all three resolutions are required"
    before, after, repeated = [Image.open(directory / name).convert("RGB") for name in names]
    diff = ImageChops.difference(before, after)
    changed = sum(1 for px in diff.getdata() if px != (0, 0, 0))
    assert changed > 0, "row toggle must affect pixels"
    assert after.tobytes() == repeated.tobytes(), "static pixels must be identical"
    metadata = json.loads((directory / f"regions_{resolution}.json").read_text(encoding="utf-8"))
    measurements = {}
    for case in ("compressed_8", "partial_4_7"):
        current = directory / f"{case}_{resolution}.png"
        assert current.exists(), "partial states are mandatory"
        values = measure(current, metadata[case], directory / names[0])
        if args.before:
            previous_meta = json.loads((args.before / f"regions_{resolution}.json").read_text(encoding="utf-8"))
            values["before"] = measure(args.before / current.name, previous_meta[case], args.before / names[0])
        measurements[case] = values
        assert values["empty_peaks"], "empty socket sampling must not be vacuous"
        assert all(delta >= 45 for delta in values["empty_background_deltas"]), f"{resolution}/{case}: empty socket contrast below +45: {values['empty_background_deltas']}"
        assert all(0.40 <= ratio <= 0.55 for ratio in values["empty_ratios"]), f"{resolution}/{case}: empty socket outside 40-55%: {values['empty_ratios']}"
        silhouette_ok = bool(values["silhouette_peaks"]) and all(
            15 <= delta <= 25 for delta in values["silhouette_background_deltas"])
        print(f"SILHOUETTE {resolution} {case} peaks={values['silhouette_peaks']} deltas={values['silhouette_background_deltas']} {'PASS' if silhouette_ok else 'RED'}")
        if not silhouette_ok:
            failures.append(f"{resolution}/{case}: above-socket silhouette must be background +15..25")
        print(f"PIXEL {resolution} {case} lit={values['lit_peak_median']:.2f} empty={values['empty_peaks']} ratios={values['empty_ratios']} deltas={values['empty_background_deltas']}")
    rows.append({"resolution": resolution, "changed_pixels": changed, "changed_bbox": diff.getbbox(), "static_repeat_equal": True,
        "measurements": measurements,
        "sha256": {path.name: hashlib.sha256(path.read_bytes()).hexdigest() for path in sorted(directory.glob(f"*_{resolution}.png"))}})
args.output.write_text(json.dumps(rows, indent=2) + "\n", encoding="utf-8")
assert not failures, "; ".join(failures)
print("ember_top_mini_row_pixel_analysis: ok resolutions=3 partial_states=6")
