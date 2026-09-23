"""Deterministic prep for the tower reward upgrade-success flame motion sheet (v2).

Input : AutoSprite animate_asset RAW video (640x640, 24 fps, 49 frames, H.264 4:2:0) of
        the approved 3-piece flame (lower_crescent under flame_crown, single straight
        alpha) composited at runtime geometry and baked on flat #ff00ff
        (checklists.md 0.4c: baked chroma + raw video + physical unmix).
Truth : the same composite kept as straight RGBA (truth_rgba_1004.npy).
Output: straight-alpha RGBA flipbook, one fixed transform for every cell,
        Real-ESRGAN x2 (realesr-animevideov3) then a sharp downscale.
Every source pixel is AutoSprite-derived; nothing is painted or interpolated.

Native frames MUST be decoded with interpolated chroma:
    ffmpeg -i <video> -vsync 0 -sws_flags spline+accurate_rnd+full_chroma_int+full_chroma_inp
           -pix_fmt rgb24 <native_frames_dir>/f%02d.png
The key signal min(R,B)-G cancels luma, so it reads chroma only. A plain `-pix_fmt rgb24`
decode repeats each 4:2:0 chroma sample over a 2x2 block, and the unmixed alpha inherits
that staircase (stepped hole edges over the bright card in the first runtime sheet,
B6A3B906...). The script refuses frames that still carry the 2x2 signature.

Usage: py -3 prepare_upgrade_flame_motion_sheet.py <native_frames_dir> <truth_rgba_1004.npy>
                                                    <realesrgan_exe> <out_dir>
"""
import hashlib
import json
import os
import subprocess
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

NATIVE_DIR, TRUTH_NPY, ESRGAN_EXE, OUT_DIR = sys.argv[1:5]
os.makedirs(OUT_DIR, exist_ok=True)

STRIDE = 2                          # native 24 fps -> every 2nd frame, played at 24 fps (2x)
FRAME_COUNT = 24
GRID = (6, 4)
TARGET_CONTENT_W = 560              # union content width after the final downscale
MARGIN_1280 = 40
ALPHA_FLOOR = 1.0 / 255.0
OPAQUE_DOM = 5.0 / 255.0            # dom <= this -> fully opaque (0.4c)
BG_DOM_MIN = 150.0 / 255.0          # background sample: dom > this (0.4c)
# The plain 0.4c unmix over-estimates partial alpha on this warm palette: flame colours
# have negative magenta dominance (B < G), so a = 1 - dom/dom_bg reads a*(1 - dom_F/dom_bg).
# Calibrated on native frame 0 against the straight-alpha truth (bins 0.02-0.3 / 0.3-0.6 /
# 0.6-0.9 read 1.106 / 1.135 / 1.097 uncorrected, 1.002 / 1.034 / 1.043 at 1.10). A palette-
# prior unmix was tried and rejected: 63-95 small enclosed holes vs 7 in the truth.
ALPHA_BIAS = 1.10
# Composite geometry: card centre at (502, 475) inside the 1004-unit square that
# AutoSprite received as 1024 px and rendered as a 640 px video. 1 unit = 1 atlas px.
SQUARE_UNITS = 1004.0
CARD_CENTER_UNITS = (502.0, 475.0)
VIDEO_PX = 640.0
LUMA = np.array([0.2126, 0.7152, 0.0722], np.float32)
GRADE = (0.60, 0.35, 0.95)          # shader defaults (chroma_scale, gold_shift, gold_blue)


def load_rgb(path):
    return np.asarray(Image.open(path).convert("RGB")).astype(np.float32) / 255.0


def dom_magenta(rgb):
    return np.minimum(rgb[..., 0], rgb[..., 2]) - rgb[..., 1]


def grade(rgb):
    cs, gs, gb = GRADE
    luma = (rgb @ LUMA)[..., None]
    g = luma + (rgb - luma) * cs
    return np.clip(np.stack([g[..., 0], g[..., 1] + (g[..., 0] - g[..., 1]) * gs, g[..., 2] * gb], -1), 0, 1)


