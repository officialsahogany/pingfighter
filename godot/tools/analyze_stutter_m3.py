"""M3 factorial attribution with unchanged M1 runtime/display/IO/window gates."""
import argparse
import hashlib
import json
import math
import pathlib
import re
import statistics

import analyze_stutter_m1 as m1
from analyze_stutter_f_samples import parse_windows
from m1_window_classification import classify_window

ARMS = ('O', 'G', 'I', 'GI')
CONTENT = ('boss_casts', 'vfx_spawns', 'paddle_contacts', 'particle_host_activations',
           'particle_host_retirements', 'active_particle_hosts_start',
           'active_particle_hosts_end', 'active_particle_hosts_max')

# P1 is a consumer of M1/M3, not a second parser or window classifier.
# Baseline/caps must be calibrated on >=3 admitted O/D/S7 legs and approved by
# the control tower. Raising a cap requires measurements and rationale in the
# SAME commit (docs/frame_cost_tripwire_p1_contract.md). No guessed defaults.
FRAME_COST_POLICY = pathlib.Path(__file__).with_name('frame_cost_p1_policy.json')
SCORE_ROOTS = ('physics.score_event.restore_pending_throw',
               'physics.score_event.match_flow_driver')


def frame_cost_axes(windows, diagnostic_only=False):
    """M1 present-window means; score wildcard is explicitly an overlapping index."""
    valid = [w for w in windows if classify_window(w)['combat']]
    if not valid:
        raise ValueError('P1: zero M1 combat windows')
    stages = {w['stage'] for w in valid}
    if len(stages) != 1:
        raise ValueError('P1: one leg must contain exactly one stage')
    stage = next(iter(stages))
    pillar = f'stage{stage}.pillar.total'
    score_labels = sorted({key for w in valid for key in w['samples']
                           if key.startswith('physics.score_event.')})
    labels = {key: m1.means(valid, key) for key in (*m1.LABELS, pillar, *score_labels)}
    if diagnostic_only:
        return {'status': 'DIAGNOSTIC_ONLY_NOT_VALID_COST', 'stage': stage,
                'valid_windows': len(valid), 'labels': labels,
                'axes_ms': {**{key: labels[key]['window_mean_ms']
                              for key in (*m1.LABELS, pillar)},
                            'score_event_sum': sum(labels[key]['window_mean_ms']
                                                   for key in score_labels) if score_labels else None},
                'score_labels': score_labels,
                'score_sum_kind': 'sum_of_present_window_label_means_nested_labels_overlap'}
    for key in (*m1.LABELS, pillar):
        if labels[key]['missing_windows']:
            raise ValueError('P1: required per-frame label missing: ' + key)
    for key in SCORE_ROOTS:
        if key not in labels or labels[key]['window_mean_ms'] is None:
            raise ValueError('P1: score route unobserved: ' + key)
    for key, metric in labels.items():
        value = metric['window_mean_ms']
        if value is None or not math.isfinite(value) or value < 0:
            raise ValueError('P1: invalid timing: ' + key)
    axes = {key: labels[key]['window_mean_ms'] for key in (*m1.LABELS, pillar)}
    axes['score_event_sum'] = sum(labels[key]['window_mean_ms'] for key in score_labels)
    return {'stage': stage, 'valid_windows': len(valid), 'axes_ms': axes,
            'labels': labels, 'score_labels': score_labels,
            'score_root_sum_ms': sum(labels[key]['window_mean_ms'] for key in SCORE_ROOTS),
            'score_sum_kind': 'sum_of_present_window_label_means_nested_labels_overlap',
            'window_values': [{'line': w['line'], 'class': classify_window(w)['class'],
                               'samples': w['samples']} for w in valid]}


