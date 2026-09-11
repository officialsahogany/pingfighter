"""M4 paired decision; reuses every M3/M1 leg validity and window definition."""
import argparse
import datetime
import hashlib
import json
import math
import pathlib
import statistics

import analyze_stutter_m3 as m3

FLOW = 'physics.update_driver.flow_update'
OWNER = 'physics.lingpet.owner_sync'


def expected_modes(pair):
    if pair not in (1, 2, 3):
        raise ValueError('Pair must be 1, 2, or 3')
    return ['AFTER', 'BEFORE'] if pair == 2 else ['BEFORE', 'AFTER']


def hashed_json(path, expected):
    path = pathlib.Path(path)
    if hashlib.sha256(path.read_bytes()).hexdigest() != expected.lower():
        raise ValueError('Receipt hash changed: ' + str(path))
    return m3.m1.read_json(path)


def validate_io(audit):
    for field in ('read_bytes', 'write_bytes', 'elapsed_seconds', 'logical_bytes_sec'):
        if type(audit.get(field)) not in (int, float) or not math.isfinite(audit[field]) or audit[field] < 0:
            raise ValueError('Invalid IO audit: ' + field)
    if audit.get('at_or_above_32mib_sec') is not (audit['logical_bytes_sec'] >= 33554432):
        raise ValueError('IO threshold receipt differs from 32 MiB/s')


def inspect_pair(path, contract):
    result = {'manifest': str(path), 'eligible': False, 'invalid_reasons': [], 'legs': []}
    try:
        pair = m3.m1.read_json(path)
        plan = hashed_json(pair['plan_path'], pair['plan_sha256'])
        result.update(pair=plan['pair'], attempt=plan['attempt'], window_tag=plan['window_tag'],
                      source_receipt_sha256=plan['source_receipt_sha256'].lower())
        if pair.get('purpose') != 'm4_paired_acceptance' or plan.get('purpose') != 'm4_paired_acceptance':
            raise ValueError('Not a paired acceptance attempt')
        if pair.get('pair') != plan['pair'] or pair.get('attempt') != plan['attempt'] or type(plan['attempt']) is not int or plan['attempt'] < 1:
            raise ValueError('Pair/attempt identity mismatch')
        if [s['mode'] for s in plan['slots']] != expected_modes(plan['pair']):
            raise ValueError('Preregistered order changed')
        if (plan.get('metric') != FLOW or plan.get('difference') != 'BEFORE_MINUS_AFTER'
                or plan.get('dispersion') != 'sample_sd_of_three_paired_differences'
                or plan.get('acceptance') != 'all_three_differences_positive_and_mean_gt_sample_sd'):
            raise ValueError('Paired decision contract changed')
        source = hashed_json(plan['source_receipt'], plan['source_receipt_sha256'])
        if (pathlib.Path(source['repository']) / 'godot').resolve() != pathlib.Path(plan['project_path']).resolve():
            raise ValueError('Frozen source belongs to a different isolated tree')
        if pair.get('completed') is not True or pair.get('release_ok') is not True:
            result['invalid_reasons'].append('Incomplete or uncleanly released pair')
        switches = pair.get('switches', [])
        if len(switches) != 2:
            result['invalid_reasons'].append('Missing switch IO audit')
        previous_finish = None
        for index, slot in enumerate(plan['slots'], 1):
            baseline = '1' if slot['mode'] == 'BEFORE' else '0'
            if slot['position'] != index or slot['leg'] != plan['pair'] or slot['baseline'] != baseline:
                raise ValueError('Slot identity mismatch')
            if index <= len(switches):
                audit = switches[index - 1]
                if audit.get('position') != index or audit.get('mode') != slot['mode'] or audit.get('baseline') != baseline:
                    raise ValueError('Actual environment switch differs from plan')
                validate_io(audit)
            manifest = m3.m1.read_json(slot['manifest'])
            manifest['_manifest_path'] = slot['manifest']
            if (manifest['window_tag'] != plan['window_tag'] or manifest['tag'] != slot['tag']
                    or manifest.get('m4_mode') != slot['mode'] or manifest.get('m4_pair_plan_sha256', '').lower() != pair['plan_sha256'].lower()
                    or pathlib.Path(manifest['m4_pair_plan_path']).resolve() != pathlib.Path(pair['plan_path']).resolve()
                    or manifest['source_receipt_sha256'].lower() != plan['source_receipt_sha256'].lower()
                    or manifest['contract_sha256'].lower() != plan['contract_sha256'].lower()):
                raise ValueError('Leg is outside this frozen source/pair/window')
            if manifest.get('m4_mode_environment') != {'STUTTER_M4_BASELINE': baseline, 'STUTTER_M4_PROFILE': '1'}:
                raise ValueError('Leg mode/profile environment missing or changed')
            if len(manifest['runs']) != 1 or manifest['runs'][0]['arm'] != 'GI' or manifest['runs'][0]['leg'] != plan['pair']:
                raise ValueError('Exactly one GI leg is required per slot')
            leg = m3.inspect_run(manifest['runs'][0], manifest, contract)
            leg['mode'] = slot['mode']
            result['legs'].append(leg)
            # Keep ordinary invalid legs and their measured values in the report.
            if not leg['eligible']:
                result['invalid_reasons'].append('Invalid ' + slot['mode'] + ' leg')
            started = datetime.datetime.fromisoformat(manifest['started_kst'])
            finished = datetime.datetime.fromisoformat(manifest['finished_kst'])
            if started < datetime.datetime.fromisoformat(plan['created_kst']):
                raise ValueError('Pair order was not fixed before measurement')
            if finished < started or (previous_finish and started < previous_finish):
                raise ValueError('Legs overlap or order timestamps changed')
            if index <= len(switches):
                switched = datetime.datetime.fromisoformat(switches[index - 1]['utc'])
                if switched > started or (previous_finish and switched < previous_finish):
                    raise ValueError('Mode switch occurred inside the wrong leg')
            previous_finish = finished
            engine = m3.m1.read_json(pathlib.Path(leg['case']) / 'run.json')
            if pathlib.Path(engine['project']).resolve() != pathlib.Path(plan['project_path']).resolve():
                raise ValueError('Engine ran a different isolated tree')
            audits = [m3.m1.read_json(p) for p in manifest.get('m4_source_io_receipts', [])]
            leg['source_verification_io'] = audits
            if len(audits) != 2 or any(a.get('ok') is not True for a in audits):
                raise ValueError('Source verification IO receipts missing or failed')
            for audit in audits:
                validate_io(audit)
                if (audit.get('purpose') != 'source_verification_io_not_mode_switch'
                        or audit.get('threshold_bytes_sec') != 33554432
                        or pathlib.Path(audit['source_receipt']).resolve() != pathlib.Path(plan['source_receipt']).resolve()):
                    raise ValueError('Source IO receipt belongs to another verification')
        result['switches'] = switches
        if len({r.get('runtime_source_sha256') for r in result['legs']}) != 1:
            raise ValueError('Different runtime source inside pair')
        if len({r.get('case') for r in result['legs']}) != 2:
            raise ValueError('Duplicate case inside pair')
        by_mode = {leg['mode']: leg for leg in result['legs']}
        result['before_ms'] = by_mode['BEFORE']['means'][FLOW]['window_mean_ms']
        result['after_ms'] = by_mode['AFTER']['means'][FLOW]['window_mean_ms']
        if any(not isinstance(v, (int, float)) or not math.isfinite(v) for v in (result['before_ms'], result['after_ms'])):
            raise ValueError('Missing or nonfinite pair metric')
        result['difference_ms'] = result['before_ms'] - result['after_ms']
        result['runtime_source_sha256'] = result['legs'][0].get('runtime_source_sha256')
        result['owner_ms'] = {mode: leg.get('companion_labels', {}).get(OWNER) for mode, leg in by_mode.items()}
        result['eligible'] = not result['invalid_reasons']
    except (OSError, KeyError, ValueError, TypeError) as error:
        result['invalid_reasons'].append(str(error))
    return result


