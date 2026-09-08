"""S5-S7 numeric comparison from F matrix manifests and original run artifacts.

Only ring-OFF canonical manifests belong here. Frame attribution and measured
causality remain separate gates. No missing leg, missing sample, failed wrapper,
or rounded percentage can become a passing numeric condition.
"""
import argparse
import hashlib
import json
import re
from pathlib import Path

from analyze_stutter_f_samples import freeze_metrics, parse_windows


def read_text(path):
    raw = Path(path).read_bytes()
    return raw.decode("utf-16" if raw.startswith((b"\xff\xfe", b"\xfe\xff")) else "utf-8-sig")


def read_json(path):
    return json.loads(read_text(path))


def compare(rows):
    stages = []
    for stage in (5, 6, 7):
        legs = [r for r in rows if r["stage"] == stage]
        complete = (len(legs) == 3 and len({r["leg"] for r in legs}) == 3
                    and all(r["performance_eligible"] and r["valid_windows"] > 0 for r in legs))
        windows = sum(r.get("valid_windows", 0) for r in legs)
        doubled = sum(r.get("doubling_windows", 0) for r in legs)
        # Compare integers, not the displayed rounded percentages. Exactly
        # 15% fails; exactly 25% is permitted only by method (b).
        a = complete and all(r["doubling_windows"] * 100 < r["valid_windows"] * 15 for r in legs)
        b = (complete and doubled * 100 < windows * 15
             and all(r["doubling_windows"] * 4 <= r["valid_windows"] for r in legs))
        f8 = complete and all(r["combat_ge250ms_windows"] == 0 for r in legs)
        stages.append({"stage": stage, "legs": legs, "complete_three_legs": complete,
                       "recorded_windows": windows, "doubling_windows": doubled,
                       "doubling_pct": 100 * doubled / windows if windows else None,
                       "method_a_numeric_condition": a, "method_b_numeric_condition": b,
                       "f8_observed_component_window_numeric_condition": f8,
                       "recorded_windows_equal_177": windows == 177,
                       "decision": "numeric_conditions_only_control_tower_decides"})
    return stages


def inspect_leg(leg):
    row = {"stage": int(leg["stage"]), "leg": str(leg["leg"]), "performance_eligible": False,
           "valid_windows": 0, "doubling_windows": 0, "combat_ge250ms_windows": None,
           "invalid_reasons": []}
    problems = row["invalid_reasons"]
    try:
        text = read_text(leg["log"])
        starts = re.findall(r"^STUTTER_F_PROBE_START[^\n]* output=([^\r\n]+)", text, re.M)
        if len(starts) != 1:
            raise ValueError("Expected one launch receipt; a missing launch is an invalid leg")
        case = Path(starts[0])
        row["case"] = str(case)
        run, battle = read_json(case / "run.json"), read_json(case / "battle.json")
        lines = read_text(case / "godot.log").splitlines()
        for okay, reason in (
            (leg.get("wrapper_exit") == 0, "wrapper exit missing or nonzero"),
            (re.search(r"^STUTTER_F_PROBE_OK exit=0 companion_processes=0 .*output=" + re.escape(str(case)) + r"\s*$", text, re.M), "wrapper terminal line missing"),
            (run.get("engine_exit") == 0 and run.get("serious_errors") == 0, "engine/serious error receipt"),
            ("stutter_f_battle_perf_probe: ok" in lines, "engine terminal line missing"),
            (run.get("require_exclusive") is True, "exclusive mode not enabled"),
            (run.get("companion_before") == [] and run.get("companion_during") == [], "companion data missing or contaminated"),
            (leg.get("ring") is False and battle.get("canonical_ring") is False and run.get("canonical_ring") is False, "ring ON or flag missing"),
            (battle.get("canonical_windows") is True and run.get("canonical_windows") is True, "canonical profile missing"),
            (battle.get("collected") is True and battle.get("mode") == "steady", "wrong or incomplete probe"),
            (battle.get("stage") == row["stage"] and battle.get("duration_sec") == 120, "stage/duration mismatch"),
            (battle.get("measurement_window") == [760, 750], "wrong measurement resolution"),
            (set(battle.get("measurement_flags", [])) == {"battle_perf_log", "battle_perf_samples"}, "canonical flags mismatch"),
            (battle.get("editor_observer_only") is False, "editor observer is not canonical"),
            (battle.get("repair_reverse_flags", {}).get("callback_query", "0") == "0", "callback query reverse is not canonical"),
            (len(battle.get("input_modules_cached_before_measurement", {})) == 4
             and all(battle.get("input_modules_cached_before_measurement", {}).values()), "input caches unprepared"),
        ):
            if not okay:
                problems.append(reason)
        priority = run.get("priority_gate") or {}
        if priority.get("priority") != "BelowNormal" or not priority.get("utc"):
            problems.append("priority admission missing")
        elif any(p.get("utc", "z") >= priority["utc"] for p in run.get("priority_drift", [])):
            problems.append("post-admission priority drift")
        for name in ("display_metadata_at_playable", "display_metadata_at_finish"):
            display = battle.get(name, {})
            if not (display.get("ready") is True and display.get("boot_queries") == 1
                    and display.get("periodic_queries") == 0):
                problems.append("display boot cache contract: " + name)
        reverse = battle.get("repair_reverse_flags")
        if not reverse or any(value != "0" for value in reverse.values()):
            problems.append("reverse fixture flags missing or enabled")
        disk = run.get("disk_samples", [])
        values = [s["free_bytes"] for s in disk if isinstance(s.get("free_bytes"), int)]
        phases = {s.get("phase") for s in disk}
        if (not {"before_launch", "running", "after_exit"} <= phases or not values
                or min(values) < 5_000_000_000 or run.get("disk_environment_contaminated") is not False):
            problems.append("disk record missing or below 5GB")
        begins = [i for i, line in enumerate(lines) if "[StutterF-CanonicalBegin]" in line]
        ends = [i for i, line in enumerate(lines) if "[StutterF-CanonicalEnd]" in line]
        if len(begins) != 1 or len(ends) != 1 or begins[0] >= ends[0]:
            raise ValueError("Canonical boundaries missing or ambiguous")
        all_windows = list(parse_windows(lines))
        combat = [w for w in all_windows if begins[0] + 1 < w["line"] <= ends[0]]
        if any(w["stage"] != row["stage"] for w in combat):
            problems.append("stage changed inside canonical interval")
        valid = [w for w in combat if w["valid"]]
        freezes = freeze_metrics(combat)
        row.update(valid_windows=len(valid), doubling_windows=sum(w["double"] for w in valid),
                   combat_ge250ms_windows=freezes["component_ge_250ms_unique_windows"],
                   whole_log_ge250ms_windows=freeze_metrics(all_windows)["component_ge_250ms_unique_windows"],
                   excluded_windows=sum(not w["valid"] for w in combat),
                   combat_freeze_details=freezes, disk_sample_count=len(values),
                   disk_before_launch_bytes=next((s.get("free_bytes") for s in disk if s.get("phase") == "before_launch"), None),
                   disk_after_exit_bytes=next((s.get("free_bytes") for s in reversed(disk) if s.get("phase") == "after_exit"), None),
                   disk_min_observed_bytes=min(values) if values else None,
                   companion_before=run.get("companion_before"), companion_during=run.get("companion_during"),
                   serve_pulses=battle.get("serve_pulses"),
                   memory_telemetry=run.get("memory_telemetry"),
                   raw_sha256={name: hashlib.sha256((case / name).read_bytes()).hexdigest()
                               for name in ("run.json", "battle.json", "godot.log")})
        row["doubling_pct"] = 100 * row["doubling_windows"] / len(valid) if valid else None
        row["performance_eligible"] = not problems and bool(valid)
    except (OSError, ValueError, KeyError, TypeError) as error:
        problems.append(str(error))
    return row


