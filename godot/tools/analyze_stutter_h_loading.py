"""Score exclusive H loading legs; preserve contaminated runs as evidence."""
import argparse
import csv
import json
from pathlib import Path


def transition_evidence(directory, loading):
    events_path = directory / "events.tsv"
    wall_path = directory / "wall_frames.tsv"
    if not events_path.exists() or not wall_path.exists():
        return {"observed": False}
    with events_path.open(encoding="utf-8-sig") as stream:
        events = list(csv.DictReader(stream, delimiter="\t"))
    phases = {}
    for event in events:
        if event["label"].startswith(("transition.", "entry.")):
            elapsed = (int(event["end_usec"]) - int(event["start_usec"])) / 1000
            phases.setdefault(event["label"], []).append(elapsed)
    draws = [int(event["end_usec"]) for event in events
             if event["label"] == "transition.first_loading_draw"]
    # Close after the actual render-server submission following the loading
    # draw, then include the next wall-frame boundary (engine delta is capped).
    renders = [int(event["end_usec"]) for event in events if event["label"] == "render_server_frame"
               and draws and int(event["start_usec"]) >= min(draws)]
    with wall_path.open(encoding="utf-8-sig") as stream:
        walls = list(csv.DictReader(stream, delimiter="\t"))
    presented = next((int(row["mono_usec"]) for row in walls
                      if renders and int(row["mono_usec"]) >= min(renders)), None)
    confirm = loading.get("selection_confirm_poll_usec", 0)
    selected = [int(row["wall_usec"]) / 1000 for row in walls
                if presented and confirm < int(row["mono_usec"]) <= presented]
    warmup = loading.get("boot_warmup_finished_poll_usec", 0)
    sync_loads = [{"path": event.get("resource_path", ""),
                   "ms": (int(event["end_usec"]) - int(event["start_usec"])) / 1000}
                  for event in events if event["label"] == "script_load_sync"
                  and confirm <= int(event["start_usec"]) < warmup]
    worker = [event for event in events if event["label"] == "transition.bootstrap_harvest"
              and event["worker"] == "1"]
    serial_ms = sum(int(event["end_usec"]) - int(event["start_usec"]) for event in worker) / 1000
    before_confirm_ms = sum(max(0, min(confirm, int(event["end_usec"])) - int(event["start_usec"]))
                            for event in worker) / 1000
    return {"observed": bool(selected), "presented_mono_usec": presented,
            "confirm_to_first_loading_frames": len(selected),
            "confirm_to_first_loading_max_ms": max(selected, default=None),
            "phases_ms": phases,
            "sync_script_loads": sorted(sync_loads, key=lambda row: -row["ms"]),
            "loading_sync_script_max_ms": max((row["ms"] for row in sync_loads), default=0),
            "serial_worker_measured_ms": serial_ms,
            "serial_worker_before_confirm_ms": before_confirm_ms,
            "serial_worker_residual_ms": serial_ms - before_confirm_ms,
            "serial_worker_note": "Measured serialized root loading, including parser/dependency/I/O waits; not isolated compiler CPU or an unconditional hardware lower bound.",
            "note": "Inclusive nested phase timings; do not sum them. Rendering submission is not a monitor photodiode measurement."}


def coverage(details):
    idle_jobs = details.get("idle_job_paths", [])
    completed = details.get("idle_completed_jobs", 0)
    idle = set(idle_jobs)
    cached = set(idle_jobs[:completed])
    boot = set(details.get("boot_texture_request_paths", []))
    return {
        "idle_plan_and_boot_calls": sorted(idle & boot),
        "idle_plan_only": sorted(idle - boot),
        "boot_calls_only": sorted(boot - idle),
        "idle_completed_cached_and_boot_calls": sorted(cached & boot),
        "idle_snapshot": details.get("idle_snapshot", {}),
        "note": "Boot calls include cache hits. Idle completed jobs are cached advances, not new GPU uploads.",
    }


