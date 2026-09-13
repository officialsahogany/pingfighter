"""Admit a cold OFF baseline or compare a final ON/reverse pair, retaining all frames."""
import argparse
import json
import re
from pathlib import Path


def read_leg(root):
    receipt = json.loads((root / 'receipt.json').read_text(encoding='utf-8-sig'))
    result = json.loads((root / 'result.json').read_text(encoding='utf-8-sig'))
    rows = json.loads((root / 'transition_frames.json').read_text(encoding='utf8'))
    logs = list(root.glob('godot_*.log'))
    if len(logs) != 1:
        raise ValueError('Exactly one retained engine log is required')
    log = logs[0].read_text(encoding='utf8', errors='replace')
    checks = {
        'engine_complete': receipt.get('engine_exit') == 0 and result.get('reason') == 'complete',
        'admitted': receipt.get('performance_admitted') is True,
        'import_errors_zero': not receipt.get('errors'),
        'unchanged_sources': not receipt.get('source_changed'),
        'source_snapshot_present': bool(receipt.get('source_hashes')),
        'unchanged_full_asset_fixture': receipt.get('fixture_unchanged') is True,
        'project_shader_cache_cold': receipt.get('shader_cache_start_empty') is True,
        'display_sealed': result.get('display_seal', {}).get('ok') is True,
        'real_4k_fullscreen': result.get('display_seal', {}).get('framebuffer_size') == [3840, 2160]
                              and result.get('display_seal', {}).get('requested', {}).get('fullscreen') is True,
        'fresh_process_identity': result.get('process_id') == receipt.get('child_pid') and bool(receipt.get('child_start_utc')),
        'both_first_entries': sorted(r['to_stage'] for r in result.get('l1_transitions', [])) == [2, 3],
    }
    stages = {}
    for entry in result.get('l1_transitions', []):
        stage = entry['to_stage']
        frames = [r for r in rows if r['to_stage'] == stage]
        gaps = [r['gap_usec'] for r in frames]
        ids = [r['frame'] for r in frames]
        loading = [r for r in frames if r['phase'] == 'loading']
        checks[f'S{stage}.all_frames'] = bool(frames) and (
            len(frames) == entry['frames']
            and ids == list(range(ids[0], ids[0] + len(ids)))
            and all(g >= 0 for g in gaps)
            and sum(gaps) == frames[-1]['elapsed_usec'] == entry['entry_total_usec']
            and max(gaps) == entry['max_frame_usec']
            and bool(loading) and loading[-1]['elapsed_usec'] == entry['total_usec']
            and max(r['gap_usec'] for r in loading) == entry['loading_max_frame_usec']
        )
        checks[f'S{stage}.first_entry'] = entry['cold_before']['entries_before'] == 0
        checks[f'S{stage}.first_combat_included'] = entry['first_combat_frames'] >= 2 and entry['entry_total_usec'] > entry['total_usec']
        owners = {}
        for row in frames:
            for label, sample in row.get('owners', {}).items():
                owners[label] = max(owners.get(label, 0), sample['total_usec'])
        # Window-level detail is retained separately; it must not be confused
        # with the authoritative per-frame owner totals above.
        window_labels = {}
        for line in log.splitlines():
            if not line.startswith('[BattlePerf-Samples]'):
                continue
            logged_stage = re.search(r'\bstage=(\d+)\b', line)
            if not logged_stage or int(logged_stage[1]) != stage:
                continue
            wall = re.search(r'wall=([\d.]+)', line)
            if not wall or not entry['begin_wall'] <= float(wall[1]) <= entry['end_wall'] + 2.1:
                continue
            for label, maximum in re.findall(r'([\w.]+) avg=[\d.]+us max=(\d+)us', line):
                if 'stage_transition_loading' in label or 'stage_runtime_prewarm' in label:
                    window_labels[label] = max(window_labels.get(label, 0), int(maximum))
        stages[stage] = {'max_frame_usec': entry['max_frame_usec'],
                         'loading_max_usec': entry['loading_max_frame_usec'],
                         'loading_total_usec': entry['total_usec'],
                         'entry_total_usec': entry['entry_total_usec'],
                         'cold_before': entry['cold_before'],
                         'bgm_after': entry.get('bgm_after', {}),
                         'top_frames': sorted(frames, key=lambda r: r['gap_usec'], reverse=True)[:12],
                         'owner_frame_maxima': owners, 'overlapping_window_labels': window_labels}
    leaks = [line for line in log.splitlines() if 'Leaked instance:' in line or 'ObjectDB instances leaked' in line or 'Orphan StringName:' in line]
    return {'receipt': receipt, 'checks': checks, 'stages': stages,
            'objectdb_classification': receipt.get('objectdb_classification', 'unknown'), 'leak_lines': leaks}


