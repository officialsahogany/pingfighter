"""Offline counterexamples for S57 evidence tools; no Godot or shared gate writes."""
import copy
import hashlib
import json
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from analyze_stutter_s57 import compare, inspect_leg, inspect_set
from inspect_stutter_s57_gate import blob_oid, match


def numeric_leg(number, windows, doubles, freezes=0):
    return {"stage": 5, "leg": str(number), "performance_eligible": True,
            "valid_windows": windows, "doubling_windows": doubles,
            "combat_ge250ms_windows": freezes}


class ComparisonCounterexamples(unittest.TestCase):
    def test_actual_176_windows_and_missing_stage_are_distinct(self):
        result = compare([numeric_leg(1, 59, 1), numeric_leg(2, 58, 1), numeric_leg(3, 59, 0)])
        self.assertTrue(result[0]["method_a_numeric_condition"])
        self.assertTrue(result[0]["method_b_numeric_condition"])
        self.assertFalse(result[0]["recorded_windows_equal_177"])
        self.assertFalse(result[1]["method_a_numeric_condition"])

    def test_single_leg_exact_15_fails_a_b_can_pass(self):
        result = compare([numeric_leg(1, 20, 3), numeric_leg(2, 20, 0), numeric_leg(3, 20, 0)])[0]
        self.assertFalse(result["method_a_numeric_condition"])
        self.assertTrue(result["method_b_numeric_condition"])

    def test_aggregate_exact_15_and_single_over_25_fail_b(self):
        result = compare([numeric_leg(1, 20, 3), numeric_leg(2, 20, 3), numeric_leg(3, 20, 3)])[0]
        self.assertFalse(result["method_b_numeric_condition"])
        result = compare([numeric_leg(1, 100, 26), numeric_leg(2, 100, 0), numeric_leg(3, 100, 0)])[0]
        self.assertFalse(result["method_b_numeric_condition"])
        result = compare([numeric_leg(1, 100, 25), numeric_leg(2, 100, 0), numeric_leg(3, 100, 0)])[0]
        self.assertTrue(result["method_b_numeric_condition"])

    def test_no_rounding_before_comparison(self):
        result = compare([numeric_leg(i, 10001, 1500) for i in range(3)])[0]
        self.assertTrue(result["method_a_numeric_condition"])
        self.assertTrue(result["method_b_numeric_condition"])

    def test_invalid_duplicate_or_zero_leg_never_passes(self):
        rows = [numeric_leg(i, 59, 0) for i in range(3)]
        rows[1]["performance_eligible"] = False
        self.assertFalse(compare(rows)[0]["method_b_numeric_condition"])
        rows[1] = copy.deepcopy(rows[0])
        self.assertFalse(compare(rows)[0]["complete_three_legs"])
        rows[1] = numeric_leg(1, 0, 0)
        self.assertFalse(compare(rows)[0]["method_a_numeric_condition"])

    def test_f8_is_independent_of_doubling(self):
        result = compare([numeric_leg(1, 59, 0), numeric_leg(2, 58, 0, 1), numeric_leg(3, 59, 0)])[0]
        self.assertTrue(result["method_b_numeric_condition"])
        self.assertFalse(result["f8_observed_component_window_numeric_condition"])


