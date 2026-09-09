"""Counterproofs for source-vs-performance and window-vs-frame claims."""
import importlib.util
import pathlib
import tempfile
import unittest

SPEC = importlib.util.spec_from_file_location(
    "audit_stutter_m1_source", pathlib.Path(__file__).parents[1] / "audit_stutter_m1_source.py")
MODULE = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(MODULE)


class SourceAuditTest(unittest.TestCase):
    def parse(self, text):
        with tempfile.TemporaryDirectory() as directory:
            source = pathlib.Path(directory) / "godot.log"
            source.write_text(text, encoding="utf-8")
            return MODULE.audit(source)

    def test_snapshot_timing_is_not_loadout_data(self):
        result = self.parse("[BattlePerf-Samples] stage=1 | inventory.build_snapshot avg=5.0us max=9us n=2\n")
        self.assertEqual([], result["serialized_json_candidates"])
        self.assertEqual("not_evaluated", result["acceptance"])

    def test_explicit_json_is_only_a_candidate(self):
        result = self.parse('[Loadout] {"items": ["one"]}\n')
        self.assertEqual([{"line": 1, "keys": ["items"]}], result["serialized_json_candidates"])
        self.assertEqual("not_evaluated", result["acceptance"])

    def test_window_maximum_is_not_weighted_mean(self):
        result = self.parse(
            "[BattlePerf-Samples] stage=5 | physics.update_driver.flow_update avg=1000.0us max=9000us n=9\n"
            "[BattlePerf-Samples] stage=5 | physics.update_driver.flow_update avg=5000.0us max=8000us n=1\n")
        value = result["unfiltered_stage_statistics"][0]["labels"][MODULE.TARGETS[0]]
        self.assertEqual(1400, value["weighted_mean_usec"])
        self.assertEqual(5000, value["max_window_mean_usec"])
        self.assertEqual(9000, value["max_call_usec"])
        self.assertEqual(2, value["max_window_mean_line"])

    def test_actual_framebuffer_and_renderer_are_retained(self):
        result = self.parse(
            "Vulkan 1.4.325 - Forward+ - Using Device #0: test\n"
            "[BattlePerf-Boundary] stage=7 | display=max_fps=72 ptick=72 vsync=off "
            "window=fullscreen configure=actual_size=(3840,2160)_actual_screen=0\n")
        self.assertEqual((3840, 2160), result["display_profiles"][0]["size"])
        self.assertIn("Forward+", result["renderer_headers"][0]["text"])

    def test_malformed_or_non_dictionary_json_is_not_a_snapshot(self):
        result = self.parse('[Loadout] {broken\n[Loadout] []\n')
        self.assertEqual([], result["serialized_json_candidates"])


if __name__ == "__main__":
    unittest.main()
