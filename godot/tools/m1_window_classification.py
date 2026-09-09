"""Cost-label reconstruction of the supplied 2026-09-09 live window CSV.

All 841 reference rows match. The original generator was not supplied, so the
1ms strict boundary is explicit rather than claimed as an exact UI-state test.
The unaccounted-maxima residual is a CSV proxy, not external-load attribution.
"""
import collections
import csv
import hashlib
import pathlib

from analyze_stutter_f_samples import parse_windows

META_LABELS = (
    ("tower_reward_pick", "draw.scene.tower_reward_pick"),
    ("tower_fullscreen_map", "draw.scene.tower_fullscreen_map"),
    ("scoreboard_result", "physics.update_driver.scoreboard_result"),
    ("victory_highlight", "physics.frame_flow.victory_highlight"),
    ("reward_external_modal", "draw.scene.reward_external_modal"),
    ("stage_transition_loading", "process.frame.stage_transition_loading"),
    ("intro", "process.frame.intro"),
)


def classify_window(window):
    samples = window["samples"]
    def peak(key):
        return samples.get(key, {}).get("max_us", 0)
    n = samples.get("00.playfield_frame_total", {}).get("n", 0)
    unaccounted_ms = (peak("process.shell.delta") - peak("draw.shell.total") - peak("physics.shell.total")) / 1000
    tags = [name for name, key in META_LABELS if peak(key) > 1000]
    if n < 100:
        category, reason = "EXCLUDED", f"playfield_n<100 ({n})"
    elif tags:
        category, reason = "EXCLUDED", "meta:" + ",".join(tags)
    elif unaccounted_ms > 20:
        category, reason = "INCLUDED_CONTAMINATED", f"unaccounted={unaccounted_ms:.1f}ms"
    else:
        category, reason = "INCLUDED", ""
    return {"line": window["line"], "stage": window["stage"], "playfield_n": n,
            "delta_max_ms": peak("process.shell.delta") / 1000,
            "draw_total_ms": peak("draw.shell.total") / 1000,
            "physics_total_ms": peak("physics.shell.total") / 1000,
            "doubling": int(peak("process.shell.delta") >= 27776),
            "class": category, "reason": reason,
            "flow_update_avg_ms": round(samples.get("physics.update_driver.flow_update", {}).get("avg_us", 0) / 1000, 3),
            "playfield_draw_avg_ms": round(samples.get("draw.scene.playfield", {}).get("avg_us", 0) / 1000, 3),
            "unaccounted_ms": unaccounted_ms, "meta_tags": tags,
            "scoreboard_transition_calls": samples.get("physics.scoreboard_result.total", {}).get("n", 0),
            "combat": category != "EXCLUDED", "clean_proxy": category == "INCLUDED"}


def validate_reference(log_path, csv_path):
    log_path, csv_path = pathlib.Path(log_path), pathlib.Path(csv_path)
    rows = list(csv.DictReader(csv_path.read_text(encoding="utf-8-sig").splitlines()))
    windows = list(parse_windows(log_path.read_text(encoding="utf-8-sig").splitlines()))
    if len(rows) != len(windows) or not rows:
        raise ValueError("live CSV/log window count mismatch or empty reference")
    mismatches = []
    for index, (row, window) in enumerate(zip(rows, windows), 1):
        actual = classify_window(window)
        for key, value in row.items():
            if key == "window_index":
                observed, expected = index, int(value)
            elif key in ("class", "reason"):
                observed, expected = actual[key], value
            elif key in ("stage", "playfield_n", "doubling"):
                observed, expected = actual[key], int(value)
            else:
                observed, expected = actual[key], float(value)
            if observed != expected:
                mismatches.append({"window": index, "key": key, "expected": expected, "actual": observed})
    result = {"windows": len(rows), "matched_rows": len(rows) - len({r["window"] for r in mismatches}),
              "mismatches": mismatches,
              "class_counts": dict(collections.Counter(classify_window(w)["class"] for w in windows)),
              "log_path": str(log_path), "log_sha256": hashlib.sha256(log_path.read_bytes()).hexdigest(),
              "csv_path": str(csv_path), "csv_sha256": hashlib.sha256(csv_path.read_bytes()).hexdigest(),
              "rule_provenance": "reconstructed predicates, exact agreement with supplied CSV; original generator unavailable",
              "meta_max_us_exclusive": 1000, "unaccounted_ms_exclusive": 20,
              "meta_labels": list(META_LABELS)}
    if mismatches:
        raise ValueError(f"live classification does not match reference: {mismatches[:5]}")
    return result
