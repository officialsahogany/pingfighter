"""Add empty camera margin before AutoSprite regeneration; no motion synthesis."""
from pathlib import Path
from PIL import Image

root = Path(__file__).resolve().parents[2]
source = root / 'docs/art_candidates/stage4_ure/source'
image = Image.open(source / 'ring_preview_v1.png').convert('RGB')
canvas = Image.new('RGB', (1536, 1536), image.getpixel((0, 0)))
canvas.paste(image, (256, 256))
canvas.save(source / 'ring_padded_v2.png')
