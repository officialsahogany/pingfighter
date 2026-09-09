"""Reproduce the SW-C source-cell boot-tip measurement; never edit assets."""
import hashlib
import json
from pathlib import Path

from PIL import Image


def main():
    root = Path(__file__).resolve().parents[3]
    measurements = []
    for side in ("right", "left"):
        path = root / f"godot/assets/sprites/characters/viper/viper_subculture_{side}_attack_sheet.png"
        image = Image.open(path).convert("RGBA")
        tips = []
        for y in range(108, 116):
            pixels = [x for x in range(160) if image.getpixel((x, y + 160))[3] >= 128]
            tips.append(max(pixels) if side == "right" else min(pixels))
        measurements.append({
            "path": path.relative_to(root).as_posix(),
            "sha256": hashlib.sha256(path.read_bytes()).hexdigest(),
            "grid": [4, 2, 8],
            "cell": [160, 160],
            "frame": 4,
            "pivot": [80, 112],
            "pivot_method": "visual inspection of hip/body axis in accepted source cell",
            "toe_x_rows_108_to_115": tips,
            "reach": abs(tips[4] - 80),
        })
    print(json.dumps(measurements, indent=2))


if __name__ == "__main__":
    main()
