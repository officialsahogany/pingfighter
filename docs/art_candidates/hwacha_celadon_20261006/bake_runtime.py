"""Bake the celadon 화차 runtime textures (3 px per game unit = 1:1 at 3840x2160).

Inputs: clean/*_clean.png (AutoSprite background removal + hole restore, see clean_parts.py).
Outputs (OUT_DIR):
  blacksmith_hwacha_cart_v1.png        cart, drawn behind the launcher's lower part
  blacksmith_hwacha_launcher_v1.png    tube bundle, rotates about PIVOT_LOCAL toward the boss
  blacksmith_hwacha_arrow_v1.png       신기전 missile, nose toward +x
  blacksmith_hwacha_assembled_v1.png   cart + upright launcher (construction ghost/fill, build HUD icon)
  blacksmith_hwacha_cart_sheen_v1.png      SHEEN_FRAMES glaze glints side by side (white, alpha = band x glaze)
  blacksmith_hwacha_launcher_sheen_v1.png  same for the launcher
Prints the game-unit layout constants the renderer uses.

  py -3 bake_runtime.py [OUT_DIR]
"""
import json
import math
import sys

from PIL import Image, ImageFilter

PX = 3.0
PAD = 2
CART_WIDTH = 42.0
LAUNCHER_HEIGHT = 38.0
ARROW_LENGTH = 46.0
# Launcher pivot at 75% of its height (hidden behind the cart's rear panel), cart-space pivot height.
LAUNCHER_PIVOT_RATIO = 0.75
PIVOT_HEIGHT = 31.0
SHEEN_FRAMES = 12


def resize_rgba(image, size):
    premultiplied = image.convert("RGBa").resize(size, Image.LANCZOS)
    result = premultiplied.convert("RGBA")
    rgb = result.convert("RGB").filter(ImageFilter.UnsharpMask(radius=1.0, percent=55, threshold=2))
    rgb.putalpha(result.getchannel("A"))
    return rgb


def pad(image):
    padded = Image.new("RGBA", (image.width + PAD * 2, image.height + PAD * 2), (0, 0, 0, 0))
    padded.alpha_composite(image, (PAD, PAD))
    return padded


def grade_celadon(image):
    """Deepen only the jade glaze (hue 90-200 deg): saturation x1.22, value x0.95. Gold, white inlay and ink stay."""
    hsv = image.convert("RGB").convert("HSV")
    h_band, s_band, v_band = hsv.split()
    h_data = h_band.load()
    s_data = s_band.load()
    v_data = v_band.load()
    for y in range(image.height):
        for x in range(image.width):
            hue = h_data[x, y] * 360.0 / 255.0
            if 90.0 <= hue <= 200.0 and s_data[x, y] > 18:
                s_data[x, y] = min(255, int(s_data[x, y] * 1.22))
                v_data[x, y] = int(v_data[x, y] * 0.95)
    graded = Image.merge("HSV", (h_band, s_band, v_band)).convert("RGB")
    graded.putalpha(image.getchannel("A"))
    return graded


def ink_outline(image, width_px):
    """Close the silhouette with a soft dark ink rim behind the sprite (art direction: ink outline)."""
    alpha = image.getchannel("A")
    grown = alpha
    for _step in range(width_px):
        grown = grown.filter(ImageFilter.MaxFilter(3))
    rim = Image.new("RGBA", image.size, (30, 36, 40, 0))
    rim.putalpha(grown.filter(ImageFilter.GaussianBlur(0.45)))
    rim.alpha_composite(image)
    return rim


def bake_sheen(image):
    """White glints sweeping top-left -> bottom-right, limited to bright glaze (not the ink outline)."""
    width, height = image.size
    source = image.load()
    atlas = Image.new("RGBA", (width * SHEEN_FRAMES, height), (0, 0, 0, 0))
    out = atlas.load()
    diagonal = float(width + height)
    for frame in range(SHEEN_FRAMES):
        center = -0.25 + 1.5 * frame / float(SHEEN_FRAMES - 1)
        for y in range(height):
            for x in range(width):
                r, g, b, a = source[x, y]
                if a == 0:
                    continue
                luma = (0.299 * r + 0.587 * g + 0.114 * b) / 255.0
                glaze = min(1.0, max(0.0, (luma - 0.38) / 0.24))
                t = (x + y) / diagonal
                distance = abs(t - center) / 0.13
                band = math.cos(min(1.0, distance) * math.pi * 0.5) ** 2
                value = int(round(a * glaze * band * 0.92))
                if value > 0:
                    out[frame * width + x, y] = (240, 255, 248, value)
    return atlas


