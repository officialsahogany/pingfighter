"""Measure real Vulkan captures; preserve raw metrics and fail closed."""
import argparse
import json
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage


def rgb(path):
    return np.asarray(Image.open(path).convert("RGB"), dtype=float) / 255.0


def saturation(a):
    high, low = a.max(axis=2), a.min(axis=2)
    return (high - low) / np.maximum(high, 1e-6)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("directory", type=Path)
    args = parser.parse_args()
    directory = args.directory
    data = json.loads((directory / "battle.json").read_text(encoding="utf-8-sig"))
    row = data["ember_row"]
    matrix = row["canvas_to_framebuffer"]

    def point(p):
        return np.array([matrix[0] * p[0] + matrix[2] * p[1] + matrix[4],
                         matrix[1] * p[0] + matrix[3] * p[1] + matrix[5]])

    images = {name: rgb(directory / (name + ".png")) for name in
              ("row", "row_off", "flight", "flight_off", "arrival", "arrival_off", "end")}
    height, width = images["row"].shape[:2]
    yy, xx = np.mgrid[:height, :width]
    x, y, w, h = row["window"]
    low, high = point([x, y]), point([x + w, y + h])
    inside = (xx >= low[0]) & (xx < high[0]) & (yy >= low[1]) & (yy < high[1])

    def purple(a):
        return ((a[:, :, 2] > a[:, :, 1] * 1.22) &
                (a[:, :, 0] > a[:, :, 1] * 1.12) &
                (a[:, :, 2] > a[:, :, 0] * 0.9) &
                (saturation(a) > 0.30))

    changed = np.max(np.abs(images["row"] - images["row_off"]), axis=2) > 0.07
    body_mask = inside & changed & purple(images["row"])
    labels, _ = ndimage.label(body_mask)
    # A silhouette must cover at least 10% of the authored orb disk. Tiny
    # disconnected halo-tinted ink details are retained as raw components,
    # but are not extra orb bodies (the old chrome has a central knot).
    canvas_scale = row["game_size"][0] / 760.0
    pitch = min(w * 0.90 / row["count"], 46.0 * 2.2 * canvas_scale)
    diameter_px = min(46.0 * canvas_scale, pitch * 0.86) * abs(matrix[0])
    minimum_silhouette_pixels = max(12, int(np.pi * (diameter_px / 2) ** 2 * 0.10))
    groups, small_components = [], []
    for label, slices in enumerate(ndimage.find_objects(labels), 1):
        if slices is None:
            continue
        area = int(np.count_nonzero(labels[slices] == label))
        if area >= 12:
            component = {"pixels": area, "center": [
                (slices[1].start + slices[1].stop) / 2,
                (slices[0].start + slices[0].stop) / 2]}
            (groups if area >= minimum_silhouette_pixels else small_components).append(component)
    target = point(row["target"])
    radius = row["radius"] * abs(matrix[0])
    distance = np.sqrt((xx - target[0]) ** 2 + (yy - target[1]) ** 2)
    annulus = (distance >= radius * 1.2) & (distance <= radius * 3.0)
    sat_delta = saturation(images["arrival"]) - saturation(images["arrival_off"])
    game_left = point(row["offset"])[0]
    flight_changed = np.max(np.abs(images["flight"] - images["flight_off"]), axis=2) > 0.07
    flight_mask = purple(images["flight"]) & flight_changed & (xx < game_left)
    end_mask = purple(images["end"]) & inside
    metrics = {
        "resolution": [width, height], "count": row["count"], "lod": row["lod"],
        "row_clusters": groups, "row_cluster_count": len(groups),
        "minimum_silhouette_pixels": minimum_silhouette_pixels,
        "small_components": small_components,
        "arrival_annulus_saturation_delta": float(sat_delta[annulus].mean()),
        "flight_purple_pixels_in_left_pillar": int(flight_mask.sum()),
        "row_purple_changed_pixels_outside_window": int((changed & purple(images["row"]) & ~inside).sum()),
        "end_purple_pixels_in_window": int(end_mask.sum()),
        "settled": row["settled"],
        "end_display": next(c["display"] for c in row["captures"] if c.get("phase") == "end"),
    }
    checks = {
        "resolution": [width, height] in ([2020, 1246], [760, 750]),
        "orb_clusters": len(groups) == row["count"],
        "arrival_chroma": metrics["arrival_annulus_saturation_delta"] >= 0.06,
        "left_pillar_flight": metrics["flight_purple_pixels_in_left_pillar"] > 0 if width == 2020 else True,
        "row_window": metrics["row_purple_changed_pixels_outside_window"] == 0,
        "end_empty": metrics["end_purple_pixels_in_window"] == 0,
        "end_balance": metrics["end_display"] == row["settled"],
    }
    metrics["checks"] = checks
    metrics["pass"] = all(checks.values())
    (directory / "pixel_metrics.json").write_text(json.dumps(metrics, indent=2), encoding="utf-8")
    crop = Image.open(directory / "row.png").crop((int(low[0]), int(low[1]), int(high[0]), int(high[1])))
    crop.resize((crop.width * 2, crop.height * 2), Image.Resampling.NEAREST).save(directory / "row_window_2x.png")
    print(json.dumps(metrics, indent=2))
    raise SystemExit(0 if metrics["pass"] else 1)


if __name__ == "__main__":
    main()