def score(loading, run):
    metrics = loading.get("selection_to_warmup_frames", {})
    details = loading.get("boot_diagnostics", {})
    frames = metrics.get("n")
    wall_ms = loading.get("poll_selection_to_warmup_ms")
    p50_ms = metrics.get("p50_ms")
    active_frames = details.get("group_frames", {}).get(
        "12_modules_item_runtime.00_active_item_runtime")
    script_wait = details.get("resource_script_wait_frames")
    texture_paths = details.get("boot_texture_request_paths")
    empty_frames = details.get("empty_work_frames")
    measured_frames = details.get("measured_work_frames", 0)
    empty_ratio = empty_frames / measured_frames if measured_frames and empty_frames is not None else None
    script_jobs = details.get("script_requests", {}).get("jobs", {})
    audio_jobs = details.get("audio_requests", {}).get("jobs", {})
    poll_frames = sum(value["frames"] for label, value in details.get("substeps", {}).items()
                      if "script_ready_poll" in label or "instance.request_poll" in label
                      or ("stream" in label and "status_poll" in label))
    checks = {
        "valid_exit": loading.get("exit") == 0 and run.get("engine_exit") == 0
        and run.get("serious_errors") == 0,
        "companion_zero": run.get("companion_before") == [] and run.get("companion_during") == []
        and run.get("acceptance") != "contaminated",
        "vulkan": loading.get("display_server") not in (None, "headless")
        and loading.get("rendering_driver", "").lower() == "vulkan",
        "smasher_dwell_1": loading.get("character") == "smasher"
        and loading.get("dwell_seconds") == 1,
        "H8_frames_600": isinstance(frames, int) and 0 < frames <= 600,
        "H8_wall_20s": isinstance(wall_ms, (int, float)) and 0 < wall_ms <= 20_000,
        "H8_p50_72fps": isinstance(p50_ms, (int, float)) and abs(p50_ms - 1000 / 72) <= .3,
        "H4_active_80": isinstance(active_frames, int) and 0 <= active_frames <= 80
        and (active_frames > 0 or details.get("active_initialized") is True),
        "H5_script_wait_20": isinstance(script_wait, int) and 0 <= script_wait <= 20,
        "H3_selected_resources": isinstance(texture_paths, list) and bool(texture_paths)
        and not any("viper_subculture" in path for path in texture_paths)
        and details.get("viper_skill_runtime_cached") is False,
    }
    rev1_checks = {
        "all_scripts_enqueued_by_frame_2": bool(script_jobs) and all(job["queued_frame"] <= 2 for job in script_jobs.values()),
        "all_audio_enqueued_by_frame_2": bool(audio_jobs) and all(job["queued_frame"] <= 2 for job in audio_jobs.values()),
        "bounded_scripts": details.get("script_requests", {}).get("peak", 999) <= 8,
        "bounded_audio": details.get("audio_requests", {}).get("peak", 999) <= 8,
        "script_terminal_ownership": bool(script_jobs) and all(job["completed_frame"] >= 0 and
            (job["submitted_frame"] < 0 or job["terminal_gets"] == 1) for job in script_jobs.values()),
        "audio_terminal_ownership": bool(audio_jobs) and all(job["completed_frame"] >= 0 and
            (job.get("cache_hit", False) or job["terminal_gets"] == 1) for job in audio_jobs.values()),
        "poll_frames_150": bool(script_jobs) and poll_frames <= 150,
        "empty_frames_20pct": empty_ratio is not None and empty_ratio <= .2,
    }
    return {"passed": all(checks.values()), "checks": checks, "rev1_checks": rev1_checks,
            "empty_work_ratio": empty_ratio, "poll_frame_sum": poll_frames,
            "script_requests": details.get("script_requests", {}),
            "audio_requests": details.get("audio_requests", {}), "frames": frames,
            "wall_ms": wall_ms, "p50_ms": p50_ms, "active_frames": active_frames,
            "resource_script_wait_frames": script_wait,
            "mythic_host_build_usec": details.get("mythic_host_build_usec"),
            "character": loading.get("character"), "dwell_seconds": loading.get("dwell_seconds"),
            "coverage": coverage(details),
            "substeps": details.get("substeps", {}),
            "note": "Substep frame counts overlap when independent work shares a frame; do not sum them."}


def rev2_checks(maximum, transition, empty_ratio):
    transition_maximum = transition.get("confirm_to_first_loading_max_ms")
    return {
        "whole_loading_max_250ms": maximum is not None and maximum <= 250,
        "confirm_to_first_loading_max_250ms": transition.get("observed", False)
            and transition_maximum is not None and transition_maximum <= 250,
        "loading_sync_scripts_50ms": "loading_sync_script_max_ms" in transition
            and transition["loading_sync_script_max_ms"] <= 50,
        "empty_frames_20pct": empty_ratio is not None and empty_ratio <= .2,
    }


