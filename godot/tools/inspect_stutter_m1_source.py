"""Verify committed M1 sources and explicitly pin native engine metadata.

The underlying strict source_exact verdict is preserved. Only UID sidecars
and native PNG/WAV import settings for already verified tracked sources may
receive separate metadata admission; arbitrary untracked source is rejected.
"""
import argparse
import hashlib
import json
import pathlib
import re

from inspect_stutter_s57_gate import audit
from prepare_stutter_m1_cache import check_environment


def pin_generated_metadata(receipt, gate):
    files = {row["path"]: row for row in receipt["files"]}
    paths = sorted(set(receipt["preserved_generated_uid_sidecars"] + receipt["untracked_foreign_paths"]))
    pinned, rejected = [], []
    for name in paths:
        check_environment()
        path = gate / name
        data = path.read_bytes()
        kind = None
        if name.endswith((".gd.uid", ".gdshader.uid")) and name[:-4] in files:
            if re.fullmatch(rb"uid://[a-z0-9]+\s*", data):
                kind = "engine_uid"
        elif name.endswith((".png.import", ".wav.import")) and name[:-7] in files:
            source = "res://" + name[:-7].removeprefix("godot/")
            text = data.decode("utf-8").replace("\r\n", "\n")
            declared = re.findall(r'^source_file="([^"]+)"$', text, re.MULTILINE)
            importer = re.findall(r'^importer="([^"]+)"$', text, re.MULTILINE)
            expected_importer = "texture" if name.endswith(".png.import") else "wav"
            if declared == [source] and importer == [expected_importer]:
                kind = "engine_native_import"
        if kind is None:
            rejected.append(name)
            continue
        stat = path.stat()
        pinned.append({"path": name, "sha256": hashlib.sha256(data).hexdigest(),
                       "file_size": stat.st_size, "file_mtime_utc_ticks": stat.st_mtime_ns // 100 + 621355968000000000,
                       "current": "pinned_generated_metadata", "expected": "generated_metadata", "kind": kind})
    receipt["pinned_generated_metadata"] = pinned
    receipt["untracked_rejected_paths"] = rejected
    receipt["source_admitted_with_pinned_metadata"] = (
        receipt["gate_head_stable"] and receipt["gate_head"] == receipt["expected_head"]
        and not (receipt["changed_during_audit"] or receipt["staged_paths"] or receipt["tracked_overlay_paths"]
                 or receipt["expected_difference_paths"] or rejected)
    )
    receipt["files"].extend(pinned)
    return receipt


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--gate", type=pathlib.Path, required=True)
    parser.add_argument("--expected-head", required=True)
    parser.add_argument("--output", type=pathlib.Path, required=True)
    args = parser.parse_args()
    if args.output.exists():
        parser.error("Refusing to overwrite an earlier source receipt")
    check_environment(True)
    original_read = pathlib.Path.read_bytes
    def guarded_read(path):
        check_environment()
        return original_read(path)
    pathlib.Path.read_bytes = guarded_read
    try:
        result = pin_generated_metadata(audit(args.gate, args.expected_head), args.gate)
    finally:
        pathlib.Path.read_bytes = original_read
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")
    print("M1_SOURCE_END strict_exact=%s admitted=%s tracked=%d pinned=%d rejected=%d" % (
        result["source_exact"], result["source_admitted_with_pinned_metadata"], result["tracked_godot_files"],
        len(result["pinned_generated_metadata"]), len(result["untracked_rejected_paths"])))
    return 0 if result["source_admitted_with_pinned_metadata"] else 3


if __name__ == "__main__":
    raise SystemExit(main())
