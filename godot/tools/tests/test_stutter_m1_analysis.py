import pathlib
import json
import hashlib
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(pathlib.Path(__file__).parents[1]))

from analyze_stutter_m1 import factorial, means, inspect_run, runtime_identity
from inspect_stutter_m1_source import pin_generated_metadata


class M1AnalysisTest(unittest.TestCase):
    def rows(self):
        return [{"stage": 1, "condition": key, "leg": leg, "eligible": True,
                 "case": key + str(leg), "runtime_source_sha256": "same-runtime",
                 "valid_windows": 100, "doubling_windows": doubled}
                for key, doubled in zip("ABCD", (1, 4, 8, 20)) for leg in (1, 2)]

    def test_factorial_differences_include_interaction(self):
        result = factorial(self.rows())[0]
        self.assertTrue(result["complete_factorial"])
        effects = result["effects_pp"]
        self.assertEqual(3, effects["renderer_at_small_B_minus_A"])
        self.assertEqual(12, effects["renderer_at_4k_D_minus_C"])
        self.assertEqual(9, effects["interaction_D_minus_B_minus_C_plus_A"])
        self.assertEqual(19, effects["combined_D_minus_A"])

    def test_missing_duplicate_or_contaminated_leg_cannot_complete(self):
        missing = self.rows()[:-1]
        duplicate = self.rows()
        duplicate[-1]["leg"] = 1
        contaminated = self.rows()
        contaminated[-1]["eligible"] = False
        for rows in (missing, duplicate, contaminated):
            self.assertFalse(factorial(rows)[0]["complete_factorial"])
            self.assertIsNone(factorial(rows)[0]["effects_pp"])

    def test_resume_keeps_valid_legs_but_rejects_mixed_runtime_or_case_reuse(self):
        rows = self.rows()
        failed = dict(rows[0], eligible=False, case="failed-attempt")
        self.assertTrue(factorial(rows + [failed])[0]["complete_factorial"])
        rows[-1]["runtime_source_sha256"] = "changed-runtime"
        self.assertFalse(factorial(rows)[0]["complete_factorial"])
        rows[-1]["runtime_source_sha256"] = "same-runtime"
        rows[-1]["case"] = rows[0]["case"]
        self.assertFalse(factorial(rows)[0]["complete_factorial"])
        rows = self.rows()
        for row in rows:
            row["loadout_snapshot"] = {"inventory": []}
        rows[-1]["loadout_snapshot"] = {"inventory": ["unexpected_item"]}
        self.assertFalse(factorial(rows)[0]["complete_factorial"])

    def test_runtime_identity_covers_runtime_and_metadata_but_allows_runner_updates(self):
        with tempfile.TemporaryDirectory() as directory:
            path = pathlib.Path(directory) / "source.json"
            source = {"gate_head_stable": True, "expected_head": "head", "source_exact": True,
                      "files": [{"path": "godot/a.gd", "sha256": "a" * 64},
                                {"path": "godot/a.gd.uid", "sha256": "b" * 64},
                                {"path": "godot/tools/runner.ps1", "sha256": "c" * 64}]}
            manifest = {"source_receipt": str(path), "candidate_head": "head"}
            def identity():
                path.write_text(json.dumps(source), encoding="utf-8")
                manifest["source_receipt_sha256"] = hashlib.sha256(path.read_bytes()).hexdigest()
                return runtime_identity(manifest)
            before = identity()
            source["files"][-1]["sha256"] = "d" * 64
            self.assertEqual(before, identity())
            source["files"][1]["sha256"] = "e" * 64
            self.assertNotEqual(before, identity())
            source["source_exact"] = False
            with self.assertRaises(ValueError):
                identity()

    def test_mean_of_windows_is_not_call_weighted_mean(self):
        windows = [{"samples": {"owner": {"avg_us": 1000, "n": 9}}},
                   {"samples": {"owner": {"avg_us": 5000, "n": 1}}},
                   {"samples": {}}]
        result = means(windows, "owner")
        self.assertEqual(3, result["window_mean_ms"])
        self.assertEqual(1.4, result["call_weighted_mean_ms"])
        self.assertEqual(1, result["missing_windows"])

    def test_missing_owner_is_not_a_zero_cost(self):
        self.assertIsNone(means([{"samples": {}}], "owner")["window_mean_ms"])

    def test_receipts_interval_and_negative_display_loadout_legs(self):
        with tempfile.TemporaryDirectory() as directory:
            case = pathlib.Path(directory)
            profile = {"renderer": "mobile", "width": 760, "height": 750, "fullscreen": False}
            manifest = {"exit_code": 0, "profiles": {"A": profile}, "fixture_environment": {"reverse": "0"}}
            source_path = case / "source.json"
            source_path.write_text(json.dumps({"source_exact": True, "gate_head_stable": True,
                                               "expected_head": "head", "files": [{"path": "godot/a.gd", "sha256": "a" * 64}]}), encoding="utf-8")
            manifest.update(source_receipt=str(source_path), candidate_head="head", tag="test", window_tag="test",
                            source_receipt_sha256=hashlib.sha256(source_path.read_bytes()).hexdigest())
            release_path = case / "test_window_end.json"
            release = {"flag_deleted": True, "tag": "test", "godot_count": 0}
            release_path.write_text(json.dumps(release), encoding="utf-8")
            run = {"stage": 1, "condition": "A", "leg": 1, "case": str(case), "log": str(case / "wrapper.log"),
                   "wrapper_exit": 0, "source_before": True, "source_after": True}
            receipt = {"engine_exit": 0, "serious_errors": 0, "require_exclusive": True,
                       "companion_before": [], "companion_during": [], "require_quiescent_io": True,
                       "external_io_contaminated": False, "external_io_samples": [{}, {}, {}],
                       "canonical_windows": True, "canonical_ring": False,
                       "priority_gate": {"priority": "BelowNormal", "utc": "2026-09-09T00:00:00Z"},
                       "priority_drift": [], "disk_environment_contaminated": False}
            battle = {"collected": True, "mode": "steady", "duration_sec": 120, "stage": 1,
                      "canonical_windows": True, "canonical_ring": False,
                      "m1_display": {"ok": True, "renderer": "mobile", "window_size": [760, 750],
                                     "framebuffer_size": [760, 750], "requested": profile},
                      "m1_loadout_before": {"entries": 1, "snapshot": {"complete": True}}, "m1_loadout_after_entries": 1}
            def window(delta, n):
                return ("[BattlePerf-Samples] stage=1 | 00.playfield_frame_total avg=6000us max=7000us n=%d; "
                        "process.shell.delta avg=13889us max=%dus n=144; "
                        "physics.update_driver.flow_update avg=3000us max=4000us n=144; "
                        "draw.scene.playfield avg=2900us max=3900us n=144" % (n, delta))
            lines = ["[BattlePerf-Loadout] {}", window(900000, 144), "[StutterF-CanonicalBegin] stage=1",
                     window(20000, 144), window(50000, 144), window(900000, 50),
                     window(50000, 144) + "; physics.update_driver.scoreboard_result avg=30us max=2413us n=144",
                     "[StutterF-CanonicalEnd] stage=1",
                     window(900000, 144), "stutter_f_battle_perf_probe: ok"]
            (case / "wrapper.log").write_text("STUTTER_F_PROBE_OK exit=0 companion_processes=0", encoding="utf-16")
            (case / "run.json").write_text(json.dumps(receipt), encoding="utf-8")
            def inspect():
                (case / "battle.json").write_text(json.dumps(battle), encoding="utf-8")
                (case / "godot.log").write_text("\n".join(lines), encoding="utf-8")
                return inspect_run(run, manifest)
            result = inspect()
            self.assertTrue(result["eligible"], result["invalid_reasons"])
            self.assertEqual((4, 2, 1, 50), (result["logged_windows"], result["valid_windows"], result["excluded_low_n_windows"], result["doubling_pct"]))
            self.assertEqual(1, result["excluded_meta_windows"])
            self.assertEqual((3, 2), (result["legacy_n_only"]["valid_windows"], result["legacy_n_only"]["doubling_windows"]))
            manifest["exit_code"] = 1  # A later failed leg cannot invalidate this closed interval.
            self.assertTrue(inspect()["eligible"])
            release["flag_deleted"] = False
            release_path.write_text(json.dumps(release), encoding="utf-8")
            self.assertFalse(inspect()["eligible"])
            release["flag_deleted"] = True
            release_path.write_text(json.dumps(release), encoding="utf-8")
            battle["m1_display"]["framebuffer_size"] = [3840, 2160]
            self.assertFalse(inspect()["eligible"])
            battle["m1_display"]["framebuffer_size"] = [760, 750]
            lines.insert(4, "[BattlePerf-Loadout] {}")
            self.assertFalse(inspect()["eligible"])

    def test_metadata_admission_preserves_strict_red_and_rejects_source_overlays(self):
        with tempfile.TemporaryDirectory() as directory, patch("inspect_stutter_m1_source.check_environment"):
            gate = pathlib.Path(directory)
            (gate / "godot").mkdir()
            (gate / "godot/a.gd.uid").write_text("uid://abc123\n", encoding="utf-8")
            (gate / "godot/p.png.import").write_text('importer="texture"\nsource_file="res://p.png"\n', encoding="utf-8")
            def receipt():
                return {"files": [{"path": "godot/a.gd"}, {"path": "godot/p.png"}],
                        "preserved_generated_uid_sidecars": ["godot/a.gd.uid"],
                        "untracked_foreign_paths": ["godot/p.png.import"], "gate_head_stable": True,
                        "gate_head": "head", "expected_head": "head", "changed_during_audit": [],
                        "staged_paths": [], "tracked_overlay_paths": [], "expected_difference_paths": [], "source_exact": False}
            result = pin_generated_metadata(receipt(), gate)
            self.assertFalse(result["source_exact"])
            self.assertTrue(result["source_admitted_with_pinned_metadata"])
            self.assertEqual(2, len(result["pinned_generated_metadata"]))
            altered = receipt()
            altered["tracked_overlay_paths"] = ["godot/a.gd"]
            self.assertFalse(pin_generated_metadata(altered, gate)["source_admitted_with_pinned_metadata"])
            (gate / "godot/p.png.import").write_text('importer="texture"\nsource_file="res://foreign.png"\n', encoding="utf-8")
            self.assertFalse(pin_generated_metadata(receipt(), gate)["source_admitted_with_pinned_metadata"])


if __name__ == "__main__":
    unittest.main()
