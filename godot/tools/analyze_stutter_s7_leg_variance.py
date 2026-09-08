"""Offline S7 variance audit; canonical windows and ring frames stay separate.

Uses archived evidence only. No Godot invocation or shared-gate mutation.
Canonical relative times are accumulated rounded engine delta, NOT timestamps.
"""
import argparse
from bisect import bisect_left, bisect_right
from collections import Counter
import csv
from datetime import datetime
import hashlib
import json
from pathlib import Path
from statistics import median

from analyze_stutter_f_samples import parse_windows
from analyze_stutter_s57_frames import is_owner

AFTER_CASES = [
    "stutter_f_probe_battle_27348_20260908185942066",
    "stutter_f_probe_battle_27348_20260908190255888",
    "stutter_f_probe_battle_27348_20260908190707851",
]
RINGS = [
    ("formal1", "ring_s7_01_analysis/stage7_leg1"),
    ("formal2", "ring_s7_01_analysis/stage7_leg2"),
    ("B1", "callback_cross_s7_02_analysis/stage7_legB1"),
    ("A1", "callback_cross_s7_02_analysis/stage7_legA1"),
    ("B2", "callback_cross_s7_02_analysis/stage7_legB2"),
    ("A2", "callback_cross_s7_02_analysis/stage7_legA2"),
]


def read_json(path):
    return json.loads(path.read_text(encoding="utf-8-sig"))


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def write_csv(path, rows):
    with path.open("w", encoding="utf-8", newline="") as handle:
        writer = csv.DictWriter(handle, fieldnames=list(rows[0]))
        writer.writeheader()
        writer.writerows(rows)


def frame_section(path):
    # Avoid materializing the large rectangular component matrix.
    with path.open(encoding="utf-8-sig") as handle:
        for line in handle:
            if line.strip() == "[frames]":
                header = next(handle).strip().split("\t")
                break
        else:
            raise ValueError("missing frames section")
        for line in handle:
            if line.startswith("["):
                break
            if line.strip():
                yield {k: int(v) for k, v in zip(header, line.strip().split("\t"))}


