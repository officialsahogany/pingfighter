"""Stream S57 ring evidence into exhaustive doubling rows and fixture receipts.

An owner is the largest observed label after explicit aggregate exclusions.
Retained labels can still contain uninstrumented children; this is not a causal verdict.
Frame wall time, engine delta, ticks, events and unmeasured time remain separate.
"""
import argparse
import csv
import gzip
import hashlib
import json
import re
from collections import Counter, defaultdict
from pathlib import Path

AGGREGATES = {
    "00.playfield_frame_total", "01.actors.total", "context.build_all",
    "draw.frame.battle_scene", "draw.scene.playfield", "draw.scene.pillar_scene",
    "physics.update_driver.total", "physics.update_driver.flow_update",
    "actors.renderer_draw", "stage1.pillar.ui_renderer", "physics.callback.lingpet",
    "physics.callback.ball", "physics.callback.player_control", "process.frame.intro",
    "process.intro.parallel_prewarm", "diagnostic.logger.total", "stage2.pillar.hud",
    "physics.shell.total", "process.shell.total", "draw.shell.total", "process.shell.delta",
}
S57_EVENT_DETAILS = {
    (11, 501): "S5 inferno cast", (11, 502): "S5 fireball cast", (11, 503): "S5 fire machine cast",
    (11, 601): "S6 tetromino spawn", (11, 602): "S6 guard spawn", (11, 603): "S6 wall spawn",
    (11, 604): "S6 crystal shield activation", (11, 605): "S6 super activation",
    (11, 701): "S7 awakening", (11, 702): "S7 cloud cast", (11, 703): "S7 escape cast",
    (11, 704): "S7 clone cast", (11, 705): "S7 shuriken cast", (11, 706): "S7 superspeed cast",
    (15, 5501): "S5 inferno burst activation", (15, 5601): "S6 debris batch",
    (15, 5602): "S6 EMP ripple", (15, 5701): "S7 clone entity batch",
    (18, 1): "S7 video player start", (18, 0): "S7 video fade and stop complete",
    (18, -1): "S7 video player start failed",
}


def is_owner(label):
    return (label not in AGGREGATES and not label.startswith("context.")
            and not label.endswith((".delta", ".total"))
            and label != "process.frame.stage_transition_loading.step.5")


