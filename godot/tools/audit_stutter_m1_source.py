"""Read-only M1 source audit. This never certifies a performance/loadout gate.

The live log contains window aggregates. A label named ``build_snapshot`` is
not a serialized inventory, and an aggregate maximum cannot identify a frame.
Keep those distinctions machine-readable before constructing an M1 fixture.
"""

from __future__ import annotations

import argparse
import collections
import hashlib
import json
import pathlib
import re


TAG = re.compile(r"^\[([^]]+)\]")
STAGE = re.compile(r"\bstage=(\d+)\b")
SAMPLE = re.compile(r"(?:^|; )([^;]+?) avg=([\d.]+)us max=(\d+)us n=(\d+)")
SIZE = re.compile(r"actual_size=\((\d+),(\d+)\)")
TARGETS = ("physics.update_driver.flow_update", "draw.scene.playfield")


def audit(source: pathlib.Path) -> dict:
    tags: collections.Counter = collections.Counter()
    profiles: dict = {}
    stages: dict = {}
    json_candidates = []
    render_headers = []
    total_lines = 0
    digest = hashlib.sha256()
    # Stream the log; no Godot launch, source mutation, or full-log copy.
    with source.open("rb") as stream:
        for number, raw in enumerate(stream, 1):
            digest.update(raw)
            total_lines = number
            line = raw.decode("utf-8-sig" if number == 1 else "utf-8").strip()
            if line.startswith("Vulkan "):
                render_headers.append({"line": number, "text": line})
            tag = TAG.match(line)
            if tag:
                tags[tag[1]] += 1
            # Only actual JSON dictionaries are snapshot candidates. Timing
            # labels containing inventory/snapshot/skill never count as state.
            start = line.find("{")
            if start >= 0:
                try:
                    value = json.loads(line[start:])
                except (json.JSONDecodeError, ValueError):
                    value = None
                if isinstance(value, dict):
                    json_candidates.append({"line": number, "keys": sorted(value)})
            if line.startswith("[BattlePerf-Boundary]"):
                size = SIZE.search(line)
                mode = re.search(r"\bwindow=(\w+)", line)
                vsync = re.search(r"\bvsync=(\w+)", line)
                fps = re.search(r"\bmax_fps=(\d+)", line)
                tick = re.search(r"\bptick=(\d+)", line)
                key = (
                    tuple(map(int, size.groups())) if size else None,
                    mode[1] if mode else None, vsync[1] if vsync else None,
                    int(fps[1]) if fps else None, int(tick[1]) if tick else None,
                )
                if key not in profiles:
                    profiles[key] = {
                        "first_line": number, "window_count": 0, "size": key[0],
                        "window": key[1], "vsync": key[2], "max_fps": key[3],
                        "physics_ticks_per_second": key[4],
                    }
                profiles[key]["window_count"] += 1
            if not line.startswith("[BattlePerf-Samples]"):
                continue
            match = STAGE.search(line)
            if not match or " | " not in line:
                continue
            stage = int(match[1])
            row = stages.setdefault(stage, {"stage": stage, "sample_windows": 0, "labels": {}})
            row["sample_windows"] += 1
            samples = {m[1]: (float(m[2]), int(m[3]), int(m[4]))
                       for m in SAMPLE.finditer(line.split(" | ", 1)[1])}
            for label in TARGETS:
                if label not in samples or samples[label][2] <= 0:
                    continue
                average, maximum, count = samples[label]
                stats = row["labels"].setdefault(label, {
                    "windows": 0, "calls": 0, "rounded_total_usec": 0.0,
                    "max_window_mean_usec": 0.0, "max_window_mean_line": number,
                    "max_call_usec": 0,
                })
                stats["windows"] += 1
                stats["calls"] += count
                stats["rounded_total_usec"] += average * count
                if average > stats["max_window_mean_usec"]:
                    stats["max_window_mean_usec"] = average
                    stats["max_window_mean_line"] = number
                stats["max_call_usec"] = max(stats["max_call_usec"], maximum)
    for row in stages.values():
        for stats in row["labels"].values():
            stats["weighted_mean_usec"] = stats.pop("rounded_total_usec") / stats["calls"]
    return {
        "schema": 1, "source": str(source.resolve()), "source_sha256": digest.hexdigest(),
        "source_bytes": source.stat().st_size, "line_count": total_lines,
        "tag_counts": dict(sorted(tags.items())), "renderer_headers": render_headers,
        "display_profiles": list(profiles.values()),
        "serialized_json_candidates": json_candidates,
        "unfiltered_stage_statistics": [stages[key] for key in sorted(stages)],
        "statistic_population": "all logged windows; meta and external contention NOT excluded",
        "acceptance": "not_evaluated",
        "missing_evidence": [
            "stage-specific owned/equipped item IDs, rolls and slot state",
            "perk IDs/levels, fusion records and cumulative growth",
            "guardian loadout, active/passive skills and equipped player skills",
            "rally/input/skill replay or representative stimulus",
            "per-frame ring and same-frame game state",
            "exact live battle-window inclusion list and external-contention exclusion ranges",
        ],
        "notes": [
            "JSON candidates need semantic review; their presence is not a valid fixture.",
            "Window maxima do not reveal which frame or holding caused a spike.",
            "Unfiltered means and max_window_mean are diagnostics, not the handoff's 379-window baseline.",
            "Zero JSON candidates plus the tag inventory disproves extraction of a JSON loadout from this log.",
        ],
    }


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("log", type=pathlib.Path)
    parser.add_argument("--output", type=pathlib.Path, required=True)
    args = parser.parse_args()
    if args.output.resolve() == args.log.resolve():
        parser.error("output must not overwrite source evidence")
    result = audit(args.log)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print("M1_SOURCE_AUDIT written=%s sample_windows=%d json_candidates=%d acceptance=not_evaluated" % (
        args.output, result["tag_counts"].get("BattlePerf-Samples", 0),
        len(result["serialized_json_candidates"])))


if __name__ == "__main__":
    main()
