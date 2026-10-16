#!/usr/bin/env python3
"""Read BattlePerf live-log snapshots. Standard library only; all costs are us.

Timing window averages are averaged without n weighting, except retained HUD
per-frame statistics. Counters are unitless. Missing observations stay null.
Residuals subtract window maxima, which need not belong to the same frame; label
attribution is association within a window, not a causal frame reconstruction.
"""
from __future__ import annotations

import argparse
from bisect import bisect_right
from collections import defaultdict
from dataclasses import dataclass, field
import hashlib
import json
import math
import os
from pathlib import Path
import re
import statistics
import sys

META_LABELS = (
    "draw.scene.tower_reward_pick", "draw.scene.tower_fullscreen_map",
    "physics.update_driver.scoreboard_result", "physics.frame_flow.victory_highlight",
    "draw.scene.reward_external_modal", "process.frame.stage_transition_loading",
    "process.frame.intro", "35.tower_ascent_flow",
)
DOUBLING_US = 27_776
STOP_US = 60_000
MIN_N = 100
SHELL = "process.shell.delta"
SCORE = "physics.score_event.match_flow.controller"
CAPTURE = "process.frame.combat_capture"
RECORD = "physics.score_event.victory_highlight_record"
PROMOTION = "process.frame.victory_highlight_promotion"
PREWARM = "process.frame.result_texture_prewarm"
SAMPLE_RE = re.compile(r"^\[BattlePerf-Samples\]\s+stage=(\d+)\s+char=(\S+)[^|]*\|\s*(.*)$")
LABEL_RE = re.compile(r"([A-Za-z0-9_.]+)\s+avg=(\d+(?:\.\d+)?)us\s+max=(\d+)us\s+n=(\d+)")
COUNTER_RE = re.compile(r"([A-Za-z0-9_.]+)\s+sum=(-?\d+)\s+max=(-?\d+)\s+n=(\d+)")
WALL_RE = re.compile(r"wall=(\d+(?:\.\d+)?)")
CONTENTION_AXES = ("external_cpu_peak_cores", "disk_bytes_sec", "gpu_engine_pct")
CONTENTION_CPU_CORES = 4.0
RETAINED = "draw.pillar.retained."


class ParseError(ValueError):
    pass


@dataclass(frozen=True)
class Sample:
    avg: float
    max: int
    n: int


@dataclass(frozen=True)
class CounterSample:
    sum: int
    max: int
    n: int


@dataclass
class Window:
    line: int
    session: int
    stage: int
    character: str
    labels: dict[str, Sample]
    counters: dict[str, CounterSample] = field(default_factory=dict)
    wall: float | None = None
    external_cpu_pct: float | None = None
    external_cpu_cores: float | None = None
    logical_processors: list[int] = field(default_factory=list)
    cpu_coverage_seconds: float = 0.0
    contention_axes: dict = field(default_factory=dict)
    contention_thresholds: dict = field(default_factory=dict)

    def contention_triggers(self):
        legacy = ["external_cpu_cores"] if self.external_cpu_cores is not None and self.external_cpu_cores >= CONTENTION_CPU_CORES else []
        return legacy + [axis for axis in CONTENTION_AXES if self.contention_axes.get(axis) is not None
                and self.contention_thresholds.get(axis) is not None
                and self.contention_axes[axis] >= self.contention_thresholds[axis]]

    def reported_contention_axes(self):
        # Keep raw observations on the Window for future calibration. Only
        # calibrated axes are admitted to the report's contention decision.
        return {axis: self.contention_axes.get(axis) if self.contention_thresholds.get(axis) is not None else None
                for axis in CONTENTION_AXES}

    def contention(self):
        if self.contention_triggers():
            return "CONTENDED"
        if self.external_cpu_cores is not None:
            return "NON_CONTENDED"
        if all(self.contention_axes.get(axis) is not None and self.contention_thresholds.get(axis) is not None
               for axis in CONTENTION_AXES):
            return "NON_CONTENDED"
        return "UNOBSERVED"

    def value(self, label, field="max"):
        sample = self.labels.get(label)
        return getattr(sample, field) if sample and sample.n > 0 else None

    def exclusion(self):
        pf = self.labels.get("00.playfield_frame_total")
        if pf is None:
            return "missing_playfield"
        if pf.n < MIN_N:
            return "low_n"
        if any((self.value(label) or 0) > 1000 for label in META_LABELS):
            return "meta"
        return None

    def residual(self):
        values = [self.value(k) for k in (SHELL, "process.shell.total", "physics.shell.total", "draw.shell.total")]
        return values[0] - sum(values[1:]) if all(v is not None for v in values) else None


def mean(values):
    values = [v for v in values if v is not None]
    return statistics.fmean(values) if values else None


def median(values):
    values = [v for v in values if v is not None]
    return statistics.median(values) if values else None


def maximum(values):
    values = [v for v in values if v is not None]
    return max(values) if values else None


