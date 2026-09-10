"""M3 factorial attribution with unchanged M1 runtime/display/IO/window gates."""
import argparse
import hashlib
import json
import pathlib

import analyze_stutter_m1 as m1
from analyze_stutter_f_samples import parse_windows
from m1_window_classification import classify_window

ARMS = ('O', 'G', 'I', 'GI')
CONTENT = ('boss_casts', 'vfx_spawns', 'paddle_contacts', 'particle_host_activations',
           'particle_host_retirements', 'active_particle_hosts_start',
           'active_particle_hosts_end', 'active_particle_hosts_max')


def runtime_identity(manifest):
    path = pathlib.Path(manifest['source_receipt'])
    if hashlib.sha256(path.read_bytes()).hexdigest() != manifest['source_receipt_sha256'].lower():
        raise ValueError('source freeze receipt changed')
    source = m1.read_json(path)
    if source.get('source_kind') != 'base_plus_uncommitted_hash_frozen_candidate' or source.get('base_head') != manifest['candidate_head']:
        raise ValueError('source is not the explicitly frozen base plus candidate')
    files = sorted((r['path'], r['sha256'].lower()) for r in source['files']
                   if pathlib.Path(r['path']).suffix not in ('.py', '.ps1', '.md'))
    if not files or len(files) != len({p for p, _ in files}):
        raise ValueError('empty or duplicate frozen runtime identity')
    return hashlib.sha256(json.dumps(files, separators=(',', ':')).encode()).hexdigest()


def content_windows(lines, arm, pet_id):
    starts = [i + 1 for i, line in enumerate(lines) if line.startswith('[StutterF-CanonicalBegin]')]
    ends = [i + 1 for i, line in enumerate(lines) if line.startswith('[StutterF-CanonicalEnd]')]
    if len(starts) != 1 or len(ends) != 1 or starts[0] >= ends[0]:
        raise ValueError('ambiguous canonical interval')
    result, previous = [], None
    for window in parse_windows(lines):
        if not starts[0] < window['line'] < ends[0]:
            continue
        line = lines[window['line'] - 1]
        if line.count(' | content=') != 1:
            raise ValueError('missing content counts')
        content = json.loads(line.split(' | content=', 1)[1])
        if content.get('schema') != 1 or type(content.get('window')) is not int:
            raise ValueError('unsupported content schema/window')
        if any(type(content.get(k)) is not int or content[k] < 0 for k in CONTENT):
            raise ValueError('negative/missing content counter')
        if content['active_particle_hosts_end'] != content['active_particle_hosts_start'] + content['particle_host_activations'] - content['particle_host_retirements']:
            raise ValueError('host lifecycle imbalance')
        if content['active_particle_hosts_max'] < max(content['active_particle_hosts_start'], content['active_particle_hosts_end']):
            raise ValueError('host maximum below endpoint')
        if previous and (content['window'] != previous['window'] + 1 or content['active_particle_hosts_start'] != previous['active_particle_hosts_end']):
            raise ValueError('content window discontinuity')
        previous = content
        guardian = content.get('guardian', {})
        expected = pet_id if arm in ('G', 'GI') else ''
        classification = classify_window(window)
        keys = ('update_calls', 'summoned_calls', 'visible_calls', 'wrong_pet_calls')
        if guardian.get('enabled') is not True or any(type(guardian.get(k)) is not int or guardian[k] < 0 for k in keys):
            raise ValueError('guardian observation missing')
        require_updates = bool(expected) or classification['combat']
        if (require_updates and guardian['update_calls'] <= 0) or guardian['wrong_pet_calls'] != 0 or guardian.get('expected_pet_id') != expected:
            raise ValueError('guardian production updates absent or wrong guardian')
        required = guardian['update_calls'] if expected else 0
        if guardian['summoned_calls'] != required or guardian['visible_calls'] != required or guardian.get('active_pet_id') != expected:
            raise ValueError('guardian was not continuously summoned, or control contaminated')
        result.append({**classification, 'guardian_observed': guardian['update_calls'] > 0, 'content': content})
    if not result:
        raise ValueError('no canonical windows')
    return result