def self_test():
    leg = {"exit": 0, "display_server": "Windows", "rendering_driver": "vulkan", "character": "smasher", "dwell_seconds": 1,
           "selection_to_warmup_frames": {"n": 600, "p50_ms": 13.889},
           "poll_selection_to_warmup_ms": 20_000,
           "boot_diagnostics": {"resource_script_wait_frames": 20, "boot_texture_request_paths": ["smasher.png"],
                                "viper_skill_runtime_cached": False,
                                "group_frames": {"12_modules_item_runtime.00_active_item_runtime": 80}}}
    run = {"engine_exit": 0, "serious_errors": 0, "companion_before": [], "companion_during": []}
    assert score(leg, run)["passed"]
    assert not score(leg, {**run, "companion_during": [{"pid": 1}]})["passed"]
    assert not score({**leg, "poll_selection_to_warmup_ms": 20_001}, run)["passed"]
    assert not score({**leg, "boot_diagnostics": {}}, run)["passed"]
    assert not score({**leg, "display_server": "headless"}, run)["passed"]
    assert not score({**leg, "rendering_driver": "opengl3"}, run)["passed"]
    sets = coverage({"idle_job_paths": ["cached", "idle_only"], "idle_completed_jobs": 1,
                     "boot_texture_request_paths": ["cached", "boot_only"]})
    assert sets["idle_plan_and_boot_calls"] == ["cached"]
    assert sets["idle_plan_only"] == ["idle_only"]
    assert sets["boot_calls_only"] == ["boot_only"]
    assert sets["idle_completed_cached_and_boot_calls"] == ["cached"]
    transition = {"observed": True, "confirm_to_first_loading_max_ms": 250,
                  "loading_sync_script_max_ms": 50}
    assert all(rev2_checks(250, transition, .2).values())
    assert not all(rev2_checks(250.001, transition, .2).values())
    assert not all(rev2_checks(250, {**transition, "confirm_to_first_loading_max_ms": 250.001}, .2).values())
    assert not all(rev2_checks(250, {**transition, "loading_sync_script_max_ms": 50.001}, .2).values())
    assert not all(rev2_checks(250, {**transition, "observed": False}, .2).values())
    assert not all(rev2_checks(250, transition, .20001).values())
    print("analyze_stutter_h_loading: self-test ok")


def variance_table(legs):
    """Keep contaminated rows visible, but never mix them into clean dispersion."""
    result = {}
    for population, selected in (
        ("clean", [leg for leg in legs if leg["checks"]["companion_zero"]]),
        ("contaminated", [leg for leg in legs if not leg["checks"]["companion_zero"]]),
    ):
        labels = sorted({label for leg in selected for label in leg["substeps"]})
        rows = []
        for label in labels:
            counts = [leg["substeps"].get(label, {}).get("frames", 0) for leg in selected]
            work_ms = [round(leg["substeps"].get(label, {}).get("work_usec", 0) / 1000, 3) for leg in selected]
            rows.append({"label": label, "frames": counts, "work_ms": work_ms,
                         "spread": max(counts) - min(counts)})
        result[population] = {"directories": [leg["directory"] for leg in selected],
                              "substeps": sorted(rows, key=lambda row: (-row["spread"], -max(row["frames"]), row["label"]))}
    return result


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("directories", nargs="*", type=Path)
    parser.add_argument("--output", type=Path)
    parser.add_argument("--require-acceptance", action="store_true")
    parser.add_argument("--require-h-rev2", action="store_true")
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args()
    if args.self_test:
        self_test()
        return 0
    legs = []
    for directory in args.directories:
        loading = json.loads((directory / "loading.json").read_text(encoding="utf-8-sig"))
        run = json.loads((directory / "run.json").read_text(encoding="utf-8-sig"))
        leg = {"directory": str(directory), **score(loading, run)}
        transition = transition_evidence(directory, loading)
        maximum = loading.get("selection_to_warmup_frames", {}).get("max_ms")
        leg["transition"] = transition
        leg["max_frame_ms"] = maximum
        leg["rev2_checks"] = rev2_checks(maximum, transition, leg["empty_work_ratio"])
        legs.append(leg)
    result = {"acceptance_3_of_3": len(legs) == 3 and all(leg["passed"] and all(leg["rev1_checks"].values()) for leg in legs),
              "h8_acceptance_3_of_3": len(legs) == 3 and all(all(leg["checks"][key] for key in
                    ("valid_exit", "companion_zero", "vulkan", "smasher_dwell_1", "H8_frames_600", "H8_wall_20s", "H8_p50_72fps")) for leg in legs),
              "legs": legs, "variance": variance_table(legs)}
    result["h_rev2_acceptance_3_of_3"] = result["h8_acceptance_3_of_3"] and all(
        all(leg["rev2_checks"].values()) for leg in legs)
    rendered = json.dumps(result, ensure_ascii=False, indent=2) + "\n"
    if args.output:
        args.output.write_text(rendered, encoding="utf-8")
    else:
        print(rendered, end="")
    failed = (args.require_acceptance and not result["acceptance_3_of_3"]) or (
        args.require_h_rev2 and not result["h_rev2_acceptance_3_of_3"])
    return 2 if failed else 0


if __name__ == "__main__":
    raise SystemExit(main())