def read_log(path, contention_policy=None):
    path = Path(path)
    windows, loadouts, receipts, sessions, unknown_labels = [], [], [], [], []
    boot_markers = []
    session = 0
    digest = hashlib.sha256()
    size = 0
    with path.open("rb") as stream:
        for number, raw in enumerate(stream, 1):
            digest.update(raw)
            size += len(raw)
            line = raw.decode("utf-8", errors="replace").strip().lstrip("\ufeff")
            if line.startswith("Godot Engine "):
                session += 1
                sessions.append({"session": session, "line": number, "godot": line, "renderer_device": None})
            elif re.match(r"^(Vulkan|OpenGL|Direct3D|Metal)\b", line):
                if not sessions:
                    sessions.append({"session": session, "line": number, "godot": None, "renderer_device": None})
                sessions[-1]["renderer_device"] = line
            elif line.startswith("[BattlePerf-Boot]"):
                try:
                    entries = [token.split("=", 1) for token in line[len("[BattlePerf-Boot]"):].split()]
                    fields = dict(entries)
                    if len(fields) != len(entries) or not fields["phase"]:
                        raise ValueError("duplicate/missing boot field")
                    wall = float(fields["wall"])
                    ticks = int(fields["ticks_usec"]) if "ticks_usec" in fields else None
                    owner = int(fields["owner"]) if "owner" in fields else None
                    if not math.isfinite(wall) or wall < 0 or (ticks is not None and ticks < 0) or (owner is not None and owner < 0):
                        raise ValueError("invalid boot clock/owner")
                except (ValueError, KeyError) as exc:
                    raise ParseError(f"{path}:{number}: invalid boot marker") from exc
                boot_markers.append({"line": number, "session": session, "phase": fields["phase"],
                                     "wall": wall, "ticks_usec": ticks, "owner": owner})
            elif line.startswith("[BattlePerf-Samples]"):
                match = SAMPLE_RE.fullmatch(line)
                if not match:
                    raise ParseError(f"{path}:{number}: malformed sample header")
                body = match[3].split(" | ", 1)[0]
                labels, counters = {}, {}
                wall = None
                for entry in body.split(";"):
                    entry = entry.strip()
                    timestamp = WALL_RE.fullmatch(entry)
                    if timestamp and math.isfinite(float(timestamp[1])):
                        if wall is not None:
                            raise ParseError(f"{path}:{number}: duplicate wall timestamp")
                        wall = float(timestamp[1])
                        continue
                    timing = LABEL_RE.fullmatch(entry)
                    counter = COUNTER_RE.fullmatch(entry)
                    parsed = timing or counter
                    if not parsed:
                        unknown_labels.append({"code": "UNKNOWN_LABEL", "line": number, "session": session,
                                               "stage": int(match[1]), "character": match[2], "entry": entry})
                        continue
                    if parsed[1] in labels or parsed[1] in counters:
                        raise ParseError(f"{path}:{number}: duplicate sample label")
                    if timing:
                        avg = float(timing[2])
                        if not math.isfinite(avg):
                            raise ParseError(f"{path}:{number}: non-finite sample")
                        labels[timing[1]] = Sample(avg, int(timing[3]), int(timing[4]))
                    else:
                        counters[counter[1]] = CounterSample(*(int(counter[i]) for i in (2, 3, 4)))
                windows.append(Window(number, session, int(match[1]), match[2], labels, counters, wall))
            else:
                for prefix, target in (("[BattlePerf-Loadout]", loadouts), ("[ResultTexturePrewarm]", receipts)):
                    if line.startswith(prefix):
                        try:
                            payload = json.loads(line[len(prefix):].strip())
                        except ValueError as exc:
                            raise ParseError(f"{path}:{number}: malformed {prefix} JSON") from exc
                        if not isinstance(payload, dict):
                            raise ParseError(f"{path}:{number}: {prefix} must contain an object")
                        if target is receipts:
                            count = payload.get("threaded_requests")
                            if not isinstance(payload.get("phase"), str) or (count is not None and (type(count) is not int or count < 0)):
                                raise ParseError(f"{path}:{number}: invalid prewarm receipt")
                        target.append({"line": number, "session": session, "data": payload})
                        break
    if not (windows or sessions or loadouts or receipts or boot_markers):
        raise ParseError(f"{path}: no recognizable Godot / BattlePerf records")
    contention = read_contention(path)
    align_contention(windows, contention["samples"])
    calibration_path = contention_policy or path.with_name(
        "baseline.contention_policy.json" if path.name == "baseline.log" else "contention_policy.json")
    contention["calibration"] = read_contention_policy(calibration_path)
    align_contention_axes(windows, contention["samples"], contention["calibration"]["thresholds"])
    return {"path": str(path.resolve()), "sha256": digest.hexdigest(), "bytes": size,
            "sessions": sessions, "windows": windows, "loadouts": loadouts, "receipts": receipts,
            "unknown_labels": unknown_labels, "contention": contention, "boot_markers": boot_markers}


def boot_summary(markers):
    pending, boots = {}, []

    def record(begin, end, reason=None):
        marker = begin or end
        seconds, wall_seconds, clock = None, None, None
        if begin and end:
            wall_seconds = end["wall"] - begin["wall"]
            if begin["ticks_usec"] is not None and end["ticks_usec"] is not None:
                clock = "ticks_usec"
                seconds = (end["ticks_usec"] - begin["ticks_usec"]) / 1_000_000
            else:
                clock, seconds = "wall", wall_seconds
            if seconds < 0:
                seconds, reason = None, "clock_reversed"
        boots.append({"session": marker["session"], "owner": marker["owner"],
                      "status": "OBSERVED" if seconds is not None else "UNOBSERVED", "reason": reason,
                      "boot_seconds": seconds, "clock": clock, "wall_seconds": wall_seconds,
                      "begin": begin, "first_battle_frame": end})

    for marker in markers:
        key = (marker["session"], marker["owner"])
        if marker["phase"] == "begin":
            if key in pending:
                record(pending.pop(key), None, "superseded_begin")
            pending[key] = marker
        elif marker["phase"] == "first_battle_frame":
            begin = pending.pop(key, None)
            record(begin, marker, None if begin else "missing_begin")
    for begin in pending.values():
        record(begin, None, "missing_first_battle_frame")
    boots.sort(key=lambda row: (row["begin"] or row["first_battle_frame"])["line"])
    observed = sum(row["status"] == "OBSERVED" for row in boots)
    return {"status": "OBSERVED" if observed else "UNOBSERVED", "marker_count": len(markers),
            "observed_boots": observed, "boots": boots}


def normalize_cpu_units(item, inherited_count=None):
    count = item.get("logical_processors", inherited_count)
    if count is not None and (type(count) is not int or count < 1):
        raise ValueError("invalid logical processor count")
    item["logical_processors"] = count
    for cores, pct in (("external_cpu_cores", "external_cpu_pct"),
                       ("external_cpu_peak_cores", "external_cpu_peak_pct")):
        if cores not in item:
            value = item.get(pct)
            item[cores] = value * count / 100 if value is not None and count is not None else None
        value = item[cores]
        if value is not None and (type(value) not in (int, float) or not math.isfinite(value) or value < 0):
            raise ValueError("invalid CPU seconds per second")
    item["cpu_units_status"] = "observed" if item["external_cpu_cores"] is not None else "unobserved_missing_cpu_units"