class RawReceiptCounterexamples(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="s57_evidence_test_")
        self.case = Path(self.temp.name)
        self.log = self.case / "driver.log"
        self.log.write_text("STUTTER_F_PROBE_START probe=battle output=" + str(self.case)
                            + "\nSTUTTER_F_PROBE_OK exit=0 companion_processes=0 acceptance=diagnostic_only output="
                            + str(self.case) + "\n", encoding="utf-8")
        self.leg = {"stage": 5, "leg": "1", "ring": False, "wrapper_exit": 0, "log": str(self.log)}
        self.run = {"engine_exit": 0, "serious_errors": 0, "require_exclusive": True,
                    "companion_before": [], "companion_during": [], "canonical_ring": False,
                    "canonical_windows": True, "priority_gate": {"priority": "BelowNormal", "utc": "2026-09-07T00:00:00Z"},
                    "priority_drift": [], "disk_environment_contaminated": False,
                    "disk_samples": [{"phase": p, "free_bytes": 10_000_000_000}
                                     for p in ("before_launch", "running", "after_exit")]}
        self.battle = {"canonical_ring": False, "canonical_windows": True, "collected": True,
                       "mode": "steady", "stage": 5, "duration_sec": 120, "measurement_window": [760, 750],
                       "measurement_flags": ["battle_perf_log", "battle_perf_samples"], "editor_observer_only": False,
                       "input_modules_cached_before_measurement": {str(i): True for i in range(4)},
                       "repair_reverse_flags": {"input": "0"}}
        for name in ("display_metadata_at_playable", "display_metadata_at_finish"):
            self.battle[name] = {"ready": True, "boot_queries": 1, "periodic_queries": 0}
        (self.case / "godot.log").write_text(
            "[BattlePerf-Samples] stage=5 | process.frame.intro avg=300000us max=300000us n=1\n"
            "[StutterF-CanonicalBegin] stage=5 duration_sec=120.000\n"
            "[BattlePerf-Samples] stage=5 | 00.playfield_frame_total avg=100us max=100us n=144 ; process.shell.delta avg=13888us max=27776us n=144\n"
            "[BattlePerf-Samples] stage=5 | 00.playfield_frame_total avg=100us max=100us n=63 ; process.shell.delta avg=13888us max=27775us n=63 ; physics.shell.total avg=250000us max=250000us n=1 ; physics.round_restart.max avg=250000us max=250000us n=1\n"
            "[StutterF-CanonicalEnd] stage=5\n"
            "stutter_f_battle_perf_probe: ok\n", encoding="utf-8")

    def tearDown(self):
        self.temp.cleanup()

    def inspect(self):
        (self.case / "run.json").write_text(json.dumps(self.run), encoding="utf-8")
        (self.case / "battle.json").write_text(json.dumps(self.battle), encoding="utf-8")
        return inspect_leg(self.leg)

    def test_original_boundaries_partial_stall_and_nested_label_dedup(self):
        row = self.inspect()
        self.assertTrue(row["performance_eligible"], row["invalid_reasons"])
        self.assertEqual((row["valid_windows"], row["doubling_windows"], row["excluded_windows"]), (1, 1, 1))
        self.assertEqual(row["combat_ge250ms_windows"], 1)
        self.assertEqual(row["whole_log_ge250ms_windows"], 2)

    def test_removed_terminal_line_is_red(self):
        self.log.write_text("STUTTER_F_PROBE_START output=" + str(self.case) + "\n", encoding="utf-8")
        self.assertFalse(self.inspect()["performance_eligible"])

    def test_callback_query_reverse_cannot_be_canonical(self):
        self.battle["repair_reverse_flags"] = {"callback_query": "1"}
        row = self.inspect()
        self.assertFalse(row["performance_eligible"])
        self.assertIn("callback query reverse is not canonical", row["invalid_reasons"])
        self.battle["repair_reverse_flags"]["callback_query"] = "0"
        self.assertTrue(self.inspect()["performance_eligible"])

    def test_successful_child_cannot_override_failed_or_incomplete_set(self):
        self.assertTrue(self.inspect()["performance_eligible"])
        manifest = {"runs": [self.leg], "exit_code": 0}
        self.assertTrue(inspect_set(manifest)[0]["performance_eligible"])
        for exit_code, error in ((1, "Source changed after leg"), (None, None), (0, "Lane release failed")):
            manifest.update(exit_code=exit_code, error=error)
            row = inspect_set(manifest)[0]
            self.assertFalse(row["performance_eligible"])
            self.assertEqual((row["valid_windows"], row["doubling_windows"]), (1, 1))
            self.assertTrue(any("set incomplete or failed" in reason for reason in row["invalid_reasons"]))

    def test_ring_intrusion_and_missing_disk_receipt_are_red(self):
        self.run["companion_during"] = [{"pid": 42, "command": "external fixture"}]
        self.assertFalse(self.inspect()["performance_eligible"])
        self.run["companion_during"] = []
        self.battle["canonical_ring"] = True
        self.assertFalse(self.inspect()["performance_eligible"])
        self.battle["canonical_ring"] = False
        self.run["disk_samples"] = []
        self.assertFalse(self.inspect()["performance_eligible"])

    def test_no_launch_is_retained_as_invalid(self):
        self.log.write_text("blocked before launch", encoding="utf-8")
        row = self.inspect()
        self.assertFalse(row["performance_eligible"])
        self.assertEqual(row["leg"], "1")


class SourceIdentityCounterexamples(unittest.TestCase):
    def test_line_endings_are_distinct_from_code_change(self):
        source = b"extends Node\n"
        self.assertEqual(match(source.replace(b"\n", b"\r\n"), blob_oid(source)), "eol_only")
        self.assertEqual(match(b"extends Resource\n", blob_oid(source), source), "mismatch")

    def test_hydrated_lfs_size_and_hash_both_must_match(self):
        payload = b"\0image fixture"
        pointer = ("version https://git-lfs.github.com/spec/v1\n"
                   "oid sha256:" + hashlib.sha256(payload).hexdigest() + "\nsize " + str(len(payload)) + "\n").encode()
        self.assertEqual(match(payload, blob_oid(pointer), pointer), "exact_lfs_payload")
        self.assertEqual(match(payload + b"x", blob_oid(pointer), pointer), "mismatch")


if __name__ == "__main__":
    unittest.main(verbosity=2)
