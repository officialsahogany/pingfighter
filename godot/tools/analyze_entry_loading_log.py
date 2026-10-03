#!/usr/bin/env python3
"""Battle-entry loading time from a real play log (docs/entry_loading_budget.md).

Reads [BattlePerf-Samples] windows (battle_perf_log.flag + battle_perf_samples.flag)
and reports, per battle entry, the loading wall time, the main-thread boot work and
what the work was spent on. Standard library only.

Boot warmup emits, per frame, one process.intro.boot_warmup_batch.step_XX_to_YY
sample (time spent in that frame's batch) and one
process.intro.boot_warmup_batch_detail.step_XX_to_YY.<detail> sample that
attributes the same batch to its primary detail label. The detail samples
partition the batch samples exactly, so grouping them never double counts.

The wall time is bounded by the two-second sample windows (resolution about 2s)
and includes waits; the main-thread work excludes waits. On a shared dev machine
both grow under disk/CPU contention, so compare entries from similar conditions,
and use run_entry_loading_budget.ps1 for the gating measurement.
"""
from __future__ import annotations

import argparse
from collections import defaultdict
from datetime import datetime
import json
import os
from pathlib import Path
import re
import sys

SAMPLE_RE = re.compile(r"^\[BattlePerf-Samples\]\s+stage=(\d+)\s+char=(\S+)[^|]*\|\s*(.*)$")
LABEL_RE = re.compile(r"([A-Za-z0-9_.]+)\s+avg=(\d+(?:\.\d+)?)us\s+max=(\d+)us\s+n=(\d+)")
WALL_RE = re.compile(r"wall=(\d+(?:\.\d+)?)")
BATCH_RE = re.compile(r"^process\.intro\.boot_warmup_batch\.step_(\d\d)_to_(\d\d)$")
DETAIL_RE = re.compile(r"^process\.intro\.boot_warmup_batch_detail\.step_\d\d_to_\d\d\.(.+)$")


def detail_group(detail: str) -> str:
    """Step plus sub-step, e.g. 17_stage_runtime_resources.04_perk_overlay."""
    parts = detail.split(".")
    if len(parts) < 2 or parts[1].startswith("sub_"):
        return parts[0]
    return parts[0] + "." + parts[1]


def read_windows(path: Path) -> list[dict]:
    windows = []
    session = 0
    with path.open("rb") as stream:
        for raw in stream:
            line = raw.decode("utf-8", errors="replace").strip().lstrip(chr(0xFEFF))
            if line.startswith("Godot Engine "):
                session += 1
                continue
            if not line.startswith("[BattlePerf-Samples]"):
                continue
            match = SAMPLE_RE.match(line)
            if not match:
                continue
            wall = None
            labels = {}
            for entry in match[3].split(" | ", 1)[0].split(";"):
                entry = entry.strip()
                stamp = WALL_RE.fullmatch(entry)
                if stamp:
                    wall = float(stamp[1])
                    continue
                timing = LABEL_RE.fullmatch(entry)
                if timing:
                    labels[timing[1]] = (float(timing[2]), int(timing[3]), int(timing[4]))
            windows.append({"session": session, "stage": int(match[1]), "character": match[2],
                            "wall": wall, "labels": labels})
    return windows


def has_boot_batch(window: dict) -> bool:
    return any(BATCH_RE.match(label) for label in window["labels"])


def entries(windows: list[dict]) -> list[dict]:
    result, current = [], None
    for index, window in enumerate(windows):
        if has_boot_batch(window):
            if current is None:
                previous = windows[index - 1] if index > 0 else None
                same_session = previous is not None and previous["session"] == window["session"]
                current = {"start_wall": previous["wall"] if same_session else None, "windows": []}
            current["windows"].append(window)
        elif current is not None:
            result.append(summarize(current))
            current = None
    if current is not None:
        result.append(summarize(current))
    return result


def summarize(entry: dict) -> dict:
    windows = entry["windows"]
    start = entry["start_wall"] if entry["start_wall"] is not None else windows[0]["wall"]
    end = windows[-1]["wall"]
    steps, groups, details = defaultdict(float), defaultdict(float), defaultdict(float)
    frames, worst_ms = 0, 0.0
    for window in windows:
        for label, (avg_us, max_us, count) in window["labels"].items():
            batch = BATCH_RE.match(label)
            if batch:
                key = batch[1] if batch[1] == batch[2] else f"{batch[1]}-{batch[2]}"
                steps[key] += avg_us * count / 1e6
                frames += count
                worst_ms = max(worst_ms, max_us / 1000.0)
                continue
            detail = DETAIL_RE.match(label)
            if detail:
                seconds = avg_us * count / 1e6
                groups[detail_group(detail[1])] += seconds
                details[detail[1]] += seconds
    work = sum(steps.values())
    return {
        "session": windows[0]["session"],
        "stage": windows[0]["stage"],
        "character": windows[0]["character"],
        "start_wall": start,
        "start_local": datetime.fromtimestamp(start).strftime("%Y-%m-%d %H:%M:%S") if start else None,
        "wall_seconds": (end - start) if (start is not None and end is not None) else None,
        "main_thread_work_seconds": work,
        "work_frames": frames,
        "worst_frame_ms": worst_ms,
        "steps": dict(sorted(steps.items(), key=lambda item: -item[1])),
        "groups": dict(sorted(groups.items(), key=lambda item: -item[1])),
        "details": dict(sorted(details.items(), key=lambda item: -item[1])),
    }