def read_contention(log_path):
    # Baseline copies must not accidentally consume the current run's sidecar.
    path = log_path.with_name("baseline.contention.jsonl" if log_path.name == "baseline.log" else "contention.jsonl")
    if not path.exists():
        return {"source": None, "samples": []}
    raw = path.read_bytes()
    samples = []
    for number, line in enumerate(raw.decode("utf-8-sig").splitlines(), 1):
        try:
            row = json.loads(line)
            start, end, cpu = (row[k] for k in ("start_wall", "wall", "external_cpu_pct"))
            if not all(type(v) in (int, float) and math.isfinite(v) for v in (start, end)) or end <= start:
                raise ValueError("invalid interval")
            if cpu is not None and (type(cpu) not in (int, float) or not math.isfinite(cpu) or not 0 <= cpu <= 100):
                raise ValueError("invalid external CPU percentage")
            for item in [row, *row.get("cpu_subsamples", []), *row.get("device_samples", [])]:
                if not isinstance(item, dict):
                    raise ValueError("invalid sub-sample object")
                normalize_cpu_units(item, row.get("logical_processors"))
                for key in (*CONTENTION_AXES, "disk_read_bytes_sec", "disk_write_bytes_sec", "external_cpu_pct"):
                    value = item.get(key)
                    if value is not None and (type(value) not in (int, float) or not math.isfinite(value) or value < 0):
                        raise ValueError("invalid contention axis")
                    if key in ("external_cpu_pct", "external_cpu_peak_pct") and value is not None and value > 100:
                        raise ValueError("invalid external CPU percentage")
                if item is not row and (not all(type(item.get(k)) in (int, float) and math.isfinite(item[k]) for k in ("start_wall", "wall"))
                                        or item["wall"] <= item["start_wall"]):
                    raise ValueError("invalid sub-sample interval")
            samples.append({**row, "line": number})
        except (ValueError, KeyError, TypeError) as exc:
            raise ParseError(f"{path}:{number}: invalid contention sample") from exc
    samples.sort(key=lambda r: r["start_wall"])
    if any(a["wall"] > b["start_wall"] + 1e-6 for a, b in zip(samples, samples[1:])):
        raise ParseError(f"{path}: overlapping contention intervals")
    return {"source": {"path": str(path.resolve()), "sha256": hashlib.sha256(raw).hexdigest(), "bytes": len(raw)},
            "samples": samples}


def read_contention_policy(path):
    if not Path(path).exists():
        return {"status": "UNOBSERVED", "thresholds": dict.fromkeys(CONTENTION_AXES), "source": None}
    raw = Path(path).read_bytes()
    data = json.loads(raw.decode("utf-8-sig"))
    if not isinstance(data, dict) or data.get("schema") not in (1, 2) or data.get("comparison") != ">=":
        raise ParseError("invalid contention calibration schema/comparison")
    thresholds = data.get("thresholds")
    if not isinstance(thresholds, dict):
        raise ParseError("invalid contention thresholds")
    for axis in CONTENTION_AXES:
        value = thresholds.get(axis)
        if value is not None and (type(value) not in (int, float) or not math.isfinite(value) or value < 0):
            raise ParseError("invalid contention threshold")
    return {**data, "thresholds": {axis: thresholds.get(axis) for axis in CONTENTION_AXES},
            "source": {"path": str(Path(path).resolve()), "sha256": hashlib.sha256(raw).hexdigest()}}


def align_contention_axes(windows, samples, thresholds):
    intervals = {axis: [] for axis in CONTENTION_AXES}
    for row in samples:
        for sample in row.get("cpu_subsamples", [row]):
            key = "external_cpu_cores" if "cpu_subsamples" in row else "external_cpu_peak_cores"
            value = sample.get(key)
            if "cpu_subsamples" in row and sample["wall"] - sample["start_wall"] > 0.4:
                value = None
            intervals["external_cpu_peak_cores"].append((sample["start_wall"], sample["wall"], value))
        for sample in row.get("device_samples", [row]):
            disk = sample.get("disk_bytes_sec")
            if "device_samples" in row:
                read, write = sample.get("disk_read_bytes_sec"), sample.get("disk_write_bytes_sec")
                disk = read + write if read is not None and write is not None else None
            for axis, value in (("disk_bytes_sec", disk), ("gpu_engine_pct", sample.get("gpu_engine_pct"))):
                intervals[axis].append((sample["start_wall"], sample["wall"], value))
    for axis, rows in intervals.items():
        rows.sort(key=lambda row: row[0])
        if any(a[1] > b[0] + 1e-6 for a, b in zip(rows, rows[1:])):
            raise ParseError(f"overlapping {axis} sub-samples")
        starts = [row[0] for row in rows]
        for w in windows:
            w.contention_thresholds = thresholds
            w.contention_axes[axis] = None
            if w.wall is None:
                continue
            start, end = w.wall - 2, w.wall
            index = max(0, bisect_right(starts, start) - 1)
            coverage, weighted, peaks = 0.0, 0.0, []
            while index < len(rows) and rows[index][0] < end:
                a, b, value = rows[index]
                overlap = max(0, min(end, b) - max(start, a))
                if value is not None and overlap > 0:
                    coverage += overlap
                    weighted += overlap * value
                    peaks.append(value)
                index += 1
            if coverage >= 2 - 1e-6:
                w.contention_axes[axis] = max(peaks) if axis == "external_cpu_peak_cores" else weighted / coverage


def align_contention(windows, samples):
    starts = [s["start_wall"] for s in samples]
    for w in windows:
        w.external_cpu_pct, w.cpu_coverage_seconds = None, 0.0
        w.external_cpu_cores, w.logical_processors = None, []
        if w.wall is None:
            continue
        # A sample line is the end of its two-second observation window. Use
        # interval overlap, not file order or nearest timestamps across gaps.
        begin, end = w.wall - 2.0, w.wall
        index = max(0, bisect_right(starts, begin) - 1)
        weighted = 0.0
        core_weighted, core_coverage = 0.0, 0.0
        while index < len(samples) and samples[index]["start_wall"] < end:
            sample = samples[index]
            overlap = max(0.0, min(end, sample["wall"]) - max(begin, sample["start_wall"]))
            if sample["external_cpu_pct"] is not None:
                w.cpu_coverage_seconds += overlap
                weighted += overlap * sample["external_cpu_pct"]
            if sample.get("external_cpu_cores") is not None:
                core_coverage += overlap
                core_weighted += overlap * sample["external_cpu_cores"]
            if overlap > 0 and sample.get("logical_processors") is not None:
                w.logical_processors = sorted(set(w.logical_processors + [sample["logical_processors"]]))
            index += 1
        if w.cpu_coverage_seconds >= 2.0 - 1e-6:
            w.external_cpu_pct = weighted / w.cpu_coverage_seconds
        if core_coverage >= 2.0 - 1e-6:
            w.external_cpu_cores = core_weighted / core_coverage


