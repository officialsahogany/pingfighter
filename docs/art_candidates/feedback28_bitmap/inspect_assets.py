"""Read-only PNG inspection; writes only the JSON QA receipt."""
from pathlib import Path
import hashlib
import json

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent
EXPECTED = {
    'smasher_nimbus_ride_manual_icon_imagegen_v1.png': 256,
    'scoreboard_defeat_skull_imagegen_v1.png': 512,
    'samramansang_mugong_icon_imagegen_v1.png': 128,
}


def inspect(path):
    with Image.open(path) as image:
        assert image.mode == 'RGBA', (path, image.mode)
        alpha = np.asarray(image)[:, :, 3]
        edge = np.concatenate((alpha[0], alpha[-1], alpha[:, 0], alpha[:, -1]))
        return {
            'path': path.relative_to(ROOT).as_posix(),
            'sha256': hashlib.sha256(path.read_bytes()).hexdigest(),
            'bytes': path.stat().st_size,
            'size': list(image.size),
            'mode': image.mode,
            'alpha_extrema': [int(alpha.min()), int(alpha.max())],
            'alpha_bbox': {str(t): Image.fromarray((alpha >= t).astype('uint8') * 255).getbbox()
                           for t in (1, 8, 32, 128, 250)},
            'alpha_positive_edge_pixels': int(np.count_nonzero(edge)),
            'transparent_corner_pixels': int(sum(alpha[y, x] == 0 for y, x in
                                                ((0, 0), (0, -1), (-1, 0), (-1, -1)))),
        }


sources = [inspect(p) for p in sorted((ROOT / 'source').glob('*.png'))]
references = [inspect(p) for p in sorted((ROOT / 'reference').glob('*.png'))]
candidates = [inspect(ROOT / 'candidates' / name) for name in EXPECTED]
for row in candidates:
    expected = EXPECTED[Path(row['path']).name]
    assert row['size'] == [expected, expected], row
    assert row['alpha_extrema'] == [0, 255], row
    assert row['alpha_positive_edge_pixels'] == 0, row
    assert row['transparent_corner_pixels'] == 4, row

receipt = {
    'status': 'asset_structure_green_user_approval_pending',
    'source_crop': 'none; entire source canvas scaled and padded',
    'sources': sources,
    'references': references,
    'candidates': candidates,
    'runtime_wiring': False,
    'accepted_promoted': False,
    'godot_import_verified': False,
    'vulkan_verified': False,
}
(ROOT / 'qa' / 'asset_qa.json').write_text(json.dumps(receipt, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
print('FEEDBACK28_ASSET_QA passed=3 rgba=3 sizes=3 transparent_corners=12 edge_pixels=0')
