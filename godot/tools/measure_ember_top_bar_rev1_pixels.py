"""Measure real Vulkan flame columns against the unlit-socket control."""
import argparse
import json
from pathlib import Path

import numpy as np
from PIL import Image


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("captures", type=Path)
    args = parser.parse_args()
    output = args.captures.parent
    rows = []
    profiles = {}
    for size in ("1920x1080", "2560x1440", "3440x1440"):
        metadata = json.loads((args.captures / f"regions_{size}.json").read_text())
        for case, control in (("static_7_7", "unlit_7"), ("compressed_8", "unlit_12")):
            on_image = Image.open(args.captures / f"{case}_{size}.png").convert("RGB")
            on = np.asarray(on_image, dtype=np.float32)
            off = np.asarray(Image.open(args.captures / f"{control}_{size}.png").convert("RGB"), dtype=np.float32)
            assert on.shape == off.shape
            region = metadata[case]
            groove_top = region["groove_center_y"] - region["groove_height"] / 2
            groove_bottom = region["groove_center_y"] + region["groove_height"] / 2
            luminance = on @ np.array([0.2126, 0.7152, 0.0722])
            delta = luminance - off @ np.array([0.2126, 0.7152, 0.0722])
            for side in ("player", "boss"):
                data = region[side]
                column_mask = np.zeros(on.shape[1], dtype=bool)
                for cell in data["cells"][:data["current"]]:
                    column_mask[max(0, int(np.ceil(cell[0]))):int(np.floor(cell[2]))] = True
                red, green, blue = on.transpose(2, 0, 1)
                color = (blue > red + 8) & (green > red + 4) if side == "player" else (red > blue + 12) & (green > blue + 2)
                # 20/255 luminance increase over the same unlit sockets rejects
                # low-level time-driven pillar background changes, not flames.
                flame = color & (delta > 20) & column_mask[None, :]
                flame[int(np.ceil(groove_bottom)) + 2:] = False
                counts = flame.sum(axis=1)
                above_border = int(counts[:int(np.floor(region["board"][1]))].sum())
                above_groove = int(counts[:int(np.floor(groove_top))].sum())
                lit_pixels = int(counts.sum())
                lit_y = np.flatnonzero(counts)
                row = dict(size=size, case=case, side=side, groove_top=groove_top,
                           groove_bottom=groove_bottom, quad_top=data["quad_top"],
                           quad_bottom=data["quad_bottom"], flame_pixels=lit_pixels,
                           flame_pixel_top=int(lit_y.min()) if len(lit_y) else None,
                           above_border=above_border, above_groove=above_groove)
                rows.append(row)
                profiles[f"{size}/{case}/{side}"] = [
                    dict(y=y, flame_pixels=int(counts[y]), mean_luminance=float(luminance[y, column_mask].mean()),
                         mean_delta=float(delta[y, column_mask].mean()))
                    for y in range(int(np.ceil(groove_bottom)) + 1)
                ]
                assert lit_pixels > data["current"] * 5, row
                assert above_border == 0 and above_groove == 0, row
                assert data["quad_top"] >= groove_top and data["quad_bottom"] <= groove_bottom, row
            orb = region["boss_orb_rect"]
            plaque = region["right_plaque_rect"]
            overlap = max(0, min(orb[2], plaque[2]) - max(orb[0], plaque[0])) * max(0, min(orb[3], plaque[3]) - max(orb[1], plaque[1]))
            assert overlap > 0 and not region["right_plaque_visible"], (size, overlap)
            on_image.crop((0, 0, on.shape[1], int(orb[3]) + 20)).save(output / f"top_{case}_{size}.png")
            zoom = on_image.crop((int(orb[0]) - 60, 0, int(orb[2]) + 60, int(orb[3]) + 30))
            zoom.resize((720, round(zoom.height * 720 / zoom.width))).save(output / f"boss_zoom_{case}_{size}.png")
        for case in ("deduction", "left_skill_collision"):
            capture = Image.open(args.captures / f"{case}_{size}.png")
            region = metadata[case]
            capture.crop((0, 0, capture.width, int(region["boss_orb_rect"][3]) + 20)).save(output / f"top_{case}_{size}.png")
        assert not metadata["left_skill_collision"]["left_plaque_visible"]
    (output / "pixel_measurements.json").write_text(json.dumps(rows, indent=2) + "\n")
    (output / "flame_column_luminance_profiles.json").write_text(json.dumps(profiles, indent=2) + "\n")
    print(f"EMBER_REV1_PIXELS profiles={len(rows)} nonvacuous=PASS above_border=0 above_groove=0 quad_bounds=PASS boss_overlap=0")


if __name__ == "__main__":
    main()