def inspect_set(manifest):
    """A successful child cannot override a failed post-leg source/lane check."""
    rows = [inspect_leg(leg) for leg in manifest["runs"]]
    if manifest.get("exit_code") != 0 or manifest.get("error"):
        reason = "set incomplete or failed: " + str(manifest.get("error") or manifest.get("exit_code"))
        for row in rows:
            row["invalid_reasons"].append(reason)
            row["performance_eligible"] = False
    return rows


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("manifests", nargs="+", type=Path)
    parser.add_argument("--phase", choices=("BEFORE", "AFTER"), required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    if args.output.exists():
        parser.error("Refusing to overwrite an earlier comparison")
    rows, sources = [], []
    for path in args.manifests:
        manifest = read_json(path)
        if manifest["kind"] != "canonical":
            parser.error("Only canonical ring-OFF manifests may enter this comparison")
        if manifest["candidate_head"] != manifest["gate_head"] or not manifest.get("source"):
            parser.error("Source identity missing or candidate/gate mismatch")
        sources.append({"head": manifest["candidate_head"], "source": manifest["source"],
                        "memory_telemetry": manifest.get("memory_telemetry")})
        for leg in manifest["runs"]:
            if int(leg["stage"]) not in (5, 6, 7):
                parser.error("S1-S4 observations cannot fill S5-S7 legs")
        rows.extend(inspect_set(manifest))
    if any(source != sources[0] for source in sources):
        parser.error("A phase requires identical committed sources, file hashes and telemetry profile")
    if any(row.get("memory_telemetry") != sources[0]["memory_telemetry"] for row in rows if row["performance_eligible"]):
        parser.error("Actual memory telemetry differs from manifest")
    result = {"schema": 1, "phase": args.phase, "source": sources[0], "stages": compare(rows),
              "analysis_tool_sha256": hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
              "input_manifests": [{"path": str(p), "sha256": hashlib.sha256(p.read_bytes()).hexdigest()} for p in args.manifests],
              "limitations": ["Numeric comparison, not final acceptance or proof of an active rally.",
                               "Rally validity, lane/nightly receipts and source audits require separate review.",
                               "Ring OFF does not establish absence of every stalled frame.",
                               "Whole-log counts include boot, intro and shutdown; nested labels are deduplicated by window.",
                               "Method (b) uses the actual sum per S57 handoff; 177 is reported, never fabricated."]}
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2), encoding="utf-8")
    print(json.dumps({"phase": args.phase, "stages": [
        {k: v for k, v in stage.items() if k != "legs"} for stage in result["stages"]]}, indent=2))
    print("S57_COMPARISON_END decision=numeric_conditions_only")
    return 0 if all(s["complete_three_legs"] for s in result["stages"]) else 3


if __name__ == "__main__":
    raise SystemExit(main())
