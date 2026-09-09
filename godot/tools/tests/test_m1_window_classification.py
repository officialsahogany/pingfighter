import csv
import pathlib
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(pathlib.Path(__file__).parents[1]))

from m1_window_classification import classify_window, validate_reference
from analyze_stutter_f_samples import parse_windows


class WindowClassificationTest(unittest.TestCase):
    def window(self, n=144, delta=27776, **extra):
        samples = {'00.playfield_frame_total': {'n': n},
                   'process.shell.delta': {'max_us': delta},
                   'draw.shell.total': {'max_us': 10000},
                   'physics.shell.total': {'max_us': 10000}}
        samples.update(extra)
        return {'line': 1, 'stage': 5, 'samples': samples}

    def test_meta_ablation_reintroduces_the_noncombat_doubling(self):
        w = self.window(**{'physics.update_driver.scoreboard_result': {'max_us': 2413}})
        actual = classify_window(w)
        self.assertEqual('meta:scoreboard_result', actual['reason'])
        self.assertFalse(actual['combat'])
        self.assertEqual(1, actual['doubling'])
        with patch('m1_window_classification.META_LABELS', ()):
            self.assertTrue(classify_window(w)['combat'])

    def test_low_n_has_priority_without_erasing_observed_delta(self):
        w = self.window(n=99, **{'process.frame.intro': {'max_us': 1001}})
        actual = classify_window(w)
        self.assertEqual('playfield_n<100 (99)', actual['reason'])
        self.assertEqual(1, actual['doubling'])
        self.assertFalse(actual['combat'])

    def test_explicit_boundary_and_ordinary_gate_labels(self):
        w = self.window(**{'physics.frame.gate.stage_transition_loading': {'max_us': 999999},
                           'process.frame.intro': {'max_us': 1000}})
        self.assertTrue(classify_window(w)['combat'])
        w['samples']['process.frame.intro']['max_us'] = 1001
        self.assertEqual('meta:intro', classify_window(w)['reason'])

    def test_residual_proxy_is_separate_from_combat_inclusion(self):
        w = self.window(delta=40000)
        self.assertEqual('INCLUDED', classify_window(w)['class'])
        w['samples']['process.shell.delta']['max_us'] = 40001
        actual = classify_window(w)
        self.assertEqual('INCLUDED_CONTAMINATED', actual['class'])
        self.assertTrue(actual['combat'])
        self.assertFalse(actual['clean_proxy'])

    def test_reference_mismatch_fails_closed(self):
        line = ('[BattlePerf-Samples] stage=5 | 00.playfield_frame_total avg=1us max=2us n=144; '
                'process.shell.delta avg=13889us max=27776us n=144; '
                'draw.shell.total avg=1us max=10000us n=144; '
                'physics.shell.total avg=1us max=10000us n=144; '
                'physics.update_driver.scoreboard_result avg=30us max=2413us n=144')
        window = next(parse_windows([line]))
        row = classify_window(window)
        keys = ['stage', 'playfield_n', 'delta_max_ms', 'draw_total_ms', 'physics_total_ms',
                'doubling', 'class', 'reason', 'flow_update_avg_ms', 'playfield_draw_avg_ms']
        with tempfile.TemporaryDirectory() as directory:
            root = pathlib.Path(directory)
            log, reference = root / 'godot.log', root / 'window_classification.csv'
            log.write_text(line, encoding='utf-8')
            def write_reference():
                with reference.open('w', encoding='utf-8', newline='') as handle:
                    writer = csv.DictWriter(handle, fieldnames=['window_index'] + keys)
                    writer.writeheader()
                    writer.writerow({'window_index': 1, **{key: row[key] for key in keys}})
            write_reference()
            self.assertEqual(1, validate_reference(log, reference)['matched_rows'])
            row['class'], row['reason'] = 'INCLUDED', ''
            write_reference()
            with self.assertRaisesRegex(ValueError, 'does not match reference'):
                validate_reference(log, reference)


if __name__ == '__main__':
    unittest.main()
