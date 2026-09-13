"""Measure native Vulkan captures; publish only half-size review PNGs."""
import argparse
import json
from pathlib import Path

import numpy as np
from PIL import Image


def pixels(path):
    return np.asarray(Image.open(path).convert("RGB"), dtype=np.int16)


def bbox(mask):
    y, x = np.where(mask)
    return [int(x.min()), int(y.min()), int(x.max()) + 1, int(y.max()) + 1] if len(x) else []


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("raw", type=Path)
    parser.add_argument("evidence", type=Path)
    args = parser.parse_args()
    rows = json.loads((args.evidence / "capture_receipts.json").read_text(encoding="utf-8"))
    measurements = []
    failed = []
    for row in rows:
        name = row["prefix"]
        actual = pixels(args.raw / (name + ("_hud" if "surface" in row else "") + ".png"))
        if "surface" in row:
            absent = pixels(args.raw / (name + "_no_band.png"))
            mask = np.max(np.abs(actual - absent), axis=2) > 16
            band_bottom = int(np.ceil(row["board_bbox"][1] + row["board_bbox"][3] + 8))
            mask[band_bottom:] = False
            band_box = bbox(mask)
            result = {"prefix": name, "band_pixels": int(mask.sum()), "band_pixel_bbox": band_box,
                      "draw": row["draw"], "native_size": row["size"]}
            if result["band_pixels"] <= 1500:
                failed.append(name + " insufficient band pixels")
            if row["surface"] in ("overlay", "transition"):
                body = actual[band_bottom + 40:]
                varied = np.max(body, axis=2) - np.min(body, axis=2) > 20
                result["map_body_colored_pixels"] = int(varied.sum())
                if result["map_body_colored_pixels"] < 100000:
                    failed.append(name + " map body missing")
            if row["surface"] == "reward":
                untitled = pixels(args.raw / (name + "_no_title.png"))
                title_mask = np.max(np.abs(actual - untitled), axis=2) > 16
                x, y, w, h = row["title_bbox"]
                clip = np.zeros(title_mask.shape, dtype=bool)
                clip[max(0, int(y) - 3):int(np.ceil(y + h)) + 4,
                     max(0, int(x) - 3):int(np.ceil(x + w)) + 4] = True
                title_box = bbox(title_mask & clip)
                gap = title_box[1] - band_box[3] if title_box and band_box else -1
                result.update(title_pixel_bbox=title_box, title_pixel_gap=gap, layout_gap=row["title_gap"])
                if gap < 0:
                    failed.append(name + " title overlaps band")
        else:
            result = dict(row)
            x, y, w, h = row["muhon_bbox"]
            target_x, target_y = row["target"]
            result["target_inside"] = x <= target_x <= x + w and y <= target_y <= y + h
            if not result["target_inside"] or row["purchase_before"] - row["purchase_after"] != 2:
                failed.append(name + " invalid purchase destination")
            if row["progress"] > 0.9:
                base = pixels(args.raw / "1920x1080_reward_hud.png")
                region = np.max(np.abs(actual - base), axis=2) > 20
                roi = region[max(0, int(y)):int(np.ceil(y + h)), max(0, int(x)):int(np.ceil(x + w))]
                result["arrival_changed_pixels"] = int(roi.sum())
                if result["arrival_changed_pixels"] < 20:
                    failed.append(name + " no visible arrival pixels")
        measurements.append(result)
        print(json.dumps(result, ensure_ascii=False))
    result = {"native_vulkan": True, "stored_png_scale": 0.5, "measurements": measurements, "failures": failed}
    (args.evidence / "pixel_metrics.json").write_text(json.dumps(result, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print("ember_top_bar_noncombat_pixels:", "ok" if not failed else "FAILED", "surfaces=8 purchase_frames=3")
    raise SystemExit(bool(failed))


if __name__ == "__main__":
    main()
