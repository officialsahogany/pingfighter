"""Four-owner regression guard. Real-play Watch is the separate acceptance gate."""
import argparse
import json
from pathlib import Path
from analyze_l1_cold_transition import read_leg

OWNERS = {14: 'stage2_pillar_scene', 15: 'stage2_playfield',
          16: 'stage2_skill_hud', 17: 'stage2_monkey'}


def analyze(off_root, on_root, reverse_root):
    legs = {name: read_leg(root) for name, root in
            [('off', off_root), ('on', on_root), ('reverse', reverse_root)]}
    checks, owners = {}, {}
    for name, leg in legs.items():
        for key, value in leg['checks'].items():
            if key not in ['admitted', 'both_first_entries']:
                checks[name + '.' + key] = value
        checks[name + '.two_S1_then_cold_S2_S3'] = set(leg['stages']) == {1, 2, 3}
        for stage in [2, 3]:
            checks[f'{name}.S{stage}.cold'] = not leg['stages'][stage]['cold_before']['playfield_prewarmed']
    checks['same_candidate_source'] = all(leg['receipt']['source_hashes'] == legs['on']['receipt']['source_hashes'] for leg in legs.values())
    checks['same_candidate_wrapper'] = len({leg['receipt']['wrapper_sha256'] for leg in legs.values()}) == 1
    checks['reverse_switch'] = legs['reverse']['receipt']['reverse'] and not legs['on']['receipt']['reverse']
    for field in ['asset_receipt_sha256', 'engine_sha256', 'loadout_sha256']:
        checks['same.' + field] = len({leg['receipt'][field] for leg in legs.values()}) == 1
    for step, owner in OWNERS.items():
        label = f'process.frame.stage_runtime_prewarm.step.{step}.{owner}'
        values = {name: leg['stages'][2]['owner_frame_maxima'].get(label, 0) for name, leg in legs.items()}
        owners[owner] = values | {'on_off_ratio': values['on'] / max(1, values['off'])}
        checks[owner + '.labels_present'] = all(values.values())
        checks[owner + '.ON_at_most_30pct_OFF'] = 0 < values['on'] <= values['off'] * .30
        checks[owner + '.ON_at_most_8ms'] = 0 < values['on'] <= 8000
        checks[owner + '.reverse_RED'] = values['reverse'] > values['off'] * .30
    for stage in [2, 3]:
        checks[f'S{stage}.duration_at_most_110pct'] = legs['on']['stages'][stage]['loading_total_usec'] <= legs['off']['stages'][stage]['loading_total_usec'] * 1.10
    return {'regression_guard': 'GREEN' if all(checks.values()) else 'RED',
            'real_play_Watch_acceptance': 'UNRUN_EXTERNAL', 'checks': checks,
            'owners_usec': owners, 'legs': legs}


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ['off', 'on', 'reverse', 'output']:
        parser.add_argument('--' + name, type=Path, required=True)
    args = parser.parse_args()
    report = analyze(args.off, args.on, args.reverse)
    args.output.write_text(json.dumps(report, indent=2), encoding='utf8')
    print('L1_REV1B_REGRESSION', report['regression_guard'], 'WATCH_ACCEPTANCE_UNRUN_EXTERNAL')
    print(json.dumps(report['owners_usec']))
    print(json.dumps({k: v for k, v in report['checks'].items() if not v}))
    raise SystemExit(0 if report['regression_guard'] == 'GREEN' else 1)
