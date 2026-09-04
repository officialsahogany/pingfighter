from __future__ import annotations

from pathlib import Path

from PIL import Image


ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "candidate" / "guardian_hatch_modal_chrome_imagegen_c03_rev2_alpha.png"
OUTPUT = ROOT / "candidate" / "guardian_hatch_modal_chrome_imagegen_c03_rev2.png"


def main() -> None:
    image = Image.open(SOURCE).convert("RGBA")
    cleaned: list[tuple[int, int, int, int]] = []
    removed = 0
    for r, g, b, a in image.getdata():
        if a > 16 and r > 225 and b > 225 and g < 35:
            cleaned.append((r, g, b, 0))
            removed += 1
        else:
            cleaned.append((r, g, b, a))
    image.putdata(cleaned)
    image.save(OUTPUT)
    print(f"ok removed_visible_magenta_pixels={removed} output={OUTPUT}")


if __name__ == "__main__":
    main()
