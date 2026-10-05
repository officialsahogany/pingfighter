"""Clean the AutoSprite background-removed 화차 parts.

1. Enclosed transparent holes (not connected to the image border) are restored from the raw draft at full
   alpha: AutoSprite's matte removed the white arrow fletching inside its ink outline.
   Holes larger than MAX_HOLE (true see-through gaps) are listed and left alone.
2. The near-opaque 254 plateau is snapped to 255 so the sprite does not read faintly see-through.
3. Report enclosed-hole stats so each restore is visible in the log.

  py -3 clean_parts.py
"""
from collections import deque

from PIL import Image

PARTS = {
    "cart": ("nobg/cart_nobg.png", "raw/cart_t2_07.png"),
    "launcher": ("nobg/launcher_nobg.png", "raw/launcher_t1_06.png"),
    "arrow": ("nobg/arrow_nobg.png", "raw/arrow_t1_11.png"),
}
ALPHA_EMPTY = 8
MAX_HOLE = 60000


def components(mask, width, height):
    """Label 4-connected True regions of a flat mask; return list of (pixels, touches_border)."""
    seen = bytearray(width * height)
    result = []
    for start in range(width * height):
        if not mask[start] or seen[start]:
            continue
        queue = deque([start])
        seen[start] = 1
        pixels = []
        border = False
        while queue:
            index = queue.popleft()
            pixels.append(index)
            x = index % width
            y = index // width
            if x == 0 or y == 0 or x == width - 1 or y == height - 1:
                border = True
            for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                if 0 <= nx < width and 0 <= ny < height:
                    other = ny * width + nx
                    if mask[other] and not seen[other]:
                        seen[other] = 1
                        queue.append(other)
        result.append((pixels, border))
    return result


def clean(name, nobg_path, raw_path):
    image = Image.open(nobg_path).convert("RGBA")
    raw = Image.open(raw_path).convert("RGBA")
    width, height = image.size
    alpha = list(image.getchannel("A").getdata())
    empty = [value <= ALPHA_EMPTY for value in alpha]
    pixels = image.load()
    raw_pixels = raw.load()
    restored = 0
    skipped = []
    for region, touches_border in components(empty, width, height):
        if touches_border:
            continue
        if len(region) > MAX_HOLE:
            skipped.append(len(region))
            continue
        # Restore the hole plus a 1px ring so the restored interior meets the outline without a seam.
        ring = set(region)
        for index in region:
            x = index % width
            y = index // width
            for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                if 0 <= nx < width and 0 <= ny < height:
                    ring.add(ny * width + nx)
        for index in ring:
            x = index % width
            y = index // width
            r, g, b, _a = raw_pixels[x, y]
            pixels[x, y] = (r, g, b, 255)
        restored += len(region)
    # Snap the matte plateau (252..254) to opaque.
    for y in range(height):
        for x in range(width):
            r, g, b, a = pixels[x, y]
            if 250 <= a < 255:
                pixels[x, y] = (r, g, b, 255)
    bbox = image.getchannel("A").point(lambda v: 255 if v > ALPHA_EMPTY else 0).getbbox()
    image = image.crop(bbox)
    image.save("clean/%s_clean.png" % name)
    print("%s: restored %d hole px, skipped holes %s, bbox %s -> %s" % (name, restored, skipped, bbox, image.size))


def main():
    import os

    os.makedirs("clean", exist_ok=True)
    for name, (nobg_path, raw_path) in PARTS.items():
        clean(name, nobg_path, raw_path)


if __name__ == "__main__":
    main()
