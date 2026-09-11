"""P1 numeric parser-to-decision counterproofs; NOT measured GPU legs."""
import copy
import hashlib
import json
import pathlib
import subprocess
import sys
import tempfile
import unittest

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[1]))
import analyze_stutter_m3 as m3


def fixture(flow=2823, playfield=2756, driver=264, controller=149, pillar=290, n=144):
    # Handoff historical values reconstructed as logger-format input. Test-only
    # ceilings below are deliberate discriminators, never production budgets.
    samples = {'00.playfield_frame_total': (6000, n), 'process.shell.delta': (13889, n),
               'draw.shell.total': (7000, n), 'physics.shell.total': (6000, n),
               'physics.update_driver.flow_update': (flow, n),
               'draw.scene.playfield': (playfield, n),
               'physics.score_event.restore_pending_throw': (1, 1),
               'physics.score_event.match_flow_driver': (driver, 1),
               'physics.score_event.match_flow.controller': (controller, 1),
               'stage7.pillar.total': (pillar, n)}
    line = '[BattlePerf-Samples] stage=7 | ' + '; '.join(
        f'{label} avg={avg}us max={int(avg)}us n={count}'
        for label, (avg, count) in samples.items())
    return list(m3.parse_windows([line]))


def row(windows=None, case='leg1'):
    return {'eligible': True, 'case': case, 'runtime_source_sha256': 'fixture-source',
            'stage': 7, 'condition': 'D', 'arm': 'O', 'loadout_snapshot': {'complete': True},
            'frame_cost': m3.frame_cost_axes(fixture() if windows is None else windows)}


def policy():
    return {'status': 'approved', 'approved_by': 'TEST_ONLY_NOT_CONTROL_TOWER',
            'measurement_evidence': ['TEST_ONLY_1', 'TEST_ONLY_2', 'TEST_ONLY_3'], 'rationale': 'synthetic comparator test',
            'score_labels': row()['frame_cost']['score_labels'],
            'ceilings_ms': {'physics.update_driver.flow_update': 3.0,
                            'draw.scene.playfield': 3.0,
                            'score_event_sum': .8, 'stage7.pillar.total': .6}}


