"""Verify accepted emblem pixels, alpha bounds, checksums and import settings."""
import argparse
import hashlib
import json
from pathlib import Path
from PIL import Image

R2_V2 = set('''fan_throw patrol_guards tear_shower curse_chest hongryun_inferno stage6_super stage7_clone
fan_wind sanjeok_club_strike water_cannon web_rescue friend_moles monkey_wild_roar mirror_world size_shift
rabbit_projectile biyeon_crosswind biyeon_leaf_blades ure_triple_thunder ure_drum_counter mukhyeon_mirror_gate
mukhyeon_shard_rain mukhyeon_tempered_hit danhong_ash_mark danhong_samjae_burn stage6_tetro_drop stage6_wall
stage7_superspeed'''.split())


def check_alpha_center(alpha):
    ordinary = alpha.getbbox()
    visible = alpha.point(lambda value: 255 if value > 12 else 0).getbbox()
    assert ordinary and visible, 'empty alpha'
    delta = [abs((ordinary[i] + ordinary[i+2] - visible[i] - visible[i+2]) / 2) for i in (0, 1)]
    assert max(delta) <= 2, ('alpha center', delta)
    return delta


def check_version(key, entry):
    version = 'v2' if key in R2_V2 else 'v1'
    assert entry['file'] == f'boss_skill_emblem_{key}_imagegen_{version}.png', (key, 'R2 selected version')
    return version


def reverse_checks():
    alpha = Image.new('L', (256, 256), 0)
    alpha.paste(255, (80, 32, 176, 224))
    check_alpha_center(alpha)
    alpha.putpixel((1, 128), 5)
    try:
        check_alpha_center(alpha)
    except AssertionError:
        pass
    else:
        raise AssertionError('faint overspray was not rejected')
    try:
        check_version('speed_defense', {'file': 'boss_skill_emblem_speed_defense_imagegen_v2.png'})
    except AssertionError:
        pass
    else:
        raise AssertionError('rejected C2 version was not rejected')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--project', type=Path, default=Path(__file__).resolve().parent.parent)
    parser.add_argument('--report', type=Path, required=True)
    args = parser.parse_args()
    folder = args.project / 'assets/sprites/hud/boss_skill_emblems'
    manifest = json.loads((folder / 'boss_skill_emblem_manifest.json').read_text(encoding='utf-8'))
    assets = manifest['assets']
    assert len(assets) == 55 and manifest['accepted_symbol_count'] == 54
    assert len(R2_V2) == 28 and manifest['selection_gate'] == 'R2'
    assert {p.name for p in folder.glob('*.png')} == {e['file'] for e in assets.values()}, 'exact 55 PNG files'
    assert {p.name for p in folder.glob('*.png.import')} == {e['file'] + '.import' for e in assets.values()}, 'exact 55 import sidecars'
    reverse_checks()
    stage_ids = [key for keys in manifest['stage_ids'].values() for key in keys]
    assert len(stage_ids) == len(set(stage_ids)) == 54
    assert set(stage_ids) == set(assets) - {'plate'}
    results = []
    for key, entry in assets.items():
        source = folder / entry['file']
        digest = hashlib.sha256(source.read_bytes()).hexdigest()
        assert digest == entry['sha256'], (key, 'checksum')
        assert entry['user_accepted'], (key, 'acceptance')
        with Image.open(source) as image:
            assert image.mode == 'RGBA', (key, 'RGBA')
            assert image.size == ((192, 256) if key == 'plate' else (256, 256)), (key, 'size')
            alpha = image.getchannel('A')
            x0, y0, x1, y1 = alpha.getbbox()
            bounds = [x0, y0, x1-x0, y1-y0]
            assert bounds == entry['alpha_bbox'], (key, 'alpha bounds')
            assert 0 < x0 < x1 < image.width and 0 < y0 < y1 < image.height, (key, 'transparent border')
            assert alpha.getextrema() == (0, 255), (key, 'transparent and opaque pixels')
            assert all(alpha.getpixel(p) == 0 for p in [(0, 0), (image.width-1, 0),
                       (0, image.height-1), (image.width-1, image.height-1)]), (key, 'corners')
            delta = check_alpha_center(alpha) if key != 'plate' else None
            version = check_version(key, entry)
            if key != 'plate':
                assert delta == entry['alpha_center_delta_0_vs_12']
                assert entry['version'] == version
                if version == 'v2':
                    assert sum(alpha.histogram()[1:13]) == 0, (key, 'faint alpha cleanup')
        sidecar = Path(str(source) + '.import').read_text(encoding='utf-8')
        assert '\ncompress/mode=0\n' in sidecar, (key, 'lossless')
        assert '\nmipmaps/generate=true\n' in sidecar, (key, 'mipmaps')
        results.append({'id': key, 'version': version, 'sha256': digest, 'alpha_bbox': bounds, 'alpha_center_delta': delta})
    report = {'status': 'passed', 'symbols': 54, 'plates': 1,
              'source_candidate_commit': manifest['source_candidate_commit'],
              'runtime_base_commit': manifest['runtime_base_commit'], 'assets': results,
              'selected_versions': {'v1': 26, 'v2': 28}, 'alpha_center_passed': 54,
              'negative_checks': ['faint_overspray_rejected', 'reverted_v2_rejected']}
    args.report.parent.mkdir(parents=True, exist_ok=True)
    args.report.write_text(json.dumps(report, indent=2) + '\n', encoding='utf-8')
    print('BOSS_SKILL_EMBLEMS_SOURCE_SEAL_OK symbols=54 plate=1 v1=26 v2=28 sha256=55 alpha_center=54 lossless_mipmaps=55 reverse=2')


if __name__ == '__main__':
    main()
