"""M1R-1 factorial comparison; window rates are not per-frame rates or FPS.

Main means are arithmetic means of present window averages, matching the
revised control-tower CSV. Also retain call-weighted means and missing counts.
"""
import argparse
import csv
import hashlib
import json
import pathlib
import statistics

from analyze_stutter_f_samples import parse_windows
from m1_window_classification import classify_window, validate_reference

LABELS = ("physics.update_driver.flow_update", "draw.scene.playfield")


def read_text(path):
    data = pathlib.Path(path).read_bytes()
    # Windows PowerShell 5 Tee-Object writes UTF-16; engine logs and the
    # structured receipts use UTF-8. Preserve both native wrapper formats.
    return data.decode("utf-16") if data.startswith((b"\xff\xfe", b"\xfe\xff")) else data.decode("utf-8-sig")


def read_json(path):
    return json.loads(read_text(path))


def runtime_identity(manifest):
    path = pathlib.Path(manifest["source_receipt"])
    if hashlib.sha256(path.read_bytes()).hexdigest() != manifest["source_receipt_sha256"].lower():
        raise ValueError("source receipt hash changed")
    source = read_json(path)
    if (not source.get("gate_head_stable") or source.get("expected_head") != manifest["candidate_head"]
            or not (source.get("source_exact") or source.get("source_admitted_with_pinned_metadata"))):
        raise ValueError("source receipt was not admitted at this candidate")
    # Operational runner/analyzer/docs can change between resumed windows.
    # Every Godot runtime file, resource and pinned metadata hash must match.
    files = sorted((f["path"], f["sha256"].lower()) for f in source["files"]
                   if pathlib.Path(f["path"]).suffix.lower() not in {".ps1", ".py", ".md"})
    if not files or len({p for p, _ in files}) != len(files):
        raise ValueError("empty or duplicate runtime identity")
    return hashlib.sha256(json.dumps(files, separators=(",", ":")).encode("utf-8")).hexdigest()


def means(windows, label):
    values = [w["samples"][label] for w in windows if w["samples"].get(label, {}).get("n", 0) > 0]
    return {"window_n": len(values), "missing_windows": len(windows) - len(values),
            "window_mean_ms": statistics.mean(v["avg_us"] for v in values) / 1000 if values else None,
            "call_weighted_mean_ms": sum(v["avg_us"] * v["n"] for v in values) / sum(v["n"] for v in values) / 1000 if values else None}


def population_metrics(windows):
    doubles = sum(w["double"] for w in windows)
    return {"valid_windows": len(windows), "doubling_windows": doubles,
            "doubling_pct": 100 * doubles / len(windows) if windows else None,
            "means": {label: means(windows, label) for label in LABELS}}