def inspect_run(run, manifest, contract):
    # Only the source-admission adapter differs: M3 is explicitly uncommitted.
    # Every original M1 engine, release, isolation, IO, display and window
    # check runs unchanged. No compatibility flags forge committed admission.
    original = m1.runtime_identity
    try:
        m1.runtime_identity = runtime_identity
        row = m1.inspect_run(run, manifest)
    finally:
        m1.runtime_identity = original
    row.update(arm=run.get('arm'), purpose=manifest.get('purpose'), contended=bool(manifest.get('contended')))
    try:
        contract_path = pathlib.Path(manifest['contract_path'])
        if m1.read_json(contract_path) != contract or hashlib.sha256(contract_path.read_bytes()).hexdigest() != manifest['contract_sha256'].lower():
            raise ValueError('preregistered contract changed')
        if row['arm'] not in ARMS or row['stage'] != 7 or row['condition'] != 'D':
            raise ValueError('outside M3 S7 D factorial')
        case = pathlib.Path(run['case'])
        io_mode = bool(m1.read_json(case / 'run.json').get('observe_io_contention'))
        if io_mode != row['contended']:
            raise ValueError('contention observation mode and manifest disagree')
        battle = m1.read_json(case / 'battle.json')
        fixture = battle['m3_fixture']
        if fixture.get('ok') is not True or fixture.get('continuous_summon_verified') is not True or fixture.get('injection_count') != 1 or fixture.get('arm') != row['arm']:
            raise ValueError('one-time production fixture or sustained summon failed')
        if fixture.get('source_row_sha256', '').lower() != contract['raw_last_row_sha256'].lower():
            raise ValueError('canonical last-row hash mismatch')
        payload = m1.read_json(contract['loadout_payload'])
        pet_id = payload['guardian']['active_pet_id']
        expected_slots = payload['active_slots'] if row['arm'] in ('I', 'GI') else fixture['baseline']['active_slots']
        if fixture['applied']['active_slots'] != expected_slots:
            raise ValueError('entry item slots do not match assigned factor')
        if fixture['final']['active_slots'] != expected_slots:
            raise ValueError('active slot factor drifted during measurement')
        if fixture.get('slots_unchanged') is not True or fixture.get('natural_spawn_deferred_verified') is not True:
            raise ValueError('stable slot factor and one-time natural spawn deferral unproven')
        row['fixture'] = fixture
        lines = m1.read_text(case / 'godot.log').splitlines()
        row['content_windows'] = content_windows(lines, row['arm'], pet_id)
        if [w['line'] for w in row['content_windows']] != [w['line'] for w in row['window_classification']]:
            raise ValueError('content and M1 populations differ')
        included = [w for w in row['content_windows'] if w['combat']]
        row['content_totals'] = {k: sum(w['content'][k] for w in included) for k in CONTENT[:5]}
        row['guardian_totals'] = {k: sum(w['content']['guardian'][k] for w in included) for k in ('update_calls', 'summoned_calls', 'visible_calls', 'wrong_pet_calls')}
        eligible_lines = {w['line'] for w in included}
        raw = [w for w in parse_windows(lines) if w['line'] in eligible_lines]
        labels = sorted({label for w in raw for label in w['samples'] if 'lingpet' in label or 'companion' in label})
        row['companion_labels'] = {label: m1.means(raw, label) for label in labels}
    except (OSError, KeyError, ValueError, TypeError) as error:
        row['invalid_reasons'].append(str(error))
    if row['contended'] or row['purpose'] != 'canonical':
        row['invalid_reasons'].append('non-canonical experiment excluded from valid aggregation and prediction')
    row['eligible'] = not row['invalid_reasons']
    return row