def summarize_canonical(captures, labels):
    rows, summaries, inputs = [], [], []
    for leg, name in enumerate(AFTER_CASES, 1):
        case = captures / name
        battle, run = read_json(case / "battle.json"), read_json(case / "run.json")
        assert not battle["canonical_ring"] and not (case / "frames.tsv").exists()
        assert run["engine_exit"] == 0 and not run["serious_errors"]
        assert not run["companion_before"] and not run["companion_during"]
        assert not run["disk_environment_contaminated"]
        gate_time = datetime.fromisoformat(run["priority_gate"]["utc"].replace("Z", "+00:00")).timestamp()
        begin_unix = battle["measurement_begin_unix_msec"] / 1000
        assert run["priority_gate"]["priority"] == "BelowNormal" and gate_time < begin_unix
        assert all(datetime.fromisoformat(p["utc"].replace("Z", "+00:00")).timestamp() < gate_time
                   for p in run["priority_drift"])
        lines = (case / "godot.log").read_text(encoding="utf-8-sig").splitlines()
        starts = [i for i, s in enumerate(lines, 1) if "[StutterF-CanonicalBegin]" in s]
        ends = [i for i, s in enumerate(lines, 1) if "[StutterF-CanonicalEnd]" in s]
        assert len(starts) == len(ends) == 1
        windows = [w for w in parse_windows(lines) if starts[0] < w["line"] < ends[0]]
        memory = []
        for m in run["memory_samples"]:
            t = datetime.fromisoformat(m["utc"].replace("Z", "+00:00")).timestamp() - begin_unix
            if 0 <= t < 120:
                memory.append(dict(m, relative_start_sec=t,
                                   relative_end_sec=t + m["query_msec"] / 1000))
        elapsed, leg_rows = 0.0, []
        for ordinal, w in enumerate(windows, 1):
            s = w["samples"]
            start = elapsed
            elapsed += s["process.shell.delta"]["avg_us"] * s["process.shell.delta"]["n"] / 1e6
            ranked = sorted(((k, v["max_us"]) for k, v in s.items() if k in labels and is_owner(k)),
                            key=lambda pair: (-pair[1], pair[0]))
            overlaps = [m for m in memory if m["relative_start_sec"] < elapsed
                        and m["relative_end_sec"] >= start]
            attempts = [a for a in battle["input_dispatch_samples"]
                        if start <= (a["started_usec"] - battle["measurement_begin_usec"]) / 1e6 < elapsed]
            row = {
                "leg": leg, "window": ordinal, "sample_line": w["line"],
                "approx_start_sec": round(start, 6), "approx_end_sec": round(elapsed, 6),
                "valid": int(w["valid"]), "double": int(w["double"]),
                "playfield_n": s["00.playfield_frame_total"]["n"],
                "delta_max_us": s["process.shell.delta"]["max_us"],
                "draw_frame_call_max_us": s.get("draw.frame.battle_scene", {}).get("max_us", ""),
                "physics_driver_call_max_us": s.get("physics.frame.update_driver", {}).get("max_us", ""),
                "trace_label_window_top3_call_max": ";".join(f"{k}={v}" for k, v in ranked[:3]),
                "input_attempts": len(attempts),
                "memory_query_approx_overlaps": len(overlaps),
                "case": name,
            }
            leg_rows.append(row)
        rows.extend(leg_rows)
        valid = [r for r in leg_rows if r["valid"]]
        doubles = [r for r in leg_rows if r["double"]]
        indices = [r["window"] for r in doubles]
        weighted = {}
        for group, subset in (("first11", windows[:11]), ("all59", windows)):
            weighted[group] = {}
            for label in ("draw.frame.battle_scene", "physics.frame.update_driver",
                          "stage7.pillar.hud_scene", "physics.ball.controller", "draw.scene.post_pillar_hud"):
                values = [w["samples"][label] for w in subset if label in w["samples"]]
                weighted[group][label] = round(sum(v["avg_us"] * v["n"] for v in values) / sum(v["n"] for v in values), 1)
        summaries.append({
            "leg": leg, "case": str(case), "windows": len(windows), "valid": len(valid),
            "doubles": len(doubles), "double_pct": 100 * len(doubles) / len(valid),
            "double_window_ordinals": indices,
            "ordinal_gaps": [b-a for a, b in zip(indices, indices[1:])],
            "doubles_by_approx_midpoint_30sec_bin": [sum(i*30 <= (r["approx_start_sec"] + r["approx_end_sec"]) / 2 < (i+1)*30 for r in doubles) for i in range(4)],
            "weighted_call_avg_us": weighted,
            "canonical_active_hud_warning_lines": [i for i, s in enumerate(lines, 1)
                                                    if starts[0] < i < ends[0]
                                                    and "WARNING: Unknown gameplay module key: active_item_hud_interaction" in s],
            "logged_delta_sum_sec": elapsed,
            "begin_usec": battle["measurement_begin_usec"], "end_usec": battle["measurement_end_usec"],
            "excluded": [r for r in leg_rows if not r["valid"]],
            "input_attempts_total": len(battle["input_dispatch_samples"]),
            "memory_queries_during_canonical": memory,
            "memory_overlap_valid_windows": sum(bool(r["memory_query_approx_overlaps"]) for r in valid),
            "memory_overlap_double_windows": sum(bool(r["memory_query_approx_overlaps"]) for r in doubles),
            "source_sha256": run["source_sha256"],
        })
        for filename in ("battle.json", "run.json", "godot.log"):
            p = case / filename
            inputs.append({"path": str(p), "sha256": sha(p)})
    assert [(s["valid"], s["doubles"]) for s in summaries] == [(59, 1), (59, 1), (58, 10)]
    return rows, summaries, inputs


