"""MI-A: deterministic white-to-alpha extraction; never generates/repaints ink."""
from pathlib import Path
import hashlib
import json

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as ndi

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "references/hwangyeokjeon_ink_cloud_user_source_2048.jpg"
EXPECTED_SHA256 = "f336dd800c3ae007bd731be3e7a41fc8dcc2e228b44e6bcbd52045f59d87b603"


def smoothstep(value):
    value = np.clip(value, 0.0, 1.0)
    return value * value * (3.0 - 2.0 * value)


def main():
    assert hashlib.sha256(SOURCE.read_bytes()).hexdigest() == EXPECTED_SHA256
    original = Image.open(SOURCE).convert("RGB")
    assert original.size == (2048, 2048)
    rgb = np.asarray(original, dtype=np.float32)
    # Max channel suppresses cream-colored paper fibers without retaining a
    # white RGB matte. Dark neutral ink remains an optical-density signal.
    darkness = 255.0 - rgb.max(axis=2)
    # This is a spatial paper/noise guide, NOT a binary output alpha. Every
    # confident ink pixel is retained, including one-pixel isolated droplets.
    # No area filter, crop, erosion, blur, or resampling touches the drawing.
    confident_ink = darkness >= 175.0
    distance = ndi.distance_transform_edt(~confident_ink)
    support = 1.0 - smoothstep((distance - 3.0) / 17.0)
    # Continuous soft toe suppresses JPEG/paper noise; the 3..20 transition is
    # smooth. Stains and feathered boundaries retain their intermediate alpha.
    density = np.maximum(darkness - 3.0, 0.0) / (255.0 - 26.0 - 3.0)
    density *= smoothstep((darkness - 3.0) / 17.0)
    alpha = np.rint(255.0 * np.clip(density * support, 0.0, 1.0)).astype(np.uint8)
    rgba = np.full((2048, 2048, 4), 26, dtype=np.uint8)
    rgba[:, :, 3] = alpha
    motif = Image.fromarray(rgba)
    candidate = ROOT / "candidate"
    qa = ROOT / "qa"
    candidate.mkdir(exist_ok=True)
    qa.mkdir(exist_ok=True)
    motif.save(candidate / "ink_cloud_motif_alpha_2048.png")

    previews = {}
    for name, color in (("light", "#F7F2E7"), ("dark", "#39424D")):
        background = Image.new("RGBA", motif.size, color)
        preview = Image.alpha_composite(background, motif).convert("RGB")
        preview.save(qa / f"mi_a_on_{name}_2048.png")
        previews[name] = preview

    # Native-pixel comparison crops include the central dry-brush spiral,
    # connected splatter, and detached droplets. Crops are QA only.
    crops = (("DRY BRUSH / SPIRAL", (914, 854, 1254, 1134)),
             ("SPLATTER / DETACHED DROPS", (1060, 1150, 1400, 1430)))
    board = Image.new("RGB", (2040, 1180), "#20252B")
    draw = ImageDraw.Draw(board)
    for row, (label, box) in enumerate(crops):
        for col, (name, picture) in enumerate((("SOURCE", original),
                                               ("LIGHT", previews["light"]),
                                               ("DARK", previews["dark"]))):
            x, y = col * 680, row * 590
            draw.text((x + 14, y + 10), f"{label} | {name} | 2x nearest", fill="white")
            board.paste(picture.crop(box).resize((680, 560), Image.Resampling.NEAREST), (x, y + 30))
    board.save(qa / "mi_a_edge_and_droplet_detail_2x.png")

    _, components = ndi.label(confident_ink, structure=np.ones((3, 3)))
    facts = {
        "source_sha256": EXPECTED_SHA256,
        "size": list(motif.size), "mode": motif.mode,
        "alpha_bbox_exclusive": list(motif.getbbox()),
        "alpha_levels": int(np.unique(alpha).size),
        "partially_transparent_pixels": int(((alpha > 0) & (alpha < 255)).sum()),
        "confident_ink_components_8_connected": components,
        "confident_ink_pixels": int(confident_ink.sum()),
        "lost_confident_ink_pixels": int((confident_ink & (alpha == 0)).sum()),
        "nonzero_alpha_canvas_border": int(np.count_nonzero(np.concatenate((alpha[0], alpha[-1], alpha[:, 0], alpha[:, -1])))),
        "rgb_everywhere": [26, 26, 26],
        "note": "Component count is a source-derived preservation check, not semantic proof for every faint mark; inspect detail board. No crop or connected-component size rejection."
    }
    assert facts["lost_confident_ink_pixels"] == 0
    assert facts["nonzero_alpha_canvas_border"] == 0
    assert facts["alpha_levels"] > 200
    (qa / "mi_a_metrics.json").write_text(json.dumps(facts, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(facts, indent=2))
    print("MI-A extraction: PASS")


if __name__ == "__main__":
    main()