def inspect_run(run, manifest):
    row = {"stage": run["stage"], "condition": run["condition"], "leg": run["leg"],
           "eligible": False, "invalid_reasons": [], "case": run.get("case"),
           "wrapper_log": run.get("log"), "wrapper_exit": run.get("wrapper_exit"),
           "source_before": run.get("source_before"), "source_after": run.get("source_after"),
           "recorded_run_error": run.get("error")}
    problems = row["invalid_reasons"]
    try:
        row["runtime_source_sha256"] = runtime_identity(manifest)
        row["candidate_head"] = manifest["candidate_head"]
        row["manifest_tag"] = manifest["tag"]
        release_root = pathlib.Path(manifest.get("_manifest_path", manifest["source_receipt"])).parent
        release = read_json(release_root / (manifest["window_tag"] + "_window_end.json"))
        case = pathlib.Path(run["case"])
        receipt = read_json(case / "run.json")
        io_samples = [s["sample"] for s in receipt.get("external_io_samples", []) if "sample" in s]
        row["external_io"] = {"contaminated": receipt.get("external_io_contaminated"), "samples": len(io_samples),
                              "query_max_msec": max((s.get("query_msec", 0) for s in io_samples), default=None),
                              "failed_observations": [s for s in io_samples if s.get("error") or s.get("processes")],
                              "guard_sha256": receipt.get("external_io_guard_sha256")}
        battle = read_json(case / "battle.json")
        wrapper = read_text(run["log"])
        lines = read_text(case / "godot.log").splitlines()
        checks = {
            "owned measurement window did not release cleanly": release.get("flag_deleted") is True and release.get("tag") == manifest["window_tag"] and release.get("godot_count") == 0,
            "wrapper failed": run.get("wrapper_exit") == 0 and "STUTTER_F_PROBE_OK exit=0 companion_processes=0" in wrapper,
            "source identity changed": run.get("source_before") is True and run.get("source_after") is True,
            "engine failed": receipt.get("engine_exit") == 0 and receipt.get("serious_errors") == 0 and "stutter_f_battle_perf_probe: ok" in lines,
            "not exclusive": receipt.get("require_exclusive") is True and receipt.get("companion_before") == [] and receipt.get("companion_during") == [],
            "external IO contaminated/unobserved": receipt.get("require_quiescent_io") is True and receipt.get("external_io_contaminated") is False and len(receipt.get("external_io_samples", [])) >= 3,
            "canonical ring-off profile missing": receipt.get("canonical_windows") is True and receipt.get("canonical_ring") is False and battle.get("canonical_windows") is True and battle.get("canonical_ring") is False,
            "not a complete 120-second steady leg": battle.get("collected") is True and battle.get("mode") == "steady" and battle.get("duration_sec") == 120 and battle.get("stage") == row["stage"],
            "priority gate missing": receipt.get("priority_gate", {}).get("priority") == "BelowNormal",
            "display contract failed": battle.get("m1_display", {}).get("ok") is True,
            "loadout snapshot entered steady frames": battle.get("m1_loadout_before", {}).get("entries") == 1 and battle.get("m1_loadout_after_entries") == 1,
            "incomplete loadout snapshot": battle.get("m1_loadout_before", {}).get("snapshot", {}).get("complete") is True,
            "reverse fixture not pinned off": bool(manifest.get("fixture_environment")) and all(v == "0" for v in manifest.get("fixture_environment", {}).values()),
        }
        for reason, okay in checks.items():
            if not okay:
                problems.append(reason)
        display = battle.get("m1_display", {})
        expected = manifest["profiles"][row["condition"]]
        if (display.get("renderer") != expected["renderer"] or display.get("window_size") != [expected["width"], expected["height"]]
                or display.get("framebuffer_size") != [expected["width"], expected["height"]]
                or display.get("requested", {}).get("fullscreen") != expected["fullscreen"]):
            problems.append("actual renderer/framebuffer differs from assigned condition")
        admitted = receipt.get("priority_gate", {}).get("utc", "")
        if any(p.get("utc", "z") >= admitted for p in receipt.get("priority_drift", [])):
            problems.append("post-admission priority drift")
        if receipt.get("disk_environment_contaminated") is not False:
            problems.append("disk contaminated/unobserved")
        starts = [i + 1 for i, line in enumerate(lines) if line.startswith("[StutterF-CanonicalBegin]")]
        ends = [i + 1 for i, line in enumerate(lines) if line.startswith("[StutterF-CanonicalEnd]")]
        if len(starts) != 1 or len(ends) != 1 or starts[0] >= ends[0]:
            raise ValueError("ambiguous canonical interval")
        snapshots = [i + 1 for i, line in enumerate(lines) if line.startswith("[BattlePerf-Loadout] ")]
        if len(snapshots) != 1 or snapshots[0] >= starts[0]:
            problems.append("loadout output was not exactly once before CanonicalBegin")
        windows = [w for w in parse_windows(lines) if starts[0] < w["line"] < ends[0]]
        if any(w["stage"] != row["stage"] for w in windows):
            problems.append("stage changed during the interval")
        classified = [dict(window_index=i, **classify_window(w)) for i, w in enumerate(windows, 1)]
        valid = [w for w, c in zip(windows, classified) if c["combat"]]
        clean = [w for w, c in zip(windows, classified) if c["clean_proxy"]]
        n_only = [w for w in windows if w["valid"]]
        row.update({"logged_windows": len(windows), **population_metrics(valid),
                    "excluded_low_n_windows": len(windows) - len(n_only),
                    "excluded_meta_windows": sum(c["playfield_n"] >= 100 and not c["combat"] for c in classified),
                    "scoreboard_proxy_mismatch_windows": sum(("scoreboard_result" in c["meta_tags"]) != (c["scoreboard_transition_calls"] > 0) for c in classified if c["playfield_n"] >= 100),
                    "excluded_windows": [c for c in classified if not c["combat"]],
                    "window_classification": classified,
                    "legacy_n_only": population_metrics(n_only),
                    "csv_clean_proxy": population_metrics(clean),
                    "loadout_entry_capture_usec": battle.get("m1_loadout_before", {}).get("capture_usec"),
                    "loadout_entry_print_usec": battle.get("m1_loadout_before", {}).get("print_usec"),
                    "loadout_snapshot": battle.get("m1_loadout_before", {}).get("snapshot"),
                    "display": display})
        if not valid or any(row["means"][label]["window_mean_ms"] is None for label in LABELS):
            problems.append("missing eligible windows or owner samples; not a zero cost")
        row["eligible"] = not problems
    except (OSError, ValueError, KeyError, TypeError) as error:
        problems.append(str(error))
    return row


