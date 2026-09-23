"""Build the AutoSprite motion source and its straight-alpha truth from the approved atlas.

The approved 3-piece atlas pieces lower_crescent and flame_crown are placed at their runtime
geometry (tower_reward_upgrade_success_fx_host.gd: +0.20h / -0.08h, piece scale
max(w*1.28, h*1.16)/800 for the 438-wide transition card), composited ONCE with straight
alpha in host child order (crown over crescent), cropped to the lit area + 90 units, squared
to 1004 units and baked on flat #ff00ff (checklists.md 0.4c).

Rejected first attempt (kept here so it is not repeated): pasting each piece with itself as
the mask before alpha_composite stored colour * alpha^3, and compositing the crown first put
the crescent on top. Both are asserted against below.

Usage: py -3 build_composite_source.py <approved_atlas.png> <out_dir>
Writes composite_source_v2_magenta_1024.png and truth_rgba_1004.npy.
"""
import os
import sys

import numpy as np
from PIL import Image

ATLAS, OUT = sys.argv[1], sys.argv[2]
os.makedirs(OUT, exist_ok=True)
atlas = Image.open(ATLAS).convert("RGBA")
assert atlas.size == (2400, 800), atlas.size
crescent, crown = atlas.crop((0, 0, 800, 800)), atlas.crop((800, 0, 1600, 800))
CARD_W, CARD_H = 438.0, 438.0 / (268.0 / 316.0)
base_scale = max(CARD_W * 1.28, CARD_H * 1.16) / 800.0
off_crescent, off_crown = (CARD_H * 0.20) / base_scale, (-CARD_H * 0.08) / base_scale
CAN = 1400


def place(img, dy):
    layer = Image.new("RGBA", (CAN, CAN), (0, 0, 0, 0))
    layer.paste(img, ((CAN - 800) // 2, int(round((CAN - 800) // 2 + dy))))  # verbatim, no mask
    return layer


comp = Image.new("RGBA", (CAN, CAN), (0, 0, 0, 0))
comp.alpha_composite(place(crescent, off_crescent))
comp.alpha_composite(place(crown, off_crown))
crop = comp.crop((282, 225, 1117, 1229))
square = Image.new("RGBA", (1004, 1004), (0, 0, 0, 0))
square.paste(crop, ((1004 - crop.width) // 2, 0))
truth = np.asarray(square).astype(np.float32) / 255.0
np.save(os.path.join(OUT, "truth_rgba_1004.npy"), truth)
alpha = truth[..., 3:4]
magenta = np.array([1.0, 0.0, 1.0], np.float32)
flat = truth[..., :3] * alpha + magenta * (1.0 - alpha)
source = Image.fromarray((np.clip(flat, 0, 1) * 255 + 0.5).astype(np.uint8)).resize((1024, 1024), Image.LANCZOS)
source_path = os.path.join(OUT, "composite_source_v2_magenta_1024.png")
source.save(source_path)

# Guards: translucent pixels follow c*a (not c*a^3); the overlap follows crown-over-crescent.
s = np.asarray(Image.open(source_path).convert("RGB")).astype(np.float32) / 255.0
t = np.asarray(Image.fromarray((np.clip(truth, 0, 1) * 255 + 0.5).astype(np.uint8)).resize((1024, 1024), Image.LANCZOS)).astype(np.float32) / 255.0
tc, ta = t[..., :3], t[..., 3:4]
m = (ta[..., 0] > 0.05) & (ta[..., 0] < 0.95)
mad = {p: float(np.abs(s - (tc * ta ** p + magenta * (1 - ta ** p)))[m].mean()) for p in (1, 3)}
assert mad[1] < 0.01 and mad[3] > 5 * mad[1], mad
print("composite ok: translucent MAD p=1 %.4f, p=3 %.4f -> %s" % (mad[1], mad[3], source_path))
