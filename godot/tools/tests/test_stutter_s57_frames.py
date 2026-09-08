"""Counterexamples for evidence loss in exhaustive ring tables."""
import json
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from analyze_stutter_s57_frames import analyze_case


class RingEvidenceCounterexamples(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.case = Path(self.temp.name)
        self.battle = dict(stage=5, collected=True, measurement_begin_usec=10000,
                           measurement_end_usec=50000, canonical_ring=True)
        self.run = dict(engine_exit=0, serious_errors=0, require_exclusive=True,
                        companion_before=[], companion_during=[], priority_drift=[],
                        priority_gate=dict(priority="BelowNormal", utc="2026-09-08T00:00:00Z"),
                        disk_environment_contaminated=False,
                        disk_samples=[dict(free_bytes=6000000000, phase=p)
                                      for p in ("before_launch", "running", "after_exit")])
        self.trace = "\n".join([
            "# frames=3 ticks=3 events=2 component_labels=2 events_overwritten=0",
            "[frames]",
            "frame_id\tmono_usec\tdelta_usec\tprocess_usec\tdraw_usec\tphys_usec\tphys_ticks\tfirst_tick_id\tunattributed_residual_usec\twall_usec",
            "0\t20000\t20000\t100\t200\t300\t1\t0\t19400\t20000",
            "1\t40000\t27776\t100\t200\t600\t1\t1\t19100\t20000",
            "2\t60000\t27775\t100\t200\t300\t1\t2\t19400\t20000",
            "[components]", "frame_id\tmono_usec\tlabel\tcalls\ttotal_usec\tmax_usec",
            "0\t20000\tphysics.shell.total\t1\t300\t300",
            "0\t20000\tstage5.skill\t0\t0\t0",
            "1\t40000\tphysics.shell.total\t1\t600\t600",
            "1\t40000\tstage5.skill\t1\t500\t500",
            "2\t60000\tphysics.shell.total\t1\t300\t300",
            "2\t60000\tstage5.skill\t0\t0\t0",
            "[ticks]", "tick_id\tmono_usec\ttick_usec\tframe_id",
            "0\t18000\t300\t0", "1\t38000\t600\t1", "2\t58000\t300\t2",
            "[tick_components]", "tick_id\tframe_id\tlabel\ttotal_usec",
            "1\t1\tstage5.skill\t500",
            "[events]", "mono_usec\tcode\tname\tparam\tframe_id\ttick_id",
            "12000\t9\tserve\t1\t0\t0", "30000\t10\tball_contact\t1\t1\t1", "",
        ])

    def analyze(self, **kwargs):
        (self.case / "battle.json").write_text(json.dumps(self.battle), encoding="utf-8")
        (self.case / "run.json").write_text(json.dumps(self.run), encoding="utf-8")
        name = "transition_frames.tsv" if "transition_begin_usec" in self.battle else "frames.tsv"
        (self.case / name).write_text(self.trace, encoding="utf-8")
        return analyze_case(self.case, **kwargs)

    def test_threshold_owner_and_production_rally(self):
        summary, rows = self.analyze(require_rally=True)
        self.assertTrue(summary["actual_rally_observed"])
        self.assertTrue(summary["environment_admissible"])
        self.assertEqual(len(rows), 1)
        self.assertEqual(rows[0]["owner_label"], "stage5.skill")
        self.assertEqual(json.loads(rows[0]["events"])[0]["code"], 10)
        self.assertEqual(json.loads(rows[0]["ticks"])[0]["owner_usec"], 500)

    def test_missing_zero_call_cell_is_red(self):
        self.trace = self.trace.replace("0\t20000\tstage5.skill\t0\t0\t0\n", "")
        with self.assertRaisesRegex(ValueError, "Component frame|component matrix"):
            self.analyze()

    def test_stage_and_loading_aggregates_do_not_hide_child_owner(self):
        original = self.trace
        for aggregate in ("stage5.pillar.total", "process.frame.stage_transition_loading.step.5"):
            self.trace = original.replace("physics.shell.total", aggregate)
            _, rows = self.analyze()
            self.assertEqual(rows[0]["owner_label"], "stage5.skill")

    def test_unmapped_event_and_missing_tail_are_red(self):
        original = self.trace
        self.trace = self.trace.replace("30000\t10\tball_contact\t1\t1\t1", "30000\t10\tball_contact\t1\t0\t1")
        with self.assertRaisesRegex(ValueError, "Unmapped event"):
            self.analyze()
        self.trace = original
        self.battle["measurement_end_usec"] = 70000
        with self.assertRaisesRegex(ValueError, "final capture interval"):
            self.analyze()

    def test_truncated_tick_section_and_overwritten_event_are_red(self):
        original = self.trace
        self.trace = self.trace.replace("2\t58000\t300\t2\n", "")
        with self.assertRaisesRegex(ValueError, "Truncated trace: ticks"):
            self.analyze()
        self.trace = original.replace("events_overwritten=0", "events_overwritten=1")
        with self.assertRaisesRegex(ValueError, "Event history overwritten"):
            self.analyze()

    def test_wrong_tick_duration_and_low_disk_are_red(self):
        original = self.trace
        self.trace = self.trace.replace("1\t38000\t600\t1", "1\t38000\t599\t1")
        with self.assertRaisesRegex(ValueError, "reconciliation"):
            self.analyze()
        self.trace = original
        self.run["disk_samples"][1]["free_bytes"] = 4999999999
        with self.assertRaisesRegex(ValueError, "Disk receipt"):
            self.analyze()

    def test_serve_without_contact_and_missing_video_are_red(self):
        original = self.trace
        self.trace = self.trace.replace("30000\t10\tball_contact", "30000\t11\tboss_cast")
        with self.assertRaisesRegex(ValueError, "production serve and contact"):
            self.analyze(require_rally=True)
        self.trace = original
        with self.assertRaisesRegex(ValueError, "Explicit S7 video"):
            self.analyze(require_video=True)
        self.battle["s57_video_intervals"] = [dict(begin_usec=20000, end_usec=35000)]
        with self.assertRaisesRegex(ValueError, "no production event proof"):
            self.analyze(require_video=True)

    def test_video_requires_matched_production_start_and_completion(self):
        self.battle.update(stage=7, transition_begin_usec=10000, measurement_begin_usec=40000)
        self.trace = self.trace.replace("events=2", "events=4")
        self.trace += "20000\t18\tstage7_video\t1\t0\t0\n35000\t18\tstage7_video\t0\t1\t1\n"
        _, rows = self.analyze(require_video=True)
        self.assertEqual(rows[0]["phase"], "entry_video*")
        self.trace = self.trace.replace("35000\t18\tstage7_video\t0", "35000\t18\tstage7_video\t-1")
        with self.assertRaisesRegex(ValueError, "Video event failed"):
            self.analyze(require_video=True)

    def test_disk_or_intrusion_not_admissible_and_historical_is_marked(self):
        del self.run["disk_samples"]
        with self.assertRaisesRegex(ValueError, "Disk receipt"):
            self.analyze()
        summary, _ = self.analyze(historical_trace_only=True)
        self.assertFalse(summary["environment_admissible"])
        self.run["companion_during"] = [dict(CommandLine="foreign QA")]
        with self.assertRaisesRegex(ValueError, "contaminated"):
            self.analyze(historical_trace_only=True)


if __name__ == "__main__":
    unittest.main()
