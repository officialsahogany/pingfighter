import copy
import hashlib
import json
import pathlib
import statistics
import sys
import tempfile
import unittest
from unittest import mock

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[1]))
import analyze_stutter_m4_pairs as m4
import stutter_m4_source_audit as source_audit


class PairedDecisionTests(unittest.TestCase):
    def rows(self, differences=(.3, .4, .5)):
        return [dict(manifest='p' + str(i), pair=i, attempt=1, eligible=True,
                     difference_ms=value, runtime_source_sha256='runtime', source_receipt_sha256='receipt',
                     legs=[{'case': str(i) + mode} for mode in ('BEFORE', 'AFTER')])
                for i, value in enumerate(differences, 1)]

    def test_aba_order_and_signed_difference(self):
        self.assertEqual([['BEFORE', 'AFTER'], ['AFTER', 'BEFORE'], ['BEFORE', 'AFTER']],
                         [m4.expected_modes(i) for i in (1, 2, 3)])
        result = m4.judge(self.rows())
        self.assertEqual('ACCEPT', result['status'])
        self.assertAlmostEqual(.4, result['mean_difference_ms'])
        self.assertAlmostEqual(.1, result['sample_sd_difference_ms'])

    def test_zero_and_negative_sign_are_red(self):
        for values in ((0, .4, .5), (-.01, 1, 1)):
            self.assertEqual('NOT_ACCEPTED', m4.judge(self.rows(values))['status'])

    def test_sd_not_standard_error_and_no_outlier_removal(self):
        values = (.02, .02, .8)
        self.assertGreater(statistics.mean(values), statistics.stdev(values) / 3 ** .5)
        result = m4.judge(self.rows(values))
        self.assertEqual('NOT_ACCEPTED', result['status'])
        self.assertEqual(list(values), result['differences_ms'])

    def test_new_rule_has_no_single_leg_or_point_424_exception(self):
        self.assertEqual('ACCEPT', m4.judge(self.rows((.01, .02, .03)))['status'])
        self.assertEqual('INCOMPLETE', m4.judge(self.rows((2, 2)))['status'])

    def test_invalid_whole_pair_retained_and_retry_both_legs(self):
        rows = self.rows()
        bad = copy.deepcopy(rows[0])
        bad.update(eligible=False, manifest='failed', attempt=1)
        rows[0].update(attempt=2, legs=[{'case': 'retry-before'}, {'case': 'retry-after'}])
        result = m4.judge([bad] + rows)
        self.assertEqual('ACCEPT', result['status'])
        self.assertEqual(['failed'], result['excluded_attempts'])

    def test_no_choice_between_two_valid_attempts(self):
        rows = self.rows()
        extra = dict(rows[0], attempt=2, legs=[{'case': 'extra-before'}, {'case': 'extra-after'}])
        self.assertEqual('INVALID_EXTRA_VALID_PAIR_NO_SELECTION_ALLOWED', m4.judge(rows + [extra])['status'])

    def test_duplicates_source_and_nonfinite_are_red(self):
        rows = self.rows()
        self.assertEqual('INVALID_DUPLICATE_ATTEMPT_OR_CASE', m4.judge(rows + [rows[0]])['status'])
        rows[0]['source_receipt_sha256'] = 'changed'
        self.assertEqual('INVALID_MIXED_SOURCE', m4.judge(rows)['status'])
        rows = self.rows((.3, float('nan'), .5))
        self.assertEqual('INVALID_NONFINITE_DIFFERENCE', m4.judge(rows)['status'])