def checkpoint_progress(battle, lines):
    context = battle.get('p1_checkpoint_context', {})
    progress = battle.get('p1_checkpoint_progress', {})
    if (context.get('ok') is not True or context.get('checkpoint_enabled') is not True
            or context.get('context') != 'tower_s7_real_checkpoint_v1'
            or not context.get('run_id') or not context.get('node_id')
            or context.get('encounter', {}).get('stage') != 7):
        raise ValueError('P1 real tower checkpoint context missing')
    start = next(i for i, line in enumerate(lines) if '[StutterF-CanonicalBegin]' in line)
    end = next(i for i, line in enumerate(lines) if '[StutterF-CanonicalEnd]' in line)
    events = []
    for line in lines[start + 1:end]:
        if 'TOWER_COMBAT_SAVE_FAILED' in line or 'TOWER_COMBAT_CONTINUE_UNSAVED' in line:
            raise ValueError('P1 checkpoint failure or unsaved bypass in measured window')
        match = re.match(r'TOWER_COMBAT_DURABLE sequence=(\d+) generation=(\d+) capture_usec=(\d+) score_to_release_usec=(\d+) gate_added_wait_usec=(\d+) result=(\d+)', line)
        if match:
            events.append(dict(zip(('sequence', 'generation', 'capture_usec', 'score_to_release_usec',
                                    'gate_added_wait_usec', 'result'), map(int, match.groups()))))
    sequences = progress.get('durable_serve_sequences', [])
    if (len(events) < 3 or len(sequences) < 3 or len(set(sequences)) != len(sequences)
            or not set(sequences).issubset({e['sequence'] for e in events})
            or progress.get('next_serve_pulses', 0) < len(sequences)):
        raise ValueError('P1 numeric durable-to-serve evidence missing')
    generation = context.get('base_generation', 0)
    sequence = 0
    for event in events:
        if event['generation'] <= generation or event['sequence'] <= sequence or event['result'] != 1:
            raise ValueError('P1 durable generation/sequence barrier invalid')
        generation, sequence = event['generation'], event['sequence']
    return {'context': context, 'progress': progress, 'durable_events': events}


def attach_frame_cost(row):
    """Only the already admitted M3/M1 canonical population may reach P1."""
    try:
        if row['arm'] != 'O':
            raise ValueError('P1: fixed default O loadout required')
        lines = m1.read_text(pathlib.Path(row['case']) / 'godot.log').splitlines()
        admitted = {w['line'] for w in row['window_classification'] if w['combat']}
        raw = [w for w in parse_windows(lines) if w['line'] in admitted]
        row['frame_cost_observation'] = frame_cost_axes(raw, diagnostic_only=True)
        if not row['eligible']:
            return
        if row.get('p1_context_required'):
            row['checkpoint_evidence'] = checkpoint_progress(
                m1.read_json(pathlib.Path(row['case']) / 'battle.json'), lines)
            drain = m1.read_json(pathlib.Path(row['case']) / 'retirement.json').get('p1_save_drain', {})
            if drain.get('dirty') is not False or drain.get('drain_timed_out') is not False:
                raise ValueError('P1 production shutdown drain unproven')
            row['checkpoint_evidence']['shutdown_drain'] = drain
        row['frame_cost'] = frame_cost_axes(raw)
        if row['frame_cost']['valid_windows'] != row['valid_windows']:
            raise ValueError('P1: M1 population changed')
    except (OSError, ValueError, KeyError, TypeError, StopIteration) as error:
        row['invalid_reasons'].append(str(error))
        row['eligible'] = False


