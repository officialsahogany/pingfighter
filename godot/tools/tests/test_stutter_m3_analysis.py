import copy
import json
import pathlib
import sys
import unittest

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[1]))
from analyze_stutter_m3 import ARMS, CONTENT, content_windows, judge
from analyze_stutter_m1 import LABELS


class M3Tests(unittest.TestCase):
    contract = {'prediction': {'flow_target_ms': 3.881, 'flow_tolerance_ms': 0.190}}

    def rows(self, g_cost=3.881, g_rate=27):
        return [dict(arm=arm, leg=leg, case=arm + str(leg), eligible=True,
                     purpose='canonical', valid_windows=100,
                     doubling_windows=g_rate if arm in ('G', 'GI') else 0,
                     doubling_pct=g_rate if arm in ('G', 'GI') else 0,
                     runtime_source_sha256='same', means={k: {'window_n': 100,
                     'window_mean_ms': g_cost if arm in ('G', 'GI') else 2.4} for k in LABELS})
                for arm in ARMS for leg in (1, 2)]

    def test_preregistered_cost_and_doubling_are_distinct(self):
        self.assertEqual('SUPPORTED', judge(self.rows(), self.contract)['prediction'])
        self.assertEqual('COST_SUPPORTED_DOUBLING_NOT_INCREASED', judge(self.rows(g_rate=0), self.contract)['prediction'])
        self.assertEqual('COST_TARGET_NOT_REPRODUCED', judge(self.rows(g_cost=3.3), self.contract)['prediction'])
        self.assertEqual('INJECTION_AUDIT_REQUIRED_NO_COST_RISE', judge(self.rows(g_cost=2.4), self.contract)['prediction'])

    def test_bad_leg_preserved_and_extension_required(self):
        rows = self.rows()
        rows[0].update(doubling_pct=30, doubling_windows=30)
        result = judge(rows, self.contract)
        self.assertEqual(['O'], result['needs_more_legs'])
        self.assertEqual(200, result['arms']['O']['valid_windows'])
        self.assertEqual(15, result['arms']['O']['doubling_pct'])
        self.assertEqual('UNTESTED', result['prediction'])

    def test_contended_experiment_never_enters_prediction_even_without_io_hit(self):
        clean = self.rows()
        experiment = copy.deepcopy(clean[2])
        experiment.update(case='G_experiment', leg=3, contended=True,
                          purpose='io_gate_experiment', doubling_pct=100, doubling_windows=100)
        self.assertEqual(judge(clean, self.contract), judge(clean + [experiment], self.contract))
        experiment['purpose'] = 'canonical'
        self.assertEqual(judge(clean, self.contract), judge(clean + [experiment], self.contract))

    def test_insufficient_duplicate_and_mixed_source_are_not_support(self):
        rows = self.rows()
        self.assertEqual('UNTESTED', judge(rows[:-1], self.contract)['prediction'])
        self.assertEqual('INVALID_DUPLICATE_LEGS', judge(rows + [rows[0]], self.contract)['prediction'])
        rows[0]['runtime_source_sha256'] = 'different'
        self.assertEqual('INVALID_MIXED_SOURCE', judge(rows, self.contract)['prediction'])

    def log(self, **changes):
        guardian = dict(enabled=True, active_pet_id='orosha', expected_pet_id='orosha',
                        update_calls=144, summoned_calls=144, visible_calls=144, wrong_pet_calls=0)
        guardian.update(changes)
        content = dict(schema=1, window=1, guardian=guardian, **{k: 0 for k in CONTENT})
        return ['[StutterF-CanonicalBegin] stage=7', '[BattlePerf-Samples] stage=7 | '
                '00.playfield_frame_total avg=4000us max=8000us n=144; '
                'process.shell.delta avg=13889us max=27776us n=144 | content=' + json.dumps(content),
                '[StutterF-CanonicalEnd] stage=7']

    def test_owned_stowed_partial_missing_wrong_guardians_rejected(self):
        self.assertEqual(1, content_windows(self.log(), 'G', 'orosha')[0]['doubling'])
        for change in ({'summoned_calls': 0}, {'summoned_calls': 143}, {'visible_calls': 0},
                       {'wrong_pet_calls': 1}, {'active_pet_id': ''}, {'enabled': False}, {'update_calls': 0}):
            with self.assertRaises(ValueError):
                content_windows(self.log(**change), 'G', 'orosha')
        with self.assertRaises(ValueError):
            content_windows(self.log(), 'O', 'orosha')

    def test_threshold_stays_27776(self):
        lines = [line.replace('max=27776us', 'max=27775us') for line in self.log()]
        self.assertEqual(0, content_windows(lines, 'G', 'orosha')[0]['doubling'])

    def test_excluded_control_window_without_physics_keeps_its_exclusion(self):
        empty = self.log(active_pet_id='', expected_pet_id='', update_calls=0,
                         summoned_calls=0, visible_calls=0)
        low_n = [line.replace('n=144', 'n=92') for line in empty]
        row = content_windows(low_n, 'I', 'orosha')[0]
        self.assertFalse(row['combat'])
        self.assertFalse(row['guardian_observed'])
        self.assertEqual('playfield_n<100 (92)', row['reason'])
        # No-update combat windows remain invalid even for the control.
        with self.assertRaises(ValueError):
            content_windows(empty, 'I', 'orosha')
        # Exclusion never licenses active guardians in O/I.
        active = [line.replace('n=144', 'n=92') for line in self.log()]
        with self.assertRaises(ValueError):
            content_windows(active, 'I', 'orosha')
        # G/GI still require positive activation evidence in every window.
        guardian_gap = [line.replace('n=144', 'n=92') for line in
                        self.log(update_calls=0, summoned_calls=0, visible_calls=0)]
        with self.assertRaises(ValueError):
            content_windows(guardian_gap, 'G', 'orosha')


if __name__ == '__main__':
    unittest.main()
