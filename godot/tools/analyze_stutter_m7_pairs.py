"""Retain every M7 live leg and apply the predeclared paired policy."""
import argparse
import csv
import datetime as dt
import json
from pathlib import Path


def read_json(path):
    return json.loads(path.read_text(encoding="utf-8-sig"))


def epoch(text):
    return dt.datetime.fromisoformat(text.replace("Z", "+00:00")).timestamp()


def analyze_leg(path, policy):
    result = read_json(path / "result.json")
    receipt = read_json(path / "receipt.json")
    with (path / "frames.tsv").open() as stream:
        rows = [{key: int(value) for key, value in row.items()}
                for row in csv.DictReader(stream, delimiter="\t")]
    valid = [row for row in rows if row["valid"]]
    count = len(valid)
    total = lambda key: sum(row[key] for row in valid)
    mean = lambda key: total(key) / count if count else None
    errors = []
    if receipt["engine_exit"] != 0 or result["reason"] != "complete":
        errors.append("collection_failed")
    if receipt.get("error_lines"):
        errors.append("engine_errors")
    if result["loadout_start"] != result["loadout_end"]:
        errors.append("loadout_changed")
    loadout = result["loadout_start"]
    if (loadout["stage"] != 1 or loadout["character"] != "viper"
            or not loadout["complete"] or loadout["inventory"]
            or loadout["active_slots"]
            or loadout["equipped_player_skills"] != ["shadow_step", "marshal_kick", "blade_rush", "nerve_strike"]
            or loadout["perks"]["runtime_skill_levels"] != {"unlock_nerve_strike": 1}
            or loadout["guardian"]["state"] != "none"):
        errors.append("loadout_not_canonical")
    if result.get("stage1_boss_variant") != "podo":
        errors.append("boss_identity")
    display = result["display"]
    if display != {"size": "(3840, 2160)", "mode": 3, "vsync": 0,
                   "max_fps": 72, "physics_hz": 72,
                   "renderer": "forward_plus", "driver": "vulkan"}:
        errors.append("display_mismatch")
    if receipt.get("instrument") or result.get("profile") != "0":
        errors.append("diagnostic_instrumentation_enabled")
    if receipt.get("child_priority") != "BelowNormal":
        errors.append("priority")
    if count < policy["minimum_valid_frames"]:
        errors.append("insufficient_valid_frames")
    if result.get("checkpoint_end", {}).get("wait_state") == "failed":
        errors.append("checkpoint_failure")
    begin = result.get("measurement_begin_unix", 0)
    end = result.get("measurement_end_unix", 0)
    if begin <= 0 or end <= begin:
        errors.append("measurement_clock_missing")
    observed = [s for s in receipt["samples"]
                if s["phase"] == "during" and begin - 6 <= epoch(s["utc"]) <= end + 6]
    if not observed:
        errors.append("contention_observation_missing")
    editors = {}
    for sample in observed:
        io = sample["io"]
        if io["error"] or io["processes"]:
            errors.append("external_io_not_clear")
        for proc in sample.get("godot", []):
            if proc["pid"] == receipt["child_pid"]:
                if proc["priority"] != "BelowNormal": errors.append("priority_drift")
                continue
            if "--editor" not in proc["command"]:
                errors.append("non_editor_companion")
            else:
                editors.setdefault(str(proc["pid"]), []).append((epoch(sample["utc"]), proc["cpu_sec"]))
    editor_rates = {}
    for pid, points in editors.items():
        if len(points) < 2 or points[-1][0] <= points[0][0]:
            errors.append("editor_cpu_observation_missing")
            continue
        rate = (points[-1][1] - points[0][1]) / (points[-1][0] - points[0][0])
        editor_rates[pid] = rate
        if rate > 0.20: errors.append("editor_cpu_high")
    doubling = sum(row["shell_us"] >= policy["doubling_threshold_us"] for row in valid)
    combined = mean("player_us") + mean("ball_us") if count else None
    return {"tag": path.name, "valid_frames": count, "all_frames": len(rows),
            "doubling_frames": doubling, "doubling_pct": 100 * doubling / count if count else None,
            "controller_us_per_valid_frame": combined,
            "player_us_per_call": total("player_us") / total("player_n") if total("player_n") else None,
            "ball_us_per_call": total("ball_us") / total("ball_n") if total("ball_n") else None,
            "player_calls_per_frame": mean("player_n"), "ball_calls_per_frame": mean("ball_n"),
            "draw_us_per_valid_frame": mean("draw_us"), "shell_us_per_valid_frame": mean("shell_us"),
            "editor_cpu_cores": editor_rates, "admission_errors": sorted(set(errors)),
            "source_hashes": receipt["source_hashes"], "loadout": loadout,
            "display_config_sha256": receipt["display_config_sha256"],
            "thresholds_pass": bool(count and 100 * doubling / count <= policy["candidate_max_doubling_pct"]
                                    and combined <= policy["candidate_max_controller_us_per_valid_frame"])}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("root", type=Path)
    args = parser.parse_args()
    policy = read_json(args.root / "live_pair_policy.json")
    legs = {}
    missing = []
    for tag in policy["order"]:
        path = args.root / tag
        if not all((path / name).exists() for name in ["result.json", "receipt.json", "frames.tsv"]):
            missing.append(tag)
            continue
        legs[tag] = analyze_leg(path, policy)
    pairs = []
    for number in range(1, 4):
        a, b = legs.get(f"P{number}_A"), legs.get(f"P{number}_B")
        if a is None or b is None: continue
        errors = a["admission_errors"] + b["admission_errors"]
        for key in ["source_hashes", "loadout", "display_config_sha256"]:
            if a[key] != b[key]: errors.append("pair_" + key + "_mismatch")
        if not (a["valid_frames"] and 0.75 <= b["valid_frames"] / a["valid_frames"] <= 1.3334):
            errors.append("pair_population_imbalance")
        if set(a["editor_cpu_cores"]) != set(b["editor_cpu_cores"]):
            errors.append("pair_editor_identity_mismatch")
        for pid in set(a["editor_cpu_cores"]) & set(b["editor_cpu_cores"]):
            if abs(a["editor_cpu_cores"][pid] - b["editor_cpu_cores"][pid]) > 0.10:
                errors.append("pair_editor_cpu_imbalance")
        delta = None if not a["valid_frames"] or not b["valid_frames"] else a["controller_us_per_valid_frame"] - b["controller_us_per_valid_frame"]
        pairs.append({"pair": number, "admission_errors": sorted(set(errors)),
                      "controller_improvement_us": delta, "candidate_thresholds_pass": b["thresholds_pass"]})
    all_sources = [leg["source_hashes"] for leg in legs.values()]
    source_equal = not all_sources or all(item == all_sources[0] for item in all_sources)
    passed = len(pairs) == 3 and not missing and source_equal and all(
        not p["admission_errors"] and p["candidate_thresholds_pass"] for p in pairs)
    status = "GREEN" if passed else ("UNRUN" if missing else "RED")
    report = {"status": status, "exit_code": 0 if passed else (2 if missing else 1),
              "missing": missing, "all_source_hashes_equal": source_equal, "pairs": pairs, "legs": legs}
    (args.root / "live_pair_aggregate.json").write_text(json.dumps(report, indent=2), encoding="utf-8")
    print(f"M7_LIVE_AGGREGATE={status} pairs={len(pairs)}/3 exit={report['exit_code']}")
    for pair in pairs: print(json.dumps(pair))
    return report["exit_code"]


if __name__ == "__main__":
    raise SystemExit(main())
