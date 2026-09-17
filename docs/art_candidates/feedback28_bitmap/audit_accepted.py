"""Audit approved bytes, import sidecars and recorded asset-only Godot gates."""
from pathlib import Path
import hashlib
import json
import re

from PIL import Image

ROOT = Path(__file__).resolve().parent
REPO = ROOT.parents[2]
EVIDENCE = ROOT / 'qa/accepted_3172_20260917100830054'
FILES = [
    ('smasher_nimbus_ride_manual_icon', 'sprites/perks', 'smasher_nimbus_ride_manual_icon.png', [256, 256], 'smasher_nimbus_ride_manual_icon_imagegen_v1.png'),
    ('scoreboard_defeat_skull', 'ui/hud', 'scoreboard_defeat_skull.png', [512, 512], 'scoreboard_defeat_skull_imagegen_v1.png'),
    ('samra_mansang', 'sprites/perks', 'samra_mansang_perk_icon.png', [128, 128], 'samramansang_mugong_icon_imagegen_v1.png'),
    ('samra_mansang', 'sprites/perks', 'samra_mansang_perk_icon_sheet.png', [1024, 128], None),
]


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


approved = json.loads((ROOT / 'qa/asset_qa.json').read_text(encoding='utf-8'))
approved_hashes = {Path(row['path']).name: row['sha256'] for row in approved['candidates']}
receipt = json.loads((EVIDENCE / 'receipt.json').read_text(encoding='utf-8-sig'))
assert receipt['status'] == 'asset_gates_passed'
entries = []
for runtime_id, folder, name, size, candidate in FILES:
    path = REPO / 'godot/assets' / folder / 'accepted/feedback28' / name
    image = Image.open(path)
    assert image.mode == 'RGBA' and list(image.size) == size
    digest = sha(path)
    if candidate:
        assert digest == approved_hashes[candidate] == sha(ROOT / 'candidates' / candidate), name
    sidecar = Path(str(path) + '.import')
    contents = sidecar.read_text(encoding='utf-8')
    source = 'res://' + path.relative_to(REPO / 'godot').as_posix()
    assert 'source_file="' + source + '"' in contents
    for setting in ('compress/mode=0', 'mipmaps/generate=false', 'process/fix_alpha_border=true', 'process/premult_alpha=false'):
        assert setting in contents, (name, setting)
    artifact = re.search(r'path="res://([^"\n]+\.ctex)"', contents).group(1)
    assert (REPO / 'godot' / artifact).is_file()
    entries.append({'runtime_id': runtime_id, 'path': source, 'size': size, 'sha256': digest,
                    'import_uid': re.search(r'uid="([^"]+)"', contents).group(1),
                    'import_sha256': sha(sidecar), 'imported_artifact_sha256': sha(REPO / 'godot' / artifact),
                    'matches_approved_static': candidate is not None})
motion = json.loads((ROOT / 'qa/samra_motion_qa.json').read_text(encoding='utf-8'))
assert motion['sheet_sha256'] == entries[-1]['sha256']
manifest = {
    'approved_candidate_commit': '5dadc450602a25c10b650fc705086a9dac807772',
    'branch_base': '53297a9ac511dd910cb7561dfaf69a569b53f704',
    'status': 'accepted_assets_ready_control_tower_review_pending', 'runtime_wiring': False,
    'assets': entries, 'sheet_grid': motion['production_grid'], 'sheet_frame_interval_msec': 250,
    'evidence_directory': EVIDENCE.relative_to(REPO).as_posix(),
    'asset_import_load_vulkan': 'passed', 'focused_warning_scan': 'passed',
    'negative_size_fixture': 'expected_red_exit_3',
    'full_headless_load': receipt['full_headless_load'],
    'full_headless_reason': receipt['full_headless_reason'],
    'full_headless_observed_first_cause': 'existing NanumSquareB.ttf .fontdata cache missing in isolated worktree',
    'production_game_screens_and_nightly': 'not_run',
}
(ROOT / 'accepted_manifest.json').write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
print('FEEDBACK28_PROMOTION_AUDIT passed assets=4 approved_static_hashes=3 lossless_imports=4')
