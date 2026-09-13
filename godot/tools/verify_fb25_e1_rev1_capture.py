"""Compare same-time production Vulkan captures, including blue flame pixel widths."""
import argparse
import json
from pathlib import Path

from PIL import Image


def middle(path):
    return next(row for row in json.loads(path.read_text(encoding="utf-8"))
                if row["capture"].endswith("charge_middle"))


def blue_width(image, box):
    x, y, width, height = box
    columns = []
    for px in range(x, x + width):
        for py in range(y, y + height):
            red, green, blue = image.getpixel((px, py))[:3]
            if blue > 100 and blue - red > 35 and blue - green > 5:
                columns.append(px)
                break
    assert columns, "No rendered blue flame pixels in the live sprite bbox"
    return max(columns) - min(columns) + 1


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--before", type=Path, required=True)
    parser.add_argument("--after", type=Path, required=True)
    parser.add_argument("--before-raw", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    before, after = middle(args.before), middle(args.after)
    assert before["window"] == after["window"] == [2020, 1246]
    assert abs(before["elapsed_sec"] - after["elapsed_sec"]) < 1e-6
    assert before["origin"] == after["origin"] and before["targets"] == after["targets"]
    old = Image.open(args.before_raw).convert("RGB")
    new = Image.open(after["raw_path"]).convert("RGB")
    assert old.size == new.size == (2020, 1246)
    measurements = []
    for current in after["sprite_boxes"]:
        if not current["sprite"].startswith("FlyingEmber"):
            continue
        previous = next(box for box in before["sprite_boxes"] if box["sprite"] == current["sprite"])
        old_width, new_width = previous["box"][2], current["box"][2]
        old_pixels, new_pixels = blue_width(old, previous["box"]), blue_width(new, current["box"])
        assert new_width / old_width >= 1.4, "Sprite bbox width below 1.4x"
        assert new_pixels / old_pixels >= 1.4, "Rendered blue pixel width below 1.4x"
        measurements.append({"sprite": current["sprite"], "bbox_width_before": old_width,
                             "bbox_width_after": new_width, "bbox_ratio": new_width / old_width,
                             "blue_pixel_width_before": old_pixels, "blue_pixel_width_after": new_pixels,
                             "blue_pixel_ratio": new_pixels / old_pixels})
    assert len(measurements) == 2
    result = {"window": [2020, 1246], "elapsed_sec": after["elapsed_sec"],
              "blue_mask": "B > 100, B-R > 35, B-G > 5 inside live sprite bbox",
              "note": "FlyingEmber2 is away from HUD slots; FlyingEmber1 overlaps the arrival region.",
              "measurements": measurements}
    args.output.write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")
    print("FB25_E1_REV1_CAPTURE_COMPARE ok " + json.dumps(measurements))


if __name__ == "__main__":
    main()