def main():
    out_dir = sys.argv[1] if len(sys.argv) > 1 else "runtime_v1"
    import os

    os.makedirs(out_dir, exist_ok=True)
    cart_src = Image.open("clean/cart_clean.png").convert("RGBA")
    launcher_src = Image.open("clean/launcher_clean.png").convert("RGBA")
    arrow_src = Image.open("clean/arrow_clean.png").convert("RGBA")

    cart_px = (round(CART_WIDTH * PX), round(CART_WIDTH * PX * cart_src.height / cart_src.width))
    launcher_px = (round(LAUNCHER_HEIGHT * PX * launcher_src.width / launcher_src.height), round(LAUNCHER_HEIGHT * PX))
    arrow_px = (round(ARROW_LENGTH * PX), round(ARROW_LENGTH * PX * arrow_src.height / arrow_src.width))
    cart = ink_outline(pad(grade_celadon(resize_rgba(cart_src, cart_px))), 2)
    launcher = ink_outline(pad(grade_celadon(resize_rgba(launcher_src, launcher_px))), 2)
    arrow = ink_outline(pad(grade_celadon(resize_rgba(arrow_src, arrow_px))), 1)

    # Layout in game units. Cart quad: midbottom of the content at the turret rect midbottom.
    cart_rect = [-cart.width / PX * 0.5, -(cart_px[1] + PAD) / PX, cart.width / PX, cart.height / PX]
    pivot_local_px = (launcher.width * 0.5, PAD + launcher_px[1] * LAUNCHER_PIVOT_RATIO)
    launcher_rect = [-pivot_local_px[0] / PX, -pivot_local_px[1] / PX, launcher.width / PX, launcher.height / PX]
    arrow_rect = [-(PAD + arrow_px[0] * 0.5) / PX, -arrow.height / PX * 0.5, arrow.width / PX, arrow.height / PX]

    # Assembled: launcher upright behind the cart, same layout as the runtime turret aiming straight up.
    top_units = PIVOT_HEIGHT + pivot_local_px[1] / PX
    left_units = cart.width / PX * 0.5
    assembled = Image.new("RGBA", (cart.width, int(math.ceil(top_units * PX)) + PAD), (0, 0, 0, 0))
    origin = (left_units * PX, top_units * PX)  # turret midbottom in assembled pixels
    launcher_pos = (
        round(origin[0] + launcher_rect[0] * PX),
        round(origin[1] - PIVOT_HEIGHT * PX + launcher_rect[1] * PX),
    )
    assembled.alpha_composite(launcher, launcher_pos)
    cart_pos = (round(origin[0] + cart_rect[0] * PX), round(origin[1] + cart_rect[1] * PX))
    assembled.alpha_composite(cart, cart_pos)
    assembled_rect = [-origin[0] / PX, -origin[1] / PX, assembled.width / PX, assembled.height / PX]

    cart.save(os.path.join(out_dir, "blacksmith_hwacha_cart_v1.png"))
    launcher.save(os.path.join(out_dir, "blacksmith_hwacha_launcher_v1.png"))
    arrow.save(os.path.join(out_dir, "blacksmith_hwacha_arrow_v1.png"))
    assembled.save(os.path.join(out_dir, "blacksmith_hwacha_assembled_v1.png"))
    bake_sheen(cart).save(os.path.join(out_dir, "blacksmith_hwacha_cart_sheen_v1.png"))
    bake_sheen(launcher).save(os.path.join(out_dir, "blacksmith_hwacha_launcher_sheen_v1.png"))

    # Muzzle: just past the tube mouths (gold rims ~20% below the arrow tips).
    layout = {
        "px_per_unit": PX,
        "cart_rect": cart_rect,
        "launcher_rect": launcher_rect,
        "arrow_rect": arrow_rect,
        "assembled_rect": assembled_rect,
        "pivot_height": PIVOT_HEIGHT,
        "launcher_tip_from_pivot": pivot_local_px[1] / PX - PAD / PX,
        "texture_px": {
            "cart": cart.size,
            "launcher": launcher.size,
            "arrow": arrow.size,
            "assembled": assembled.size,
        },
        "sheen_frames": SHEEN_FRAMES,
    }
    print(json.dumps(layout, indent=1))
    with open(os.path.join(out_dir, "layout.json"), "w", encoding="utf-8") as handle:
        json.dump(layout, handle, indent=1)


if __name__ == "__main__":
    main()