def label_summary(windows, label):
    observations = [w.labels[label] for w in windows if w.value(label) is not None]
    return {"label": label, "windows": len(observations), "avg_us": mean(s.avg for s in observations),
            "max_us": maximum(s.max for s in observations)}


def doubling(windows):
    observed = [w for w in windows if w.value(SHELL) is not None]
    count = sum(w.value(SHELL) >= DOUBLING_US for w in observed)
    return {"windows": len(windows), "doubling": count if observed else None,
            "doubling_pct": 100 * count / len(windows) if windows and len(observed) == len(windows) else None,
            "missing_shell": len(windows) - len(observed),
            "stop_windows": sum(w.value(SHELL) >= STOP_US for w in observed) if observed else None}


def canonical_summary(windows):
    valid = [w for w in windows if w.exclusion() is None]
    return {**doubling(valid), "sample_windows": len(windows),
            "low_n_windows": sum(w.exclusion() == "low_n" for w in windows),
            "missing_playfield_windows": sum(w.exclusion() == "missing_playfield" for w in windows),
            "meta_windows": sum(w.exclusion() == "meta" for w in windows),
            "flow_avg_us": mean(w.value("physics.update_driver.flow_update", "avg") for w in valid),
            "playfield_avg_us": mean(w.value("draw.scene.playfield", "avg") for w in valid)}


def retained_hud_summary(windows):
    valid = [w for w in windows if w.exclusion() is None]
    result = {"windows": len(valid)}
    for suffix, key in (("inline_frames", "inline"), ("static_redraws", "static")):
        observed = [w.counters[RETAINED + suffix] for w in valid
                    if RETAINED + suffix in w.counters and w.counters[RETAINED + suffix].n > 0]
        frames = sum(s.n for s in observed)
        total = sum(s.sum for s in observed) if observed else None
        result.update({key + "_windows": len(observed), key + "_n": frames,
                       key + "_sum": total, key + "_max": maximum(s.max for s in observed),
                       key + "_per_frame": total / frames if frames else None})
    # Production records both costs once per HUD frame, including zero costs.
    # Pair within each window; absent/n=0 or mismatched denominators cannot be
    # borrowed from another window or silently treated as zero.
    pairs = []
    mismatched = 0
    for w in valid:
        total, submit = (w.labels.get(RETAINED + suffix) for suffix in ("total", "submit"))
        if total and submit and total.n > 0 and submit.n > 0:
            if total.n == submit.n:
                pairs.append((total, submit))
            else:
                mismatched += 1
    frames = sum(total.n for total, _ in pairs)
    result.update({"cost_windows": len(pairs), "cost_frames": frames, "cost_mismatched_windows": mismatched,
                   "retained_total_submit_avg_us": sum((total.avg + submit.avg) * total.n
                                                        for total, submit in pairs) / frames if frames else None})
    return result


def canonical_pair(windows):
    valid = [w for w in windows if w.exclusion() is None]
    return {**canonical_summary(windows),
            "non_contended": canonical_summary([w for w in windows if w.contention() == "NON_CONTENDED"]),
            "contended_windows": sum(w.contention() == "CONTENDED" for w in valid),
            "cpu_unobserved_windows": sum(w.contention() == "UNOBSERVED" for w in valid)}


def policy_admission(log):
    aligned = sum(w.contention() != "UNOBSERVED" for w in log["windows"])
    verified = log["contention"]["source"] is not None and aligned > 0
    return {"contention": "VERIFIED" if verified else "UNVERIFIED",
            "population": "NON_CONTENDED" if verified else "ALL", "aligned_windows": aligned}


def policy_prewarm_summary(log, population):
    if population == "ALL":
        return receipt_summary(log)
    # Receipts are emitted before the sample flush that contains their work.
    # Never borrow an earlier window or cross a Godot session boundary.
    windows = log["windows"]
    lines = [w.line for w in windows]
    admitted = []
    for receipt in log["receipts"]:
        pos = bisect_right(lines, receipt["line"])
        if pos < len(windows) and windows[pos].session == receipt["session"] and windows[pos].contention() == "NON_CONTENDED":
            admitted.append(receipt)
    result = receipt_summary({**log, "receipts": admitted})
    # Find the actual first canonical window before applying CPU admission.
    # Filtering windows first would silently substitute a later cheap prewarm.
    all_first = receipt_summary(log)["first_valid_windows"]
    clean_lines = {w.line for w in windows if w.contention() == "NON_CONTENDED"}
    result["first_valid_windows"] = [r for r in all_first if r["window_line"] in clean_lines or r["window_line"] is None]
    return result


def warning_summary(log):
    return {"UNKNOWN_LABEL": len(log["unknown_labels"]), "items": log["unknown_labels"]}


def score_summary(windows):
    scored = [w for w in windows if w.value(SCORE) is not None]
    children = sorted({k for w in scored for k in w.labels if k.startswith(CAPTURE + ".")})
    return {**doubling(scored), "lines": [w.line for w in scored],
            "residual_max_median_us": median(w.residual() for w in scored),
            "residual_observed_windows": sum(w.residual() is not None for w in scored),
            "combat_capture": label_summary(scored, CAPTURE),
            "combat_capture_children": [label_summary(scored, k) for k in children],
            "victory_highlight_record": label_summary(scored, RECORD),
            "victory_highlight_promotion": label_summary(scored, PROMOTION)}


def warm_label(label):
    return any(word in label.lower() for word in ("boot", "intro", "prewarm"))


def attribution_label(label):
    return not (label in ("draw.scene.playfield", "draw.scene.pillar") or warm_label(label) or "total" in label or any(token in label for token in
                ("shell", "frame_controller", "update_driver", "frame_flow", "callback", "battle_scene")))


