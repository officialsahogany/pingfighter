"""Pack reviewed AutoSprite frames using one fixed transform for the whole set."""
import hashlib
import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont


ROOT = Path(__file__).resolve().parent


def main():
    plan = json.loads((ROOT / "packing_plan.json").read_text(encoding="utf-8-sig"))
    out = ROOT / "prepared"
    out.mkdir(exist_ok=True)
    manifest = {"source": "AutoSprite MCP", "status": "prepared_candidate",
                "transform": "One fixed transform per motion; no per-frame recentering or interpolation",
                "sheets": []}
    overview = Image.new("RGB", (8 * 156, len(plan) * 180), "#20252d")
    draw = ImageDraw.Draw(overview)
    font = ImageFont.truetype("C:/Windows/Fonts/malgun.ttf", 15)
    labels = {"walk": "정면 이동", "idle": "대기", "attack": "방망이 공격", "dash": "대시", "stun": "기절", "victory": "승리", "defeat": "패배"}
    for row, item in enumerate(plan):
        state, name, indices = item["state"], item["source"], item["indices"]
        source = Image.open(ROOT / f"{name}_source.png").convert("RGBA")
        atlas = json.loads((ROOT / f"{name}_atlas.json").read_text(encoding="utf-8-sig"))
        entries = list(atlas["frames"].values())
        count = len(indices)
        cols, rows = (4, 4) if count == 16 else (3, 3)
        assert count in (8, 16)
        sheet = Image.new("RGBA", (cols * 256, rows * 256))
        playback = []
        for i, source_index in enumerate(indices):
            rect = entries[source_index].get("frame", entries[source_index])
            x, y, w, h = (rect[k] for k in ("x", "y", "w", "h"))
            assert (w, h) == (512, 512)
            raw = source.crop((x, y, x + w, y + h))
            scale, tx, ty = item.get("transform", [0.5, 0.0, 0.0])
            if [scale, tx, ty] == [0.5, 0.0, 0.0]:
                frame = raw.resize((256, 256), Image.Resampling.LANCZOS)
            else:
                frame = raw.transform((256, 256), Image.Transform.AFFINE,
                    (1 / scale, 0, -tx / scale, 0, 1 / scale, -ty / scale), Image.Resampling.BICUBIC)
            a = np.asarray(frame.getchannel("A"))
            assert not any(np.any(v) for v in [a[0], a[-1], a[:, 0], a[:, -1]]), (state, i, "clipped edge")
            sheet.alpha_composite(frame, ((i % cols) * 256, (i // cols) * 256))
            bg = Image.new("RGBA", (256, 256), "#20252d")
            bg.alpha_composite(frame)
            playback.append(bg.convert("RGB"))
            if i < 8:
                overview.paste(bg.resize((156, 156), Image.Resampling.LANCZOS).convert("RGB"), (i * 156, row * 180 + 24))
        filename = f"sanjeok_boss_{state}_{count}f_autosprite_v1.png"
        sheet.save(out / filename)
        interval = item["frame_duration_ms"]
        playback[0].save(out / f"{state}_preview.gif", save_all=True, append_images=playback[1:],
                          duration=interval, loop=0, disposal=2)
        draw.text((8, row * 180 + 3), labels[state], fill="white", font=font)
        manifest["sheets"].append({"state": state, "file": filename, "source": name,
            "source_indices": indices, "grid": [cols, rows], "frame_count": count,
            "cell_size": [256, 256], "frame_duration_ms": interval,
            "fixed_transform": item.get("transform", [0.5, 0.0, 0.0]),
            "sha256": hashlib.sha256((out / filename).read_bytes()).hexdigest()})
    overview.save(out / "overview.png")
    (out / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    print(f"Prepared {len(plan)} candidate sheets; zero cell-edge alpha")


if __name__ == "__main__":
    main()