def summarize_rings(root):
    summaries, rows, exposures, inputs = [], [], [], []
    for tag, stem in RINGS:
        path = root / (stem + ".json")
        d = read_json(path)
        assert d["environment_admissible"] and not d["historical_trace_only"]
        begin, end = d["begin_usec"], d["end_usec"]
        frames = [f for f in frame_section(Path(d["trace"]))
                  if f["mono_usec"] >= begin and f["mono_usec"] - f["wall_usec"] < end]
        doubled = [f for f in frames if f["delta_usec"] >= 27776]
        assert len(frames) == d["observed_frames"] and len(doubled) == d["doubling_frames"]
        with path.with_suffix(".csv").open(encoding="utf-8-sig", newline="") as handle:
            owners = {int(r["frame_id"]): r for r in csv.DictReader(handle)}
        assert set(owners) == {f["frame_id"] for f in doubled}
        events = d["event_timeline"]
        groups = {
            "boss_cast": [e for e in events if e["code"] == 11],
            "clone_batch_5701": [e for e in events if e["code"] == 15 and e["param"] == 5701],
            "serve": [e for e in events if e["code"] == 9],
            "rally_contact": [e for e in events if e["code"] == 10],
            "score": [e for e in events if e["code"] == 3],
            "audio_start": [e for e in events if e["code"] == 16],
            "generic_vfx_500": [e for e in events if e["code"] == 15 and e["param"] == 500],
            "log_flush": [e for e in events if e["code"] == 17],
        }
        groups.update({f"boss_cast_{p}": [e for e in groups["boss_cast"] if e["param"] == p]
                       for p in sorted({e["param"] for e in groups["boss_cast"]})})
        first_casts = {}
        for e in sorted(groups["boss_cast"], key=lambda e: e["mono_usec"]):
            first_casts.setdefault(e["param"], e)
        groups["first_cast_per_param"] = list(first_casts.values())
        near = {}
        for group, evs in groups.items():
            times = sorted(e["mono_usec"] for e in evs)
            near[group] = {f["frame_id"] for f in frames
                           if bisect_right(times, f["mono_usec"]) > bisect_left(times, f["mono_usec"] - 100000)}
            hits = len(near[group] & set(owners))
            double_times = sorted(f["mono_usec"] for f in doubled)
            opportunity_hits = sum(bisect_right(double_times, t+100000) > bisect_left(double_times, t) for t in times)
            exposures.append({
                "leg": tag, "event_group": group, "events": len(times),
                "event_opportunities_followed_by_double_within_100ms": opportunity_hits,
                "double_frames_with_event_prior_100ms": hits, "all_double_frames": len(doubled),
                "normal_frames_with_event_prior_100ms": len(near[group]) - hits,
                "all_normal_frames": len(frames) - len(doubled),
            })
        flush_ids = {e["frame_id"] for e in groups["log_flush"]}
        for f in doubled:
            o = owners[f["frame_id"]]
            assert int(o["delta_us"]) == f["delta_usec"] and int(o["wall_us"]) == f["wall_usec"]
            assert int(o["tick_count"]) == f["phys_ticks"] and int(o["physics_us"]) == f["phys_usec"]
            assert abs(float(o["t_sec"]) - (f["mono_usec"] - begin) / 1e6) < 0.000002
            row = {"leg": tag, "frame_id": f["frame_id"], "t_sec": o["t_sec"],
                   "delta_us": f["delta_usec"], "wall_us": f["wall_usec"],
                   "phys_ticks": f["phys_ticks"], "phys_us": f["phys_usec"],
                   "draw_us": f["draw_usec"], "process_us": f["process_usec"],
                   "wall_outside_shells_us": o["wall_outside_shells_us"],
                   "owner_label": o["owner_label"], "owner_total_us": o["owner_total_us"],
                   "owner_peak_us": o["owner_peak_us"],
                   "same_frame_flush": int(f["frame_id"] in flush_ids),
                   "prior_100ms_groups": ";".join(g for g in groups if f["frame_id"] in near[g]),
                   "case": Path(d["case"]).name}
            rows.append(row)
        ft = sorted(e["mono_usec"] for e in groups["log_flush"])
        gaps = [(b-a)/1e6 for a, b in zip(ft, ft[1:])]
        summaries.append({"leg": tag, "case": d["case"], "observed_frames": len(frames),
                          "double_frames": len(doubled),
                          "doubles_by_30sec_bin": [sum(i*30 <= (f["mono_usec"]-begin)/1e6 < (i+1)*30 for f in doubled) for i in range(4)],
                          "owner_counts": dict(Counter(o["owner_label"] for o in owners.values())),
                          "same_frame_flush_doubles": len(set(owners) & flush_ids),
                          "flushes": len(ft), "flush_gap_sec_min_median_max": [min(gaps), median(gaps), max(gaps)],
                          "phys_ticks_in_double": dict(Counter(f["phys_ticks"] for f in doubled)),
                          "source_manifest_sha256": d["source_manifest_sha256"],
                          "recorded_trace_sha256": d["trace_sha256"],
                          "trace_hash_rechecked_in_this_analysis": False})
        for p in (path, path.with_suffix(".csv")):
            inputs.append({"path": str(p), "sha256": sha(p)})
    assert len(rows) == 201
    return rows, summaries, exposures, inputs


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--evidence-root", type=Path, required=True)
    parser.add_argument("--capture-root", type=Path, required=True)
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()
    labels = set(read_json(args.evidence_root / "callback_cross_s7_02_analysis/stage7_legA1.json")["component_labels"])
    windows, canonical, inputs = summarize_canonical(args.capture_root, labels)
    frames, rings, exposure, ring_inputs = summarize_rings(args.evidence_root)
    args.out.mkdir(parents=True, exist_ok=True)
    write_csv(args.out / "canonical_windows.csv", windows)
    write_csv(args.out / "ring_doubling_frames.csv", frames)
    write_csv(args.out / "ring_event_exposure.csv", exposure)
    summary = {"schema": "s7_variance_offline_v1", "canonical": canonical, "rings": rings,
               "inputs": inputs + ring_inputs, "tool_sha256": sha(Path(__file__)),
               "timing_caution": "Canonical: summed avg_delta*n, rounded and phase-uncalibrated. Ring: end-of-interval monotonic timestamp. Exposure is association, not causation."}
    (args.out / "summary.json").write_text(json.dumps(summary, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"PASS S7_VARIANCE_OFFLINE canonical_windows={len(windows)} valid=176 doubles=12 ring_frames={len(frames)} exposure_rows={len(exposure)}")


if __name__ == "__main__":
    main()
