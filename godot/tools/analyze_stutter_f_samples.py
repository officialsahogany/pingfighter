"""Read-only canonical windows and separately identified frame-ring percentiles."""
import argparse
import hashlib
import json
import math
import re
from collections import Counter
import csv
import io
from pathlib import Path

HEADER = re.compile(r"\[BattlePerf-Samples\] stage=(\d+)\b")
BOUNDARY = re.compile(r"\[BattlePerf-Boundary\] stage=(\d+)\b.*?monitor=.*?\bproc=([\d.]+)ms")
SAMPLE = re.compile(r"([^ ;|]+) avg=([\d.]+)us max=(\d+)us n=(\d+)")
COMPONENTS = (
    "physics.items.active_runtime",
    "physics.scoreboard_result.victory_presentation",
    "draw.scene.tower_reward_pick",
    "physics.lingpet.prewarm_step",
    "process.frame.stage_transition_loading.step.6",
    "draw.pillar_overlay.hud",
    "draw.scene.playfield",
    "draw.scene.pillar_scene",
    "draw.scene.post_pillar_hud",
    "physics.update_driver.flow_update",
    "process.frame.intro",
)


def parse_windows(lines):
    pending_boundary = None
    for line_no, line in enumerate(lines, 1):
        boundary = BOUNDARY.search(line)
        if boundary is not None:
            pending_boundary = {"stage": int(boundary[1]), "proc_ms": float(boundary[2]), "line": line_no}
            continue
        header = HEADER.search(line)
        if header is None:
            continue
        samples = {
            key: {"avg_us": float(avg), "max_us": int(peak), "n": int(count)}
            for key, avg, peak, count in SAMPLE.findall(line)
        }
        valid = samples.get("00.playfield_frame_total", {}).get("n", 0) >= 100
        delta = samples.get("process.shell.delta")
        if valid and delta is None:
            raise ValueError(f"valid window at line {line_no} has no process.shell.delta")
        if pending_boundary is not None and pending_boundary["stage"] != int(header[1]):
            raise ValueError(f"boundary stage mismatch at Samples line {line_no}")
        yield {
            "line": line_no, "stage": int(header[1]), "samples": samples,
            "valid": valid, "double": valid and delta["max_us"] >= 27776,
            "boundary": pending_boundary,
        }
        pending_boundary = None


def freeze_metrics(windows):
    """Do not silently turn absent playfield data into measured n=0 combat."""
    observed = [w for w in windows if "00.playfield_frame_total" in w["samples"]]
    partial = [w for w in observed if w["samples"]["00.playfield_frame_total"]["n"] < 100]
    boundary_values = [w["boundary"]["proc_ms"] for w in partial if w.get("boundary")]
    hits = []
    for window in windows:
        for label, sample in window["samples"].items():
            if sample["max_us"] >= 250000 and not label.endswith(".delta"):
                hits.append({"line": window["line"], "stage": window["stage"], "label": label,
                             "max_us": sample["max_us"], "valid": window["valid"],
                             "playfield_present": "00.playfield_frame_total" in window["samples"]})
    labels = {}
    for hit in hits:
        row = labels.setdefault(hit["label"], {"label_window_hits": 0, "max_us": 0})
        row["label_window_hits"] += 1
        row["max_us"] = max(row["max_us"], hit["max_us"])
    return {
        "playfield_present_n_lt_100_windows": len(partial),
        "playfield_missing_windows": len(windows) - len(observed),
        "all_excluded_windows": sum(not w["valid"] for w in windows),
        "partial_window_boundary_proc_max_ms": max(boundary_values, default=None),
        "partial_windows_missing_boundary": sum(w.get("boundary") is None for w in partial),
        "component_ge_250ms_label_window_hits": len(hits),
        "component_ge_250ms_unique_windows": len({h["line"] for h in hits}),
        "component_ge_250ms_combat_observed_label_window_hits": sum(h["playfield_present"] for h in hits),
        "component_ge_250ms_by_label": dict(sorted(labels.items())),
        "component_ge_250ms_hits": hits,
        "caution": "Nested labels overlap. Label-window hits are neither disjoint stalls nor per-frame counts. Missing Boundary is not zero.",
    }


