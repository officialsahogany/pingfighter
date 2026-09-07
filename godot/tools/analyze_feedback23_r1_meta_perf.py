"""Summarize actual draw frames; never add maxima from different frames."""
from pathlib import Path
import argparse
import json
import math
import re


def summarize(path):
    data = json.loads(path.read_text(encoding="utf-8-sig"))
    wrapper_path = path.with_name("wrapper.json")
    wrapper = json.loads(wrapper_path.read_text(encoding="utf-8-sig")) if wrapper_path.exists() else {}
    result = []
    for row in data["rows"]:
        target = row["target"]
        cold = row["cold_frames"]
        warm = row["frames"]
        all_frames = cold + warm
        peak_index = max(range(len(all_frames)), key=lambda i: all_frames[i].get(target, 0))
        peak = all_frames[peak_index]
        values = sorted(frame.get(target, 0) for frame in warm)
        result.append({
            "case": data["case"], "size": row["size"], "source": str(path),
            "valid_draws": row["valid"], "native_exit": wrapper.get("native_exit"),
            "serious": wrapper.get("serious"), "companions": wrapper.get("start_companions", []),
            "first_ms": cold[0].get(target, 0) / 1000,
            "cold_max_ms": max(frame.get(target, 0) for frame in cold) / 1000,
            "warm_p95_ms": values[math.ceil(len(values) * .95) - 1] / 1000,
            "warm_max_ms": max(values) / 1000,
            "all_max_ms": peak[target] / 1000, "peak_index": peak_index,
            "frames_over_8ms": sum(frame.get(target, 0) > 8000 for frame in all_frames),
            "peak_frame_ms": {k: v / 1000 for k, v in peak.items()},
            "prepare_ms": row["prepare_usec"] / 1000,
            "prepare_leaves_ms": {k: v / 1000 for k, v in row.get("prepare_leaves", {}).items()},
            "construction_ms": row.get("construction_usec", 0) / 1000,
            "capture": str(path.with_name(row["capture"])),
        })
    return result


def live_windows(path):
    labels = ["draw.scene.tower_fullscreen_map", "draw.scene.tower_reward_pick",
              "draw.scene.reward_external_modal", "physics.victory_presentation.prepare_tower",
              "process.frame.defeat_chance_gems_continue"]
    result = {label: [] for label in labels}
    for number, line in enumerate(path.read_text(encoding="utf-8-sig").splitlines(), 1):
        if "[BattlePerf-Samples]" not in line:
            continue
        for label in labels:
            match = re.search(re.escape(label) + r" avg=([\d.]+)us max=(\d+)us n=(\d+)", line)
            if match:
                result[label].append({"line": number, "avg_ms": float(match[1])/1000,
                                      "max_ms": int(match[2])/1000, "n": int(match[3])})
    return result


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("root", type=Path)
    parser.add_argument("--live-log", type=Path)
    args = parser.parse_args()
    rows = []
    for path in sorted(args.root.rglob("measurements.json")):
        rows.extend(summarize(path))
    output = {"runs": rows}
    if args.live_log:
        output["live_windows"] = live_windows(args.live_log)
    (args.root / "summary.json").write_text(json.dumps(output, ensure_ascii=False, indent=2), encoding="utf-8")
    print("| Run | Case | Size | First ms | Warm p95 ms | Max ms | Wrapper |")
    print("|---|---|---|---:|---:|---:|---|")
    for row in rows:
        run = Path(row["source"]).parent.name
        wrapper = "GREEN" if row["native_exit"] == 0 and row["serious"] == 0 else "RED/unverified"
        print(f'| {run} | {row["case"]} | {row["size"][0]}x{row["size"][1]} | '
              f'{row["first_ms"]:.3f} | {row["warm_p95_ms"]:.3f} | {row["all_max_ms"]:.3f} | {wrapper} |')