def analyze(baseline, normal=None, reverse=None):
    off = read_leg(baseline)
    checks = {'baseline.' + k: v for k, v in off['checks'].items()}
    checks['baseline.pristine'] = off['receipt'].get('baseline') is True
    for stage, data in off['stages'].items():
        checks[f'baseline.S{stage}.cold_prewarm'] = not data['cold_before']['playfield_prewarmed']
        checks[f'baseline.S{stage}.reproduces_250ms'] = data['loading_max_usec'] >= 250000
    details = {'baseline': off}
    if normal is not None and reverse is not None:
        on, red = read_leg(normal), read_leg(reverse)
        details.update(normal=on, reverse=red)
        for name, leg in [('normal', on), ('reverse', red)]:
            checks.update({name + '.' + k: v for k, v in leg['checks'].items()})
        checks['same_candidate_source'] = on['receipt'].get('source_hashes') == red['receipt'].get('source_hashes')
        checks['same_candidate_wrapper'] = on['receipt'].get('wrapper_sha256') == red['receipt'].get('wrapper_sha256')
        checks['same_asset_fixture'] = len({leg['receipt'].get('asset_receipt_sha256') for leg in [off, on, red]}) == 1
        checks['same_engine_binary'] = all(leg['receipt'].get('engine_sha256') for leg in [off, on, red]) and len({leg['receipt'].get('engine_sha256') for leg in [off, on, red]}) == 1
        checks['same_loadout'] = len({leg['receipt'].get('loadout_sha256') for leg in [off, on, red]}) == 1
        checks['reverse_switch'] = not on['receipt'].get('reverse') and red['receipt'].get('reverse') is True
        for stage in [2, 3]:
            if stage not in on['stages'] or stage not in red['stages'] or stage not in off['stages']:
                checks[f'S{stage}.present'] = False
                continue
            checks[f'S{stage}.max_33ms'] = on['stages'][stage]['max_frame_usec'] <= 33000
            checks[f'S{stage}.duration_10pct'] = on['stages'][stage]['loading_total_usec'] <= off['stages'][stage]['loading_total_usec'] * 1.1
            checks[f'S{stage}.reverse_RED'] = red['stages'][stage]['loading_max_usec'] >= 250000
            bgm_names = [leg['stages'][stage]['bgm_after'].get('current') for leg in [off, on, red]]
            checks[f'S{stage}.same_selected_bgm'] = all(bgm_names) and len(set(bgm_names)) == 1
        for name, leg in [('baseline', off), ('normal', on), ('reverse', red)]:
            checks[name + '.shutdown_classified'] = leg['objectdb_classification'] not in ['unknown', 'unclassified_shutdown_warning']
    return {'seal': 'GREEN' if all(checks.values()) else 'UNACCEPTED',
            'mode': 'pair' if normal else 'cold_baseline', 'checks': checks, 'details': details}


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('baseline', type=Path)
    parser.add_argument('--normal', type=Path)
    parser.add_argument('--reverse', type=Path)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    if (args.normal is None) != (args.reverse is None):
        parser.error('--normal and --reverse are required together')
    result = analyze(args.baseline, args.normal, args.reverse)
    args.output.write_text(json.dumps(result, indent=2), encoding='utf8')
    print('L1_COLD_SEAL', result['mode'], result['seal'])
    print(json.dumps({key: value for key, value in result['checks'].items() if not value}))
    raise SystemExit(0 if result['seal'] == 'GREEN' else 1)