def analyze(windows):
    windows = list(windows)
    valid = [w for w in windows if w["valid"]]
    doubles = [w for w in windows if w["double"]]
    counts = Counter(w["stage"] for w in valid)
    double_counts = Counter(w["stage"] for w in doubles)
    stages = []
    for stage in sorted(counts):
        n, hits = counts[stage], double_counts[stage]
        stages.append({
            "stage": stage, "valid_windows": n, "doubling_windows": hits,
            "doubling_pct": round(100 * hits / n, 1),
            "gate_scope": "official" if 1 <= stage <= 4 else "extension",
            "gate": "BELOW_15_SINGLE_LEG" if hits / n < 0.15 else "FAIL",
            "acceptance": "requires at least two valid legs per stage, every leg below 15%",
        })
    components = {}
    for key in COMPONENTS:
        all_hits = [w for w in windows if w["samples"].get(key, {}).get("max_us", 0) >= 8000]
        canonical_hits = [w for w in all_hits if w["double"]]
        worst = max(all_hits, key=lambda w: w["samples"][key]["max_us"], default=None)
        components[key] = {
            "observed_max_us": max((w["samples"][key]["max_us"] for w in windows if key in w["samples"]), default=None),
            "all_window_hits_ge_8ms": len(all_hits),
            "canonical_doubling_window_hits_ge_8ms": len(canonical_hits),
            "canonical_worst_us": max((w["samples"][key]["max_us"] for w in canonical_hits), default=None),
            "all_worst": None if worst is None else {
                "us": worst["samples"][key]["max_us"], "line": worst["line"],
                "stage": worst["stage"], "valid_combat_window": worst["valid"],
            },
        }
    playfield = []
    keys = {k for w in valid for k in w["samples"] if re.match(r"^[0-9]{2}[^.]*\.", k) and not k.startswith("00.")}
    for key in keys:
        values = [w["samples"][key] for w in valid if key in w["samples"]]
        averages = sorted(v["avg_us"] for v in values)
        playfield.append({
            "key": key, "windows": len(values),
            "window_avg_p95_us": averages[math.ceil(0.95 * len(averages)) - 1],
            "max_us": max(v["max_us"] for v in values),
        })
    playfield.sort(key=lambda row: row["window_avg_p95_us"], reverse=True)
    return {
        "definition": "delta max>=27776us; playfield n>=100; S1-4 <15%",
        "sample_windows": len(windows), "valid_windows": len(valid),
        "doubling_windows": len(doubles),
        "doubling_pct": round(100 * len(doubles) / len(valid), 1) if valid else None,
        "stages": stages, "components": components,
        "freeze_metrics": freeze_metrics(windows),
        "draw_playfield_keys": sorted({k for w in windows for k in w["samples"] if k.startswith("draw.playfield.")}),
        "existing_numbered_playfield_labels_top15": playfield[:15],
        "caution": "Window maxima do not prove simultaneous costs or per-frame p95; no physics catch-up inference without aligned ring data.",
    }


def analyze_ring(text):
    sections = {}
    current = None
    for line in text.splitlines():
        if line.startswith("[") and line.endswith("]"):
            current = line[1:-1]
            sections[current] = []
        elif current and line.strip():
            sections[current].append(line)
    tables = {key: list(csv.DictReader(io.StringIO("\n".join(lines)), delimiter="\t"))
              for key, lines in sections.items()}
    frames = tables.get("frames", [])
    if not frames:
        raise ValueError("ring has no closed frames; missing ingress is not GREEN")
    by_id = {int(frame["frame_id"]): frame for frame in frames}
    if len(by_id) != len(frames):
        raise ValueError("duplicate frame IDs")
    if any(int(b["frame_id"]) != int(a["frame_id"]) + 1 or int(b["mono_usec"]) < int(a["mono_usec"])
           for a, b in zip(frames, frames[1:])):
        raise ValueError("frame IDs or monotonic chronology are discontinuous")
    components = {}
    for row in tables.get("components", []):
        frame_id = int(row["frame_id"])
        if frame_id not in by_id or row["mono_usec"] != by_id[frame_id]["mono_usec"]:
            raise ValueError("component frame ID/monotonic timestamp join failed")
        label_rows = components.setdefault(row["label"], {})
        if frame_id in label_rows:
            raise ValueError("duplicate component frame ID")
        label_rows[frame_id] = row
    for label, rows in components.items():
        if set(rows) != set(by_id):
            raise ValueError(f"{label}: missing zero-call frames would bias p95")
    observed = {fid for fid, row in components.get("00.playfield_frame_total", {}).items()
                if int(row["calls"]) > 0}

    def stats(values):
        values = sorted(values)
        return {"n": len(values), "p95_usec": values[math.ceil(.95 * len(values)) - 1],
                "max_usec": values[-1]} if values else {"n": 0, "p95_usec": None, "max_usec": None}

    def population(ids):
        # Header keys are the ring's persisted contract, not window sample keys.
        sample_frames = [by_id[fid] for fid in ids]
        ranked = [{"label": label, **stats([int(rows[fid]["total_usec"]) for fid in ids])}
                  for label, rows in components.items() if label != "00.playfield_frame_total"]
        ranked.sort(key=lambda row: row["p95_usec"] or 0, reverse=True)
        shell = {key: stats([int(frame[key]) for frame in sample_frames])
                 for key in ("delta_usec", "process_usec", "draw_usec", "phys_usec", "wall_usec")
                 if key in frames[0]}
        doubled = [frame for frame in sample_frames if int(frame["delta_usec"]) >= 27776]
        return {"frames": len(ids), "shell": shell, "components_ranked_by_frame_total_p95": ranked,
                "doubling_frames": len(doubled),
                "doubling_with_multiple_physics_ticks": sum(int(f["phys_ticks"]) >= 2 for f in doubled)}

    return {"definition": "frame ring; nearest-rank p95 of per-frame component total; zero-call frames included",
            "all_frames": population(set(by_id)), "playfield_active_frames": population(observed),
            "caution": "Not canonical 2-second window gate. Nested labels overlap. Mixed physics ticks do not by themselves prove a spiral or external CPU cause."}