def frame_cost_decision(rows, policy, calibrate=False, observation_review=False):
    result = {'status': 'INVALID', 'exit_code': 1, 'reasons': [], 'comparisons': []}
    if not rows or any(not r.get('eligible') or not r.get('frame_cost') for r in rows):
        result['reasons'].append('missing or ineligible measured leg; never zero-cost GREEN')
        return result
    observations = any(r.get('admission_policy') == 'p1_observed_contention' for r in rows)
    if observation_review and (not observations or calibrate or len(rows) != 1):
        result['reasons'].append('observation review requires one explicitly admitted contention leg')
        return result
    if observations and ((not calibrate and not observation_review) or any(r.get('admission_policy') != 'p1_observed_contention' for r in rows)):
        result['reasons'].append('P1 contention observations are dispersion-only, never a performance PASS')
        return result
    cases = {str(pathlib.Path(r['case']).resolve()).casefold() for r in rows}
    if len(cases) != len(rows):
        result['reasons'].append('duplicate leg evidence')
        return result
    signatures = {(r['runtime_source_sha256'], r['stage'], r['condition'], r['arm'],
                   json.dumps({k: r.get('checkpoint_evidence', {}).get('context', {}).get(k)
                               for k in ('context', 'node_id', 'encounter')}, sort_keys=True),
                   json.dumps(r['loadout_snapshot'], sort_keys=True),
                   () if observations else tuple(r['frame_cost']['score_labels'])) for r in rows}
    if len(signatures) != 1:
        result['reasons'].append('mixed runtime, stage, display, loadout or score label inventory')
        return result
    axes = rows[0]['frame_cost']['axes_ms']
    if calibrate:
        if len(rows) < 3:
            result['reasons'].append('calibration requires >=3 independent admitted legs')
            return result
        spread = {}
        for axis in axes:
            values = [r['frame_cost']['axes_ms'][axis] for r in rows]
            low, high = min(values), max(values)
            spread[axis] = {'leg_values_ms': values, 'minimum_estimate_ms': low,
                            'minimum_leg_cases': [r['case'] for r, value in zip(rows, values) if value == low],
                            'sample_sd_ms': statistics.stdev(values), 'min_ms': low,
                            'max_ms': high, 'range_ms': high - low,
                            'normal_max_to_min_plus_0_5_ms': [high, low + .5],
                            'observed_0_5ms_separation_possible': high < low + .5}
        result.update(status='CALIBRATION_ONLY', exit_code=2, dispersion=spread,
                      estimator='minimum_of_leg_window_means_not_mean_across_legs',
                      score_label_inventories=[r['frame_cost']['score_labels'] for r in rows],
                      reasons=['current-head dispersion only; caps stay null until post-repair second window'])
        return result
    if len(rows) != 1:
        result['reasons'].append('gate consumes exactly one leg, not a favorable pooled average')
        return result
    caps = policy.get('ceilings_ms', {})
    evidence = policy.get('measurement_evidence', [])
    deferred = policy.get('deferred_axes', {})
    score_deferred = (policy.get('status') == 'approved_partial'
                      and caps.get('score_event_sum') is None
                      and bool(deferred.get('score_event_sum', {}).get('reason'))
                      and bool(deferred.get('score_event_sum', {}).get('owner')))
    if (policy.get('status') not in ('approved', 'approved_partial') or not policy.get('approved_by')
            or not isinstance(evidence, list) or len(evidence) < 3
            or len({json.dumps(item, sort_keys=True) for item in evidence}) != len(evidence)
            or not policy.get('rationale')
            or (not score_deferred and policy.get('score_labels') != rows[0]['frame_cost']['score_labels'])):
        result.update(status='BLOCKED', exit_code=2,
                      reasons=['unapproved/uncalibrated policy or changed score label inventory'])
        return result
    for axis, value in axes.items():
        if axis == 'score_event_sum' and score_deferred:
            result['deferred_axes'] = [{'axis': axis, 'observed_ms': value,
                                      'ceiling_ms': None, **deferred[axis]}]
            continue
        cap = caps.get(axis)
        if type(cap) not in (int, float) or not math.isfinite(cap) or cap <= 0:
            result.update(status='BLOCKED', exit_code=2, reasons=['missing/nonfinite cap: ' + axis])
            return result
        result['comparisons'].append({'axis': axis, 'observed_ms': value, 'ceiling_ms': cap,
                                      'excess_ms': value - cap, 'pass': value <= cap})
    passed = all(item['pass'] for item in result['comparisons'])
    result.update(status=('PASS_PARTIAL' if score_deferred else 'PASS') if passed else 'RED',
                  exit_code=0 if passed else 1, coverage_complete=not score_deferred)
    if observation_review:
        result.update(status='OBSERVED_WITHIN_CAPS_PARTIAL' if passed and score_deferred else ('OBSERVED_WITHIN_CAPS' if passed else 'OBSERVED_OVER_CAP'),
                      exit_code=2 if passed else 1,
                      reasons=['observed contention review; not strict M3 performance certification'])
    return result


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