def write_admission_fixture(case):
    """Full on-disk M3/M1 receipts for parser tests, never a real measurement."""
    def write(name, value):
        path = case / name
        path.write_text(json.dumps(value), encoding='utf-8')
        return str(path)
    def sha(path):
        return hashlib.sha256(pathlib.Path(path).read_bytes()).hexdigest()
    source = write('source.json', {'source_kind': 'base_plus_uncommitted_hash_frozen_candidate',
                                  'base_head': 'fixture-head', 'files': [{'path': 'godot/fixture.gd', 'sha256': 'a' * 64}]})
    payload = write('payload.json', {'guardian': {'active_pet_id': 'fixture-pet'}, 'active_slots': []})
    contract = write('contract.json', {'raw_last_row_sha256': 'b' * 64, 'loadout_payload': payload,
                                     'prediction': {'flow_target_ms': 3.881, 'flow_tolerance_ms': .190}})
    write('fixture_window_end.json', {'flag_deleted': True, 'tag': 'fixture', 'godot_count': 0})
    write('retirement.json', {'p1_save_drain': {'dirty': False, 'drain_timed_out': False}})
    write('run.json', {'engine_exit': 0, 'serious_errors': 0, 'require_exclusive': True,
                      'companion_before': [], 'companion_during': [], 'require_quiescent_io': True,
                      'external_io_contaminated': False, 'external_io_samples': [{}, {}, {}],
                      'canonical_windows': True, 'canonical_ring': False,
                      'priority_gate': {'priority': 'BelowNormal', 'utc': '2026-09-11T00:00:00Z'},
                      'priority_drift': [], 'disk_environment_contaminated': False})
    display = {'renderer': 'forward_plus', 'width': 3840, 'height': 2160, 'fullscreen': True}
    write('battle.json', {'collected': True, 'mode': 'steady', 'duration_sec': 120, 'stage': 7,
                         'p1_checkpoint_context': {'ok': True, 'checkpoint_enabled': True,
                             'context': 'tower_s7_real_checkpoint_v1', 'run_id': 'fixture',
                             'node_id': 'fixture_s7', 'encounter': {'stage': 7}, 'base_generation': 1},
                         'p1_checkpoint_progress': {'durable_serve_sequences': [1, 2, 3], 'next_serve_pulses': 3},
                         'canonical_windows': True, 'canonical_ring': False,
                         'm1_display': {'ok': True, 'renderer': 'forward_plus', 'window_size': [3840, 2160],
                                        'framebuffer_size': [3840, 2160], 'requested': display},
                         'm1_loadout_before': {'entries': 1, 'snapshot': {'complete': True}},
                         'm1_loadout_after_entries': 1,
                         'm3_fixture': {'ok': True, 'continuous_summon_verified': True, 'injection_count': 1,
                                        'arm': 'O', 'source_row_sha256': 'b' * 64,
                                        'baseline': {'active_slots': []}, 'applied': {'active_slots': []},
                                        'final': {'active_slots': []}, 'slots_unchanged': True,
                                        'natural_spawn_deferred_verified': True}})
    content = dict(schema=1, window=1, **{key: 0 for key in m3.CONTENT})
    content['guardian'] = dict(enabled=True, expected_pet_id='', active_pet_id='', update_calls=144,
                               summoned_calls=0, visible_calls=0, wrong_pet_calls=0)
    window = '[BattlePerf-Samples] stage=7 | ' + '; '.join(
        f"{key} avg={v['avg_us']}us max={v['max_us']}us n={v['n']}"
        for key, v in fixture()[0]['samples'].items()) + ' | content=' + json.dumps(content)
    (case / 'godot.log').write_text('\n'.join(['[BattlePerf-Loadout] {}', '[StutterF-CanonicalBegin]',
                                               window, *[f'TOWER_COMBAT_DURABLE sequence={i} generation={i+1} capture_usec=100 score_to_release_usec=1750000 gate_added_wait_usec=0 result=1' for i in (1, 2, 3)],
                                               '[StutterF-CanonicalEnd]', 'stutter_f_battle_perf_probe: ok']), encoding='utf-8')
    wrapper = case / 'wrapper.log'
    wrapper.write_text('STUTTER_F_PROBE_OK exit=0 companion_processes=0', encoding='utf-8')
    run = dict(stage=7, condition='D', leg=1, arm='O', case=str(case), log=str(wrapper),
               wrapper_exit=0, source_before=True, source_after=True)
    manifest = write('manifest.json', dict(tag='fixture', window_tag='fixture', candidate_head='fixture-head',
                                          source_receipt=source, source_receipt_sha256=sha(source),
                                          contract_path=contract, contract_sha256=sha(contract),
                                          profiles={'D': display}, fixture_environment={'reverse': '0'},
                                          purpose='canonical', contended=False, runs=[run]))
    return manifest, contract