def judge(rows, contract):
    selected = [r for r in rows if r.get('eligible') and r.get('purpose') == 'canonical' and not r.get('contended')]
    summary = {}
    for arm in ARMS:
        legs = [r for r in selected if r['arm'] == arm]
        n = sum(r['valid_windows'] for r in legs)
        rates = [r['doubling_pct'] for r in legs]
        costs = {}
        for label in m1.LABELS:
            count = sum(r['means'][label]['window_n'] for r in legs)
            costs[label] = sum(r['means'][label]['window_mean_ms'] * r['means'][label]['window_n'] for r in legs) / count if count else None
        summary[arm] = {'legs': len(legs), 'valid_windows': n, 'window_mean_ms': costs,
                        'doubling_pct': 100 * sum(r['doubling_windows'] for r in legs) / n if n else None,
                        'spread_pp': max(rates, default=0) - min(rates, default=0)}
    result = {'arms': summary, 'prediction': 'UNTESTED', 'needs_more_legs': []}
    for arm, s in summary.items():
        needed = 4 if s['spread_pp'] > 15 else 2
        if s['legs'] < needed:
            result['needs_more_legs'].append(arm)
    if result['needs_more_legs']:
        return result
    if len({r['runtime_source_sha256'] for r in selected}) != 1:
        result['prediction'] = 'INVALID_MIXED_SOURCE'
        return result
    if len({(r['arm'], r['leg']) for r in selected}) != len(selected) or len({r['case'] for r in selected}) != len(selected):
        result['prediction'] = 'INVALID_DUPLICATE_LEGS'
        return result
    flow = {arm: s['window_mean_ms'][m1.LABELS[0]] for arm, s in summary.items()}
    result['flow_effects_ms'] = {'G_minus_O': flow['G'] - flow['O'], 'I_minus_O': flow['I'] - flow['O'],
                               'GI_minus_O': flow['GI'] - flow['O'], 'interaction': flow['GI'] - flow['G'] - flow['I'] + flow['O']}
    target, tolerance = contract['prediction']['flow_target_ms'], contract['prediction']['flow_tolerance_ms']
    result['cost_target_matched'] = {arm: abs(flow[arm] - target) <= tolerance for arm in ('G', 'GI')}
    result['doubling_increased'] = {arm: summary[arm]['doubling_pct'] > summary['O']['doubling_pct'] for arm in ('G', 'GI')}
    result['prediction'] = 'SUPPORTED' if result['cost_target_matched']['G'] else 'COST_TARGET_NOT_REPRODUCED'
    if flow['G'] <= flow['O']:
        result['prediction'] = 'INJECTION_AUDIT_REQUIRED_NO_COST_RISE'
    elif result['cost_target_matched']['G'] and not result['doubling_increased']['G']:
        result['prediction'] = 'COST_SUPPORTED_DOUBLING_NOT_INCREASED'
    result['unstable_arms_after_extension'] = [arm for arm, s in summary.items() if s['spread_pp'] > 15]
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('manifests', nargs='+', type=pathlib.Path)
    parser.add_argument('--contract', required=True, type=pathlib.Path)
    parser.add_argument('--output', required=True, type=pathlib.Path)
    args = parser.parse_args()
    if args.output.exists():
        parser.error('never overwrite earlier evidence')
    contract = m1.read_json(args.contract)
    rows = []
    for path in args.manifests:
        manifest = m1.read_json(path)
        manifest['_manifest_path'] = str(path)
        rows.extend(inspect_run(run, manifest, contract) for run in manifest['runs'])
    result = {'schema': 1, 'contract': contract, 'runs': rows, 'judgment': judge(rows, contract)}
    args.output.write_text(json.dumps(result, indent=2, ensure_ascii=False) + '\n', encoding='utf-8')
    print(json.dumps({'output': str(args.output), 'eligible': sum(r['eligible'] for r in rows), 'judgment': result['judgment']}, ensure_ascii=False))


if __name__ == '__main__':
    main()