def inspect_p1_observation(run, manifest, contract):
    """Explicit 2026-09-11 user admission amendment; M1 window rules unchanged.

    Preserve the strict M3 verdict. Only observed contention/isolation exclusions
    are waived for this dispersion population, never engine/source/display errors.
    """
    row = inspect_run(run, manifest, contract)
    row['strict_m3_eligible'] = row['eligible']
    row['strict_m3_invalid_reasons'] = list(row['invalid_reasons'])
    row['admission_policy'] = 'p1_observed_contention'
    try:
        if (manifest.get('purpose') != 'p1_current_head_dispersion'
                or manifest.get('p1_observe_contention') is not True
                or manifest.get('p1_estimator') != 'minimum_of_leg_window_means'
                or run.get('arm') != 'O'):
            raise ValueError('P1 observation contract missing')
        case = pathlib.Path(run['case'])
        receipt = m1.read_json(case / 'run.json')
        evidence_root = pathlib.Path(manifest['_manifest_path']).parent
        start = m1.read_json(evidence_root / (manifest['window_tag'] + '_window_start.json'))
        release = m1.read_json(evidence_root / (manifest['window_tag'] + '_window_end.json'))
        if (start.get('p1_observe_contention') is not True or start.get('tag') != manifest['window_tag']
                or release.get('flag_deleted') is not True or release.get('tag') != manifest['window_tag']):
            raise ValueError('P1 explicit window or owned release unproven')
        wrapper = m1.read_text(run['log'])
        if run.get('wrapper_exit') != 0 or len(re.findall(r'^STUTTER_F_PROBE_OK exit=0 companion_processes=\d+ .*output=', wrapper, re.M)) != 1:
            raise ValueError('P1 actual wrapper terminal missing')
        samples = [s['sample'] for s in receipt.get('external_io_samples', []) if 'sample' in s]
        if (receipt.get('observe_io_contention') is not True or receipt.get('require_exclusive') is not False
                or receipt.get('require_quiescent_io') is not True or len(samples) < 3
                or any(s.get('error') for s in samples)):
            raise ValueError('P1 external contention observations missing or failed')
        row['contention_exposure'] = {
            'companion_before': receipt.get('companion_before'),
            'companion_during': receipt.get('companion_during'),
            'io_samples': len(samples),
            'io_exposed_samples': sum(bool(s.get('processes')) for s in samples),
            'io_process_observations': [s for s in samples if s.get('processes')],
            'external_io_contaminated': receipt.get('external_io_contaminated'),
            'companion_at_release': release.get('godot_count'),
            'run_receipt': str(case / 'run.json'),
            'run_receipt_sha256': hashlib.sha256((case / 'run.json').read_bytes()).hexdigest()}
        waived = {'owned measurement window did not release cleanly', 'wrapper failed', 'not exclusive',
                  'external IO contaminated/unobserved',
                  'non-canonical experiment excluded from valid aggregation and prediction'}
        row['invalid_reasons'] = [reason for reason in row['invalid_reasons'] if reason not in waived]
        row['eligible'] = not row['invalid_reasons']
    except (OSError, ValueError, KeyError, TypeError) as error:
        row['invalid_reasons'].append(str(error))
        row['eligible'] = False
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
    parser.add_argument('--frame-cost', action='store_true', help='P1 one-leg gate; unchanged M3 admission')
    parser.add_argument('--frame-cost-calibrate', action='store_true', help='P1 >=3-leg dispersion, never PASS')
    parser.add_argument('--frame-cost-review', action='store_true', help='Compare one contention observation with approved axes; never strict PASS')
    parser.add_argument('--frame-cost-policy', type=pathlib.Path, default=FRAME_COST_POLICY)
    args = parser.parse_args()
    if args.output.exists():
        parser.error('never overwrite earlier evidence')
    contract = m1.read_json(args.contract)
    rows = []
    for path in args.manifests:
        manifest = m1.read_json(path)
        manifest['_manifest_path'] = str(path)
        inspector = inspect_p1_observation if (args.frame_cost_calibrate or args.frame_cost_review) and manifest.get('p1_observe_contention') else inspect_run
        rows.extend(inspector(run, manifest, contract) for run in manifest['runs'])
    result = {'schema': 1, 'contract': contract, 'runs': rows, 'judgment': judge(rows, contract)}
    if args.frame_cost or args.frame_cost_calibrate or args.frame_cost_review:
        for row in rows:
            row['p1_context_required'] = True
            attach_frame_cost(row)
        result['frame_cost_policy_path'] = str(args.frame_cost_policy)
        result['frame_cost_policy_sha256'] = hashlib.sha256(args.frame_cost_policy.read_bytes()).hexdigest()
        result['judgment'] = frame_cost_decision(rows, m1.read_json(args.frame_cost_policy),
                                                args.frame_cost_calibrate, args.frame_cost_review)
    args.output.write_text(json.dumps(result, indent=2, ensure_ascii=False) + '\n', encoding='utf-8')
    print(json.dumps({'output': str(args.output), 'eligible': sum(r['eligible'] for r in rows), 'judgment': result['judgment']}, ensure_ascii=False))
    if args.frame_cost or args.frame_cost_calibrate or args.frame_cost_review:
        raise SystemExit(result['judgment']['exit_code'])


if __name__ == '__main__':
    main()