def draw_label(label):
    return bool(re.match(r"^(draw\.|\d+\.|actors\.|stage\d+\.pillar\.)", label))


def winners(windows, draw_only=False):
    selected = defaultdict(list)
    unobserved = 0
    for window in windows:
        eligible = [(s.max, k) for k, s in window.labels.items()
                    if s.n > 0 and attribution_label(k) and (not draw_only or draw_label(k))]
        if not eligible:
            unobserved += 1
            continue
        # Lexical tie break is deterministic; exactly one winner per window.
        value, key = sorted(eligible, key=lambda pair: (-pair[0], pair[1]))[0]
        selected[key].append(value)
    return {"unobserved_windows": unobserved, "labels": sorted(
        ({"label": k, "windows": len(v), "mean_max_us": mean(v)} for k, v in selected.items()),
        key=lambda row: (-row["windows"], -row["mean_max_us"], row["label"]))}


def max_medians(windows):
    return {"windows": len(windows), "shell_us": median(w.value(SHELL) for w in windows),
            "residual_us": median(w.residual() for w in windows),
            "draw_us": median(w.value("draw.shell.total") for w in windows),
            "physics_us": median(w.value("physics.shell.total") for w in windows)}


def group_windows(windows):
    groups = defaultdict(list)
    for window in windows:
        groups[(window.stage, window.character)].append(window)
    return groups


def historical_windows(windows, exclude_score):
    """Audit the handoff's older arithmetic; NEVER used by canonical/policy."""
    return [w for w in windows if "00.playfield_frame_total" in w.labels
            and w.labels["00.playfield_frame_total"].n >= MIN_N
            and (not exclude_score or w.value(SCORE) is None)]


def historical_summary(windows):
    rows = []
    for (stage, character), group in sorted(group_windows(windows).items()):
        for exclude_score in (False, True):
            selected = historical_windows(group, exclude_score)
            labels = [label_summary(selected, k) for k in ("physics.player_control.controller", "physics.ball.controller")]
            # Historical hand arithmetic diluted present-label avg sums over ALL
            # selected windows, including windows where the label was absent.
            # Preserve that diagnostic explicitly, alongside observation coverage.
            # Entirely absent labels remain null, and this is not a policy input.
            contributions = [row["avg_us"] * row["windows"] / len(selected)
                             if row["windows"] and selected else None for row in labels]
            rows.append({"stage": stage, "character": character,
                         "scope": "n100_no_score_including_meta" if exclude_score else "n100_including_meta_and_score",
                         **doubling(selected), "controller_labels": labels,
                         "historical_controller_sum_us": sum(contributions) if all(v is not None for v in contributions) else None})
    return rows


def attribution(windows):
    rows = []
    for (stage, character), group in sorted(group_windows(windows).items()):
        valid = [w for w in group if w.exclusion() is None and w.value(SHELL) is not None]
        doubled = [w for w in valid if w.value(SHELL) >= DOUBLING_US]
        normal = [w for w in valid if w.value(SHELL) < DOUBLING_US]
        rows.append({"stage": stage, "character": character, "all_labels": winners(doubled),
                     "draw_labels": winners(doubled, True), "doubling_max_medians": max_medians(doubled),
                     "normal_max_medians": max_medians(normal)})
    return rows


def receipt_summary(log):
    receipts = log["receipts"]
    scores = [r for r in receipts if r["data"].get("phase") == "score"]
    loading = [r for r in receipts if r["data"].get("phase", "").startswith("loading:")]
    valid = defaultdict(list)
    for window in log["windows"]:
        if window.exclusion() is None:
            valid[(window.session, window.character, window.stage)].append(window)
    lines = {key: [w.line for w in rows] for key, rows in valid.items()}
    first_windows = []
    for index, receipt in enumerate(loading):
        phase = receipt["data"]["phase"]
        parts = phase.split(":")
        if len(parts) < 3 or not parts[2].isdigit():
            raise ParseError(f"invalid loading key at line {receipt['line']}: {phase}")
        key = (receipt["session"], parts[1], int(parts[2]))
        candidates = valid.get(key, [])
        pos = bisect_right(lines.get(key, []), receipt["line"])
        window = candidates[pos] if pos < len(candidates) else None
        # Never assign a later loading entry's window to an unobserved entry.
        next_line = loading[index + 1]["line"] if index + 1 < len(loading) else math.inf
        if window is not None and window.line >= next_line:
            window = None
        first_windows.append({"loading_key": phase, "receipt_line": receipt["line"],
                              "session": receipt["session"], "window_line": window.line if window else None,
                              "prewarm_max_us": window.value(PREWARM) if window else None})
    counts = [r["data"].get("threaded_requests") for r in scores]
    return {"loading_keys": sorted({r["data"]["phase"] for r in loading}),
            "score_receipts": len(scores), "score_threaded_observed": sum(c is not None for c in counts),
            "score_threaded_positive": sum(c > 0 for c in counts if c is not None) if any(c is not None for c in counts) else None,
            "score_threaded_positive_receipts": [r for r in scores if (r["data"].get("threaded_requests") or 0) > 0],
            "first_valid_windows": first_windows, "receipts": receipts}


def baseline_delta(current, baseline, historical=False):
    select = lambda log: historical_windows(log["windows"], True) if historical else [w for w in log["windows"] if w.exclusion() is None]
    a = group_windows(select(current))
    b = group_windows(select(baseline))
    result = []
    for key in sorted(a.keys() & b.keys()):
        labels = {k for w in a[key] for k in w.labels} & {k for w in b[key] for k in w.labels}
        rows = []
        for label in labels:
            if warm_label(label):
                continue
            now, old = label_summary(a[key], label), label_summary(b[key], label)
            if min(now["windows"], old["windows"]) < 50:
                continue
            now_avg = now["avg_us"] * now["windows"] / len(a[key]) if historical else now["avg_us"]
            old_avg = old["avg_us"] * old["windows"] / len(b[key]) if historical else old["avg_us"]
            delta = now_avg - old_avg
            rows.append({"label": label, "current_windows": now["windows"], "baseline_windows": old["windows"],
                         "current_scope_windows": len(a[key]), "baseline_scope_windows": len(b[key]),
                         "current_avg_us": now_avg, "baseline_avg_us": old_avg,
                         "delta_us": delta, "flag": "REGRESSION?" if delta >= 300 else ""})
        result.append({"stage": key[0], "character": key[1],
                       "labels": sorted(rows, key=lambda r: (-r["delta_us"], r["label"]))})
    return result


