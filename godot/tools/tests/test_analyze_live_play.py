"""D2 parser -> report -> policy counterproofs; no Godot, assets or live logs."""
import copy
import hashlib
import json
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import time
import unittest

TOOLS = Path(__file__).resolve().parents[1]
REPO = TOOLS.parents[1]
sys.path.insert(0, str(TOOLS))
import analyze_live_play as live
from calibrate_live_play_contention import calibrate

POLICY = json.loads((TOOLS / "live_play_policy.json").read_text(encoding="utf-8"))


def window(delta=27775, n=100, labels=None, stage=1, character="viper", counters=None, wall=1002):
    values = {
        "00.playfield_frame_total": (1000, 2000, n),
        live.SHELL: (13889, delta, n),
        "process.shell.total": (100, 1000, n),
        "physics.shell.total": (200, 2000, n),
        "draw.shell.total": (300, 3000, n),
    }
    values.update(labels or {})
    entries = [
        f"{key} avg={avg}us max={maximum}us n={count}"
        for key, value in values.items() if value is not None for avg, maximum, count in [value]]
    entries += [f"{key} sum={total} max={maximum} n={count}"
                for key, (total, maximum, count) in (counters or {}).items()]
    if wall is not None:
        entries.insert(0, f"wall={wall}")
    return f"[BattlePerf-Samples] stage={stage} char={character} weather= | " + "; ".join(entries)


def receipt(phase, threaded=0):
    return '[ResultTexturePrewarm] ' + json.dumps({"phase": phase, "threaded_requests": threaded})


def boot_marker(phase, wall, ticks=None, owner=42):
    return (f"[BattlePerf-Boot] wall={wall:.6f} phase={phase}" +
            (f" ticks_usec={ticks}" if ticks is not None else "") + f" owner={owner}")


def passing_fixture():
    return [receipt("loading:viper:1:podo", 8), receipt("score"), window(labels={
        live.SCORE: (20, 30, 1), live.PREWARM: (0, 0, 100),
        live.CAPTURE + ".build": (20, 4000, 100), live.RECORD: (10, 999, 1),
        live.PROMOTION: (10, 2000, 1), "physics.player_control.controller": (250, 300, 100),
        "physics.ball.controller": (250, 300, 100),
        "paddle_bounce.post_hit.air_strike": (100, 120, 1),
        "physics.items.mythic_total": (200, 250, 100),
    })]


class ReportTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        # Explicit synthetic thresholds, never presented as real calibration.
        (self.root / "contention_policy.json").write_text(json.dumps({"schema": 1, "comparison": ">=",
            "status": "FIXTURE", "thresholds": {"external_cpu_peak_cores": 25, "disk_bytes_sec": 1000, "gpu_engine_pct": 50}}), encoding="utf-8")

    def log(self, lines, name="fixture.log", cpu="clean"):
        path = self.root / name
        if cpu == "clean":
            # Existing policy fixtures now explicitly observe clean CPU. Legacy
            # logs without timestamps/sidecars have a separate reverse test.
            rows = []
            rewritten = []
            for line in lines:
                if line.startswith("[BattlePerf-Samples]") and "wall=" in line:
                    wall = 1002 + 2 * len(rows)
                    line = re.sub(r"wall=[\d.]+", f"wall={wall}", line)
                    rows.append({"start_wall": wall - 2, "wall": wall, "external_cpu_pct": 0})
                rewritten.append(line)
            lines = rewritten
            cpu = rows
        sidecar = path.with_name("contention.jsonl")
        if cpu is not None:
            cpu = [{"schema": 3, "logical_processors": 16, "external_cpu_peak_cores": row.get("external_cpu_pct"), "disk_bytes_sec": 0,
                    "gpu_engine_pct": 0, **row} for row in cpu]
            sidecar.write_text("".join(json.dumps(row) + "\n" for row in cpu), encoding="utf-8")
        elif sidecar.exists():
            sidecar.unlink()
        path.write_text("\n".join(lines) + "\n", encoding="utf-8")
        return live.read_log(path)

    def report(self, lines):
        return live.analyze(self.log(lines), POLICY)

    def test_three_axis_contention_each_positive_negative_and_missing(self):
        limits = {"external_cpu_peak_cores": 25, "disk_bytes_sec": 1000, "gpu_engine_pct": 50}
        for axis, limit in limits.items():
            for value, state in ((limit, "CONTENDED"), (limit - 0.001, "NON_CONTENDED")):
                with self.subTest(axis=axis, value=value):
                    sample = {"start_wall": 1000, "wall": 1002, "external_cpu_pct": 1, axis: value}
                    log = self.log([window(60000)], cpu=[sample])
                    self.assertEqual(log["windows"][0].contention(), state)
                    self.assertEqual(log["windows"][0].contention_triggers(), [axis] if state == "CONTENDED" else [])
                    report = live.analyze(log, POLICY)
                    canonical = report["canonical_by_stage"][0]
                    self.assertEqual(canonical["windows"], 1)
                    self.assertEqual(canonical["contended_windows"], int(state == "CONTENDED"))
                    self.assertEqual(canonical["non_contended"]["windows"], int(state == "NON_CONTENDED"))
                    self.assertEqual(report["exit_code"], int(state == "NON_CONTENDED"))
        sample = {"start_wall": 1000, "wall": 1002, "external_cpu_pct": 1, "gpu_engine_pct": None}
        self.assertEqual(self.log([window()], cpu=[sample])["windows"][0].contention(), "NON_CONTENDED")
        sample["disk_bytes_sec"] = 1000
        self.assertEqual(self.log([window()], cpu=[sample])["windows"][0].contention(), "CONTENDED")
        sample["gpu_engine_pct"] = 250 # GPU engine sums are not capped at 100.
        self.assertEqual(self.log([window()], cpu=[sample])["windows"][0].contention_axes["gpu_engine_pct"], 250)

    def test_three_axis_subsample_timing_and_no_cpu_average_substitution(self):
        policy = self.root / 'contention_policy.json'
        config = json.loads(policy.read_text())
        config['thresholds']['external_cpu_peak_cores'] = 4
        policy.write_text(json.dumps(config))
        subs = [{"start_wall": 1000 + i * .2, "wall": 1000 + (i + 1) * .2,
                 "external_cpu_pct": 40 if i == 3 else 0} for i in range(10)]
        sample = {"start_wall": 1000, "wall": 1002, "external_cpu_pct": 4, "cpu_subsamples": subs,
                  "device_samples": [{"start_wall": 1000, "wall": 1001, "disk_read_bytes_sec": 100, "disk_write_bytes_sec": 300, "gpu_engine_pct": 20},
                                     {"start_wall": 1001, "wall": 1002, "disk_read_bytes_sec": 300, "disk_write_bytes_sec": 500, "gpu_engine_pct": 40}]}
        w = self.log([window()], cpu=[sample])["windows"][0]
        self.assertEqual(w.external_cpu_pct, 4)
        self.assertEqual(w.contention_axes, {"external_cpu_peak_cores": 6.4, "disk_bytes_sec": 600, "gpu_engine_pct": 30})
        self.assertEqual(w.contention(), "CONTENDED")
        sample["cpu_subsamples"] = subs[:3] + subs[4:] # Missing the peak interval is a coverage gap, not zero.
        self.assertIsNone(self.log([window()], cpu=[sample])["windows"][0].contention_axes["external_cpu_peak_cores"])
        sample["cpu_subsamples"] = list(reversed(subs))
        sample["device_samples"].reverse()
        self.assertEqual(self.log([window()], cpu=[sample])["windows"][0].contention_axes, w.contention_axes)
        sample["cpu_subsamples"] = [*subs, {**subs[0], "external_cpu_pct": None}]
        with self.assertRaises(live.ParseError):
            self.log([window()], cpu=[sample])
        sample["cpu_subsamples"] = ["invalid"]
        with self.assertRaises(live.ParseError):
            self.log([window()], cpu=[sample])

    def test_contention_calibration_zero_clean_false_positives_and_minimum_reverse(self):
        clean_rows = [{"start_wall": 1000, "wall": 1002, "external_cpu_pct": 1, "external_cpu_peak_cores": 5, "disk_bytes_sec": 100, "gpu_engine_pct": 20},
                      {"start_wall": 1002, "wall": 1004, "external_cpu_pct": 1, "external_cpu_peak_cores": 8, "disk_bytes_sec": 200, "gpu_engine_pct": 30}]
        bad_rows = [{**r, "external_cpu_peak_cores": 12} for r in clean_rows]
        clean = self.log([window(), window(wall=1004)], name="clean.log", cpu=clean_rows)
        bad = self.log([window(60000), window(60000, wall=1004)], name="bad.log", cpu=bad_rows)
        result = calibrate(clean, bad)
        self.assertEqual(result["status"], "CALIBRATED")
        self.assertEqual(result["cohorts"]["clean"]["CONTENDED"], 0)
        self.assertEqual(result["cohorts"]["contended"]["CONTENDED"], 2)
        # Re-reading a JSON calibration must preserve the one-float boundary.
        calibration_path = self.root / "calibrated.json"
        calibration_path.write_text(json.dumps(result), encoding="utf-8")
        self.assertEqual(live.read_contention_policy(calibration_path)["thresholds"], result["thresholds"])
        for axis, maximum in (("external_cpu_peak_cores", 8), ("disk_bytes_sec", 200), ("gpu_engine_pct", 30)):
            self.assertGreater(result["thresholds"][axis], maximum)
            self.assertEqual(live.math.nextafter(result["thresholds"][axis], -live.math.inf), maximum)
            # The immediately lower float must falsely flag a clean maximum.
            for w in clean["windows"]:
                w.contention_thresholds = {**result["thresholds"], axis: maximum}
            self.assertTrue(any(w.contention() == "CONTENDED" for w in clean["windows"]))
        for w in clean["windows"]:
            w.contention_axes["gpu_engine_pct"] = None
        missing = calibrate(clean, bad)
        self.assertEqual(missing["status"], "UNOBSERVED")
        self.assertIsNone(missing["thresholds"]["gpu_engine_pct"])
        for w in clean["windows"]:
            w.contention_axes = dict.fromkeys(live.CONTENTION_AXES)
        self.assertEqual(calibrate(clean, bad)["thresholds"], dict.fromkeys(live.CONTENTION_AXES))

    def test_contention_calibration_inseparable_and_legacy_axes_unobserved(self):
        clean = self.log([window()])
        result = calibrate(clean, copy.deepcopy(clean))
        self.assertEqual(result["status"], "INSEPARABLE")
        self.assertEqual(result["cohorts"]["clean"]["CONTENDED"], 0)
        self.assertEqual(result["cohorts"]["contended"]["CONTENDED"], 0)
        path = Path(clean["path"])
        # Literal old schema: a 90% two-second average is not a 200ms maximum.
        path.with_name("contention.jsonl").write_text(json.dumps({"schema": 1, "start_wall": 1000,
            "wall": 1002, "external_cpu_pct": 90}) + "\n", encoding="utf-8")
        legacy = live.read_log(path)
        self.assertEqual(legacy["windows"][0].contention_axes, dict.fromkeys(live.CONTENTION_AXES))
        report = live.analyze(legacy, POLICY)
        self.assertEqual(report["policy_admission"]["population"], "ALL")
        self.assertEqual(report["policy_admission"]["contention"], "UNVERIFIED")
        self.assertEqual(legacy["windows"][0].contention(), "UNOBSERVED")

    def test_cpu32_units_boundaries_and_legacy_count(self):
        (self.root / 'contention_policy.json').unlink()
        for count, pct, cores, state in ((32, 7.5, 2.4, 'NON_CONTENDED'),
                                          (32, 12.5, 4.0, 'CONTENDED'),
                                          (32, 12.499, 3.99968, 'NON_CONTENDED'),
                                          (16, 25, 4.0, 'CONTENDED'),
                                          (None, 90, None, 'UNOBSERVED')):
            w = self.log([window()], cpu=[{'start_wall': 1000, 'wall': 1002,
                'logical_processors': count, 'external_cpu_pct': pct}])['windows'][0]
            if cores is None:
                self.assertIsNone(w.external_cpu_cores)
            else:
                self.assertAlmostEqual(w.external_cpu_cores, cores)
            self.assertEqual(w.contention(), state)
        # Direct cores are authoritative; percent is reporting only.
        w = self.log([window()], cpu=[{'start_wall':1000, 'wall':1002,
            'external_cpu_pct':90, 'external_cpu_cores':0.5, 'logical_processors':32}])['windows'][0]
        self.assertEqual(w.contention(), 'NON_CONTENDED')
        # Old percent calibration must not silently use the current machine size.
        p = self.root / 'old_policy.json'
        p.write_text(json.dumps({'schema':1, 'comparison':'>=', 'thresholds':{'external_cpu_peak_pct':25}}))
        self.assertIsNone(live.read_contention_policy(p)['thresholds']['external_cpu_peak_cores'])

    def test_uncalibrated_new_axes_fall_back_to_legacy_and_report_unobserved(self):
        path = self.root / "contention_policy.json"
        path.unlink()
        rows = [{"start_wall": 1000, "wall": 1002, "external_cpu_pct": 24.999,
                 "external_cpu_peak_cores": 100, "disk_bytes_sec": 1e9, "gpu_engine_pct": 300},
                {"start_wall": 1002, "wall": 1004, "external_cpu_pct": 25,
                 "external_cpu_peak_cores": 0, "disk_bytes_sec": 0, "gpu_engine_pct": 0}]
        log = self.log([window(60000), window(wall=1004)], cpu=rows)
        report = live.analyze(log, POLICY)
        self.assertEqual([w.contention() for w in log["windows"]], ["NON_CONTENDED", "CONTENDED"])
        self.assertEqual(log["windows"][0].contention_axes["external_cpu_peak_cores"], 100) # Available to the calibrator.
        self.assertEqual(report["exit_code"], 1)
        self.assertEqual(report["policy_admission"]["aligned_windows"], 2)
        for row in report["contention"]["windows"]:
            self.assertTrue(all(row[a] is None for a in live.CONTENTION_AXES))
        text = live.render_text(report)
        self.assertIn("Contention calibration file: UNOBSERVED", text.splitlines()[2])
        # A partial file enables only its GPU axis; legacy CPU remains active.
        path.write_text(json.dumps({"schema": 1, "comparison": ">=", "thresholds": {"gpu_engine_pct": 300}}), encoding="utf-8")
        report = live.analyze(live.read_log(log["path"]), POLICY)
        self.assertEqual([r["triggers"] for r in report["contention"]["windows"]], [["gpu_engine_pct"], ["external_cpu_cores"]])
        self.assertEqual(report["exit_code"], 0)
        self.assertIsNone(report["contention"]["windows"][0]["disk_bytes_sec"])
        self.assertEqual(report["contention"]["windows"][0]["gpu_engine_pct"], 300)
        self.assertEqual(live.render_text(report).splitlines()[2], f"Contention calibration file: {path.resolve()}")

    def test_recorded_legacy_runs_restore_rev3_1_admission_and_doubling(self):
        fixture = json.loads((TOOLS / "tests/fixtures/legacy_contention_runs.json").read_text(encoding="utf-8"))
        for run in fixture["runs"]:
            lines = []
            for wall, stage, character, n, meta, delta, _ in run["windows"]:
                labels = {live.SHELL: (1, delta, 1) if delta is not None else None,
                          "35.tower_ascent_flow": (0, meta, 1)}
                if n is None:
                    labels["00.playfield_frame_total"] = None
                lines.append(window(n=n if n is not None else 100, labels=labels, stage=stage, character=character, wall=wall))
            source = self.root / "recorded.log"
            source.write_text("\n".join(lines) + "\n", encoding="utf-8")
            sidecar = [{"schema": 1, **dict(zip(fixture["cpu_columns"], row))} for row in run["cpu"]]
            source.with_name("contention.jsonl").write_text("".join(json.dumps(r) + "\n" for r in sidecar), encoding="utf-8")
            path = source.with_name("contention_policy.json")
            for thresholds in (None, {}, {"gpu_engine_pct": 50}, dict.fromkeys(live.CONTENTION_AXES, 1)):
                with self.subTest(run=run["name"], thresholds=thresholds):
                    if thresholds is None:
                        if path.exists():
                            path.unlink()
                    else:
                        path.write_text(json.dumps({"schema": 1, "comparison": ">=", "thresholds": thresholds}), encoding="utf-8")
                    log = live.read_log(source)
                    report = live.analyze(log, POLICY)
                    # Original files have no processor count: no machine-size guess.
                    self.assertEqual(report["policy_admission"], {"contention": "UNVERIFIED", "population": "ALL", "aligned_windows": 0})
                    self.assertTrue(all(w.contention() == 'UNOBSERVED' for w in log['windows']))
                    self.assertEqual(len(report["canonical_by_stage"]), len(run["expected"]["canonical"]))
                    for actual, expected in zip(report["canonical_by_stage"], run["expected"]["canonical"]):
                        for key, value in expected.items():
                            if key not in ("non_contended", "contended_windows", "cpu_unobserved_windows"):
                                self.assertEqual(actual[key], value)
                    self.assertTrue(all(r[a] is None for r in report["contention"]["windows"] for a in live.CONTENTION_AXES))

    def test_calibration_cli_from_new_observations_then_report_header(self):
        for name in ("clean", "contended"):
            (self.root / name).mkdir()
        clean = self.log([window()], name="clean/godot.log", cpu=[{
            "start_wall": 1000, "wall": 1002, "external_cpu_pct": 1,
            "external_cpu_peak_cores": 10, "disk_bytes_sec": 100, "gpu_engine_pct": 20}])
        bad = self.log([window(60000)], name="contended/godot.log", cpu=[{
            "start_wall": 1000, "wall": 1002, "external_cpu_pct": 1,
            "external_cpu_peak_cores": 40, "disk_bytes_sec": 500, "gpu_engine_pct": 60}])
        self.assertEqual(live.analyze(bad, POLICY)["exit_code"], 1) # Legacy-only before calibration.
        output = self.root / "new_calibration.json"
        result = subprocess.run([sys.executable, "-B", str(TOOLS / "calibrate_live_play_contention.py"),
            "--clean", clean["path"], "--contended", bad["path"], "--output", str(output)],
            capture_output=True, encoding="utf-8")
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn("LIVE_PLAY_CONTENTION_CALIBRATION exit=0 status=CALIBRATED", result.stdout)
        self.assertEqual(json.loads(output.read_text(encoding="utf-8"))["cohorts"]["clean"]["CONTENDED"], 0)
        report = live.analyze(live.read_log(bad["path"], output), POLICY)
        self.assertEqual(report["exit_code"], 0)
        self.assertEqual(report["contention"]["windows"][0]["triggers"], list(live.CONTENTION_AXES))
        self.assertEqual(report["contention"]["calibration"]["source"]["path"], str(output.resolve()))
        self.assertEqual(live.render_text(report).splitlines()[2], f"Contention calibration file: {output.resolve()}")

    def test_calibration_does_not_hide_clean_meta_or_low_n_windows(self):
        clean = self.log([window(), window(n=99), window(labels={"35.tower_ascent_flow": (1, 1001, 1)})])
        for index, w in enumerate(clean["windows"]):
            w.contention_axes = dict.fromkeys(live.CONTENTION_AXES, 10 * (index + 1))
        bad = copy.deepcopy(clean)
        for w in bad["windows"]:
            w.contention_axes = dict.fromkeys(live.CONTENTION_AXES, 40)
        result = calibrate(clean, bad)
        self.assertEqual(result["cohorts"]["clean"]["windows"], 3)
        self.assertEqual(result["cohorts"]["clean"]["CONTENDED"], 0)
        self.assertTrue(all(r["clean_max"] == 30 for r in result["axes"].values()))
        self.assertTrue(all(v > 30 for v in result["thresholds"].values()))
        # A clean legacy CPU exceedance cannot be calibrated away by new axes.
        clean["windows"][0].external_cpu_cores = 4
        self.assertEqual(calibrate(clean, bad)["status"], "INSEPARABLE")

    @unittest.skipUnless(sys.platform == "win32", "PowerShell counters are Windows-only")
    def test_device_counter_sum_missing_and_invalid_reverse(self):
        shell = shutil.which("powershell") or shutil.which("pwsh")
        helper = str(TOOLS / "live_play_contention.ps1").replace("'", "''")
        script = r"""
. '__HELPER__'
$sample = [pscustomobject]@{ Timestamp=[datetimeoffset]::FromUnixTimeSeconds(1002); CounterSamples=@(
    [pscustomobject]@{Path='\\host\GPU Engine(first)\Utilization Percentage';Status=0;CookedValue=90},
    [pscustomobject]@{Path='\\host\GPU Engine(second)\Utilization Percentage';Status=0;CookedValue=80},
    [pscustomobject]@{Path='\\host\PhysicalDisk(_Total)\Disk Read Bytes/sec';Status=0;CookedValue=100},
    [pscustomobject]@{Path='\\host\PhysicalDisk(_Total)\Disk Write Bytes/sec';Status=0;CookedValue=300},
    [pscustomobject]@{Path='\\host\PhysicalDisk(0 C:)\Disk Read Bytes/sec';Status=0;CookedValue=9999}
)}
Convert-LiveDeviceSample $sample | ConvertTo-Json -Compress
$sample.CounterSamples[1].Status = 1
Convert-LiveDeviceSample $sample | ConvertTo-Json -Compress
$sample.CounterSamples = @($sample.CounterSamples | Where-Object { $_.Path -notlike '*\GPU Engine(*)\*' })
Convert-LiveDeviceSample $sample | ConvertTo-Json -Compress
$sample.CounterSamples[0].CookedValue = [double]::NaN
Convert-LiveDeviceSample $sample | ConvertTo-Json -Compress
""".replace("__HELPER__", helper)
        run = subprocess.run([shell, "-NoProfile", "-Command", script], capture_output=True, encoding="utf-8", timeout=20)
        self.assertEqual(run.returncode, 0, run.stderr)
        good, invalid, missing, nan = [json.loads(line) for line in run.stdout.splitlines()]
        self.assertEqual(good, {"wall": 1002, "gpu_engine_pct": 170, "disk_read_bytes_sec": 100, "disk_write_bytes_sec": 300})
        for row in (invalid, missing):
            self.assertIsNone(row["gpu_engine_pct"])
            self.assertEqual(row["disk_read_bytes_sec"] + row["disk_write_bytes_sec"], 400)
        self.assertIsNone(nan["disk_read_bytes_sec"])

    def test_boot_duration_top_section_json_and_policy_independence(self):
        pair = [boot_marker("begin", 1000, 1_000_000), boot_marker("first_battle_frame", 1003.25, 4_250_000)]
        report = self.report(pair + passing_fixture())
        boot = report["boot"]
        self.assertEqual((boot["status"], boot["marker_count"], boot["observed_boots"]), ("OBSERVED", 2, 1))
        row = boot["boots"][0]
        self.assertEqual((row["boot_seconds"], row["wall_seconds"], row["clock"]), (3.25, 3.25, "ticks_usec"))
        self.assertEqual((row["begin"]["line"], row["first_battle_frame"]["line"], row["owner"]), (1, 2, 42))
        self.assertEqual(report["policy"], self.report(passing_fixture())["policy"])
        text = live.render_text(report)
        self.assertLess(text.index("부트 시간 (초)"), text.index("Session identity"))
        self.assertIn("3.250000", text)
        # A marker-only log is valid input, and the CLI carries the duration in JSON.
        log = self.log(pair)
        result = subprocess.run([sys.executable, "-B", str(TOOLS / "analyze_live_play.py"), log["path"], "--json"],
                                capture_output=True, encoding="utf-8")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(json.loads(result.stdout)["boot"]["boots"][0]["boot_seconds"], 3.25)

    def test_boot_pairing_owner_session_order_and_no_reuse_reverse(self):
        report = self.report(["Godot Engine first", boot_marker("begin", 1000, 100, owner=1),
                              boot_marker("first_battle_frame", 1001, 200, owner=2),
                              "Godot Engine second", boot_marker("first_battle_frame", 1002, 300, owner=1),
                              boot_marker("begin", 1003, 1000, owner=1),
                              boot_marker("begin", 1004, 2000, owner=1),
                              boot_marker("first_battle_frame", 1005, 1_002_000, owner=1),
                              boot_marker("first_battle_frame", 1006, 2_002_000, owner=1)])
        boot = report["boot"]
        self.assertEqual(boot["observed_boots"], 1)
        observed = next(row for row in boot["boots"] if row["status"] == "OBSERVED")
        self.assertEqual((observed["session"], observed["begin"]["line"], observed["boot_seconds"]), (2, 7, 1))
        self.assertEqual([row["reason"] for row in boot["boots"]],
                         ["missing_first_battle_frame", "missing_begin", "missing_begin", "superseded_begin", None, "missing_begin"])
        reverse = self.report([boot_marker("first_battle_frame", 1001), boot_marker("begin", 1000)])["boot"]
        self.assertEqual(reverse["observed_boots"], 0)
        self.assertTrue(all(row["boot_seconds"] is None for row in reverse["boots"]))

    def test_boot_clocks_fallback_zero_and_reversal(self):
        for ticks, walls, expected, clock in (((100, 2_000_100), (1000, 900), 2, "ticks_usec"),
                                              ((100, 99), (1000, 1001), None, "ticks_usec"),
                                              ((None, None), (1000, 1002.75), 2.75, "wall"),
                                              ((None, None), (1001, 1000), None, "wall"),
                                              ((50, 50), (1000, 1000), 0, "ticks_usec")):
            with self.subTest(ticks=ticks, walls=walls):
                row = self.report([boot_marker("begin", walls[0], ticks[0]),
                                   boot_marker("first_battle_frame", walls[1], ticks[1])])["boot"]["boots"][0]
                self.assertEqual((row["boot_seconds"], row["clock"]), (expected, clock))
                self.assertEqual(row["status"], "UNOBSERVED" if expected is None else "OBSERVED")
                self.assertEqual(row["reason"], "clock_reversed" if expected is None else None)

    def test_boot_absent_future_phase_and_invalid_marker(self):
        boot = self.report(passing_fixture())["boot"]
        self.assertEqual(boot, {"status": "UNOBSERVED", "marker_count": 0, "observed_boots": 0, "boots": []})
        boot = self.report([boot_marker("future_phase", 1000)])["boot"]
        self.assertEqual((boot["marker_count"], boot["observed_boots"]), (1, 0))
        for payload in ("wall=nan phase=begin", "wall=1 phase=begin ticks_usec=-1", "wall=1",
                        "wall=1 phase=begin wall=2", "wall=1 phase=begin owner=oops"):
            with self.subTest(payload=payload), self.assertRaises(live.ParseError):
                self.log(["[BattlePerf-Boot] " + payload])

    def test_policy_contention_fallback_and_verified_reverse(self):
        bad = [receipt("loading:viper:1:podo"), receipt("score", 1),
               window(60000, labels={live.SCORE: (1, 1, 1), live.PREWARM: (1, 5000, 100),
                                    live.CAPTURE + ".build": (1, 5001, 1), live.RECORD: (1, 1000, 1),
                                    live.PROMOTION: (1, 2001, 1), "physics.player_control.controller": (800, 800, 100),
                                    "physics.ball.controller": (800, 800, 100),
                                    "paddle_bounce.post_hit.air_strike": (201, 201, 100),
                                    "physics.items.mythic_total": (201, 201, 100)})]
        lines = bad + [line.replace("wall=1002", "wall=1004") for line in passing_fixture()]
        aligned = [{"start_wall": 1000, "wall": 1002, "external_cpu_pct": 25},
                   {"start_wall": 1002, "wall": 1004, "external_cpu_pct": 0}]
        cases = [(aligned, "VERIFIED", "NON_CONTENDED", 2, "PASS"),
                 (None, "UNVERIFIED", "ALL", 0, "FAIL"),
                 ([], "UNVERIFIED", "ALL", 0, "FAIL"),
                 ([{"start_wall": 2000, "wall": 2002, "external_cpu_pct": 0}], "UNVERIFIED", "ALL", 0, "FAIL"),
                 ([{"start_wall": 1001, "wall": 1002, "external_cpu_pct": 0}], "UNVERIFIED", "ALL", 0, "FAIL")]
        for cpu, status, population, count, expected in cases:
            with self.subTest(cpu=cpu):
                report = live.analyze(self.log(lines, cpu=cpu), POLICY)
                self.assertEqual(report["policy_admission"], {"contention": status, "population": population, "aligned_windows": count})
                self.assertEqual([p["status"] for p in report["policy"]], [expected] * 5)
                self.assertIn(f"Policy decisions: CONTENTION={status} population={population}", live.render_text(report))
                self.assertEqual(report["exit_code"], int(expected == "FAIL"))
        no_wall = [re.sub(r"wall=\d+; ", "", line) for line in lines]
        report = live.analyze(self.log(no_wall, cpu=aligned), POLICY)
        self.assertEqual(report["policy_admission"]["contention"], "UNVERIFIED")
        self.assertEqual(report["exit_code"], 1)
        # Aligned but entirely contended is VERIFIED with zero admitted windows;
        # it must not trigger ALL merely because no clean window remains.
        report = live.analyze(self.log(lines, cpu=[{**r, "external_cpu_pct": 25} for r in aligned]), POLICY)
        self.assertEqual(report["policy_admission"]["population"], "NON_CONTENDED")
        self.assertEqual([p["status"] for p in report["policy"]], ["UNOBSERVED"] * 5)

    def test_contention_alignment_boundary_reverse_and_split(self):
        rows = [{"start_wall": 1000, "wall": 1002, "external_cpu_pct": 25},
                {"start_wall": 1002, "wall": 1004, "external_cpu_pct": 24.999}]
        lines = [window(60000, wall=1002), window(wall=1004), window(60000, wall=1010)]
        log = self.log(lines, cpu=list(reversed(rows)))
        self.assertEqual([w.wall for w in log["windows"]], [1002, 1004, 1010])
        self.assertNotIn("wall", log["windows"][0].labels)
        report = live.analyze(log, POLICY)
        aligned = report["contention"]["windows"]
        self.assertEqual([r["status"] for r in aligned], ["CONTENDED", "NON_CONTENDED", "UNOBSERVED"])
        self.assertEqual([r["external_cpu_pct"] for r in aligned], [25, 24.999, None])
        row = report["canonical_by_stage"][0]
        self.assertEqual((row["windows"], row["doubling"], row["contended_windows"], row["cpu_unobserved_windows"]), (3, 2, 1, 1))
        self.assertEqual((row["non_contended"]["windows"], row["non_contended"]["doubling_pct"]), (1, 0))
        self.assertEqual(report["policy"][3]["checks"][0]["status"], "PASS")
        self.assertIn("외부 CPU%", live.render_text(report))
        # Swap CPU time positions: the expensive window is now clean and must
        # fail policy. Neither input ordering nor nearest-neighbour borrowing works.
        rows[0]["external_cpu_pct"], rows[1]["external_cpu_pct"] = 24.999, 25
        reverse = live.analyze(self.log(lines, cpu=rows), POLICY)
        self.assertEqual(reverse["policy"][3]["checks"][0]["status"], "FAIL")
        self.assertEqual(reverse["canonical_by_stage"][0]["non_contended"]["doubling_pct"], 100)

    def test_contention_overlap_gap_missing_and_malformed_wall(self):
        rows = [{"start_wall": 1000, "wall": 1002, "external_cpu_pct": 0},
                {"start_wall": 1002, "wall": 1004, "external_cpu_pct": 50}]
        log = self.log([window(wall=1003), window(wall=1001), window(wall=None)], cpu=rows)
        self.assertEqual(log["windows"][0].external_cpu_pct, 25)
        self.assertEqual(log["windows"][0].contention(), "CONTENDED")
        self.assertIsNone(log["windows"][1].external_cpu_pct) # Partial coverage is not clean.
        self.assertIsNone(log["windows"][2].external_cpu_pct)
        rows[1]["start_wall"] = 1002.1
        self.assertIsNone(self.log([window(wall=1003)], cpu=rows)["windows"][0].external_cpu_pct)
        rows[1]["start_wall"] = 1002
        rows[1]["external_cpu_pct"] = None
        self.assertIsNone(self.log([window(wall=1003)], cpu=rows)["windows"][0].external_cpu_pct)
        report = live.analyze(self.log(passing_fixture(), cpu=None), POLICY)
        self.assertEqual([p["status"] for p in report["policy"]], ["PASS"] * 5)
        self.assertEqual(report["policy_admission"]["contention"], "UNVERIFIED")
        self.assertEqual(report["canonical_by_stage"][0]["windows"], 1)
        self.assertEqual(report["canonical_by_stage"][0]["non_contended"]["windows"], 0)
        log = self.log([window(wall=None) + "; wall=broken"], cpu=rows)
        self.assertEqual(len(log["unknown_labels"]), 1)
        self.assertIsNone(log["windows"][0].wall)
        with self.assertRaises(live.ParseError):
            self.log([window() + "; wall=1004"])
        rows[1]["start_wall"] = 1001.9
        with self.assertRaises(live.ParseError):
            self.log([window()], cpu=rows)
        baseline = self.log([window()], name="baseline.log")
        self.assertIsNone(baseline["contention"]["source"]) # Current sidecar must not bleed into baseline.
        self.assertIsNone(baseline["windows"][0].external_cpu_pct)

    def test_contention_filters_score_and_prewarm_without_borrowing(self):
        cpu = [{"start_wall": 1000, "wall": 1002, "external_cpu_pct": 25},
               {"start_wall": 1002, "wall": 1004, "external_cpu_pct": 0}]
        bad = [receipt("loading:viper:1:podo"), receipt("score", 1),
               window(60000, labels={live.SCORE: (1, 1, 1), live.PREWARM: (1, 5000, 100),
                                    live.CAPTURE + ".build": (1, 9999, 1), live.RECORD: (1, 9999, 1)})]
        good = [line.replace("wall=1002", "wall=1004") for line in passing_fixture()]
        report = live.analyze(self.log(bad + good, cpu=cpu), POLICY)
        self.assertEqual(report["prewarm"]["score_threaded_positive"], 1)
        self.assertEqual(report["policy_prewarm"]["score_threaded_positive"], 0)
        self.assertEqual([p["status"] for p in report["policy"]], ["PASS"] * 5)
        only_bad_entry = bad + [window(wall=1004, labels={live.PREWARM: (0, 0, 100)})]
        report = live.analyze(self.log(only_bad_entry, cpu=cpu), POLICY)
        self.assertEqual(report["policy"][0]["checks"][1]["status"], "UNOBSERVED")
        # A receipt after the last flush or across an engine restart cannot use
        # a prior clean window to manufacture a policy observation.
        for lines in ([window(), receipt("score", 1)],
                      [receipt("score", 1), "Godot Engine v4.6.2", window()]):
            self.assertIsNone(live.analyze(self.log(lines), POLICY)["policy"][0]["checks"][0]["value"])

    @unittest.skipUnless(sys.platform == "win32", "PowerShell CPU watcher is Windows-only")
    def test_watch_cpu_math_and_bounded_real_collection(self):
        shell = shutil.which("powershell") or shutil.which("pwsh")
        helper = str(TOOLS / "live_play_contention.ps1").replace("'", "''")
        script = """
. '__HELPER__'
$before = @{wall=1000;tick=0;system=@(0L,0L,0L);processes=@{};unreadable=0}
$after = @{wall=1002;tick=2*[Diagnostics.Stopwatch]::Frequency;system=@(40000000L,80000000L,0L);processes=@{};unreadable=0}
for ($i=1; $i -le 7; $i++) {
    $before.processes[$i] = @{pid=$i;name='worker';seconds=0}
    $after.processes[$i] = @{pid=$i;name='worker';seconds=0.4}
}
$after.processes[1].name = 'Godot_v4.6.2-stable_win64'
$after.processes[1].seconds = 1
Get-LiveCpuInterval $before $after | ConvertTo-Json -Depth 5 -Compress
$after.processes[1].name = 'worker'
Get-LiveCpuInterval $before $after | ConvertTo-Json -Depth 5 -Compress
$after.wall = 1005
Get-LiveCpuInterval $before $after | ConvertTo-Json -Depth 5 -Compress
""".replace("__HELPER__", helper)
        measured = subprocess.run([shell, "-NoProfile", "-Command", script], capture_output=True, encoding="utf-8")
        self.assertEqual(measured.returncode, 0, measured.stderr)
        row, reverse, clock_jump = [json.loads(line) for line in measured.stdout.splitlines()]
        self.assertAlmostEqual(row["total_cpu_pct"], 50)
        self.assertAlmostEqual(row["external_cpu_pct"], 30) # Six workers, not just top five.
        self.assertEqual(len(row["top_processes"]), 5)
        self.assertTrue(row["top_processes"][0]["godot"])
        self.assertAlmostEqual(row["top_processes"][0]["cpu_pct"], 12.5)
        self.assertAlmostEqual(reverse["external_cpu_pct"], 42.5)
        self.assertIsNone(clock_jump["external_cpu_pct"])
        source = Path(self.log([window()])["path"])
        original = source.read_bytes()
        started_wall = time.time()
        run = subprocess.run([shell, "-NoProfile", "-ExecutionPolicy", "Bypass", "-File",
                              str(TOOLS / "run_live_play_report.ps1"), "-Log", str(source), "-NoBaseline",
                              "-ReportRoot", str(self.root / "watch_reports"), "-Watch", "-WatchSeconds", "4"],
                             capture_output=True, encoding="utf-8", errors="replace", timeout=30)
        self.assertEqual(run.returncode, 0, run.stdout + run.stderr)
        last = run.stdout.strip().splitlines()[-1]
        self.assertTrue(last.startswith("LIVE_PLAY_REPORT exit=0 CONTENTION=UNVERIFIED report="), last)
        directory = Path(last.split(" report=", 1)[1])
        samples = [json.loads(line) for line in (directory / "contention.jsonl").read_text(encoding="utf-8").splitlines()]
        self.assertEqual(len(samples), 2)
        for row in samples:
            self.assertGreater(row["wall"], row["start_wall"])
            self.assertGreaterEqual(row["start_wall"], started_wall)
            self.assertLessEqual(row["wall"], time.time())
            self.assertTrue(0 <= row["external_cpu_pct"] <= 100)
            self.assertTrue(0 <= row["total_cpu_pct"] <= 100)
            self.assertEqual(len(row["top_processes"]), 5)
            self.assertTrue(row["clock_valid"])
            self.assertEqual(row["observer_priority"], "BelowNormal")
            self.assertEqual(row["schema"], 3)
            self.assertGreater(row['logical_processors'], 0)
            self.assertGreaterEqual(row['external_cpu_cores'], 0)
            self.assertEqual(row["cpu_subsample_target_ms"], 200)
            self.assertGreater(len(row["cpu_subsamples"]), 1)
            self.assertEqual(row["cpu_subsamples"][0]["start_wall"], row["start_wall"])
            self.assertEqual(row["cpu_subsamples"][-1]["wall"], row["wall"])
            valid = all(s["elapsed_seconds"] <= 0.4 and s["external_cpu_pct"] is not None for s in row["cpu_subsamples"])
            self.assertEqual(row["external_cpu_peak_cores"], max(s["external_cpu_cores"] for s in row["cpu_subsamples"]) if valid else None)
            for axis in ("disk_read_bytes_sec", "disk_write_bytes_sec", "disk_bytes_sec", "gpu_engine_pct"):
                self.assertIn(axis, row)
                self.assertTrue(row[axis] is None or row[axis] >= 0)
            for point in row["device_samples"]:
                self.assertGreater(point["wall"], point["start_wall"])
        self.assertEqual(source.read_bytes(), original)
        self.assertEqual((directory / "godot.log").read_bytes(), original)
        self.assertNotEqual((directory / "contention.jsonl").read_bytes(), source.with_name("contention.jsonl").read_bytes())
        stop = self.root / "STOP_WATCH"
        stop.touch()
        stopped = subprocess.run([shell, "-NoProfile", "-ExecutionPolicy", "Bypass", "-File",
                                  str(TOOLS / "run_live_play_report.ps1"), "-Log", str(source), "-NoBaseline",
                                  "-ReportRoot", str(self.root / "watch_reports"), "-Watch", "-StopFile", str(stop)],
                                 capture_output=True, encoding="utf-8", errors="replace", timeout=30)
        self.assertEqual(stopped.returncode, 0, stopped.stdout + stopped.stderr)
        self.assertTrue(stopped.stdout.strip().splitlines()[-1].startswith("LIVE_PLAY_REPORT exit=0 CONTENTION=UNVERIFIED report="))

    def test_counter_parsing_and_timing_isolation(self):
        inline = live.RETAINED + "inline_frames"
        static = live.RETAINED + "static_redraws"
        log = self.log([window(30000, counters={inline: (100, 1, 100), static: (0, 0, 100),
                                               "future.counter": (900000, 900000, 100)})] * 50)
        self.assertEqual(log["unknown_labels"], [])
        first = log["windows"][0]
        self.assertEqual(first.counters[inline], live.CounterSample(100, 1, 100))
        self.assertEqual(first.counters[static], live.CounterSample(0, 0, 100))
        self.assertNotIn(inline, first.labels)
        self.assertIsNone(first.value(inline))
        self.assertEqual(live.label_summary(log["windows"], inline)["windows"], 0)
        report = live.analyze(log, POLICY, log)
        plain = self.report([window(30000)] * 50)
        self.assertEqual(report["policy"], plain["policy"])
        self.assertEqual(report["attribution"], plain["attribution"])
        self.assertFalse(any("future.counter" == row["label"] for group in report["delta"] for row in group["labels"]))
        self.assertEqual(report["warnings"]["UNKNOWN_LABEL"], 0)
        self.assertIn("리테인드 HUD 계수", live.render_text(report))

    def test_retained_hud_combat_stage_frame_weighting(self):
        def hud(frames, inline, redraws, cost, **kwargs):
            return window(labels={live.RETAINED + "total": (cost, 100, frames),
                                  live.RETAINED + "submit": (cost / 5, 100, frames),
                                  **kwargs.pop("labels", {})},
                          counters={live.RETAINED + "inline_frames": (inline, 1, frames),
                                    live.RETAINED + "static_redraws": (redraws, 4, frames)}, **kwargs)
        report = self.report([hud(100, 20, 4, 10), hud(300, 180, 8, 30),
                              hud(500, 500, 9999, 9000, n=99),
                              hud(500, 500, 9999, 9000, labels={"35.tower_ascent_flow": (1, 1001, 1)}),
                              hud(500, 500, 9999, 9000, labels={"00.playfield_frame_total": None}),
                              hud(200, 200, 0, 0, stage=2)])
        first, second = report["retained_hud_by_stage"]
        self.assertEqual((first["stage"], first["windows"], first["inline_n"], first["static_n"], first["cost_frames"]),
                         (1, 2, 400, 400, 400))
        self.assertEqual((first["inline_sum"], first["inline_max"], first["static_sum"], first["static_max"]), (200, 1, 12, 4))
        self.assertEqual(first["inline_per_frame"], 0.5)
        self.assertEqual(first["static_per_frame"], 0.03)
        self.assertEqual(first["retained_total_submit_avg_us"], 30)
        self.assertEqual((second["stage"], second["inline_per_frame"], second["static_per_frame"],
                          second["retained_total_submit_avg_us"]), (2, 1, 0, 0))

    def test_retained_missing_zero_and_mismatched_observations(self):
        rows = [window(), window(counters={live.RETAINED + "inline_frames": (0, 0, 0)},
                                 labels={live.RETAINED + "submit": (0, 0, 0)}),
                window(labels={live.RETAINED + "total": (10, 20, 100)}),
                window(labels={live.RETAINED + "submit": (5, 20, 100)}),
                window(labels={live.RETAINED + "total": (10, 20, 100), live.RETAINED + "submit": (5, 20, 200)})]
        row = self.report(rows)["retained_hud_by_stage"][0]
        self.assertEqual((row["windows"], row["inline_windows"], row["cost_windows"], row["cost_mismatched_windows"]), (5, 0, 0, 1))
        for key in ("inline_sum", "inline_max", "inline_per_frame", "static_per_frame", "retained_total_submit_avg_us"):
            self.assertIsNone(row[key], key)
        # Observed zeros have a positive denominator; older missing telemetry
        # does not dilute either the count ratio or timing average.
        rows.append(window(counters={live.RETAINED + "inline_frames": (0, 0, 100)},
                           labels={live.RETAINED + "total": (0, 0, 100), live.RETAINED + "submit": (0, 0, 100)}))
        row = self.report(rows)["retained_hud_by_stage"][0]
        self.assertEqual((row["inline_per_frame"], row["retained_total_submit_avg_us"], row["cost_frames"]), (0, 0, 100))

    def test_unknown_label_formats_warn_and_continue_reverse(self):
        broken = [live.RETAINED + "inline_frames sum=100us max=1 n=100",
                  live.RETAINED + "inline_frames sum=100 max=1", "new.metric p95=5ms",
                  "truncated", "new.timing avg=oopsus max=5us n=1"]
        line = window(counters={live.RETAINED + "static_redraws": (3, 2, 100)})
        line += "; " + "; ".join(broken) + "; later.valid avg=12us max=15us n=100 | content={}"
        log = self.log([line])
        report = live.analyze(log, POLICY, log)
        self.assertEqual(report["warnings"]["UNKNOWN_LABEL"], len(broken))
        self.assertEqual([row["entry"] for row in report["warnings"]["items"]], broken)
        self.assertTrue(all(row["line"] == 1 and row["stage"] == 1 and row["code"] == "UNKNOWN_LABEL"
                            for row in report["warnings"]["items"]))
        self.assertEqual(log["windows"][0].value("later.valid", "avg"), 12)
        self.assertEqual(report["retained_hud_by_stage"][0]["static_sum"], 3)
        self.assertIsNone(report["retained_hud_by_stage"][0]["inline_per_frame"])
        self.assertEqual(report["canonical_by_stage"][0]["windows"], 1)
        self.assertEqual(report["exit_code"], 0)
        self.assertEqual(report["baseline"]["warnings"]["UNKNOWN_LABEL"], len(broken))
        rendered = live.render_text(report)
        self.assertIn("Warnings (current): UNKNOWN_LABEL=5", rendered)
        self.assertIn("Warnings (baseline): UNKNOWN_LABEL=5", rendered)
        result = subprocess.run([sys.executable, "-B", str(TOOLS / "analyze_live_play.py"), log["path"], "--json"],
                                capture_output=True, encoding="utf-8")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(json.loads(result.stdout)["warnings"]["UNKNOWN_LABEL"], len(broken))

    def test_exact_threshold_and_stop_reverse(self):
        report = self.report([window(27775), window(27776), window(59999), window(60000)])
        row = report["canonical_by_stage"][0]
        self.assertEqual((row["windows"], row["doubling"], row["doubling_pct"], row["stop_windows"]), (4, 3, 75, 1))
        self.assertEqual(self.report([window(27775)])["canonical_by_stage"][0]["doubling"], 0)

    def test_minimum_n_reverse_and_missing_playfield(self):
        report = self.report([window(60000, 99), window(27775, 100), window(labels={"00.playfield_frame_total": None})])
        row = report["canonical_by_stage"][0]
        self.assertEqual((row["windows"], row["doubling"], row["low_n_windows"], row["missing_playfield_windows"]), (1, 0, 1, 1))
        self.assertEqual(self.report([window(60000, 100)])["canonical_by_stage"][0]["doubling"], 1)

    def test_each_of_eight_meta_labels_strict_boundary(self):
        self.assertEqual(len(live.META_LABELS), 8)
        for label in live.META_LABELS:
            with self.subTest(label=label):
                row = self.report([window(30000, labels={label: (1, 1000, 1)}),
                                   window(30000, labels={label: (1, 1001, 1)})])["canonical_by_stage"][0]
                self.assertEqual((row["windows"], row["doubling"], row["meta_windows"]), (1, 1, 1))
        row = self.report([window(30000, labels={"unrelated.meta": (1, 100000, 1)})])["canonical_by_stage"][0]
        self.assertEqual(row["windows"], 1)

    def test_tower_dashboard_exclusion_reaches_canonical_policy_and_attribution(self):
        # A dashboard can run in the playfield pass with n>=100. It must not
        # become a combat doubling/stop sample merely because its draw host does.
        label = "35.tower_ascent_flow"
        for maximum, expected_windows, expected_pct, expected_state in (
                (1000, 2, 50, "FAIL"), (1001, 1, 0, "PASS")):
            with self.subTest(maximum=maximum):
                report = self.report([window(), window(60000, labels={label: (1, maximum, 100)})])
                for group in ("canonical_by_stage", "canonical_by_character"):
                    row = report[group][0]
                    self.assertEqual(row["windows"], expected_windows)
                    self.assertEqual(row["doubling_pct"], expected_pct)
                    self.assertEqual(row["meta_windows"], 2 - expected_windows)
                    self.assertEqual(row["stop_windows"], expected_windows - 1)
                self.assertEqual(report["policy"][3]["checks"][0]["status"], expected_state)
                self.assertEqual(report["attribution"][0]["doubling_max_medians"]["windows"], expected_windows - 1)
                # Historical handoff arithmetic deliberately retains meta windows.
                self.assertEqual(report["historical_by_character"][0]["windows"], 2)

    def test_score_scope_and_signed_residual_not_clamped(self):
        report = self.report([window(30000, 1, {live.SCORE: (1, 1, 1), live.META_LABELS[0]: (2, 9000, 1)}),
                              window(5000, labels={live.SCORE: (1, 1, 1)}), window(60000)])
        score = report["score"]
        self.assertEqual((score["windows"], score["doubling"]), (2, 1))
        self.assertEqual(score["residual_max_median_us"], (24000 - 1000) / 2)
        self.assertEqual(report["canonical_by_stage"][0]["windows"], 2)
        missing = self.report([window(labels={live.SCORE: (1, 1, 1), "draw.shell.total": None})])
        self.assertIsNone(missing["score"]["residual_max_median_us"])

    def test_capture_children_and_record_promotion(self):
        row = self.report([window(labels={live.SCORE: (1, 1, 1), live.CAPTURE: (100, 800, 100),
                                          live.CAPTURE + ".build": (20, 700, 100), live.RECORD: (1, 900, 1),
                                          live.PROMOTION: (80, 1000, 2)})])["score"]
        self.assertEqual(row["combat_capture"]["max_us"], 800)
        self.assertEqual(row["combat_capture_children"][0]["max_us"], 700)
        self.assertEqual(row["victory_highlight_promotion"]["avg_us"], 80)
        self.assertIsNone(self.report([window()])["score"]["victory_highlight_record"]["max_us"])

    def test_receipts_first_valid_entry_association_reverse(self):
        lines = [receipt("loading:viper:1:podo", 8), window(labels={live.PREWARM: (2, 9999, 1)}, n=99),
                 window(labels={live.PREWARM: (2, 80, 1)}), receipt("score"), receipt("score", 2),
                 receipt("loading:viper:2:dalji", 2), window(stage=1, labels={live.PREWARM: (2, 9000, 1)}),
                 window(stage=2, labels={live.PREWARM: (2, 70, 1)})]
        row = self.report(lines)["prewarm"]
        self.assertEqual((row["score_receipts"], row["score_threaded_positive"]), (2, 1))
        self.assertEqual([v["prewarm_max_us"] for v in row["first_valid_windows"]], [80, 70])
        self.assertEqual(row["score_threaded_positive_receipts"][0]["data"]["threaded_requests"], 2)
        self.assertIsNone(self.report([window()])["prewarm"]["score_threaded_positive"])

    def test_no_borrowing_prewarm_from_later_window_or_entry(self):
        row = self.report([receipt("loading:viper:1:podo"), window(), window(labels={live.PREWARM: (0, 90, 1)})])
        self.assertIsNone(row["prewarm"]["first_valid_windows"][0]["prewarm_max_us"])
        row = self.report([receipt("loading:viper:1:podo"), receipt("loading:viper:1:gaksi"),
                           window(labels={live.PREWARM: (0, 90, 1)})])
        self.assertIsNone(row["prewarm"]["first_valid_windows"][0]["window_line"])
        self.assertEqual(row["prewarm"]["first_valid_windows"][1]["prewarm_max_us"], 90)

    def test_sessions_loadouts_identity_and_no_cross_session_receipts(self):
        entry = {"entry_sequence": 2, "character": "viper", "equipped_mythic_ids": ["soul_burst"], "owned_passive_ids": [],
                 "guardian_summary": {"id": "maribo", "skills": [{"level": 3}]}, "effective_perk_levels": {"dash": 7}}
        row = self.report(["Godot Engine v4.6.2", "Vulkan 1.4 - Forward+ - Device", '[BattlePerf-Loadout] ' + json.dumps(entry),
                           receipt("loading:viper:1:podo"), "Godot Engine v4.6.2", window()])
        self.assertEqual(row["identity"]["loadouts"][0]["data"], entry)
        self.assertEqual(len(row["identity"]["sessions"]), 2)
        self.assertIsNone(row["prewarm"]["first_valid_windows"][0]["window_line"])

    def test_attribution_filters_and_separate_draw_winner(self):
        labels = {k: (10, 99999, 1) for k in ["draw.frame.total", "draw.frame.battle_scene", "draw.pillar.total", "draw.scene.playfield",
                  "00.playfield_frame_total", "physics.frame_flow.x", "physics.update_driver.x", "draw.callback.x",
                  "draw.shell.x", "draw.frame_controller.x", "draw.intro.x"]}
        labels["00.playfield_frame_total"] = (10, 99999, 100)
        labels.update({"physics.ball.controller": (10, 8000, 100), "stage1.pillar.hud_scene": (10, 7000, 100)})
        row = self.report([window(40000, labels=labels), window(15000)])["attribution"][0]
        self.assertEqual(row["all_labels"]["labels"][0]["label"], "physics.ball.controller")
        self.assertEqual(row["draw_labels"]["labels"][0]["label"], "stage1.pillar.hud_scene")
        self.assertEqual(row["normal_max_medians"]["shell_us"], 15000)
        self.assertEqual(row["doubling_max_medians"]["residual_us"], 34000)
        self.assertEqual(self.report([window()])["attribution"][0]["all_labels"]["labels"], [])

    def test_delta_50_window_boundary_sort_sign_and_sparse_observation(self):
        def rows(cost):
            return [window(labels={"draw.frame.battle_scene": (cost, 4000, 100), "actors.player": (cost / 2, 4000, 100),
                                   "draw.intro.x": (cost, 4000, 100)}) for _ in range(50)]
        old = self.log(rows(100), "old.log")
        current = self.log(rows(400), "current.log")
        delta = live.baseline_delta(current, old)[0]["labels"]
        self.assertEqual((delta[0]["label"], delta[0]["delta_us"], delta[0]["flag"]), ("draw.frame.battle_scene", 300, "REGRESSION?"))
        self.assertNotIn("draw.intro.x", [r["label"] for r in delta])
        self.assertEqual(next(r for r in live.baseline_delta(old, current)[0]["labels"] if r["label"] == "draw.frame.battle_scene")["delta_us"], -300)
        current["windows"].pop()
        self.assertEqual(live.baseline_delta(current, old)[0]["labels"], [])
        sparse = self.log(rows(400)[:-1] + [window()], "sparse.log")
        self.assertNotIn("draw.frame.battle_scene", [r["label"] for r in live.baseline_delta(sparse, old)[0]["labels"]])

    def test_policy_all_pass_and_empty_unobserved(self):
        report = self.report(passing_fixture())
        self.assertEqual([r["status"] for r in report["policy"]], ["PASS"] * 5)
        self.assertEqual(report["exit_code"], 0)
        report = self.report([window(character="smasher")])
        self.assertEqual([r["status"] for r in report["policy"]], ["UNOBSERVED"] * 5)
        self.assertEqual(report["exit_code"], 0)

    def test_historical_crosscheck_never_changes_canonical_or_policy(self):
        rows = [window(30000, labels={live.META_LABELS[0]: (2, 2000, 1),
                 "physics.player_control.controller": (300, 400, 100), "physics.ball.controller": (200, 300, 100)}),
                window(30000, labels={live.SCORE: (1, 1, 1)}), window()]
        report = self.report(rows)
        self.assertEqual(report["canonical_by_stage"][0]["windows"], 2)
        history = report["historical_by_character"]
        self.assertEqual((history[0]["windows"], history[0]["doubling"]), (3, 2))
        self.assertEqual((history[1]["windows"], history[1]["doubling"]), (2, 1))
        self.assertEqual(history[1]["historical_controller_sum_us"], 250)
        self.assertEqual(history[1]["controller_labels"][0]["windows"], 1)
        self.assertIsNone(report["policy"][3]["checks"][1]["value"])
        self.assertIsNone(self.report([window()])["historical_by_character"][0]["historical_controller_sum_us"])

    def test_each_policy_violation_reverse(self):
        mutations = [("P2", '"threaded_requests": 0', '"threaded_requests": 1'),
                     ("P2", 'max=0us', 'max=2000us'),
                     ("S5", 'max=27775us', 'max=27776us'),
                     ("S5", 'max=4000us', 'max=4001us'),
                     ("M6", 'max=999us', 'max=1000us'),
                     ("M6", 'max=2000us', 'max=2001us'),
                     ("M7", 'avg=250us', 'avg=251us'),
                     ("M5", 'avg=100us max=120us', 'avg=100.1us max=120us'),
                     ("M5", 'avg=200us max=250us', 'avg=200.1us max=250us')]
        for policy_id, old, new in mutations:
            with self.subTest(policy=policy_id, mutation=new):
                changed = [line.replace(old, new) for line in passing_fixture()]
                report = self.report(changed)
                self.assertEqual(next(r for r in report["policy"] if r["id"] == policy_id)["status"], "FAIL")
                self.assertEqual(report["exit_code"], 1)
        # Changing the JSON policy, rather than Python, changes the decision.
        policy = copy.deepcopy(POLICY)
        policy["policies"][3]["checks"][1]["limit"] = 499
        row = live.analyze(self.log(passing_fixture()), policy)
        self.assertEqual(row["policy"][3]["status"], "FAIL")

    def test_policy_percentage_boundaries_reverse(self):
        for doubled, expected in ((3, "PASS"), (4, "FAIL")):
            report = self.report([window(27776 if i < doubled else 27775, labels={live.SCORE: (1, 1, 1)}) for i in range(10)])
            self.assertEqual(report["policy"][1]["checks"][0]["status"], expected)
        for doubled, expected in ((2, "PASS"), (3, "FAIL")):
            report = self.report([window(27776 if i < doubled else 27775) for i in range(10)])
            self.assertEqual(report["policy"][3]["checks"][0]["status"], expected)

    def test_missing_values_are_never_zero_and_fail_dominates(self):
        lines = [line.replace('"threaded_requests": 0', '"other": 0') for line in passing_fixture()]
        row = self.report(lines)
        self.assertEqual(row["policy"][0]["status"], "UNOBSERVED")
        row = self.report([receipt("score", 1)] + lines)
        self.assertEqual(row["policy"][0]["status"], "FAIL")
        row = self.report([window(labels={live.SHELL: None})])
        self.assertIsNone(row["canonical_by_stage"][0]["doubling_pct"])
        self.assertIsNone(row["policy"][3]["checks"][1]["value"])
        row = self.report([window(labels={"physics.player_control.controller": (1, 1, 100)})])
        self.assertIsNone(row["policy"][3]["checks"][1]["value"])

    def test_input_corruption_is_parse_error(self):
        for line in ("not a perf log", "[BattlePerf-Samples] stage=oops char=viper | truncated",
                     "[BattlePerf-Loadout] []", "[ResultTexturePrewarm] {", receipt("score", -1)):
            with self.subTest(line=line), self.assertRaises(live.ParseError):
                self.log([window(), line] if line != "not a perf log" else [line])
        with self.assertRaises(live.ParseError):
            self.report([window() + "; process.shell.delta avg=1us max=1us n=1"])

    def test_valid_session_without_samples_is_unobserved(self):
        report = self.report(["Godot Engine v4.6.2", '[BattlePerf-Loadout] {"character":"smasher","stage":3}'])
        self.assertEqual(report["identity"]["characters"], ["smasher"])
        self.assertEqual(report["identity"]["stages"], [3])
        self.assertEqual([r["status"] for r in report["policy"]], ["UNOBSERVED"] * 5)
        policy = copy.deepcopy(POLICY)
        policy["policies"][1]["checks"][0]["scope"] = "scroe"
        with self.assertRaises(live.ParseError):
            live.analyze(self.log([window()]), policy)

    def test_cli_codes_json_text_and_source_preservation(self):
        source = Path(self.log(passing_fixture())["path"])
        before = source.read_bytes()
        for json_mode in (False, True):
            result = subprocess.run([sys.executable, "-B", str(TOOLS / "analyze_live_play.py"), str(source),
                                     *(["--json"] if json_mode else [])], capture_output=True, encoding="utf-8")
            self.assertEqual(result.returncode, 0, result.stderr)
            if json_mode:
                self.assertEqual(json.loads(result.stdout)["policy"][0]["status"], "PASS")
            else:
                self.assertIn("POLICY P2 PASS", result.stdout)
        result = subprocess.run([sys.executable, "-B", str(TOOLS / "analyze_live_play.py"), str(source),
                                 "--output-json", str(source)], capture_output=True)
        self.assertEqual(result.returncode, 2)
        self.assertEqual(source.read_bytes(), before)
        sidecar = source.with_name("contention.jsonl")
        before_cpu = sidecar.read_bytes()
        result = subprocess.run([sys.executable, "-B", str(TOOLS / "analyze_live_play.py"), str(source),
                                 "--output-json", str(sidecar)], capture_output=True)
        self.assertEqual(result.returncode, 2)
        self.assertEqual(sidecar.read_bytes(), before_cpu)
        source.write_text(receipt("score", 1) + "\n" + window(), encoding="utf-8")
        result = subprocess.run([sys.executable, "-B", str(TOOLS / "analyze_live_play.py"), str(source), "--json"], capture_output=True)
        self.assertEqual(result.returncode, 1)
        source.write_text("empty", encoding="utf-8")
        result = subprocess.run([sys.executable, "-B", str(TOOLS / "analyze_live_play.py"), str(source)], capture_output=True)
        self.assertEqual(result.returncode, 2)

    @unittest.skipUnless(sys.platform == "win32", "PowerShell wrapper is Windows-only")
    def test_wrapper_copy_first_baseline_selection_and_terminal_codes(self):
        shell = shutil.which("powershell") or shutil.which("pwsh")
        self.assertIsNotNone(shell)
        reports = self.root / "reports"
        source = Path(self.log([window()], "godot20260910.log")["path"])
        original_hash = hashlib.sha256(source.read_bytes()).hexdigest()
        def run(*extra):
            process = subprocess.run([shell, "-NoProfile", "-ExecutionPolicy", "Bypass", "-File",
                                      str(TOOLS / "run_live_play_report.ps1"), "-Log", str(source),
                                      "-ReportRoot", str(reports), *extra], capture_output=True, encoding="utf-8", errors="replace")
            last = process.stdout.strip().splitlines()[-1]
            self.assertRegex(last, rf"^LIVE_PLAY_REPORT exit={process.returncode} CONTENTION=(UNVERIFIED|VERIFIED) report=", process.stdout + process.stderr)
            directory = Path(last.split(" report=", 1)[1])
            self.assertEqual((directory / "godot.log").read_bytes(), source.read_bytes())
            return process, directory
        first, first_dir = run("-NoBaseline")
        self.assertEqual(first.returncode, 0, first.stdout + first.stderr)
        second, second_dir = run()
        self.assertEqual(second.returncode, 0)
        self.assertNotEqual(first_dir, second_dir)
        self.assertEqual((second_dir / "baseline.log").read_bytes(), source.read_bytes())
        self.assertEqual((second_dir / "baseline.contention.jsonl").read_bytes(), source.with_name("contention.jsonl").read_bytes())
        self.assertEqual((second_dir / "baseline.contention_policy.json").read_bytes(), source.with_name("contention_policy.json").read_bytes())
        third, third_dir = run("-Baseline", str(first_dir / "godot.log"))
        self.assertEqual(third.returncode, 0)
        self.assertEqual(json.loads((third_dir / "report.json").read_text(encoding="utf-8"))["baseline"]["path"], str((third_dir / "baseline.log").resolve()))
        self.assertEqual(hashlib.sha256(source.read_bytes()).hexdigest(), original_hash)
        # Explicit calibration is copied into the report, replacing discovery.
        explicit = self.root / "explicit_policy.json"
        explicit.write_text(json.dumps({"schema": 1, "comparison": ">=", "thresholds": dict.fromkeys(live.CONTENTION_AXES)}), encoding="utf-8")
        uncalibrated, explicit_dir = run("-NoBaseline", "-ContentionPolicy", str(explicit))
        self.assertEqual(uncalibrated.returncode, 0)
        self.assertEqual((explicit_dir / "contention_policy.json").read_bytes(), explicit.read_bytes())
        self.assertEqual(json.loads((explicit_dir / "report.json").read_text(encoding="utf-8"))["policy_admission"]["contention"], "VERIFIED")
        self.assertIn(f"Contention calibration file: {explicit_dir / 'contention_policy.json'}", uncalibrated.stdout)
        source.write_text(window(character="smasher"), encoding="utf-8")
        mismatch, mismatch_dir = run()
        self.assertEqual(mismatch.returncode, 0)
        self.assertFalse((mismatch_dir / "baseline.log").exists())
        source.write_text(receipt("score", 1) + "\n" + window(), encoding="utf-8")
        failed, _ = run("-NoBaseline")
        self.assertEqual(failed.returncode, 1)
        # Same log, opposite admission: a contended spike is excluded only when
        # CPU alignment is verified. Both header and terminal marker must agree.
        rows = [window(60000), window(wall=1004)]
        cpu = [{"start_wall": 1000, "wall": 1002, "external_cpu_pct": 25},
               {"start_wall": 1002, "wall": 1004, "external_cpu_pct": 0}]
        for sidecar, status, population, code in ((cpu, "VERIFIED", "NON_CONTENDED", 0),
                                                 (None, "UNVERIFIED", "ALL", 1)):
            self.log(rows, name=source.name, cpu=sidecar)
            result, directory = run("-NoBaseline")
            self.assertEqual(result.returncode, code)
            self.assertIn(f"Policy decisions: CONTENTION={status} population={population}", result.stdout)
            self.assertTrue(result.stdout.strip().splitlines()[-1].startswith(f"LIVE_PLAY_REPORT exit={code} CONTENTION={status} report="))
            report = json.loads((directory / "report.json").read_text(encoding="utf-8"))
            self.assertEqual(report["policy_admission"]["population"], population)
        source.write_text("malformed", encoding="utf-8")
        corrupt, _ = run("-NoBaseline")
        self.assertEqual(corrupt.returncode, 2)

    def test_gate_lockstep_and_loadout_source_contract(self):
        ci = (REPO / ".github/workflows/godot-ci.yml").read_text(encoding="utf-8")
        hook = (TOOLS / "run_pre_push_checks.ps1").read_text(encoding="utf-8")
        for script in ("test_frame_cost_p1.py", "test_analyze_live_play.py"):
            self.assertEqual(ci.count(script), 1)
            self.assertEqual(hook.count(script), 1)
        snapshot = (REPO / "godot/scripts/core/battle_perf_loadout_snapshot.gd").read_text(encoding="utf-8")
        for field in ("equipped_mythic_ids", "owned_passive_ids", "guardian_summary", "effective_perk_levels"):
            self.assertIn('"' + field + '"', snapshot)
        self.assertIn("perks.get_effective_runtime_skill_levels()", snapshot)
        self.assertNotIn("get_instance(", snapshot)
        self.assertNotIn("ResourceLoader", snapshot)
        self.assertEqual(ci.count("res://tests/battle_perf_loadout_entry_smoke.gd"), 1)
        self.assertEqual(hook.count("res://tests/battle_perf_loadout_entry_smoke.gd"), 1)
        logger = (REPO / "godot/scripts/core/battle_perf_logger.gd").read_text(encoding="utf-8")
        flush = next(line for line in logger.splitlines() if 'print("[BattlePerf-Samples]' in line)
        self.assertIn('" | wall=%.6f; " % Time.get_unix_time_from_system()', flush)