def default_log() -> Path | None:
    appdata = os.environ.get("APPDATA")
    if not appdata:
        return None
    path = Path(appdata) / "Godot" / "app_userdata" / "pingfighter" / "logs" / "godot.log"
    return path if path.exists() else None


def format_entry(path: Path, entry: dict, top: int) -> list[str]:
    wall = "?" if entry["wall_seconds"] is None else f"{entry['wall_seconds']:.0f}s"
    lines = [
        f"ENTRY_LOADING_LOG {path.name} start={entry['start_local']} stage={entry['stage']} "
        f"character={entry['character']} wall~{wall} main_thread_work={entry['main_thread_work_seconds']:.1f}s "
        f"frames={entry['work_frames']} worst_frame={entry['worst_frame_ms']:.0f}ms"
    ]
    for group, seconds in list(entry["groups"].items())[:top]:
        lines.append(f"    {seconds:6.2f}s  {group}")
    return lines


def self_test() -> None:
    import tempfile

    def sample(wall, labels):
        body = "; ".join([f"wall={wall:.3f}"] + [f"{name} avg={avg}us max={mx}us n={n}" for name, avg, mx, n in labels])
        return f"[BattlePerf-Samples] stage=1 char=smasher weather= | {body} | tail"

    lines = [
        "Godot Engine v4.6.2.stable.official",
        sample(100.0, [("process.frame.total", 900, 1200, 10)]),
        sample(102.0, [
            ("process.intro.boot_warmup_batch.step_17_to_17", 20000, 30000, 50),
            ("process.intro.boot_warmup_batch_detail.step_17_to_17.17_stage_runtime_resources.04_perk_overlay.overlay.fusion", 20000, 30000, 30),
            ("process.intro.boot_warmup_batch_detail.step_17_to_17.17_stage_runtime_resources.10_lingpet_runtime.lingpet.icons", 20000, 30000, 20),
        ]),
        sample(104.0, [
            ("process.intro.boot_warmup_batch.step_02_to_02", 10000, 40000, 10),
            ("process.intro.boot_warmup_batch_detail.step_02_to_02.02_texture_resources.sub_05", 10000, 40000, 10),
        ]),
        sample(106.0, [("process.frame.total", 900, 1200, 10)]),
        sample(108.0, [("process.intro.boot_warmup_batch.step_17_to_17", 1000, 1000, 1)]),
    ]
    with tempfile.TemporaryDirectory() as folder:
        path = Path(folder) / "godot.log"
        path.write_text("\n".join(lines) + "\n", encoding="utf-8")
        found = entries(read_windows(path))
    assert len(found) == 2, found
    first = found[0]
    assert abs(first["wall_seconds"] - 4.0) < 1e-9, first["wall_seconds"]
    assert abs(first["main_thread_work_seconds"] - 1.1) < 1e-9, first["main_thread_work_seconds"]
    assert first["work_frames"] == 60, first["work_frames"]
    assert abs(first["worst_frame_ms"] - 40.0) < 1e-9
    assert list(first["groups"]) == [
        "17_stage_runtime_resources.04_perk_overlay",
        "17_stage_runtime_resources.10_lingpet_runtime",
        "02_texture_resources",
    ], first["groups"]
    assert abs(first["groups"]["17_stage_runtime_resources.04_perk_overlay"] - 0.6) < 1e-9
    assert detail_group("13_modules_update_runtime") == "13_modules_update_runtime"
    print("analyze_entry_loading_log self-test: ok")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("logs", nargs="*", type=Path, help="godot.log files (default: latest play log)")
    parser.add_argument("--top", type=int, default=8, help="contributor groups per entry")
    parser.add_argument("--json", action="store_true", help="print JSON instead of text")
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args()
    if args.self_test:
        self_test()
        return 0
    paths = args.logs or ([default_log()] if default_log() else [])
    if not paths:
        print("analyze_entry_loading_log: no log given and no default play log found", file=sys.stderr)
        return 2
    report = []
    for path in paths:
        found = entries(read_windows(path))
        report.append({"log": str(path), "entries": found})
        if not args.json:
            if not found:
                print(f"ENTRY_LOADING_LOG {path.name} entries=0 (BattlePerf samples off or no battle entry)")
            for entry in found:
                print("\n".join(format_entry(path, entry, args.top)))
    if args.json:
        json.dump(report, sys.stdout, ensure_ascii=False, indent=1)
        print()
    return 0


if __name__ == "__main__":
    sys.exit(main())