class FrameCostP1Tests(unittest.TestCase):
    def test_partial_approval_never_silently_approves_deferred_score(self):
        candidate = policy()
        candidate.update(status='approved_partial', deferred_axes={'score_event_sum':
            {'owner': 'S5', 'reason': 'unlabelled deferred capture'}})
        candidate['ceilings_ms']['score_event_sum'] = None
        green = m3.frame_cost_decision([row(fixture(driver=90000))], candidate)
        self.assertEqual(('PASS_PARTIAL', 0, False),
                         (green['status'], green['exit_code'], green['coverage_complete']))
        self.assertGreater(green['deferred_axes'][0]['observed_ms'], 90)
        self.assertEqual(3, len(green['comparisons']))
        for axis in ('physics.update_driver.flow_update', 'draw.scene.playfield', 'stage7.pillar.total'):
            measured = row()
            measured['frame_cost']['axes_ms'][axis] = candidate['ceilings_ms'][axis] + .001
            red = m3.frame_cost_decision([measured], candidate)
            self.assertEqual(('RED', 1), (red['status'], red['exit_code']))
        candidate['deferred_axes'].clear()
        self.assertEqual('BLOCKED', m3.frame_cost_decision([row()], candidate)['status'])

    def test_control_tower_caps_and_observation_reverse_are_numeric(self):
        current = m3.m1.read_json(m3.FRAME_COST_POLICY)
        expected = {'physics.update_driver.flow_update': 3.19,
                    'draw.scene.playfield': 3.170, 'stage7.pillar.total': 2.040}
        measured = row()
        measured['admission_policy'] = 'p1_observed_contention'
        within = m3.frame_cost_decision([measured], current, observation_review=True)
        self.assertEqual(('OBSERVED_WITHIN_CAPS_PARTIAL', 2), (within['status'], within['exit_code']))
        self.assertEqual('INVALID', m3.frame_cost_decision([measured], current)['status'])
        for axis, cap in expected.items():
            self.assertEqual(cap, current['ceilings_ms'][axis])
            changed = copy.deepcopy(measured)
            changed['frame_cost']['axes_ms'][axis] = cap + .001
            result = m3.frame_cost_decision([changed], current, observation_review=True)
            self.assertEqual(('OBSERVED_OVER_CAP', 1), (result['status'], result['exit_code']))
            self.assertEqual([axis], [item['axis'] for item in result['comparisons'] if not item['pass']])
            print('P1_APPROVED_AXIS_REVERSE ' + json.dumps(result))

    def test_checkpoint_evidence_requires_real_numeric_progress(self):
        with tempfile.TemporaryDirectory() as directory:
            case = pathlib.Path(directory)
            write_admission_fixture(case)
            battle = m3.m1.read_json(case / 'battle.json')
            lines = m3.m1.read_text(case / 'godot.log').splitlines()
            self.assertEqual(3, len(m3.checkpoint_progress(battle, lines)['durable_events']))
            for bad in ([s for s in lines if 'TOWER_COMBAT_DURABLE' not in s],
                        [s.replace('generation=4', 'generation=2') for s in lines],
                        lines[:-2] + ['TOWER_COMBAT_SAVE_FAILED reason=test'] + lines[-2:]):
                with self.assertRaises(ValueError): m3.checkpoint_progress(battle, bad)

    def test_observed_contention_keeps_strict_red_and_never_certifies_gate(self):
        with tempfile.TemporaryDirectory() as directory:
            case = pathlib.Path(directory)
            manifest_path, contract_path = write_admission_fixture(case)
            manifest = m3.m1.read_json(manifest_path)
            manifest.update(purpose='p1_current_head_dispersion', contended=True, p1_observe_contention=True,
                            p1_estimator='minimum_of_leg_window_means', _manifest_path=manifest_path)
            (case / 'fixture_window_start.json').write_text(json.dumps({'tag': 'fixture', 'p1_observe_contention': True}))
            (case / 'fixture_window_end.json').write_text(json.dumps({'tag': 'fixture', 'flag_deleted': True, 'godot_count': 1}))
            receipt = m3.m1.read_json(case / 'run.json')
            receipt.update(require_exclusive=False, observe_io_contention=True, external_io_contaminated=True,
                           companion_before=[{'pid': 123}], companion_during=[{'pid': 123}],
                           external_io_samples=[{'sample': {'processes': [{'pid': 123}]}}] * 3)
            (case / 'run.json').write_text(json.dumps(receipt))
            (case / 'wrapper.log').write_text('STUTTER_F_PROBE_OK exit=0 companion_processes=1 acceptance=diagnostic_only output=fixture\n')
            contract = m3.m1.read_json(contract_path)
            observed = m3.inspect_p1_observation(manifest['runs'][0], manifest, contract)
            self.assertTrue(observed['eligible'], observed['invalid_reasons'])
            self.assertFalse(observed['strict_m3_eligible'])
            self.assertEqual(3, observed['contention_exposure']['io_exposed_samples'])
            m3.attach_frame_cost(observed)
            self.assertEqual(1, m3.frame_cost_decision([observed], policy())['exit_code'])
            receipt['external_io_samples'][0]['sample']['error'] = 'counter unavailable'
            (case / 'run.json').write_text(json.dumps(receipt))
            self.assertFalse(m3.inspect_p1_observation(manifest['runs'][0], manifest, contract)['eligible'])

    def test_cli_reuses_real_m3_m1_admission_then_cost_decision(self):
        with tempfile.TemporaryDirectory() as directory:
            case = pathlib.Path(directory)
            manifest, contract = write_admission_fixture(case)
            policy_path = case / 'test_only_policy.json'
            policy_path.write_text(json.dumps(policy()), encoding='utf-8')
            def run(name):
                output = case / (name + '.json')
                process = subprocess.run([sys.executable, str(pathlib.Path(m3.__file__)), manifest,
                                          '--contract', contract, '--output', str(output), '--frame-cost',
                                          '--frame-cost-policy', str(policy_path)], capture_output=True, text=True)
                self.assertTrue(output.exists(), process.stderr)
                return process.returncode, m3.m1.read_json(output)
            code, green = run('green')
            self.assertEqual(0, code, green)
            log = case / 'godot.log'
            log.write_text(log.read_text().replace('avg=2823.0us', 'avg=3359.0us'), encoding='utf-8')
            code, red = run('red')
            self.assertEqual((1, 'RED'), (code, red['judgment']['status']))
            self.assertEqual(3.359, red['runs'][0]['frame_cost']['axes_ms'][m3.m1.LABELS[0]])
            battle = m3.m1.read_json(case / 'battle.json')
            battle['m1_display']['framebuffer_size'] = [760, 750]
            (case / 'battle.json').write_text(json.dumps(battle), encoding='utf-8')
            code, invalid = run('bad_display')
            self.assertEqual((1, 'INVALID'), (code, invalid['judgment']['status']))
            self.assertTrue(invalid['runs'][0]['invalid_reasons'])

    def test_historical_regression_fixture_moves_three_axes_and_is_red(self):
        # Pillar 817 is synthetic: 290 + the handoff HUD component delta (769-242).
        # It is NOT a measured stage7 total. The 1us restore root is synthetic too.
        baseline = m3.frame_cost_decision([row()], policy())
        changed = row(fixture(flow=3359, driver=1437, controller=1260, pillar=817))
        reverse = m3.frame_cost_decision([changed], policy())
        self.assertEqual(('PASS', 0), (baseline['status'], baseline['exit_code']))
        self.assertEqual(('RED', 1), (reverse['status'], reverse['exit_code']))
        failed = {c['axis'] for c in reverse['comparisons'] if not c['pass']}
        self.assertEqual({'physics.update_driver.flow_update', 'score_event_sum', 'stage7.pillar.total'}, failed)
        print('P1_HANDOFF_DELTA_FIXTURE_NOT_RUNTIME ' + json.dumps({'before': baseline, 'after': reverse}))

    def test_each_axis_independently_changes_numeric_output_and_fails(self):
        for key, kwargs in [('physics.update_driver.flow_update', {'flow': 3500}),
                            ('draw.scene.playfield', {'playfield': 3500}),
                            ('score_event_sum', {'driver': 1200}),
                            ('stage7.pillar.total', {'pillar': 900})]:
            result = m3.frame_cost_decision([row(fixture(**kwargs))], policy())
            self.assertEqual(1, result['exit_code'])
            self.assertEqual([key], [c['axis'] for c in result['comparisons'] if not c['pass']])
            print('P1_AXIS_REVERSE ' + json.dumps(result))

    def test_empty_missing_meta_low_n_are_not_green(self):
        for windows in ([], fixture(n=99)):
            with self.assertRaises(ValueError):
                m3.frame_cost_axes(windows)
        for key in (*m3.m1.LABELS, 'stage7.pillar.total', *m3.SCORE_ROOTS):
            windows = fixture()
            del windows[0]['samples'][key]
            with self.assertRaises(ValueError):
                m3.frame_cost_axes(windows)
        windows = fixture()
        windows[0]['samples']['process.frame.intro'] = {'avg_us': 10, 'max_us': 1001, 'n': 144}
        with self.assertRaises(ValueError):
            m3.frame_cost_axes(windows)
        windows[0]['samples']['process.frame.intro']['max_us'] = 1000
        self.assertEqual(1, m3.frame_cost_axes(windows)['valid_windows'])

    def test_stopped_battle_exposes_missing_cost_without_zero_cost_green(self):
        windows = fixture() + fixture()
        del windows[1]['samples'][m3.m1.LABELS[0]]
        observed = m3.frame_cost_axes(windows, diagnostic_only=True)
        self.assertEqual('DIAGNOSTIC_ONLY_NOT_VALID_COST', observed['status'])
        self.assertEqual(1, observed['labels'][m3.m1.LABELS[0]]['missing_windows'])
        self.assertAlmostEqual(2.823, observed['axes_ms'][m3.m1.LABELS[0]])
        with self.assertRaises(ValueError):
            m3.frame_cost_axes(windows)
        result = m3.frame_cost_decision([{'eligible': False,
                                         'frame_cost_observation': observed}], policy(), True)
        self.assertEqual(('INVALID', 1), (result['status'], result['exit_code']))

    def test_present_window_mean_is_m1_not_call_weighted_or_zero_filled(self):
        windows = fixture() + fixture(flow=4823)
        windows[1]['samples']['physics.update_driver.flow_update']['n'] = 1
        for label in list(windows[1]['samples']):
            if label.startswith('physics.score_event.'):
                del windows[1]['samples'][label]
        result = m3.frame_cost_axes(windows)
        self.assertAlmostEqual(3.823, result['axes_ms'][m3.m1.LABELS[0]])
        self.assertAlmostEqual(.414, result['axes_ms']['score_event_sum'])
        self.assertEqual(1, result['labels'][m3.SCORE_ROOTS[1]]['missing_windows'])
        self.assertAlmostEqual(.265, result['score_root_sum_ms'])

    def test_policy_absent_unapproved_nonfinite_and_bool_are_blocked(self):
        for change in ({'status': 'pending'}, {'approved_by': None}, {'score_labels': []},
                       {'measurement_evidence': ['one']}, {'measurement_evidence': ['same'] * 3}):
            p = policy()
            p.update(change)
            self.assertEqual(2, m3.frame_cost_decision([row()], p)['exit_code'])
        for value in (None, True, float('nan'), float('inf'), -1, 0):
            p = policy()
            p['ceilings_ms'][m3.m1.LABELS[0]] = value
            self.assertEqual(2, m3.frame_cost_decision([row()], p)['exit_code'])
        current = m3.m1.read_json(m3.FRAME_COST_POLICY)
        self.assertIsNone(current['ceilings_ms']['score_event_sum'])
        self.assertEqual('PASS_PARTIAL', m3.frame_cost_decision([row()], current)['status'])

    def test_one_leg_gate_and_three_independent_leg_calibration(self):
        rows = [row(fixture(flow=cost), 'leg' + str(i)) for i, cost in enumerate((2800, 3000, 3224))]
        self.assertEqual(1, m3.frame_cost_decision(rows, policy())['exit_code'])
        self.assertEqual(1, m3.frame_cost_decision(rows[:2], policy(), True)['exit_code'])
        result = m3.frame_cost_decision(rows, policy(), True)
        self.assertEqual(('CALIBRATION_ONLY', 2), (result['status'], result['exit_code']))
        self.assertAlmostEqual(.424, result['dispersion'][m3.m1.LABELS[0]]['range_ms'])
        self.assertEqual(2.8, result['dispersion'][m3.m1.LABELS[0]]['minimum_estimate_ms'])
        self.assertNotIn('mean_ms', result['dispersion'][m3.m1.LABELS[0]])
        for mutate in ('duplicate', 'source', 'invalid', 'labels'):
            changed = copy.deepcopy(rows)
            if mutate == 'duplicate': changed[-1]['case'] = rows[0]['case']
            if mutate == 'source': changed[-1]['runtime_source_sha256'] = 'different'
            if mutate == 'invalid': changed[-1]['eligible'] = False
            if mutate == 'labels': changed[-1]['frame_cost']['score_labels'].append('new')
            self.assertEqual('INVALID', m3.frame_cost_decision(changed, policy(), True)['status'])

    def test_floor_identity_is_explicit(self):
        windows = fixture()
        windows[0]['stage'] = 1
        windows[0]['samples']['stage1.pillar.total'] = windows[0]['samples'].pop('stage7.pillar.total')
        result = m3.frame_cost_axes(windows)
        self.assertIn('stage1.pillar.total', result['axes_ms'])
        self.assertNotIn('stage7.pillar.total', result['axes_ms'])

    def test_ci_prepush_deterministic_checks_and_nightly_only_measurement(self):
        root = pathlib.Path(__file__).resolve().parents[3]
        for relative in ('.github/workflows/godot-ci.yml', 'godot/tools/run_pre_push_checks.ps1',
                         'godot/tools/run_nightly_smoke.ps1'):
            text = (root / relative).read_text(encoding='utf-8-sig')
            self.assertIn('test_frame_cost_p1.py', text)
            if 'run_nightly' not in relative:
                self.assertNotIn('-FrameCostGate', text)
                self.assertNotIn('run_stutter_m3_leg.ps1', text)
                self.assertIn('res://tests/frame_cost_p1_context_smoke.gd', text)
            else:
                self.assertIn('Invoke-NightlyFrameCostP1', text)


if __name__ == '__main__':
    if '--reverse-fixture' in sys.argv:
        result = m3.frame_cost_decision([row(fixture(flow=3359, driver=1437, controller=1260, pillar=817))], policy())
        print('P1_REVERSE_FIXTURE_NOT_RUNTIME ' + json.dumps(result))
        sys.exit(result['exit_code'])
    unittest.main()
