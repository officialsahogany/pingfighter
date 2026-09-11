"""Measure the F2 neutral seams in the 2020x1246 Vulkan captures."""
import argparse
import json
from pathlib import Path

import cv2
import numpy as np


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("capture_directory", type=Path)
    args = parser.parse_args()
    folder = args.capture_directory
    idle = cv2.imread(str(folder / "serin_idle_neutral.png"))
    assert idle is not None and idle.shape[:2] == (1246, 2020)
    rois = {
        "face": (835, 298, 135, 110),
        "hair": (855, 215, 125, 82),
        "torso": (794, 503, 111, 139),
        "hip": (875, 690, 70, 110),
        "dagger": (615, 264, 105, 124),
    }
    baseline = cv2.cvtColor(idle, cv2.COLOR_BGR2GRAY)
    result = {}
    panels = [idle]
    for filename in ("serin_confirm_first_unblended", "serin_confirm_f96"):
        capture = cv2.imread(str(folder / (filename + ".png")))
        assert capture is not None and capture.shape == idle.shape
        panels.append(capture)
        gray = cv2.cvtColor(capture, cv2.COLOR_BGR2GRAY)
        result[filename] = {}
        for name, (x, y, width, height) in rois.items():
            template = baseline[y:y + height, x:x + width]
            window = gray[y - 16:y + height + 16, x - 16:x + width + 16]
            scores = cv2.matchTemplate(window, template, cv2.TM_CCOEFF_NORMED)
            _, correlation, _, location = cv2.minMaxLoc(scores)
            dx, dy = location[0] - 16, location[1] - 16
            result[filename][name] = {
                "dx": dx, "dy": dy, "correlation": round(correlation, 5),
                "pass": dx * dx + dy * dy <= 4 and correlation >= 0.65,
            }
    result["status"] = "PASS" if all(
        roi["pass"] for seam in result.values() for roi in seam.values()
    ) else "FAIL"
    # Unscaled runtime crops retain the actual pixel spacing for review.
    contact = np.zeros((800, 625 * 3, 3), dtype=np.uint8)
    for index, (capture, label) in enumerate(zip(
        panels, ("IDLE NEUTRAL", "CONFIRM F0 - NO BLEND", "CONFIRM F96 - NEUTRAL RETURN")
    )):
        contact[40:786, index * 625:(index + 1) * 625] = capture[170:916, 590:1215]
        cv2.putText(contact, label, (index * 625 + 12, 26), cv2.FONT_HERSHEY_SIMPLEX, 0.65, (255, 255, 255), 1)
    assert cv2.imwrite(str(folder / "serin_seam_comparison_1x.png"), contact)
    (folder / "pixel_seam.json").write_text(json.dumps(result, indent=2), encoding="utf-8")
    print(json.dumps(result, indent=2))
    raise SystemExit(0 if result["status"] == "PASS" else 1)


if __name__ == "__main__":
    main()