class SourceAuditTests(unittest.TestCase):
    def test_success_error_and_overwrite_are_recorded(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = pathlib.Path(tmp)
            receipt = root / 'source.json'
            receipt.write_text('{}', encoding='utf-8')
            def success(_repo, _receipt):
                # Actual disk API read, not injected zero IO counters.
                receipt.read_bytes()
            row = source_audit.audited_verify(root, receipt, root / 'good.json', success)
            self.assertTrue(row['ok'])
            self.assertGreaterEqual(row['read_bytes'], 0)
            def failure(_repo, _receipt):
                raise ValueError('deliberate source mismatch')
            with self.assertRaisesRegex(ValueError, 'deliberate'):
                source_audit.audited_verify(root, receipt, root / 'bad.json', failure)
            self.assertFalse(json.loads((root / 'bad.json').read_text())['ok'])
            with self.assertRaisesRegex(ValueError, 'overwrite'):
                source_audit.audited_verify(root, receipt, root / 'good.json', success)


class PairReceiptTests(unittest.TestCase):
    def make_fixture(self, root):
        def write(name, value):
            path = root / name
            path.write_text(json.dumps(value), encoding='utf-8')
            return str(path)
        def sha(path):
            return hashlib.sha256(pathlib.Path(path).read_bytes()).hexdigest()
        source = write('source.json', {'repository': str(root)})
        slots = []
        for index, mode in enumerate(m4.expected_modes(2), 1):
            slots.append(dict(position=index, mode=mode, baseline='1' if mode == 'BEFORE' else '0',
                              tag=mode, leg=2, manifest=str(root / (mode + '.json'))))
        plan = dict(purpose='m4_paired_acceptance', pair=2, attempt=1, window_tag='shared', slots=slots,
                    source_receipt=source, source_receipt_sha256=sha(source), contract_sha256='contract',
                    project_path=str(root / 'godot'), metric=m4.FLOW, difference='BEFORE_MINUS_AFTER',
                    dispersion='sample_sd_of_three_paired_differences', acceptance='all_three_differences_positive_and_mean_gt_sample_sd',
                    created_kst='2026-09-11T00:00:00+09:00')
        plan_path = write('plan.json', plan)
        switches = []
        for index, slot in enumerate(slots):
            timestamp = '2026-09-11T00:%02d:00+09:00' % (index * 10 + 1)
            case = root / ('case_' + slot['mode'])
            case.mkdir()
            (case / 'run.json').write_text(json.dumps({'project': str(root / 'godot')}))
            audits = [write(slot['mode'] + str(i) + '_io.json', dict(ok=True,
                      purpose='source_verification_io_not_mode_switch', source_receipt=source,
                      threshold_bytes_sec=33554432, read_bytes=1024, write_bytes=0,
                      elapsed_seconds=.1, logical_bytes_sec=10240, at_or_above_32mib_sec=False)) for i in range(2)]
            write(slot['mode'] + '.json', dict(window_tag='shared', tag=slot['tag'], m4_mode=slot['mode'],
                  m4_pair_plan_sha256=sha(plan_path), m4_pair_plan_path=plan_path, source_receipt_sha256=sha(source),
                  contract_sha256='contract', m4_mode_environment={'STUTTER_M4_BASELINE': slot['baseline'], 'STUTTER_M4_PROFILE': '1'},
                  runs=[dict(arm='GI', leg=2, case=str(case))], started_kst=timestamp,
                  finished_kst='2026-09-11T00:%02d:00+09:00' % (index * 10 + 5), m4_source_io_receipts=audits))
            switches.append(dict(position=index+1, mode=slot['mode'], baseline=slot['baseline'], utc=timestamp,
                                 read_bytes=0, write_bytes=0, elapsed_seconds=.01, logical_bytes_sec=0,
                                 at_or_above_32mib_sec=False))
        return pathlib.Path(write('pair.json', dict(purpose='m4_paired_acceptance', pair=2, attempt=1,
                   plan_path=plan_path, plan_sha256=sha(plan_path), completed=True, release_ok=True, switches=switches)))

    def test_inspection_uses_existing_leg_gate_and_keeps_b_minus_a_when_reversed(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = pathlib.Path(tmp)
            path = self.make_fixture(root)
            def inspect(run, manifest, _contract):
                return dict(eligible=True, runtime_source_sha256='same', case=run['case'],
                            means={m4.FLOW: {'window_mean_ms': 3.0 if manifest['m4_mode'] == 'BEFORE' else 2.6}})
            with mock.patch.object(m4.m3, 'inspect_run', side_effect=inspect) as original_gate:
                result = m4.inspect_pair(path, {})
                self.assertTrue(result['eligible'], result)
                self.assertEqual(2, original_gate.call_count)
                self.assertAlmostEqual(.4, result['difference_ms'])
            with mock.patch.object(m4.m3, 'inspect_run', side_effect=lambda *args: dict(inspect(*args), eligible=False)):
                self.assertFalse(m4.inspect_pair(path, {})['eligible'])
            # Mutation of a planned leg's mode must fail before it can be averaged.
            leg = root / 'BEFORE.json'
            data = json.loads(leg.read_text())
            data['m4_mode_environment']['STUTTER_M4_BASELINE'] = '0'
            leg.write_text(json.dumps(data))
            with mock.patch.object(m4.m3, 'inspect_run', side_effect=inspect):
                self.assertFalse(m4.inspect_pair(path, {})['eligible'])


    def test_io_threshold_is_recorded_without_inventing_a_new_validity_gate(self):
        audit = dict(read_bytes=33554432, write_bytes=0, elapsed_seconds=1,
                     logical_bytes_sec=33554432, at_or_above_32mib_sec=True)
        m4.validate_io(audit)
        with self.assertRaisesRegex(ValueError, 'threshold'):
            m4.validate_io(dict(audit, at_or_above_32mib_sec=False))
        with self.assertRaisesRegex(ValueError, 'read_bytes'):
            m4.validate_io(dict(audit, read_bytes=-1))


if __name__ == '__main__':
    unittest.main()
