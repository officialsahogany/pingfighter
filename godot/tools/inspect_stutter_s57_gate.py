"""Read-only materialized Godot source audit; never updates a shared gate.

Compare with both the gate's current commit (foreign overlays) and the requested
BEFORE commit (source identity). Git status alone confuses hydrated LFS objects
and line endings with edits. Imported .godot payloads are outside this audit.
"""
import argparse
import hashlib
import io
import json
import subprocess
from collections import Counter
from datetime import datetime
from pathlib import Path


def git(root, *args):
    return subprocess.check_output(["git", "-C", str(root), *args])


def tree(root, ref):
    result = {}
    for entry in git(root, "ls-tree", "-rz", ref, "--", "godot").split(b"\0"):
        if entry:
            meta, name = entry.split(b"\t", 1)
            if meta.split()[1] == b"blob":
                result[name.decode("utf-8")] = meta.split()[2].decode()
    return result


def blob_oid(data):
    return hashlib.sha1(b"blob " + str(len(data)).encode() + b"\0" + data).hexdigest()


def match(data, oid, committed=None):
    if data is None:
        return "missing"
    if blob_oid(data) == oid:
        return "exact_blob"
    if b"\0" not in data and blob_oid(data.replace(b"\r\n", b"\n")) == oid:
        return "eol_only"
    if committed is not None:
        if committed.startswith(b"version https://git-lfs.github.com/spec/v1\n"):
            values = dict(line.split(" ", 1) for line in committed.decode().splitlines())
            if (values.get("oid") == "sha256:" + hashlib.sha256(data).hexdigest()
                    and int(values["size"]) == len(data)):
                return "exact_lfs_payload"
        if b"\0" not in data and data.replace(b"\r\n", b"\n") == committed.replace(b"\r\n", b"\n"):
            return "eol_only"
    return "mismatch"


def audit(gate, expected):
    current = git(gate, "rev-parse", "HEAD").decode().strip()
    expected = git(gate, "rev-parse", expected + "^{commit}").decode().strip()
    current_tree, expected_tree = tree(gate, current), tree(gate, expected)
    rows, unresolved, file_stats = [], [], {}
    # One file at a time: large raster/audio source assets are not retained.
    for name in sorted(current_tree.keys() | expected_tree.keys()):
        path = gate / name
        if path.is_file():
            stat = path.stat()
            file_stats[name] = (stat.st_size, stat.st_mtime_ns)
        data = path.read_bytes() if path.is_file() else None
        row = {"path": name, "sha256": hashlib.sha256(data).hexdigest() if data is not None else None}
        if data is not None:
            row["file_size"] = file_stats[name][0]
            row["file_mtime_utc_ticks"] = file_stats[name][1] // 100 + 621355968000000000
        for label, entries in (("current", current_tree), ("expected", expected_tree)):
            oid = entries.get(name)
            row[label + "_oid"] = oid
            row[label] = match(data, oid) if oid else ("extra" if data is not None else "absent")
            if oid and row[label] == "mismatch":
                unresolved.append((row, label, oid))
        rows.append(row)
        if len(rows) % 2000 == 0:
            print("S57_SOURCE_AUDIT_PROGRESS files=" + str(len(rows)), flush=True)
    # Pipe the full bounded request at once; alternating writes/reads can
    # deadlock Windows cat-file --batch buffering on a long source manifest.
    oids = list(dict.fromkeys(oid for _, _, oid in unresolved))
    objects = {}
    if oids:
        raw = subprocess.run(["git", "-C", str(gate), "cat-file", "--batch"],
                             input=("\n".join(oids) + "\n").encode(), stdout=subprocess.PIPE,
                             check=True).stdout
        stream = io.BytesIO(raw)
        for oid in oids:
            header = stream.readline().split()
            if header[:2] != [oid.encode(), b"blob"]:
                raise ValueError("Unexpected Git object header")
            objects[oid] = stream.read(int(header[2]))
            if stream.read(1) != b"\n":
                raise ValueError("Truncated Git object stream")
        for row, label, oid in unresolved:
            row[label] = match((gate / row["path"]).read_bytes(), oid, objects[oid])
    # Generated UID sidecars are listed separately, preserved, and never
    # silently deleted. Other untracked Godot files prevent source admission.
    untracked = [p.decode("utf-8") for p in git(gate, "ls-files", "--others",
                 "--exclude-standard", "-z", "--", "godot").split(b"\0") if p]
    sidecars = [p for p in untracked if p.endswith(".gd.uid") and p[:-4] in current_tree]
    foreign = [p for p in untracked if p not in sidecars]
    overlays = [r["path"] for r in rows if r["current"] in ("missing", "mismatch")]
    differences = [r["path"] for r in rows if r["expected"] in ("missing", "mismatch", "extra")]
    final_head = git(gate, "rev-parse", "HEAD").decode().strip()
    changed_during_audit = []
    for name, before in file_stats.items():
        path = gate / name
        after = path.stat() if path.is_file() else None
        if after is None or (after.st_size, after.st_mtime_ns) != before:
            changed_during_audit.append(name)
    # Compare the index to HEAD without invoking filters or refreshing stat data.
    staged = git(gate, "diff", "--cached", "--name-only").decode().splitlines()
    return {
        "schema": 1, "checked_kst": datetime.now().astimezone().isoformat(),
        "audit_tool_sha256": hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
        "gate": str(gate), "gate_head": current, "gate_head_after": final_head,
        "expected_head": expected, "gate_head_stable": current == final_head,
        "changed_during_audit": changed_during_audit,
        "staged_paths": staged, "tracked_godot_files": len(rows),
        "current_counts": dict(Counter(r["current"] for r in rows)),
        "expected_counts": dict(Counter(r["expected"] for r in rows)),
        "tracked_overlay_paths": overlays, "untracked_foreign_paths": foreign,
        "preserved_generated_uid_sidecars": sidecars,
        "expected_difference_paths": differences,
        "source_exact": current == final_head == expected and not (staged or differences or foreign or changed_during_audit),
        "godot_scope_free_of_overlays": current == final_head and not (staged or overlays or foreign or changed_during_audit),
        "files": rows,
        "limitations": ["A point-in-time read-only audit; repeat under your owned token before each set.",
                        "No cache import, cache hydration, gate update, process termination, or lane acquisition.",
                        "Files outside godot/ need a separate overlay audit before any gate HEAD update.",
                        "Imported cache payloads and ignored files are not verified."],
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--gate", type=Path, required=True)
    parser.add_argument("--expected-head", required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    if args.output.exists():
        parser.error("Refusing to overwrite an earlier source receipt")
    result = audit(args.gate.resolve(), args.expected_head)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2), encoding="utf-8")
    print(json.dumps({k: v for k, v in result.items() if k not in
                     ("files", "expected_difference_paths", "preserved_generated_uid_sidecars")}, indent=2))
    print("S57_SOURCE_AUDIT_END source_exact=" + str(result["source_exact"]).lower())
    return 0 if result["source_exact"] else 3


if __name__ == "__main__":
    raise SystemExit(main())
