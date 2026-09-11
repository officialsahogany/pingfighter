"""Read-only pixel inspection; never edits generated PNG pixels."""
from pathlib import Path
from PIL import Image
import hashlib, json

root = Path(__file__).resolve().parent
assets = root.parents[2] / 'godot/assets/ui/hud/fb24_d'
rows = []
for path in sorted(assets.glob('*_imagegen_v1.png')):
    im = Image.open(path)
    assert im.mode == 'RGBA', (path.name, im.mode)
    a = im.getchannel('A')
    w,h = im.size
    corners = [a.getpixel(p) for p in [(0,0),(w-1,0),(0,h-1),(w-1,h-1)]]
    bbox = a.getbbox()
    center = a.getpixel((w//2,h//2))
    checks = dict(corners_transparent=corners == [0]*4, center_opaque=center == 255,
        padded_bbox=bbox[0] > 0 and bbox[1] > 0 and bbox[2] < w and bbox[3] < h)
    rows.append(dict(file=path.name, size=[w,h], alpha_bbox=list(bbox), corners=corners,
        center_alpha=center, checks=checks, transparent_pixels=a.histogram()[0], opaque_pixels=a.histogram()[255],
        sha256=hashlib.sha256(path.read_bytes()).hexdigest(), bytes=path.stat().st_size))
(root/'asset_measurements.json').write_text(json.dumps(rows,indent=2)+'\n',encoding='utf-8')
fails=sum(not all(r['checks'].values()) for r in rows)
print('FB24_D_ASSET_CHECK PASS=%d FAIL=%d (RGBA, corners, padded bbox, opaque center)' % (len(rows)-fails,fails))
raise SystemExit(1 if fails else 0)