def policy_metric(rule, log, report):
    metric = rule["metric"]
    if metric == "score_threaded_positive":
        receipts = report["policy_prewarm"]
        value = receipts["score_threaded_positive"]
        # A known violation still fails even when other receipts are missing.
        if value == 0 and receipts["score_threaded_observed"] != receipts["score_receipts"]:
            return None
        return value
    if metric == "first_prewarm_max_us":
        values = [r["prewarm_max_us"] for r in report["policy_prewarm"]["first_valid_windows"]]
        observed = maximum(values)
        if any(v is None for v in values) and (observed is None or observed < rule["limit"]):
            return None
        return observed
    windows = log["windows"]
    if report["policy_admission"]["population"] == "NON_CONTENDED":
        windows = [w for w in windows if w.contention() == "NON_CONTENDED"]
    if rule.get("scope") == "score":
        windows = [w for w in windows if w.value(SCORE) is not None]
    else:
        windows = [w for w in windows if w.exclusion() is None]
    if "stage" in rule:
        windows = [w for w in windows if w.stage == rule["stage"]]
    if "character" in rule:
        windows = [w for w in windows if w.character == rule["character"]]
    if metric == "doubling_pct":
        return doubling(windows)["doubling_pct"]
    if metric == "prefix_max_us":
        return maximum(s.max for w in windows for k, s in w.labels.items() if k.startswith(rule["prefix"]) and s.n > 0)
    if metric == "label_max_us":
        return maximum(w.value(rule["label"]) for w in windows)
    if metric == "label_avg_us":
        return mean(w.value(rule["label"], "avg") for w in windows)
    if metric == "paired_avg_sum_us":
        # Both owners must be observed in the SAME window; absent is never zero.
        return mean(sum(w.value(k, "avg") for k in rule["labels"])
                    for w in windows if all(w.value(k, "avg") is not None for k in rule["labels"]))
    raise ParseError(f"unknown policy metric: {metric}")


def evaluate_policy(policy, log, report):
    if not isinstance(policy, dict) or policy.get("schema") != 1 or not policy.get("policies"):
        raise ParseError("policy must have schema=1 and nonempty policies")
    result = []
    for item in policy["policies"]:
        if not item.get("checks"):
            raise ParseError("policy checks cannot be empty")
        checks = []
        for rule in item["checks"]:
            if rule.get("scope", "canonical") not in ("canonical", "score"):
                raise ParseError("invalid policy window scope")
            op, limit = rule["op"], rule["limit"]
            if op not in ("<", "<=", "==") or type(limit) not in (int, float) or not math.isfinite(limit):
                raise ParseError("invalid policy operator/limit")
            value = policy_metric(rule, log, report)
            passed = value is not None and {"<": value < limit, "<=": value <= limit, "==": value == limit}[op]
            checks.append({**rule, "value": value, "status": "UNOBSERVED" if value is None else "PASS" if passed else "FAIL"})
        states = {c["status"] for c in checks}
        status = "FAIL" if "FAIL" in states else "UNOBSERVED" if "UNOBSERVED" in states else "PASS"
        result.append({"id": item["id"], "status": status, "checks": checks})
    return result


