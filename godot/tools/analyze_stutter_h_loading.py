"""Score exclusive H loading legs; preserve contaminated runs as evidence."""
import argparse
import json
from pathlib import Path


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
        "H4_active_80": isinstance(active_frames, int) and 0 < active_frames <= 80,
        "H5_script_wait_20": isinstance(script_wait, int) and 0 <= script_wait <= 20,
        "H3_selected_resources": isinstance(texture_paths, list) and bool(texture_paths)
        and not any("viper_subculture" in path for path in texture_paths)
        and details.get("viper_skill_runtime_cached") is False,
    }
    return {"passed": all(checks.values()), "checks": checks, "frames": frames,
            "wall_ms": wall_ms, "p50_ms": p50_ms, "active_frames": active_frames,
            "resource_script_wait_frames": script_wait,
            "mythic_host_build_usec": details.get("mythic_host_build_usec"),
            "character": loading.get("character"), "dwell_seconds": loading.get("dwell_seconds"),
            "coverage": coverage(details),
            "substeps": details.get("substeps", {}),
            "note": "Substep frame counts overlap when independent work shares a frame; do not sum them."}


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
    print("analyze_stutter_h_loading: self-test ok")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("directories", nargs="*", type=Path)
    parser.add_argument("--output", type=Path)
    parser.add_argument("--require-acceptance", action="store_true")
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args()
    if args.self_test:
        self_test()
        return 0
    legs = []
    for directory in args.directories:
        loading = json.loads((directory / "loading.json").read_text(encoding="utf-8-sig"))
        run = json.loads((directory / "run.json").read_text(encoding="utf-8-sig"))
        legs.append({"directory": str(directory), **score(loading, run)})
    result = {"acceptance_3_of_3": len(legs) == 3 and all(leg["passed"] for leg in legs), "legs": legs}
    rendered = json.dumps(result, ensure_ascii=False, indent=2) + "\n"
    if args.output:
        args.output.write_text(rendered, encoding="utf-8")
    else:
        print(rendered, end="")
    return 2 if args.require_acceptance and not result["acceptance_3_of_3"] else 0


if __name__ == "__main__":
    raise SystemExit(main())
