"""Keep monotonic boundary time, engine delta and censored slice logs distinct."""
import argparse
import csv
import hashlib
import io
import json
import math
import re
from collections import defaultdict
from pathlib import Path


def metrics(values):
    values = sorted(values)
    def percentile(p):
        return values[max(0, math.ceil(len(values) * p) - 1)] / 1000 if values else None
    return {"n": len(values), "total_ms": sum(values) / 1000,
            "p50_ms": percentile(.5), "p95_ms": percentile(.95), "max_ms": percentile(1)}


def historical(path):
    raw = path.read_bytes()
    lines = raw.decode("utf-8-sig").splitlines()
    snapshots = [json.loads(line.split("__LIVE_GATE_JSON=", 1)[1]) for line in lines if "__LIVE_GATE_JSON=" in line]
    if len(snapshots) != 1:
        raise ValueError("expected exactly one preserved LiveGate snapshot")
    snapshot = snapshots[0]
    boundaries = snapshot["boundaries"]
    def elapsed(start, end):
        return (boundaries[end]["mono_usec"] - boundaries[start]["mono_usec"]) / 1000
    slice_re = re.compile(r"\[BootWarmup-Slice\].*elapsed=([\d.]+)ms")
    all_slices = []
    initial_slices = []
    boot_windows = []
    reached_playfield = False
    sample_re = re.compile(r"([^ ;|]+) avg=([\d.]+)us max=(\d+)us n=(\d+)")
    for line_no, line in enumerate(lines, 1):
        if "[BattlePerf-Samples]" in line:
            samples = {key: (float(avg), int(peak), int(n)) for key, avg, peak, n in sample_re.findall(line)}
            if "00.playfield_frame_total" in samples:
                reached_playfield = True
            if not reached_playfield and any(key.startswith("process.intro.boot_warmup") for key in samples):
                boot_windows.append((line_no, samples))
        match = slice_re.search(line)
        if match:
            all_slices.append(round(float(match[1]) * 1000))
            if not reached_playfield:
                initial_slices.append(round(float(match[1]) * 1000))
    shell = {}
    for key in ["process.shell.delta", "process.shell.total", "physics.shell.total", "draw.shell.total", "process.intro.boot_warmup_step"]:
        samples = [row[key] for _, row in boot_windows if key in row]
        shell[key] = {"n": sum(n for _, _, n in samples),
                      "approx_total_ms": sum(avg*n for avg, _, n in samples)/1000,
                      "max_ms": max((peak for _, peak, _ in samples), default=0)/1000}
    return {"sha256": hashlib.sha256(raw).hexdigest(), "source": str(path),
            "boundary_wall_ms": {"selection_to_warmup": elapsed("selection_confirm", "boot_warmup_finished"),
                                 "warmup_to_playable": elapsed("boot_warmup_finished", "battle_playable"),
                                 "selection_to_playable": elapsed("selection_confirm", "battle_playable")},
            "engine_populations": snapshot["populations"], "decision": snapshot["decision"],
            "slice_whole_log": metrics(all_slices), "slice_before_first_playfield": metrics(initial_slices),
            "boot_sample_windows": len(boot_windows), "boot_window_lines": [n for n, _ in boot_windows],
            "approx_boot_window_shell": shell,
            "caveat": "Slice lines are threshold-censored; shell sums use rounded averages in mixed sample windows, not exact frame attribution."}


def sections(text):
    result = {}
    for block in re.split(r"(?m)^\[([^\]]+)\]\s*$", text)[1:][::2]:
        result[block] = []
    current = None
    body = []
    for line in text.splitlines():
        if line.startswith("[") and line.endswith("]"):
            if current:
                result[current] = list(csv.DictReader(io.StringIO("\n".join(body)), delimiter="\t"))
            current, body = line[1:-1], []
        elif current and line.strip() and not line.startswith("#"):
            body.append(line)
    if current:
        result[current] = list(csv.DictReader(io.StringIO("\n".join(body)), delimiter="\t"))
    return result