def analyze(log, policy, baseline=None):
    windows = log["windows"]
    admission = policy_admission(log)
    groups = group_windows(windows)
    stages = defaultdict(list)
    for window in windows:
        stages[window.stage].append(window)
    characters = {w.character for w in windows}
    stage_ids = set(stages)
    for entry in log["loadouts"]:
        character, stage = entry["data"].get("character"), entry["data"].get("stage")
        if isinstance(character, str) and character:
            characters.add(character)
        if type(stage) is int:
            stage_ids.add(stage)
    result = {"schema": 1, "source": {k: log[k] for k in ("path", "sha256", "bytes")},
              "boot": boot_summary(log["boot_markers"]),
              "identity": {"sessions": log["sessions"], "characters": sorted(characters),
                           "stages": sorted(stage_ids), "loadouts": log["loadouts"]},
              "method": {"minimum_playfield_n": MIN_N, "doubling_us": DOUBLING_US, "meta_max_exclusive_us": 1000,
                         "meta_labels": list(META_LABELS), "averaging": "unweighted observed-window avg",
                         "residual": "process.shell.delta max - process.shell.total max - physics.shell.total max - draw.shell.total max; not same-frame timing",
                         "attribution": "window association; maximum label, lexical tie break; not causality"},
              "canonical_by_stage": [{"stage": k, **canonical_pair(v)} for k, v in sorted(stages.items())],
              "canonical_by_character": [{"stage": s, "character": c, **canonical_pair(v)} for (s, c), v in sorted(groups.items())],
              "contention": {"source": log["contention"]["source"], "calibration": log["contention"]["calibration"],
                             "cpu_threshold_cores": CONTENTION_CPU_CORES,
                             "windows": [{"line": w.line, "session": w.session, "stage": w.stage, "character": w.character,
                                          "wall": w.wall, "external_cpu_pct": w.external_cpu_pct,
                                          "external_cpu_cores": w.external_cpu_cores, "logical_processors": w.logical_processors,
                                          "coverage_seconds": w.cpu_coverage_seconds, "status": w.contention(),
                                          **w.reported_contention_axes(), "triggers": w.contention_triggers(),
                                          "canonical": w.exclusion() is None} for w in windows]},
              "policy_admission": admission,
              "policy_prewarm": policy_prewarm_summary(log, admission["population"]),
              "retained_hud_by_stage": [{"stage": k, **retained_hud_summary(v)} for k, v in sorted(stages.items())],
              "warnings": warning_summary(log),
              "score": score_summary(windows), "prewarm": receipt_summary(log), "attribution": attribution(windows),
              "baseline": None, "delta": [], "historical_delta": [], "historical_by_character": historical_summary(windows)}
    result["method"]["boot"] = (
        "BattlePerf-Boot begin -> first_battle_frame in log order, paired by session and owner. "
        "Seconds = ticks_usec difference / 1,000,000 when both ticks exist; otherwise wall difference. "
        "Wall delta and both original markers are retained. Missing/reversed pairs remain UNOBSERVED. "
        "Measures scene-ready begin to first battle frame, not process launch. Independent of CPU admission and policy.")
    result["method"]["contention"] = (
        "wall is UTC Unix window-end seconds. Align [wall-2, wall] to sidecar intervals; CPU takes the maximum "
        "over overlapping 200ms sub-samples, disk/GPU use duration-weighted averages; require full 2-second coverage per axis. "
        "external_cpu_cores >=4.0 always marks CONTENDED. Legacy percent requires recorded logical_processors for conversion; missing count is UNOBSERVED. A calibration file adds any observed CPU 200ms peak cores/disk Bps/GPU "
        "engine sum >= its threshold. Legacy percent-only CPU calibration is ignored; disk/GPU thresholds remain valid. "
        "Below-threshold CPU cores admits NON_CONTENDED unless a calibrated axis exceeds its limit; "
        "without CPU cores, NON_CONTENDED requires all three calibrated axes observed below their limits. "
        "With at least one aligned window, policy uses NON_CONTENDED only (CONTENTION=VERIFIED); "
        "score receipts use the next same-session sample and first-prewarm never substitutes a later window. "
        "No classifiable windows falls back to ALL policy windows/receipts (CONTENTION=UNVERIFIED), "
        "retaining canonical/score scope filters. Historical, attribution and delta remain all-window diagnostics.")
    result["method"]["retained_hud"] = (
        "Canonical combat windows only. Unitless ratios: sum(counter.sum) / sum(counter.n), using observed HUD frames, "
        "not playfield n. Cost: sum((retained.total avg + retained.submit avg) * n) / sum(n), paired within windows "
        "with equal positive n. Missing/n=0 excluded, coverage shown; zero with positive n is observed. "
        "Counters never enter timing attribution, delta or policy.")
    result["method"]["historical"] = (
        "Handoff crosscheck only, not canonical or policy: n>=100, meta INCLUDED; with/without score windows. "
        "Historical controller sum and delta divide present-label avg sums by ALL scope windows (absent labels dilute). "
        "Entirely absent labels remain UNOBSERVED; observed counts are exposed. Historical delta excludes score windows.")
    if baseline:
        result["baseline"] = {k: baseline[k] for k in ("path", "sha256", "bytes")}
        result["baseline"]["warnings"] = warning_summary(baseline)
        result["baseline"]["contention_source"] = baseline["contention"]["source"]
        result["delta"] = baseline_delta(log, baseline)
        result["historical_delta"] = baseline_delta(log, baseline, historical=True)
    result["policy"] = evaluate_policy(policy, log, result)
    result["exit_code"] = int(any(row["status"] == "FAIL" for row in result["policy"]))
    return result


def format_value(value):
    if value is None:
        return "UNOBSERVED"
    if isinstance(value, float):
        return f"{value:.2f}"
    return str(value)


def table(title, rows, keys):
    lines = ["", title, " | ".join(keys), " | ".join("---" for _ in keys)]
    lines.extend(" | ".join(format_value(row.get(k)) for k in keys) for row in rows)
    if not rows:
        lines.append("UNOBSERVED")
    return lines