def factorial(rows):
    output = []
    for stage in (1, 5, 7):
        groups = {key: [r for r in rows if r["stage"] == stage and r["condition"] == key and r["eligible"]] for key in "ABCD"}
        complete = all(len(g) == 2 and {r["leg"] for r in g} == {1, 2} and all(r["eligible"] for r in g) for g in groups.values())
        selected = [r for group in groups.values() for r in group]
        identities = {r.get("runtime_source_sha256") for r in selected}
        loadouts = {json.dumps(r.get("loadout_snapshot"), sort_keys=True) for r in selected}
        distinct_cases = {str(pathlib.Path(r["case"]).resolve()).casefold() for r in selected if r.get("case")}
        complete = complete and len(identities) == 1 and None not in identities and len(distinct_cases) == 8 and len(loadouts) == 1
        row = {"stage": stage, "complete_factorial": complete, "rates": {}, "effects_pp": None}
        if complete:
            rates = {key: 100 * sum(r["doubling_windows"] for r in group) / sum(r["valid_windows"] for r in group) for key, group in groups.items()}
            a, b, c, d = (rates[key] for key in "ABCD")
            row["rates"] = rates
            row["effects_pp"] = {"renderer_at_small_B_minus_A": b - a, "renderer_at_4k_D_minus_C": d - c,
                                 "resolution_mobile_C_minus_A": c - a, "resolution_forward_D_minus_B": d - b,
                                 "interaction_D_minus_B_minus_C_plus_A": d - b - c + a, "combined_D_minus_A": d - a}
        output.append(row)
    return output