def analyze_case(case, require_rally=False, require_video=False, historical_trace_only=False):
    case = Path(case)
    data = json.loads((case / "battle.json").read_text(encoding="utf-8-sig"))
    run = json.loads((case / "run.json").read_text(encoding="utf-8-sig"))
    if not (data.get("collected") is True and run.get("engine_exit") == 0
            and run.get("serious_errors") == 0 and run.get("require_exclusive") is True
            and run.get("companion_before") == [] and run.get("companion_during") == []):
        raise ValueError("Incomplete or contaminated engine collection")
    disk = run.get("disk_samples", [])
    disk_values = [s.get("free_bytes") for s in disk if isinstance(s.get("free_bytes"), int)]
    if not historical_trace_only and (run.get("disk_environment_contaminated") is not False
            or not {"before_launch", "running", "after_exit"} <= {s.get("phase") for s in disk}
            or not disk_values or min(disk_values) < 5_000_000_000):
        raise ValueError("Disk receipt missing or contaminated")
    priority = run.get("priority_gate") or {}
    if (priority.get("priority") != "BelowNormal" or not priority.get("utc")
            or any(p.get("utc", "z") >= priority["utc"] for p in run.get("priority_drift", []))):
        raise ValueError("Priority admission missing or drifted")
    begin = int(data.get("transition_begin_usec", data.get("measurement_begin_usec", 0)))
    playable = int(data.get("measurement_begin_usec", 0))
    end = int(data.get("measurement_end_usec", 0))
    if not (0 < begin <= playable < end):
        raise ValueError("Explicit capture interval missing")
    trace = case / ("transition_frames.tsv" if "transition_begin_usec" in data else "frames.tsv")
    if not trace.exists():
        trace = Path(str(trace) + ".gz")
    opener = gzip.open if trace.suffix == ".gz" else open
    frames, ticks = {}, {}
    events, tick_rows = defaultdict(list), defaultdict(list)
    metadata, counts, label_order = {}, Counter(), []
    section, header = None, None
    component_index = 0
    frame_order = []
    boundary_unmapped_events, boundary_unmapped_ticks = [], []
    raw_events = []
    with opener(trace, "rt", encoding="utf-8-sig") as stream:
        for raw in stream:
            line = raw.rstrip("\r\n")
            if line.startswith("#"):
                metadata.update(dict(re.findall(r"(\w+)=(\w+)", line)))
                continue
            if not line:
                continue
            if line.startswith("[") and line.endswith("]"):
                section, header = line[1:-1], None
                continue
            cells = line.split("\t")
            if header is None:
                header = cells
                continue
            if len(cells) != len(header):
                raise ValueError("Truncated TSV row in " + str(section))
            row = dict(zip(header, cells))
            counts[section] += 1
            if section == "frames":
                frame = {k: int(v) for k, v in row.items()}
                fid = frame["frame_id"]
                if fid in frames or (frame_order and fid != frame_order[-1] + 1):
                    raise ValueError("Frame IDs missing or duplicated")
                if frame_order and frame["mono_usec"] < frames[frame_order[-1]]["mono_usec"]:
                    raise ValueError("Frame chronology reversed")
                frame.update(owner_label="unmeasured", owner_usec=0, owner_peak_usec=0)
                frames[fid] = frame
                frame_order.append(fid)
            elif section == "components":
                fid, mono = int(row["frame_id"]), int(row["mono_usec"])
                columns = int(metadata.get("component_labels", 0))
                if columns <= 0 or component_index // columns >= len(frame_order):
                    raise ValueError("Component matrix exceeds declared shape")
                if fid != frame_order[component_index // columns] or mono != frames[fid]["mono_usec"]:
                    raise ValueError("Component frame/timestamp join failed")
                column = component_index % columns
                label = row["label"]
                if component_index < columns:
                    if label in label_order:
                        raise ValueError("Duplicate component label")
                    label_order.append(label)
                elif label != label_order[column]:
                    raise ValueError("Missing or reordered zero-call component cells")
                frame = frames[fid]
                total, calls = int(row["total_usec"]), int(row["calls"])
                if calls and is_owner(label) and total > frame["owner_usec"]:
                    frame.update(owner_label=label, owner_usec=total, owner_peak_usec=int(row["max_usec"]))
                component_index += 1
            elif section == "ticks":
                tick = {k: int(v) for k, v in row.items()}
                tid, fid = tick["tick_id"], tick["frame_id"]
                if tid in ticks:
                    raise ValueError("Duplicate tick ID")
                tick.update(owner_label="unmeasured", owner_usec=0)
                ticks[tid] = tick
                tick_rows[fid].append(tick)
                if fid not in frames:
                    if begin <= tick["mono_usec"] <= end:
                        raise ValueError("Unmapped tick inside requested interval")
                    boundary_unmapped_ticks.append(tid)
            elif section == "tick_components":
                tid, fid = int(row["tick_id"]), int(row["frame_id"])
                if tid not in ticks or ticks[tid]["frame_id"] != fid:
                    raise ValueError("Tick component join failed")
                total = int(row["total_usec"])
                if is_owner(row["label"]) and total > ticks[tid]["owner_usec"]:
                    ticks[tid].update(owner_label=row["label"], owner_usec=total)
            elif section == "events":
                event = {k: (v if k == "name" else int(v)) for k, v in row.items()}
                if (event["code"], event["param"]) in S57_EVENT_DETAILS:
                    event["detail"] = S57_EVENT_DETAILS[event["code"], event["param"]]
                raw_events.append(event)
                fid, mono = event["frame_id"], event["mono_usec"]
                frame = frames.get(fid)
                if frame is None or not frame["mono_usec"] - frame["wall_usec"] <= mono <= frame["mono_usec"]:
                    if begin <= mono <= end:
                        raise ValueError("Unmapped event inside requested interval")
                    boundary_unmapped_events.append(event)
                else:
                    events[fid].append(event)
    for name in ("frames", "ticks", "events"):
        if counts[name] != int(metadata.get(name, -1)):
            raise ValueError("Truncated trace: " + name)
    if int(metadata.get("events_overwritten", -1)) != 0:
        raise ValueError("Event history overwritten")
    if component_index != len(frames) * int(metadata.get("component_labels", -1)):
        raise ValueError("Incomplete component matrix")
    for fid, frame in frames.items():
        joined = tick_rows[fid]
        if (frame["phys_ticks"] != len(joined)
                or frame["phys_usec"] != sum(t["tick_usec"] for t in joined)
                or frame["first_tick_id"] != (joined[0]["tick_id"] if joined else -1)):
            raise ValueError("Frame/tick count, duration or first-tick reconciliation failed")
    if not frames or (min(f["mono_usec"] - f["wall_usec"] for f in frames.values()) > begin + 1000
                      or max(f["mono_usec"] for f in frames.values()) < end):
        raise ValueError("Initial or final capture interval missing")
    observed = [f for f in frames.values() if f["mono_usec"] >= begin and f["mono_usec"] - f["wall_usec"] < end]
    fixture_events = [e for e in raw_events if playable <= e["mono_usec"] <= end]
    event_counts = Counter(e["name"] for e in fixture_events)
    serve = sum(e["code"] == 9 for e in fixture_events)
    contact = sum(e["code"] == 10 for e in fixture_events)
    if require_rally and (serve == 0 or contact == 0):
        raise ValueError("Fixture did not produce a recorded production serve and contact")
    videos, video_begin = [], None
    for event in raw_events:
        if event["code"] != 18:
            continue
        mono, state = event["mono_usec"], event["param"]
        if data["stage"] != 7 or "transition_begin_usec" not in data:
            raise ValueError("Video event outside S7 transition")
        if state == 1 and video_begin is None and begin <= mono < playable:
            video_begin = mono
        elif state == 0 and video_begin is not None and video_begin < mono <= playable:
            videos.append({"begin_usec": video_begin, "end_usec": mono, "source": "production_event_18"})
            video_begin = None
        else:
            raise ValueError("Video event failed, duplicated or chronologically invalid")
    if video_begin is not None:
        raise ValueError("Video completion event missing")
    if data.get("s57_video_intervals") and not videos:
        raise ValueError("Video interval metadata has no production event proof")
    if require_video and not videos:
        raise ValueError("Explicit S7 video intervals missing; steady ring cannot prove boot-video coverage")
    doubled = []
    for frame in observed:
        fid = frame["frame_id"]
        if frame["delta_usec"] < 27776:
            continue
        video = any(frame["mono_usec"] >= int(v["begin_usec"])
                    and frame["mono_usec"] - frame["wall_usec"] < int(v["end_usec"]) for v in videos)
        doubled.append({"stage": data["stage"], "frame_id": fid,
                        "t_sec": (frame["mono_usec"] - begin) / 1e6,
                        "initial_partial_interval": fid == frame_order[0] and bool(data.get("transition_first_interval_partial", data.get("first_ring_interval_partial", False))),
                        "phase": "entry_video*" if video else ("first5s" if "transition_begin_usec" in data and frame["mono_usec"] >= playable else ("transition" if "transition_begin_usec" in data else "steady")),
                        "owner_label": frame["owner_label"], "owner_total_us": frame["owner_usec"],
                        "owner_peak_us": frame["owner_peak_usec"], "tick_count": frame["phys_ticks"],
                        "delta_us": frame["delta_usec"], "wall_us": frame["wall_usec"],
                        "physics_us": frame["phys_usec"], "draw_us": frame["draw_usec"], "process_us": frame["process_usec"],
                        "wall_outside_shells_us": max(0, frame["wall_usec"] - frame["phys_usec"] - frame["draw_usec"] - frame["process_usec"]),
                        "events": json.dumps(events[fid], separators=(",", ":")),
                        "ticks": json.dumps(tick_rows[fid], separators=(",", ":"))})
    first5 = [f for f in observed if f["mono_usec"] >= playable and f["mono_usec"] - f["wall_usec"] < end]
    contact_times = [(e["mono_usec"] - playable) / 1e6 for e in fixture_events if e["code"] == 10]
    summary = {"case": str(case), "stage": data["stage"], "begin_usec": begin, "playable_usec": playable,
               "environment_admissible": not historical_trace_only,
               "historical_trace_only": historical_trace_only,
               "end_usec": end, "observed_frames": len(observed), "doubling_frames": len(doubled),
               "observed_owner_counts": Counter(r["owner_label"] for r in doubled),
               "event_counts": event_counts, "serve_events": serve, "contact_events": contact,
               "detailed_event_counts": Counter(e.get("detail", e["name"]) for e in fixture_events),
               "event_timeline": [e for e in raw_events if begin <= e["mono_usec"] <= end],
               "contact_times_sec": contact_times, "actual_rally_observed": serve > 0 and contact > 0,
               "component_labels": label_order, "events_overwritten": 0,
               "boundary_unmapped_events": boundary_unmapped_events, "boundary_unmapped_ticks": boundary_unmapped_ticks,
               "video_intervals": videos, "video_coverage": "explicit_intervals" if videos else "unmeasured",
               "first5_physics_max_us": max((f["phys_usec"] for f in first5), default=None) if "transition_begin_usec" in data else None,
               "first5_draw_max_us": max((f["draw_usec"] for f in first5), default=None) if "transition_begin_usec" in data else None,
               "first5_physics_tick_max_us": max((t["tick_usec"] for t in ticks.values()
                                                  if playable <= t["mono_usec"] <= end), default=None) if "transition_begin_usec" in data else None,
               "first5_sample_physics_max_us": data.get("samples", {}).get("physics.shell.total", {}).get("max_usec") if "transition_begin_usec" in data else None,
               "first5_sample_draw_max_us": data.get("samples", {}).get("draw.shell.total", {}).get("max_usec") if "transition_begin_usec" in data else None,
               "wall_ge250ms_frames": sum(f["wall_usec"] >= 250000 for f in observed),
               "trace": str(trace), "trace_sha256": hashlib.sha256(trace.read_bytes()).hexdigest(),
               "analysis_tool_sha256": hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
               "raw_sha256": {name: hashlib.sha256((case / name).read_bytes()).hexdigest()
                              for name in ("battle.json", "run.json", "godot.log") if (case / name).exists()},
               "caution": "Largest observed label after explicit aggregate exclusions is not a root cause or necessarily a leaf. Catch-up tick totals and preceding stalls require a separate causal comparison."}
    return summary, doubled


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("case", type=Path)
    parser.add_argument("--output-prefix", type=Path, required=True)
    parser.add_argument("--require-rally", action="store_true")
    parser.add_argument("--require-video", action="store_true")
    parser.add_argument("--historical-trace-only", action="store_true",
                        help="Parser crosscheck only; missing historical disk receipt never becomes admissible evidence")
    args = parser.parse_args()
    summary, rows = analyze_case(args.case, args.require_rally, args.require_video, args.historical_trace_only)
    prefix = str(args.output_prefix)
    if Path(prefix + ".json").exists() or Path(prefix + ".csv").exists():
        parser.error("Refusing to overwrite evidence")
    args.output_prefix.parent.mkdir(parents=True, exist_ok=True)
    Path(prefix + ".json").write_text(json.dumps(summary, indent=2), encoding="utf-8")
    fields = list(rows[0]) if rows else ["stage", "frame_id", "t_sec", "phase", "owner_label", "tick_count", "events"]
    with open(prefix + ".csv", "w", encoding="utf-8-sig", newline="") as stream:
        writer = csv.DictWriter(stream, fieldnames=fields)
        writer.writeheader(); writer.writerows(rows)
    print(json.dumps({k: summary[k] for k in ("stage", "observed_frames", "doubling_frames", "serve_events", "contact_events", "actual_rally_observed", "video_coverage")}))
    print("S57_FRAMES_END exit=0 exhaustive_doubling_rows=" + str(len(rows)))


if __name__ == "__main__":
    main()
