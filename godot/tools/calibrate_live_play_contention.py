"""Calibrate three-axis contention from copied clean/contended live-play logs."""
import argparse
import json
import math
from pathlib import Path
import sys

from analyze_live_play import CONTENTION_AXES, read_log


def calibrate(clean, contended):
    # The zero-clean-false-positive requirement covers every log window,
    # including meta/low-n windows that the performance policy later excludes.
    cohorts = {name: log["windows"]
               for name, log in (("clean", clean), ("contended", contended))}
    thresholds, axes = {}, {}
    for axis in CONTENTION_AXES:
        values = {name: [w.contention_axes[axis] for w in rows if w.contention_axes[axis] is not None]
                  for name, rows in cohorts.items()}
        complete = bool(values["clean"]) and len(values["clean"]) == len(cohorts["clean"])
        # For a >= gate this is the smallest representable float that admits
        # every clean observation, including its worst outlier. No rounding.
        threshold = math.nextafter(max(values["clean"]), math.inf) if complete else None
        if threshold is not None and not math.isfinite(threshold):
            threshold = None
        thresholds[axis] = threshold
        axes[axis] = {"clean_observed_windows": len(values["clean"]),
                      "contended_observed_windows": len(values["contended"]),
                      "clean_max": max(values["clean"], default=None),
                      "contended_max": max(values["contended"], default=None), "threshold": threshold}
    counts = {}
    for name, rows in cohorts.items():
        for w in rows:
            w.contention_thresholds = thresholds
        counts[name] = {"windows": len(rows), **{state: sum(w.contention() == state for w in rows)
                                               for state in ("CONTENDED", "NON_CONTENDED", "UNOBSERVED")}}
    complete = all(thresholds[a] is not None and axes[a]["contended_observed_windows"] == len(cohorts["contended"])
                   for a in CONTENTION_AXES) and bool(cohorts["contended"])
    # New axes add to the fixed CPU-seconds/second gate. A clean CPU exceedance
    # cannot be hidden by fitting larger new-axis thresholds.
    separable = counts["clean"]["CONTENDED"] == 0 and counts["contended"]["CONTENDED"] > 0
    status = "CALIBRATED" if complete and separable else "INSEPARABLE" if complete else "UNOBSERVED"
    return {"schema": 2, "status": status, "comparison": ">=", "thresholds": thresholds,
            "scope": "all BattlePerf windows, including meta/low-n; no outlier removal",
            "rule": "nextafter(clean axis maximum, +infinity); missing clean coverage has no threshold",
            "axes": axes, "cohorts": counts,
            "sources": {name: {"log": {k: log[k] for k in ("path", "sha256", "bytes")},
                                "contention": log["contention"]["source"]}
                        for name, log in (("clean", clean), ("contended", contended))}}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--clean", type=Path, required=True)
    parser.add_argument("--contended", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    inputs = [p for log in (args.clean, args.contended) for p in
              (log, log.with_name("contention.jsonl"), log.with_name("contention_policy.json"))]
    if any(args.output.resolve() == p.resolve() or (args.output.exists() and p.exists() and args.output.samefile(p)) for p in inputs):
        parser.error("output must not overwrite input evidence")
    result = calibrate(read_log(args.clean), read_log(args.contended))
    args.output.write_text(json.dumps(result, ensure_ascii=False, indent=2, allow_nan=False) + "\n", encoding="utf-8")
    code = 0 if result["status"] == "CALIBRATED" else 2
    print(f"LIVE_PLAY_CONTENTION_CALIBRATION exit={code} status={result['status']} output={args.output}")
    return code


if __name__ == "__main__":
    sys.exit(main())