def judge(pairs):
    selected = [p for p in pairs if p.get('eligible')]
    result = {'status': 'INCOMPLETE', 'valid_pairs': len(selected), 'required_pairs': 3,
              'difference_definition': 'BEFORE_MINUS_AFTER',
              'dispersion_definition': 'sample SD of the three paired differences (denominator n-1)',
              'excluded_attempts': [p.get('manifest') for p in pairs if not p.get('eligible')]}
    identities = [(p.get('pair'), p.get('attempt')) for p in pairs]
    cases = [leg['case'] for p in pairs for leg in p.get('legs', []) if leg.get('case')]
    if len(set(identities)) != len(identities) or len(set(cases)) != len(cases):
        return dict(result, status='INVALID_DUPLICATE_ATTEMPT_OR_CASE')
    if len({p['pair'] for p in selected}) != len(selected) or len(selected) > 3:
        return dict(result, status='INVALID_EXTRA_VALID_PAIR_NO_SELECTION_ALLOWED')
    if len(selected) != 3 or {p['pair'] for p in selected} != {1, 2, 3}:
        return result
    if any(len({p.get(key) for p in selected}) != 1 or selected[0].get(key) is None
           for key in ('runtime_source_sha256', 'source_receipt_sha256')):
        return dict(result, status='INVALID_MIXED_SOURCE')
    selected.sort(key=lambda p: p['pair'])
    values = [p['difference_ms'] for p in selected]
    if not all(isinstance(v, (int, float)) and math.isfinite(v) for v in values):
        return dict(result, status='INVALID_NONFINITE_DIFFERENCE')
    mean = statistics.mean(values)
    spread = statistics.stdev(values)
    positive = all(v > 0 for v in values)
    result.update(differences_ms=values, mean_difference_ms=mean, sample_sd_difference_ms=spread,
                  all_positive=positive, mean_exceeds_sd=mean > spread,
                  status='ACCEPT' if positive and mean > spread else 'NOT_ACCEPTED')
    return result


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('manifests', nargs='+', type=pathlib.Path)
    parser.add_argument('--contract', required=True, type=pathlib.Path)
    parser.add_argument('--output', required=True, type=pathlib.Path)
    args = parser.parse_args()
    if args.output.exists():
        parser.error('Never overwrite earlier evidence')
    contract = m3.m1.read_json(args.contract)
    pairs = [inspect_pair(path, contract) for path in args.manifests]
    result = {'schema': 1, 'purpose': 'm4_paired_acceptance', 'pairs': pairs, 'judgment': judge(pairs)}
    args.output.write_text(json.dumps(result, indent=2, ensure_ascii=False) + '\n', encoding='utf-8')
    print(json.dumps(result['judgment'], ensure_ascii=False))