def verify_reference_logs(directory):
    """Opt-in local acceptance, separate from the portable synthetic CI suite."""
    reports = {}
    timings = {}
    checks = []
    baseline = live.read_log(directory / "run8_2029.log")
    for name in ("run8_2029", "run9a_0218", "run10_hanmiryang", "run8_current"):
        start = time.perf_counter()
        log = live.read_log(directory / (name + ".log"))
        reports[name] = live.analyze(log, POLICY, baseline if name == "run10_hanmiryang" else None)
        timings[name] = time.perf_counter() - start

    def check(name, actual, expected, tolerance=0):
        passed = abs(actual - expected) <= tolerance if tolerance else actual == expected
        checks.append({"check": name, "actual": actual, "expected": expected, "pass": passed})

    for name, expected in {"run8_2029": [(230, 45), (80, 9)],
                           "run9a_0218": [(145, 10), (73, 3), (45, 22), (108, 11)],
                           "run10_hanmiryang": [(67, 39), (67, 49)]}.items():
        for stage, pair in enumerate(expected, 1):
            row = next(r for r in reports[name]["canonical_by_stage"] if r["stage"] == stage)
            check(f"{name} canonical S{stage} (windows,doubling)", [row["windows"], row["doubling"]], list(pair))
    for name, count, doubled in (("run8_2029", 47, 7), ("run9a_0218", 67, 12), ("run10_hanmiryang", 20, 13)):
        score = reports[name]["score"]
        check(name + " score (windows,doubling)", [score["windows"], score["doubling"]], [count, doubled])
    for name, character, scope, count, doubled in (
            ("run8_2029", "viper", "n100_including_meta_and_score", 93, 37),
            ("run9a_0218", "viper", "n100_no_score_including_meta", 181, 25),
            ("run10_hanmiryang", "smasher", "n100_no_score_including_meta", 113, 66)):
        row = next(r for r in reports[name]["historical_by_character"]
                   if r["stage"] == 1 and r["character"] == character and r["scope"] == scope)
        check(name + " historical " + scope, [row["windows"], row["doubling"]], [count, doubled])
        if name == "run9a_0218":
            check("run9a historical controller sum us", row["historical_controller_sum_us"], 648.5696132596686, 0.001)
    check("run9a score threaded positive", reports["run9a_0218"]["prewarm"]["score_threaded_positive"], 0)
    check("run8_current score threaded positive", reports["run8_current"]["prewarm"]["score_threaded_positive"], 1)
    # Rev3.1 restores ALL policy when CPU alignment cannot be verified.
    check("run8_current P2 without CPU observation", reports["run8_current"]["policy"][0]["status"], "FAIL")
    delta = next(r for r in reports["run10_hanmiryang"]["historical_delta"] if r["stage"] == 1 and r["character"] == "smasher")
    for label, expected in (("draw.frame.battle_scene", 1381.102448377582),
                            ("draw.scene.playfield", 839.3180235988202), ("stage1.pillar.hud_scene", 439.9323097345132)):
        row = next(r for r in delta["labels"] if r["label"] == label)
        check("historical delta " + label, row["delta_us"], expected, 0.001)
        check("historical regression flag " + label, row["flag"], "REGRESSION?")
    # These whole real logs are larger than 5 MB. Retain every timing; no retry selection.
    for name, elapsed in timings.items():
        check(name + " under 5 seconds", elapsed < 5, True)
    code = int(any(not row["pass"] for row in checks))
    print(json.dumps({"source_snapshots": {name: r["source"] for name, r in reports.items()},
                      "timings_seconds": timings, "checks": checks, "exit_code": code}, indent=2))
    print(f"LIVE_PLAY_REFERENCE_CHECK exit={code} checks={len(checks)}")
    return code


if __name__ == "__main__":
    if "--reference-dir" in sys.argv:
        sys.exit(verify_reference_logs(Path(sys.argv[sys.argv.index("--reference-dir") + 1])))
    if "--reverse-fixture" in sys.argv:
        # Deliberately violate the exact-threshold assertion. This must exit 1.
        live.DOUBLING_US = 27_777
        suite = unittest.defaultTestLoader.loadTestsFromName("ReportTests.test_exact_threshold_and_stop_reverse", sys.modules[__name__])
    else:
        suite = unittest.defaultTestLoader.loadTestsFromTestCase(ReportTests)
    result = unittest.TextTestRunner(verbosity=2).run(suite)
    code = 0 if result.wasSuccessful() else 1
    print(f"LIVE_PLAY_REPORT_TESTS exit={code} tests={result.testsRun} failures={len(result.failures)} errors={len(result.errors)}")
    sys.exit(code)
