"""Copy approved NR-ART-1 bytes and measure their declared cells offline."""
from pathlib import Path
import hashlib
import importlib.util
import json
import shutil

ROOT = Path(__file__).resolve().parents[1]
ART = ROOT / 'docs/art_candidates/smasher_pixel_cloud_v2'
OUT = ROOT / 'godot/assets/sprites/smasher'
APPROVED = '8a41acf5e58421d07133410d2d1e339e89bfab00'
NAMES = {
    'idle': 'hanmiryang_pixel_idle_v2_4x2_160.png',
    'left': 'hanmiryang_pixel_left_v2_4x2_160.png',
    'right': 'hanmiryang_pixel_right_v2_4x2_160.png',
    'attack_left': 'hanmiryang_pixel_attack_left_v3_4x4_160.png',
    'attack_right': 'hanmiryang_pixel_attack_right_v4_4x4_160.png',
}


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main():
    from PIL import Image
    contract = json.loads((ART / 'candidate_contract.json').read_text(encoding='utf-8'))
    # Reuse the production alpha>0 measurement algorithm with explicit cells.
    generator = ROOT / 'tools/measure_player_sprite_body_insets.py'
    spec = importlib.util.spec_from_file_location('body_inset_measurement', generator)
    measure = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(measure)
    sheets = []
    for sheet in contract['sheets']:
        source = ART / sheet['candidate']
        target = OUT / NAMES[sheet['motion']]
        assert sha(source) == sheet['candidate_sha256'], source
        assert not target.exists() or sha(target) == sha(source), f'Collision: {target}'
        cols, rows, frames = sheet['grid']
        assert (cols, rows, frames) == ((4, 4, 16) if sheet['motion'].startswith('attack') else (4, 2, 8))
        with Image.open(source) as image:
            assert image.size == (cols * 160, rows * 160)
        if not target.exists():
            shutil.copyfile(source, target)
        assert sha(target) == sha(source)
        relative = 'assets/sprites/smasher/' + target.name
        # Explicit contract is authoritative; no inferred grid is accepted.
        measure.CELL_SIZE_OVERRIDES[relative] = (160, 160)
        metrics = measure.measure(str(target), relative)
        assert metrics['cols'] == cols and len(metrics['cells']) == frames
        assert min(v * 160 for pair in metrics['cells'] for v in pair) >= 4
        sheets.append({
            'motion': sheet['motion'], 'path': 'res://' + relative,
            'approved_candidate': sheet['candidate'], 'sha256': sha(target),
            'md5': hashlib.md5(target.read_bytes()).hexdigest(),
            'previous_path': 'res://assets/sprites/smasher/' + Path(sheet['reference']).name,
            'grid': sheet['grid'], 'cell': [160, 160], 'measurement': metrics,
        })
    receipt = {
        'status': 'approved_art_runtime_promotion_in_progress',
        'approved_art_commit': APPROVED,
        'measurement_generator_sha256': sha(generator),
        'alpha_floor': 0,
        'source_transform': 'none; byte-identical copy of approved rev4',
        'prewarm_owner': 'battle_resources -> BattleSmasherSpritePaths -> battle_texture_spec_store',
        'sheets': sheets,
    }
    (OUT / 'hanmiryang_pixel_cloud_v2_manifest.json').write_text(
        json.dumps(receipt, indent=2) + '\n', encoding='utf-8')
    for entry in sheets:
        print(entry['motion'], entry['grid'], entry['measurement']['anchor'], entry['measurement']['motion_px'])
    print('NR_ART1_COPY_MEASURE_PASS sheets=5 frames=56 approved_bytes_unchanged=true')


if __name__ == '__main__':
    main()