def render_text(report):
    calibration_source = report["contention"]["calibration"]["source"]
    calibration_path = calibration_source["path"] if calibration_source else "UNOBSERVED (external_cpu_cores >=4.0 default)"
    lines = [f"Live play report: {report['source']['path']}", f"SHA256 {report['source']['sha256']}",
             f"Contention calibration file: {calibration_path}",
             "Costs: us. Averages: unweighted observed windows except retained HUD. Missing: UNOBSERVED.",
             report["method"]["residual"], report["method"]["attribution"]]
    lines += table("부트 시간 (초): begin → first_battle_frame", [
        {**row, "boot_seconds": f"{row['boot_seconds']:.6f}" if row["boot_seconds"] is not None else None,
         "reason": row["reason"] or "",
         "begin_line": row["begin"]["line"] if row["begin"] else None,
         "first_frame_line": row["first_battle_frame"]["line"] if row["first_battle_frame"] else None}
        for row in report["boot"]["boots"]],
        ("session", "owner", "boot_seconds", "clock", "status", "begin_line", "first_frame_line", "reason"))
    lines.append(report["method"]["boot"])
    lines += table("Session identity", report["identity"]["sessions"], ("session", "godot", "renderer_device"))
    lines.append(f"Characters={report['identity']['characters']} stages={report['identity']['stages']}")
    lines.append("Loadout entries (all original keys retained):")
    lines.extend(json.dumps(row, ensure_ascii=False, sort_keys=True) for row in report["identity"]["loadouts"])
    keys = ("stage", "windows", "doubling", "doubling_pct", "flow_avg_us", "playfield_avg_us", "low_n_windows", "missing_playfield_windows", "meta_windows", "stop_windows", "missing_shell")
    def population_rows(rows):
        return [item for row in rows for item in
                ({**row, "population": "ALL"},
                 {**row, **row["non_contended"], "population": "NON_CONTENDED",
                  "contended_windows": 0, "cpu_unobserved_windows": 0})]
    lines += table("Canonical by stage", population_rows(report["canonical_by_stage"]), ("population", *keys, "contended_windows", "cpu_unobserved_windows"))
    lines += table("Canonical by stage / character", population_rows(report["canonical_by_character"]), ("population", "character", *keys))
    lines.append(report["method"]["contention"])
    lines.append("Contention source: " + json.dumps(report["contention"]["source"]))
    lines.append("Contention calibration: " + json.dumps(report["contention"]["calibration"], ensure_ascii=False))
    lines += table("간섭 세 축 / 외부 CPU% (2초 창)", [{**r, "외부 CPU%": r["external_cpu_pct"]} for r in report["contention"]["windows"]],
                   ("line", "session", "stage", "character", "wall", "external_cpu_cores", "logical_processors", "외부 CPU%", *CONTENTION_AXES, "triggers", "status", "canonical"))
    lines += table("리테인드 HUD 계수", report["retained_hud_by_stage"],
                   ("stage", "windows", "inline_windows", "inline_n", "inline_sum", "inline_max", "inline_per_frame",
                    "static_windows", "static_n", "static_sum", "static_max", "static_per_frame",
                    "cost_windows", "cost_frames", "retained_total_submit_avg_us", "cost_mismatched_windows"))
    lines.append(report["method"]["retained_hud"])
    for source, warnings in [("current", report["warnings"]),
                             *([("baseline", report["baseline"]["warnings"])] if report["baseline"] else [])]:
        lines.append(f"Warnings ({source}): UNKNOWN_LABEL={warnings['UNKNOWN_LABEL']}")
        if warnings["items"]:
            lines += table(f"UNKNOWN_LABEL ({source}; skipped entries)", warnings["items"],
                           ("line", "session", "stage", "character", "entry"))
    lines.append(report["method"]["historical"])
    lines += table("Historical handoff crosscheck (NOT canonical / policy)", report["historical_by_character"],
                   ("stage", "character", "scope", "windows", "doubling", "doubling_pct", "historical_controller_sum_us"))
    for row in report["historical_by_character"]:
        lines += table(f"Historical observation coverage S{row['stage']} {row['character']} {row['scope']}", row["controller_labels"],
                       ("label", "windows", "avg_us"))
    score = report["score"]
    lines += table("Score windows (all score-event windows, including meta / n<100)", [score],
                   ("windows", "doubling", "doubling_pct", "residual_max_median_us", "residual_observed_windows", "missing_shell"))
    lines += table("Score capture / record / promotion", [score["combat_capture"], *score["combat_capture_children"],
                   score["victory_highlight_record"], score["victory_highlight_promotion"]], ("label", "windows", "avg_us", "max_us"))
    prewarm = report["prewarm"]
    lines += table("Prewarm score receipts", [prewarm], ("score_receipts", "score_threaded_observed", "score_threaded_positive"))
    lines.append("Loading keys: " + json.dumps(prewarm["loading_keys"]))
    lines += table("First valid window per loading entry", prewarm["first_valid_windows"],
                   ("session", "loading_key", "receipt_line", "window_line", "prewarm_max_us"))
    for row in report["attribution"]:
        title = f"S{row['stage']} {row['character']}"
        for category in ("all_labels", "draw_labels"):
            lines += table(title + " doubling winners: " + category, row[category]["labels"], ("label", "windows", "mean_max_us"))
            lines.append(f"Unattributed windows: {row[category]['unobserved_windows']}")
        lines += table(title + " window-max medians", [{"kind": k, **row[k]} for k in ("doubling_max_medians", "normal_max_medians")],
                       ("kind", "windows", "shell_us", "residual_us", "draw_us", "physics_us"))
    if report["baseline"]:
        lines.append("Baseline: " + json.dumps(report["baseline"]))
    for row in report["delta"]:
        lines += table(f"S{row['stage']} {row['character']} label delta (current - baseline)", row["labels"],
                       ("label", "baseline_windows", "current_windows", "baseline_avg_us", "current_avg_us", "delta_us", "flag"))
    for row in report["historical_delta"]:
        lines += table(f"Historical handoff delta S{row['stage']} {row['character']} (NOT canonical / policy)", row["labels"],
                       ("label", "baseline_windows", "current_windows", "baseline_scope_windows", "current_scope_windows",
                        "baseline_avg_us", "current_avg_us", "delta_us", "flag"))
    admission = report["policy_admission"]
    lines.append(f"\nPolicy decisions: CONTENTION={admission['contention']} population={admission['population']} aligned_windows={admission['aligned_windows']}")
    for row in report["policy"]:
        lines += table(f"POLICY {row['id']} {row['status']}", row["checks"], ("id", "value", "op", "limit", "status"))
    return "\n".join(lines) + "\n"


def default_log():
    return Path(os.environ.get("APPDATA", str(Path.home() / "AppData" / "Roaming"))) / "Godot/app_userdata/pingfighter/logs/godot.log"


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("log", nargs="?", type=Path, default=default_log())
    parser.add_argument("--baseline", type=Path)
    parser.add_argument("--contention-policy", type=Path, help="calibrated multi-axis thresholds; absent means UNOBSERVED")
    parser.add_argument("--policy", type=Path, default=Path(__file__).with_name("live_play_policy.json"))
    parser.add_argument("--json", action="store_true", help="print the complete report as JSON")
    parser.add_argument("--output-json", type=Path, help="also save JSON (must differ from every input)")
    parser.add_argument("--output-text", type=Path, help="also save text (must differ from every input)")
    args = parser.parse_args(argv)
    try:
        inputs = {p.resolve() for p in (args.log, args.baseline, args.policy, args.contention_policy) if p}
        inputs.update(p.with_name("baseline.contention_policy.json" if p.name == "baseline.log" else "contention_policy.json").resolve()
                      for p in (args.log, args.baseline) if p)
        inputs.update(p.with_name("baseline.contention.jsonl" if p.name == "baseline.log" else "contention.jsonl").resolve()
                      for p in (args.log, args.baseline) if p)
        outputs = [p.resolve() for p in (args.output_json, args.output_text) if p]
        aliases_input = any(dst.exists() and src.exists() and dst.samefile(src) for dst in outputs for src in inputs)
        if inputs.intersection(outputs) or aliases_input or len(set(outputs)) != len(outputs):
            raise ParseError("report outputs must be distinct from inputs and each other")
        policy = json.loads(args.policy.read_text(encoding="utf-8-sig"))
        report = analyze(read_log(args.log, args.contention_policy), policy, read_log(args.baseline) if args.baseline else None)
        encoded = json.dumps(report, ensure_ascii=False, indent=2, allow_nan=False) + "\n"
        rendered = render_text(report)
        if args.output_json:
            args.output_json.write_text(encoded, encoding="utf-8")
        if args.output_text:
            args.output_text.write_text(rendered, encoding="utf-8")
        print(encoded if args.json else rendered, end="")
        return report["exit_code"]
    except (OSError, ValueError, KeyError, TypeError) as exc:
        print(f"LIVE_PLAY_PARSE_ERROR: {exc}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    sys.exit(main())