def live_baseline(path):
    rows = list(csv.DictReader(path.read_text(encoding="utf-8-sig").splitlines()))
    output = {"path": str(path), "sha256": hashlib.sha256(path.read_bytes()).hexdigest(), "populations": {}}
    def owner_means(group):
        output = {}
        for label, field in zip(LABELS, ("flow_update_avg_ms", "playfield_draw_avg_ms")):
            values = [float(r[field]) for r in group if float(r[field]) > 0]
            output[label] = {"window_n": len(values), "missing_windows": len(group) - len(values),
                             "mean_ms": statistics.mean(values) if values else None}
        return output
    for name, classes in (("reported_379", {"INCLUDED", "INCLUDED_CONTAMINATED"}), ("uncontaminated", {"INCLUDED"})):
        selected = [r for r in rows if r["class"] in classes]
        stages = []
        for stage in range(1, 8):
            group = [r for r in selected if int(r["stage"]) == stage]
            stages.append({"stage": stage, "windows": len(group), "doubling_windows": sum(int(r["doubling"]) for r in group),
                           "doubling_pct": 100 * sum(int(r["doubling"]) for r in group) / len(group) if group else None,
                           "means": owner_means(group)})
        output["populations"][name] = {"windows": len(selected), "means": owner_means(selected), "stages": stages}
    return output


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("manifests", type=pathlib.Path, nargs="*")
    parser.add_argument("--classification", type=pathlib.Path, required=True)
    parser.add_argument("--live-log", type=pathlib.Path, required=True)
    parser.add_argument("--output", type=pathlib.Path, required=True)
    args = parser.parse_args()
    reference = validate_reference(args.live_log, args.classification)
    rows = []
    for path in args.manifests:
        manifest = read_json(path)
        manifest["_manifest_path"] = str(path)
        rows.extend(inspect_run(run, manifest) for run in manifest["runs"])
    selected = [r for r in rows if r["eligible"]]
    expected = {(s, c, leg) for s in (1, 5, 7) for c in "ABCDE" for leg in ((1,) if c == "E" else (1, 2))}
    keys = [(r["stage"], r["condition"], r["leg"]) for r in selected]
    cases = {str(pathlib.Path(r["case"]).resolve()).casefold() for r in selected}
    identities = {r["runtime_source_sha256"] for r in selected}
    loadout_variants = {stage: len({json.dumps(r["loadout_snapshot"], sort_keys=True) for r in selected if r["stage"] == stage}) for stage in (1, 5, 7)}
    collection = {"expected_legs": 27, "eligible_legs": len(selected),
                  "missing": sorted(expected - set(keys)), "unexpected": sorted(set(keys) - expected),
                  "unique_cases": len(cases), "runtime_identities": sorted(identities), "loadout_variants_by_stage": loadout_variants,
                  "complete": len(keys) == len(cases) == 27 and set(keys) == expected and len(identities) == 1 and all(n == 1 for n in loadout_variants.values())}
    def alternate_factorial(key):
        return factorial([dict(r, **r[key], eligible=r["eligible"] and r[key]["valid_windows"] > 0)
                          for r in rows if key in r])
    result = {"schema": 2, "acceptance": "numeric_confound_diagnosis_only", "definition": "120s LOG+SAMPLES, ring OFF; playfield n>=100; exclude meta cost labels max>1000us per validated CSV reconstruction; delta max>=27776us; means of present window averages",
              "classification_reference": reference, "collection": collection,
              "live": live_baseline(args.classification), "legs": rows, "factorial": factorial(rows),
              "factorial_legacy_n_only": alternate_factorial("legacy_n_only"),
              "factorial_csv_clean_proxy": alternate_factorial("csv_clean_proxy"),
              "cautions": ["Report low-n exclusions: n>=100 can censor very slow 4K windows; zero eligible windows is not GREEN.",
                           "Two legs do not isolate loadout, gameplay/input, editor/debugger, or window-compositor effects.",
                           "C/D are fullscreen while A/B are windowed; resolution contrasts also include the requested window-mode change.",
                           "Do not add these window percentages to per-frame rates or interpret residuals as proven loadout cost.",
                           "Legacy n-only metrics included meta windows and are retained only to trace the corrected preliminary reports.",
                           "Cost-label meta predicates reproduce the supplied CSV but are not exact UI-state observations; original generator unavailable.",
                           "The CSV unaccounted-maxima proxy is not proof of external contention; the actual run IO gate remains independent.",
                           "Default entry snapshots match, but the existing probe permits natural item pickups and score transitions during measurement."]}
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    window_path = args.output.with_suffix(".windows.csv")
    fields = ["stage", "condition", "leg", "case", "window_index", "line", "playfield_n", "delta_max_ms",
              "draw_total_ms", "physics_total_ms", "doubling", "class", "reason", "flow_update_avg_ms",
              "playfield_draw_avg_ms", "unaccounted_ms", "scoreboard_transition_calls"]
    with window_path.open("w", encoding="utf-8-sig", newline="") as handle:
        writer = csv.DictWriter(handle, fieldnames=fields)
        writer.writeheader()
        for row in selected:
            for window in row["window_classification"]:
                combined = dict(window, **{k: row[k] for k in ("stage", "condition", "leg", "case")})
                writer.writerow({key: combined[key] for key in fields})
    print("M1_ANALYSIS legs=%d eligible=%d complete_stages=%d" % (len(rows), sum(r["eligible"] for r in rows), sum(s["complete_factorial"] for s in result["factorial"])))


if __name__ == "__main__":
    main()