def self_test():
    lines = [
        f"[BattlePerf-Samples] stage=1 | 00.playfield_frame_total avg=1us max=1us n={n}; process.shell.delta avg=1us max={d}us n=101; physics.items.active_runtime avg=1us max=9000us n=1"
        for n, d in ((99, 90000), (100, 27775), (100, 27776))
    ]
    result = analyze(parse_windows(lines))
    assert result["valid_windows"] == 2 and result["doubling_windows"] == 1
    assert result["doubling_pct"] == 50.0
    component = result["components"][COMPONENTS[0]]
    assert component["all_window_hits_ge_8ms"] == 3
    assert component["canonical_doubling_window_hits_ge_8ms"] == 1
    intro = analyze(parse_windows([
        "[BattlePerf-Samples] stage=2 | process.frame.intro avg=1us max=983362us n=1",
        "[BattlePerf-Samples] stage=2 | 00.playfield_frame_total avg=1us max=1us n=100; process.shell.delta avg=1us max=13000us n=100; process.frame.intro avg=1us max=1234us n=100",
    ]))
    assert intro["components"]["process.frame.intro"]["observed_max_us"] == 983362
    assert intro["freeze_metrics"]["component_ge_250ms_unique_windows"] == 1
    assert intro["stages"][0]["gate"] == "BELOW_15_SINGLE_LEG"
    freeze_lines = [
        "[BattlePerf-Boundary] stage=1 monitor=fps=1 proc=6000ms phys=1ms | shell=proc=7ms",
        "[BattlePerf-Samples] stage=1 | 00.playfield_frame_total avg=1us max=1us n=64; physics.items.active_runtime avg=1us max=6833231us n=1",
        "[BattlePerf-Samples] stage=1 | draw.frame.intro avg=1us max=250000us n=1",
        "[BattlePerf-Samples] stage=1 | 00.playfield_frame_total avg=1us max=1us n=99; process.shell.delta avg=1us max=900000us n=1",
    ]
    freeze = analyze(parse_windows(freeze_lines))["freeze_metrics"]
    assert freeze["playfield_present_n_lt_100_windows"] == 2
    assert freeze["playfield_missing_windows"] == 1
    assert freeze["partial_window_boundary_proc_max_ms"] == 6000
    assert freeze["partial_windows_missing_boundary"] == 1  # Never reuse stale Boundary.
    assert freeze["component_ge_250ms_label_window_hits"] == 2  # delta is not a component.
    ring = "[frames]\nframe_id\tmono_usec\tdelta_usec\tdraw_usec\tphys_ticks\n0\t10\t27776\t42\t2\n1\t20\t13000\t7\t1\n[components]\nframe_id\tmono_usec\tlabel\tcalls\ttotal_usec\tmax_usec\n0\t10\t00.playfield_frame_total\t1\t42\t42\n1\t20\t00.playfield_frame_total\t0\t0\t0\n0\t10\t01.actors.total\t1\t12\t12\n1\t20\t01.actors.total\t0\t0\t0\n"
    result_ring = analyze_ring(ring)
    assert result_ring["all_frames"]["frames"] == 2
    assert result_ring["playfield_active_frames"]["frames"] == 1
    assert result_ring["all_frames"]["doubling_with_multiple_physics_ticks"] == 1
    for broken in (ring.replace("1\t20\t01.actors.total\t0\t0\t0\n", ""),
                   ring.replace("0\t10\t01.actors.total", "0\t11\t01.actors.total")):
        try:
            analyze_ring(broken)
        except ValueError:
            pass
        else:
            raise AssertionError("missing/misaligned component must fail")
    print("analyze_stutter_f_samples: self-test ok")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("log", type=Path, nargs="?")
    parser.add_argument("--self-test", action="store_true")
    parser.add_argument("--ring", type=Path, help="analyze a v3 frame-ring TSV separately from canonical windows")
    args = parser.parse_args()
    if args.self_test:
        self_test()
    if args.log:
        raw = args.log.read_bytes()
        result = analyze(parse_windows(raw.decode("utf-8-sig", errors="replace").splitlines()))
        result["source_sha256"] = hashlib.sha256(raw).hexdigest()
        print(json.dumps(result, ensure_ascii=False, indent=2))
    if args.ring:
        raw = args.ring.read_bytes()
        result = analyze_ring(raw.decode("utf-8-sig"))
        result["source_sha256"] = hashlib.sha256(raw).hexdigest()
        print(json.dumps(result, ensure_ascii=False, indent=2))
    elif not args.self_test and not args.log:
        parser.error("log or --self-test is required")


if __name__ == "__main__":
    main()