def run_result(directory):
    result = json.loads((directory / "loading.json").read_text(encoding="utf-8-sig"))
    gate = result.get("live_gate", {})
    boundaries = gate.get("boundaries", {})
    start = boundaries.get("selection_confirm", {}).get("mono_usec", result["selection_confirm_poll_usec"])
    end = boundaries.get("boot_warmup_finished", {}).get("mono_usec", result["boot_warmup_finished_poll_usec"])
    if not isinstance(start, (int, float)) or not isinstance(end, (int, float)) or end <= start:
        raise ValueError("missing or unordered loading boundaries")
    output = {"directory": str(directory), "boundary_source": "live_gate" if boundaries else "poll",
              "warmup_wall_ms": (end-start)/1000, "engine_population": gate.get("populations", {}).get("selection_to_warmup"),
              "wall_frame_metrics": result["selection_to_warmup_frames"]}
    ring_path = directory / "frames.tsv"
    if ring_path.exists():
        frames = sections(ring_path.read_text(encoding="utf-8"))["frames"]
        # Complete intervals only, so start/end straddling frames do not leak.
        frames = [{k: int(v) for k, v in row.items()} for row in frames
                  if int(row["mono_usec"])-int(row["wall_usec"]) >= start and int(row["mono_usec"]) <= end]
        totals = {key: sum(row[key] for row in frames) for key in ["wall_usec","delta_usec","process_usec","draw_usec","phys_usec","phys_ticks"]}
        residual = totals["wall_usec"]-totals["process_usec"]-totals["draw_usec"]-totals["phys_usec"]
        output["ring"] = {"n":len(frames), "minimum_200_frames": len(frames)>=200,
                          "wall_metrics": metrics([row["wall_usec"] for row in frames]), "totals":totals,
                          "shell_residual_usec":residual,
                          "shell_residual_ratio":residual/totals["wall_usec"] if totals["wall_usec"] else None,
                          "caveat":"Residual is neutral engine/render/OS/pacing time; nested labels and worker times must not be added to shell totals."}
        event_path = directory / "events.tsv"
        if event_path.exists():
            events = list(csv.DictReader(io.StringIO(event_path.read_text()),delimiter="\t"))
            labels = defaultdict(list)
            frame_totals = defaultdict(lambda:defaultdict(int))
            frame_counts = defaultdict(lambda:defaultdict(int))
            for row in events:
                a,b = int(row["start_usec"]),int(row["end_usec"])
                if a < start or b > end:
                    continue
                label = row["label"]+(".worker" if row["worker"]=="1" else ".main")
                labels[label].append(b-a)
                for frame in frames:
                    lo,hi = frame["mono_usec"]-frame["wall_usec"],frame["mono_usec"]
                    overlap=max(0,min(b,hi)-max(a,lo))
                    if lo <= a < hi:
                        frame_counts[label][frame["frame_id"]]+=1
                    if overlap:
                        frame_totals[label][frame["frame_id"]]+=overlap
            output["event_labels"] = {label:{**metrics(values),"max_per_frame_ms":max(frame_totals[label].values(),default=0)/1000,
                                            "max_calls_per_frame":max(frame_counts[label].values(),default=0)}
                                      for label,values in labels.items()}
    return output


def self_test():
    assert metrics([1,2,3,4])["p50_ms"] == .002
    assert metrics([1,2,3,4])["p95_ms"] == .004
    assert metrics([])["max_ms"] is None
    assert sections("[frames]\na\tb\n1\t2\n\n[ticks]\nc\n3\n")["frames"] == [{"a":"1","b":"2"}]
    print("analyze_stutter_g_loading: self-test ok")


if __name__ == "__main__":
    parser=argparse.ArgumentParser()
    parser.add_argument("path",nargs="?",type=Path)
    parser.add_argument("--historic",action="store_true")
    parser.add_argument("--self-test",action="store_true")
    parser.add_argument("--output",type=Path)
    args=parser.parse_args()
    if args.self_test:
        self_test()
    else:
        result=historical(args.path) if args.historic else run_result(args.path)
        rendered=json.dumps(result,ensure_ascii=False,indent=2)
        if args.output:
            args.output.write_text(rendered+"\n",encoding="utf-8")
        else:
            print(rendered)
