"""Offline AutoSprite atlas inspection; never generates or interpolates art."""
import argparse
import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw


def inspect(root, name, seconds):
    source = Image.open(root / f"{name}_source.png").convert("RGBA")
    atlas = json.loads((root / f"{name}_atlas.json").read_text(encoding="utf-8-sig"))
    entries = list(atlas["frames"].values())
    frames = []
    metrics = []
    for i, entry in enumerate(entries):
        rect = entry.get("frame", entry)
        x, y, w, h = (rect[k] for k in ("x", "y", "w", "h"))
        assert x + w <= source.width and y + h <= source.height
        frame = source.crop((x, y, x + w, y + h))
        alpha = np.asarray(frame.getchannel("A"))
        edge = np.concatenate((alpha[0], alpha[-1], alpha[:, 0], alpha[:, -1]))
        metrics.append({"frame": i, "bbox": frame.getbbox(),
                        "edge_alpha_nonzero": int(np.count_nonzero(edge)),
                        "opaque_pixels": int(np.count_nonzero(alpha > 240))})
        frames.append(frame)
    cols = 5
    panel = 192
    sheet = Image.new("RGB", (cols * panel, ((len(frames) + cols - 1) // cols) * (panel + 20)), "#20252d")
    painter = ImageDraw.Draw(sheet)
    animation = []
    for i, frame in enumerate(frames):
        tile = Image.new("RGBA", (panel, panel), "#20252d")
        tile.alpha_composite(frame.resize((panel, panel), Image.Resampling.LANCZOS))
        x, y = (i % cols) * panel, (i // cols) * (panel + 20)
        sheet.paste(tile.convert("RGB"), (x, y + 20))
        painter.text((x + 6, y + 4), f"{i:02d}", fill="white")
        preview = Image.new("RGBA", frame.size, "#20252d")
        preview.alpha_composite(frame)
        animation.append(preview.convert("RGB"))
    sheet.save(root / f"{name}_contact.png")
    animation[0].save(root / f"{name}_preview.gif", save_all=True, append_images=animation[1:],
                      duration=round(seconds * 1000 / len(frames)), loop=0, disposal=2)
    report = {"name": name, "sheet_size": source.size, "frame_count": len(frames),
              "source_seconds": seconds, "frames": metrics,
              "edge_alpha_nonzero": sum(m["edge_alpha_nonzero"] for m in metrics)}
    (root / f"{name}_qa.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({k: v for k, v in report.items() if k != "frames"}))


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("name")
    parser.add_argument("--seconds", type=float, default=2.0)
    args = parser.parse_args()
    inspect(Path(__file__).resolve().parent, args.name, args.seconds)
