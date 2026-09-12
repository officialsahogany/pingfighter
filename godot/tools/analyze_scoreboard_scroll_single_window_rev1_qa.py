"""Exact v1 parity and transform-only chrome receipts from windowed Vulkan PNGs."""
import argparse
import hashlib
import json
from pathlib import Path

import numpy as np
from PIL import Image


NORMAL_CASES = (
    "legacy_round", "legacy_10_9", "legacy_minus_reveal", "legacy_score_mirage",
    "legacy_deduction_reveal", "ember_5_2", "ember_7_3_static", "ember_7_3_burn", "ember_7_3_settled",
)


def analyze(folder, output, allow_old_sources=False):
    receipt = json.loads((folder / "receipt.json").read_text(encoding="utf-8-sig"))
    assert receipt["revision"] == "v4-rev1" and receipt["renderer"] == "vulkan"
    assert not receipt["failures"], receipt["failures"]
    assert receipt["chrome_texture_steps_before"] == 1 and receipt["chrome_texture_steps_after"] == 2
    root = Path(__file__).resolve().parents[1]
    if not allow_old_sources:
        for name, expected in receipt["sources"].items():
            source = (root / "scripts/hud" / (name + ".gd")).read_text(encoding="utf-8")
            assert hashlib.sha256(source.encode()).hexdigest() == expected, ("source drift", name)

    def pixels(name):
        return np.array(Image.open(folder / (name + ".png")).convert("RGBA"))

    parity = {}
    for name in NORMAL_CASES:
        parity[name] = int(np.any(pixels(name) != pixels(name + "_baseline"), axis=2).sum())
        print(f"SINGLE_WINDOW_REV1_PIXEL_EQUAL resolution={receipt['resolution']} case={name} diff_pixels={parity[name]}")
    assert all(value == 0 for value in parity.values()), ("ordinary v1 parity", parity)

    single = pixels("transform_empty")
    dual = pixels("transform_v1_counterfactual")
    changed = np.any(single != dual, axis=2)
    window = receipt["score_window_rect"]
    pos, size = np.array(window["position"]), np.array(window["size"])
    board_size = size / np.array([787 / 1601, 346 / 897])
    origin = pos - board_size * [407 / 1601, 281 / 897]
    lo, hi = origin + board_size * [.14, .28] - 2, origin + board_size * [.86, .75] + 2
    yy, xx = np.mgrid[:single.shape[0], :single.shape[1]]
    mask = (xx >= lo[0]) & (xx <= hi[0]) & (yy >= lo[1]) & (yy <= hi[1])
    outside = int((changed & ~mask).sum())
    assert changed.sum() > 100 and outside == 0, ("transform chrome scope", changed.sum(), outside)
    output.mkdir(parents=True, exist_ok=True)
    bounds = tuple(np.floor(np.r_[pos - 4, pos + size + 4]).astype(int))
    for name in ("transform_empty", "legacy_round", "ember_5_2"):
        image = Image.open(folder / (name + ".png"))
        # Normal v1 spans both windows; retain the full board in its enlargement.
        crop = bounds if name == "transform_empty" else tuple(np.floor(np.r_[origin, origin + board_size]).astype(int))
        image = image.crop(crop)
        image.resize((image.width * 2, image.height * 2), Image.Resampling.NEAREST).save(output / (name + "_2x.png"))
    timeline = ["transform_before", "transform_0.000", "transform_0.075", "transform_0.150", "transform_0.350", "transform_1.740"]
    frames = [Image.open(folder / (name + ".png")).convert("RGB") for name in timeline]
    frames[0].save(output / "transform_boundary.gif", save_all=True, append_images=frames[1:], duration=[450, 75, 75, 200, 600, 750], loop=0)
    result = dict(folder=str(folder), resolution=receipt["resolution"], parity=parity,
                  transform_chrome_changed_pixels=int(changed.sum()), transform_outside_mask_pixels=outside,
                  chrome_texture_steps_before=1, chrome_texture_steps_after=2)
    (output / "pixel_metrics.json").write_text(json.dumps(result, indent=2), encoding="utf-8")
    return result


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--folders", nargs="+", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--allow-old-sources", action="store_true", help="Inspect preserved receipts only; never current acceptance")
    args = parser.parse_args()
    results = [analyze(folder, args.output / folder.name, args.allow_old_sources) for folder in args.folders]
    (args.output / "pixel_metrics.json").write_text(json.dumps(results, indent=2), encoding="utf-8")
    print(f"SINGLE_WINDOW_REV1_PIXEL_QA_OK runs={len(results)} ordinary_diff_pixels=0 transform_outside_mask_pixels=0")


if __name__ == "__main__":
    main()