def bleed(rgb, a, body_threshold=0.5):
    body = a > body_threshold
    if not body.any():
        return rgb
    _, idx = ndimage.distance_transform_edt(~body, return_indices=True)
    out = rgb.copy()
    hole = a < body_threshold
    out[hole] = rgb[idx[0], idx[1]][hole]
    return out


def resize_premult(rgb, a, size):
    pm = rgb * a[..., None]
    ch = [np.asarray(Image.fromarray(np.ascontiguousarray(pm[..., c])).resize(size, Image.LANCZOS)) for c in range(3)]
    a2 = np.clip(np.asarray(Image.fromarray(np.ascontiguousarray(a)).resize(size, Image.LANCZOS)), 0, 1)
    rgb2 = np.clip(np.stack(ch, -1) / np.maximum(a2, 1e-4)[..., None], 0, 1)
    return rgb2, a2


native = sorted(f for f in os.listdir(NATIVE_DIR) if f.endswith(".png"))
frames = [load_rgb(os.path.join(NATIVE_DIR, f)) for f in native]
assert len(frames) == 49 and frames[0].shape == (640, 640, 3), (len(frames), frames[0].shape)


def chroma_block_signature(rgb):
    """Share of uniform 2x2 key-signal blocks on the chroma grid minus the share one pixel off it."""
    d = np.round(dom_magenta(rgb) * 255.0)

    def uniform(dd):
        h, w = dd.shape[0] // 2 * 2, dd.shape[1] // 2 * 2
        blk = dd[:h, :w].reshape(h // 2, 2, w // 2, 2)
        return float(((blk.max(axis=(1, 3)) - blk.min(axis=(1, 3))) <= 2).mean())

    return uniform(d) - uniform(d[1:, 1:])


# Plain rgb24 decode of this take: 0.33; interpolated chroma: 0.03.
CHROMA_BLOCK_MAX = 0.10
CHROMA_BLOCK_SIGNATURE = max(chroma_block_signature(f) for f in frames[::8])
print("chroma 2x2 block signature (on-grid minus off-grid uniform share): %.3f" % CHROMA_BLOCK_SIGNATURE)
assert CHROMA_BLOCK_SIGNATURE < CHROMA_BLOCK_MAX, (
    "native frames repeat 4:2:0 chroma over 2x2 blocks; re-decode with full_chroma_int (see docstring)")

# 0) background noise floor measured on the border (pure key colour)
border = np.concatenate([frames[0][:24].reshape(-1, 3), frames[0][-24:].reshape(-1, 3),
                         frames[0][:, :24].reshape(-1, 3), frames[0][:, -24:].reshape(-1, 3)])
bdom = dom_magenta(border)
print("border dom: median=%.4f p1=%.4f min=%.4f" % (np.median(bdom), np.percentile(bdom, 1), bdom.min()))


def key(rgb):
    """0.4c physical unmix against the per-frame key colour."""
    dom = dom_magenta(rgb)
    bgmask = dom > BG_DOM_MIN
    dom_bg = float(np.median(dom[bgmask]))
    bg = np.median(rgb[bgmask], axis=0)
    a = np.clip(1.0 - dom / dom_bg, 0.0, 1.0)
    a = np.where(a >= 0.999, 1.0, np.clip(a / ALPHA_BIAS, 0.0, 1.0))
    a[dom <= OPAQUE_DOM] = 1.0
    fg = np.clip((rgb - bg * (1.0 - a)[..., None]) / np.maximum(a, 1e-3)[..., None], 0.0, 1.0)
    return fg, a, dom_bg, bg


# measure the key noise on the outer ring only (guaranteed key colour); a dom > 150 mask
# also catches faint flame glow and pushed the drop threshold to 0.29 in the first run
fg0, a0, dom_bg0, bg0 = key(frames[0])
ring_mask = np.zeros((640, 640), bool)
ring_mask[:16] = True
ring_mask[-16:] = True
ring_mask[:, :16] = True
ring_mask[:, -16:] = True
noise_a = a0[ring_mask]
DROP_A = float(max(0.02, np.percentile(noise_a, 99.9) + 0.01))
print("key bg=%s dom_bg=%.4f  bg-noise alpha p99.9=%.4f -> drop below %.3f" % (np.round(bg0, 3), dom_bg0,
      np.percentile(noise_a, 99.9), DROP_A))


# Fixed crop window = the painted composition (truth alpha > 0.1 bbox at video scale) plus
# CROP_MARGIN_640. It comes from the approved geometry, not from the take, so transient
# sparks cannot inflate the cell and the card-space transform is deterministic.
# Inward edge feather (sprite-generation SKILL 2.3.1) relative to that window: wisps under
# the bowl and flying sparks dissolve over EDGE_FEATHER_PX instead of being cut at the cell
# edge. The painted body sits CROP_MARGIN_640 inside the window, deeper than the band.
CROP_MARGIN_640 = 32
EDGE_FEATHER_PX = 20.0
_truth_for_crop = np.load(TRUTH_NPY)
_ta640 = np.clip(np.asarray(Image.fromarray(np.ascontiguousarray(_truth_for_crop[..., 3])).resize((640, 640), Image.LANCZOS)), 0, 1)
_ty, _tx = np.where(_ta640 > 0.1)
CROP640 = (max(0, int(_tx.min()) - CROP_MARGIN_640), max(0, int(_ty.min()) - CROP_MARGIN_640),
           min(640, int(_tx.max()) + 1 + CROP_MARGIN_640), min(640, int(_ty.max()) + 1 + CROP_MARGIN_640))
_yy, _xx = np.mgrid[0:640, 0:640].astype(np.float32)
_d = np.minimum(np.minimum(_xx - CROP640[0], (CROP640[2] - 1) - _xx), np.minimum(_yy - CROP640[1], (CROP640[3] - 1) - _yy))
_t = np.clip(_d / EDGE_FEATHER_PX, 0.0, 1.0)
EDGE_FEATHER = _t * _t * _t * (_t * (_t * 6.0 - 15.0) + 10.0)   # smootherstep, 0 outside the window
print("crop window @640 (truth bbox + %d) = %s" % (CROP_MARGIN_640, CROP640))


def key_clean(rgb):
    fg, a, dom_bg, bg = key(rgb)
    a = a * EDGE_FEATHER
    a[a < DROP_A] = 0.0
    return fg, a, dom_bg


# 1) truth at video scale (premultiplied resize of the straight composite)
truth = np.load(TRUTH_NPY)
t_rgb, t_a = resize_premult(truth[..., :3], truth[..., 3], (640, 640))

# 1b) containment: the video may only move the painted flame, never add objects. Every
#     frame's alpha > 0.1 must stay inside the truth bbox (+24 px) and opaque coverage may
#     not swing more than 15 % from frame 0 (the rejected second take drew a literal moon
#     and crown from frame 13 on: coverage 27 % -> 35 %, alpha at every frame edge).
ty, tx = np.where(t_a > 0.1)
TB = (int(tx.min()) - 24, int(ty.min()) - 24, int(tx.max()) + 24, int(ty.max()) + 24)
cover0 = None
contain_fail = []
for i, fr in enumerate(frames):
    _, ai, _, _ = key(fr)
    ai[ai < DROP_A] = 0.0
    yy, xx = np.where(ai > 0.1)
    cover = float((ai > 0.5).mean())
    cover0 = cover if cover0 is None else cover0
    inside = np.zeros_like(ai, bool)
    inside[max(0, TB[1]):TB[3] + 1, max(0, TB[0]):TB[2] + 1] = True
    outside_mass = float(((ai > 0.1) & ~inside).mean())
    near_edge = bool((ai[:3] > 0.1).any() or (ai[-3:] > 0.1).any() or (ai[:, :3] > 0.1).any() or (ai[:, -3:] > 0.1).any())
    # small translucent wisps just outside the painted bbox are flame motion; a new object
    # moves the opaque coverage or puts real mass outside the box (or reaches the frame edge)
    if outside_mass > 0.01 or abs(cover - cover0) / cover0 > 0.15:
        contain_fail.append((i, round(outside_mass, 4), near_edge, round(cover, 4)))
print("containment: truth bbox+24=%s  failing native frames=%d" % (TB, len(contain_fail)))
if contain_fail:
    print("  first failures:", contain_fail[:6])
    raise SystemExit("REJECT TAKE: video adds or moves content outside the painted flame")

# 2) fixed colour transfer (Reinhard mean/std per channel, body pixels, ALL frames pooled)
picks_all = list(range(len(frames)))
body_px = []
for i in picks_all[::4]:
    fg, a, _ = key_clean(frames[i])
    body_px.append(fg[a > 0.9])
mv = np.concatenate(body_px)
tv = t_rgb[t_a > 0.9]
m_mu, m_sd = mv.mean(0), mv.std(0)
t_mu, t_sd = tv.mean(0), tv.std(0)
ratio = np.clip(t_sd / np.maximum(m_sd, 1e-6), 0.7, 1.4)
print("colour transfer: motion mu=%s sd=%s -> truth mu=%s sd=%s ratio=%s" % (
    np.round(m_mu, 4), np.round(m_sd, 4), np.round(t_mu, 4), np.round(t_sd, 4), np.round(ratio, 3)))


def transfer(fg):
    return np.clip((fg - m_mu) * ratio + t_mu, 0.0, 1.0)


# 3) gates on native frame 0 (geometrically identical to the truth)
f0, a0c, _ = key_clean(frames[0])
f0 = transfer(f0)
gates = {}
for lo, hi in ((0.02, 0.3), (0.3, 0.6), (0.6, 0.9)):
    m = (t_a >= lo) & (t_a < hi)
    gates["alpha_ratio_%.2f_%.2f" % (lo, hi)] = round(float(a0c[m].mean() / max(t_a[m].mean(), 1e-6)), 4)
dark_opaque = (t_a >= 0.95) & ((grade(t_rgb) @ LUMA) < 0.35)
gates["dark_opaque_translucent_pct"] = round(float((a0c[dark_opaque] < 0.7).mean() * 100.0), 3)


def small_holes(alpha):
    holes = alpha < 0.7
    lbl, n = ndimage.label(holes)
    border_ids = set(np.unique(np.concatenate([lbl[0], lbl[-1], lbl[:, 0], lbl[:, -1]])))
    sizes = ndimage.sum(np.ones_like(alpha), lbl, index=np.arange(1, n + 1))
    return int(sum(1 for i, s in enumerate(sizes, 1) if i not in border_ids and s <= 400 * (640.0 / 1004.0) ** 2))


rim = (t_a > 0.3) & (t_a < 0.9)
gates["rim_graded_value_ratio"] = round(float(grade(f0)[rim].max(-1).mean() / grade(t_rgb)[rim].max(-1).mean()), 4)
gates["small_holes_motion"] = small_holes(a0c)
gates["small_holes_truth"] = small_holes(t_a)
both = (a0c > 0.9) & (t_a > 0.9)
gates["frame0_body_mean_diff_255_info"] = [round(float(x) * 255.0, 2) for x in (f0[both].mean(0) - t_rgb[both].mean(0))]
gates["iou_alpha_0_5"] = round(float(((a0c > 0.5) & (t_a > 0.5)).sum() / max(1, ((a0c > 0.5) | (t_a > 0.5)).sum())), 4)
graded_err = np.abs((grade(f0) * a0c[..., None] + np.array([0.86, 0.82, 0.72]) * (1 - a0c[..., None]))
                    - (grade(t_rgb) * t_a[..., None] + np.array([0.86, 0.82, 0.72]) * (1 - t_a[..., None])))
gates["on_hanji_mean_err"] = round(float(graded_err[(t_a > 0.02) | (a0c > 0.02)].mean()), 4)
print("gates:", json.dumps(gates))
gate_fail = []
for kk in ("alpha_ratio_0.02_0.30", "alpha_ratio_0.30_0.60", "alpha_ratio_0.60_0.90"):
    if not 0.85 <= gates[kk] <= 1.15:
        gate_fail.append(kk)
if gates["dark_opaque_translucent_pct"] > 0.5:
    gate_fail.append("dark_opaque_translucent_pct")
if gates["small_holes_motion"] > gates["small_holes_truth"]:
    gate_fail.append("small_holes")
if not 0.90 <= gates["rim_graded_value_ratio"] <= 1.10:
    gate_fail.append("rim_graded_value_ratio")
if max(abs(float(x)) for x in (m_mu - t_mu)) > 0.10 or not all(0.8 <= float(x) <= 1.25 for x in ratio):
    gate_fail.append("colour_transfer_out_of_bounds")
gates["failed"] = gate_fail
print("GATES", "PASS" if not gate_fail else "FAIL " + ",".join(gate_fail))

# 4) choose the stride phase whose wrap is the smallest jump
best = None
for phase in range(STRIDE):
    picks = [phase + STRIDE * i for i in range(FRAME_COUNT)]
    if picks[-1] >= len(frames):
        continue
    lum = []
    for i in picks:
        fg, a, _ = key_clean(frames[i])
        lum.append((transfer(fg) @ LUMA) * a)
    steps = [float(np.abs(lum[k + 1] - lum[k]).mean()) for k in range(FRAME_COUNT - 1)]
    wrap = float(np.abs(lum[0] - lum[-1]).mean())
    r = wrap / float(np.mean(steps))
    if best is None or r < best[0]:
        best = (r, phase, picks)
_, phase, picks = best
print("phase=%d picks=%d..%d wrap/mean_step=%.2f" % (phase, picks[0], picks[-1], best[0]))

# 5) key + transfer + bleed -> Real-ESRGAN (RGB only), alpha kept separately
esr_in = os.path.join(OUT_DIR, "esrgan_in")
esr_out = os.path.join(OUT_DIR, "esrgan_out")
os.makedirs(esr_in, exist_ok=True)
os.makedirs(esr_out, exist_ok=True)
alphas = []
for n, i in enumerate(picks):
    fg, a, _ = key_clean(frames[i])
    fg = transfer(fg)
    alphas.append(a)
    Image.fromarray((np.clip(bleed(fg, a), 0, 1) * 255 + 0.5).astype(np.uint8)).save(os.path.join(esr_in, "%02d.png" % n))
subprocess.run([ESRGAN_EXE, "-i", esr_in, "-o", esr_out, "-n", "realesr-animevideov3", "-s", "2", "-f", "png",
                "-m", os.path.join(os.path.dirname(ESRGAN_EXE), "models")], check=True, capture_output=True)
big = []
for n in range(FRAME_COUNT):
    rgb = load_rgb(os.path.join(esr_out, "%02d.png" % n))
    assert rgb.shape == (1280, 1280, 3), rgb.shape
    a = np.clip(np.asarray(Image.fromarray(alphas[n]).resize((1280, 1280), Image.LANCZOS)), 0, 1).astype(np.float32)
    a[a < ALPHA_FLOOR] = 0.0
    big.append((rgb, a))

# 6) ONE fixed crop for all cells (union bbox + margin), never per-cell recentring
cx0, cy0, cx1, cy1 = CROP640[0] * 2, CROP640[1] * 2, CROP640[2] * 2, CROP640[3] * 2
ux0, uy0, ux1, uy1 = cx0 + 2 * CROP_MARGIN_640, cy0 + 2 * CROP_MARGIN_640, cx1 - 2 * CROP_MARGIN_640, cy1 - 2 * CROP_MARGIN_640
k = TARGET_CONTENT_W / float(ux1 - ux0)
cell_w = int(round((cx1 - cx0) * k / 4.0)) * 4
cell_h = int(round((cy1 - cy0) * k / 4.0)) * 4
kx, ky = cell_w / float(cx1 - cx0), cell_h / float(cy1 - cy0)
print("union@1280=(%d,%d,%d,%d) crop=(%d,%d,%d,%d) cell=%dx%d" % (ux0, uy0, ux1, uy1, cx0, cy0, cx1, cy1, cell_w, cell_h))
cols, rows = GRID
sheet = np.zeros((rows * cell_h, cols * cell_w, 4), np.float32)
for n, (rgb, a) in enumerate(big):
    st, a_s = resize_premult(rgb[cy0:cy1, cx0:cx1], a[cy0:cy1, cx0:cx1], (cell_w, cell_h))
    a_s = a_s.astype(np.float32)
    a_s[a_s < ALPHA_FLOOR] = 0.0
    st = bleed(st, a_s, 0.5)
    r, c = divmod(n, cols)
    sheet[r * cell_h:(r + 1) * cell_h, c * cell_w:(c + 1) * cell_w] = np.concatenate([st, a_s[..., None]], -1)
sheet8 = (np.clip(sheet, 0, 1) * 255 + 0.5).astype(np.uint8)
runtime_png = os.path.join(OUT_DIR, "sheet.png")
Image.fromarray(sheet8).save(runtime_png, optimize=True)

# 7) QA on the 8-bit result exactly as shipped (alpha > 0 like Image.get_used_rect)
q = sheet8.astype(np.float32) / 255.0
edge_alpha_max, corner_max, edge_touch, hard_perim, bboxes, hashes, lum = 0, 0, [], [], [], set(), []
for n in range(FRAME_COUNT):
    r, c = divmod(n, cols)
    blk = sheet8[r * cell_h:(r + 1) * cell_h, c * cell_w:(c + 1) * cell_w]
    a8 = blk[..., 3]
    ring = np.concatenate([a8[0, :], a8[-1, :], a8[:, 0], a8[:, -1]])
    edge_alpha_max = max(edge_alpha_max, int(ring.max()))
    if ring.max() > 0:
        edge_touch.append(n)
    corner_max = max(corner_max, int(max(a8[0, 0], a8[0, -1], a8[-1, 0], a8[-1, -1])))
    ys, xs = np.where(a8 > 0)
    x0, y0, x1, y1 = int(xs.min()), int(ys.min()), int(xs.max()), int(ys.max())
    bboxes.append((x0, y0, x1, y1))
    perim = np.concatenate([a8[y0, x0:x1 + 1], a8[y1, x0:x1 + 1], a8[y0:y1 + 1, x0], a8[y0:y1 + 1, x1]])
    hard_perim.append(float((perim > 180).mean() * 100.0))
    hashes.add(hashlib.sha256(blk.tobytes()).hexdigest())
    cq = q[r * cell_h:(r + 1) * cell_h, c * cell_w:(c + 1) * cell_w]
    lum.append((cq[..., :3] @ LUMA) * cq[..., 3])
steps = [float(np.abs(lum[i + 1] - lum[i]).mean()) for i in range(FRAME_COUNT - 1)]
wrap_final = float(np.abs(lum[0] - lum[-1]).mean())
min_margin = min(min(b[0], b[1], cell_w - 1 - b[2], cell_h - 1 - b[3]) for b in bboxes)
cxs = [(b[0] + b[2]) / 2 for b in bboxes]
cys = [(b[1] + b[3]) / 2 for b in bboxes]

# 8) card-space transform for the runtime host
upv = SQUARE_UNITS / VIDEO_PX
cc1280 = (CARD_CENTER_UNITS[0] / upv * 2.0, CARD_CENTER_UNITS[1] / upv * 2.0)
card_center_in_cell = ((cc1280[0] - cx0) * kx, (cc1280[1] - cy0) * ky)
qa = {
    "source_frames": {"native_count": 49, "native_fps": 24, "stride": STRIDE, "phase": phase, "picked_native_indices": picks,
                      "decode": "ffmpeg -vsync 0 -sws_flags spline+accurate_rnd+full_chroma_int+full_chroma_inp -pix_fmt rgb24",
                      "chroma_block_signature_max": round(CHROMA_BLOCK_SIGNATURE, 4), "chroma_block_limit": CHROMA_BLOCK_MAX},
    "key": {"kind": "magenta_physical_unmix_0.4c", "dom": "min(R,B)-G", "bg_dom_min": BG_DOM_MIN,
            "opaque_dom": OPAQUE_DOM, "alpha_bias": ALPHA_BIAS, "edge_feather_px_640": EDGE_FEATHER_PX, "drop_alpha_below": round(DROP_A, 4), "frame0_key_rgb": [round(float(x), 4) for x in bg0]},
    "colour_transfer": {"kind": "reinhard_mean_std_fixed_all_frames", "motion_mu": [round(float(x), 5) for x in m_mu],
                        "motion_sd": [round(float(x), 5) for x in m_sd], "truth_mu": [round(float(x), 5) for x in t_mu],
                        "truth_sd": [round(float(x), 5) for x in t_sd], "sd_ratio_clamped": [round(float(x), 4) for x in ratio]},
    "gates_frame0_vs_truth": gates,
    "esrgan": {"exe": "tools/realesrgan/realesrgan-ncnn-vulkan.exe", "model": "realesr-animevideov3", "scale": 2,
               "order": "key -> transfer -> alpha-bleed RGB -> ESRGAN RGB -> Lanczos alpha -> recombine"},
    "fixed_transform": {"union_bbox_1280": [ux0, uy0, ux1, uy1], "crop_1280": [cx0, cy0, cx1, cy1],
                        "scale_x": kx, "scale_y": ky, "per_cell_recentring": False,
                        "resize": "premultiplied_lanczos_then_unpremultiply"},
    "grid": {"cols": cols, "rows": rows, "frame_count": FRAME_COUNT, "cell_size": [cell_w, cell_h],
             "sheet_size": [cols * cell_w, rows * cell_h], "read_order": "row_major"},
    "card_space": {"card_center_in_cell": [round(card_center_in_cell[0], 3), round(card_center_in_cell[1], 3)],
                   "units_per_cell_px": [round((upv / 2.0) / kx, 6), round((upv / 2.0) / ky, 6)],
                   "unit": "approved 3-piece atlas pixel (800-px cell units)"},
    "qa": {"alpha_threshold": 0, "edge_alpha_max": edge_alpha_max, "edge_touch_frames": edge_touch,
           "corner_alpha_max": corner_max, "min_cell_margin_px": int(min_margin), "unique_frame_hashes": len(hashes),
           "bbox_center_drift_px": [round(max(cxs) - min(cxs), 2), round(max(cys) - min(cys), 2)],
           "hard_bbox_perimeter_pct": {"mean": round(float(np.mean(hard_perim)), 3), "max": round(float(np.max(hard_perim)), 3)},
           "adjacent_step_mean": round(float(np.mean(steps)), 5), "adjacent_step_max": round(float(np.max(steps)), 5),
           "loop_closure_mean_abs_diff": round(wrap_final, 5),
           "loop_closure_over_mean_step": round(wrap_final / float(np.mean(steps)), 3),
           "loop_closure_over_max_step": round(wrap_final / float(np.max(steps)), 3)},
    "runtime_sheet_sha256": hashlib.sha256(open(runtime_png, "rb").read()).hexdigest().upper(),
    "runtime_sheet_md5": hashlib.md5(open(runtime_png, "rb").read()).hexdigest(),
    "runtime_sheet_bytes": os.path.getsize(runtime_png),
}
with open(os.path.join(OUT_DIR, "prep_qa.json"), "w") as fh:
    json.dump(qa, fh, indent=2)
print(json.dumps(qa["grid"]))
print(json.dumps(qa["card_space"]))
print(json.dumps(qa["qa"]))
print("sheet sha256", qa["runtime_sheet_sha256"], qa["runtime_sheet_bytes"], "bytes")
