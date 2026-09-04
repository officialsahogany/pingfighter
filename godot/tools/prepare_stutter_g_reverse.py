"""Prepare, but never apply, a 16-path E-rev1 reverse on the current candidate.

Three-way merge preserves post-E changes. Conflicts fail closed and are emitted
as review artifacts; this tool never replaces runtime files or edits the index.
"""
import argparse
import difflib
import hashlib
import json
import re
import subprocess
import tempfile
from pathlib import Path


def git(repo, *args, required=True):
    completed = subprocess.run(["git", "-c", f"safe.directory={repo.as_posix()}", "-C", str(repo), *args], capture_output=True)
    if required and completed.returncode:
        raise RuntimeError(completed.stderr.decode("utf-8", errors="replace"))
    return completed


def prepare(repo, output):
    revision = "bd89c816c"
    paths = git(repo, "diff-tree", "--no-commit-id", "--name-only", "-r", revision).stdout.decode().splitlines()
    if len(paths) != 16:
        raise ValueError("E revision must contain exactly 16 paths")
    output.mkdir(parents=True, exist_ok=True)
    patch = []
    manifest = []
    conflicts = []
    for path in paths:
        current_path = repo / path
        current_raw = current_path.read_bytes() if current_path.exists() else b""
        current = current_raw.replace(b"\r\n", b"\n")
        before_result = git(repo, "show", f"{revision}^:{path}", required=False)
        after = git(repo, "show", f"{revision}:{path}").stdout
        before = before_result.stdout if before_result.returncode == 0 else b""
        with tempfile.TemporaryDirectory(prefix="stutter_g_reverse_") as scratch:
            names = [Path(scratch) / name for name in ["current", "e_after", "e_before"]]
            for name, body in zip(names, [current, after, before]):
                name.write_bytes(body)
            merged = git(repo, "merge-file", "-p", *map(str, names), required=False)
        replacement = merged.stdout
        # Reviewed post-E overlap: preserve the newer F ring arm; remove only E
        # lookahead / batch harvesting and their G timing brackets. Any other
        # conflict remains a blocker, never a blanket "ours/theirs" resolution.
        if merged.returncode:
            conflict_pattern = rb"(?m)^<<<<<<< [^\n]+\n(.*?)^=======\n(.*?)^>>>>>>> [^\n]+\n"
            blocks = list(re.finditer(conflict_pattern, replacement, re.S))
            if len(blocks) == 1 and not blocks[0][2].strip():
                ours = blocks[0][1]
                chosen = None
                if path.endswith("battle_boot_warmup_controller.gd") and ours.startswith(b"\t\tif not made_progress:\n") and b"LoadingDiagnostic.finish(9, diagnostic_started)" in ours:
                    chosen = b""
                elif path.endswith("project_resource_loader.gd") and ours.startswith(b"\tfunc harvest_batch(") and b"LoadingDiagnostic.finish(1, started, true)" in ours:
                    chosen = b""
                elif path.endswith("battle_frame_flow_controller.gd") and ours.startswith(b'\tif perf_logger != null and perf_logger.has_method("arm_frame_ring_for_battle"):\n') and b'"finish_loading_frame_pacing"' in ours:
                    chosen = b"\n".join(ours.split(b"\n")[:2]) + b"\n"
                if chosen is not None:
                    replacement = replacement[:blocks[0].start()] + chosen + replacement[blocks[0].end():]
        if b"<<<<<<< " in replacement or merged.returncode > 1:
            artifact = output / (path.replace("/", "__") + ".conflict")
            artifact.write_bytes(replacement)
            conflicts.append(path)
            continue
        manifest.append({"path": path, "keep_sha256": hashlib.sha256(current_raw).hexdigest(),
                         "removed_sha256": hashlib.sha256(replacement).hexdigest(),
                         "removed_exists": bool(replacement) or before_result.returncode == 0})
        patch.extend(difflib.unified_diff(current.decode("utf-8").splitlines(keepends=True),
                                        replacement.decode("utf-8").splitlines(keepends=True),
                                        fromfile="a/"+path,
                                        tofile="b/"+path if replacement or before_result.returncode == 0 else "/dev/null"))
    (output / "manifest.json").write_text(json.dumps({"base": git(repo,"rev-parse","HEAD").stdout.decode().strip(),
                                                    "revision": revision,"paths":manifest,"conflicts":conflicts},indent=2)+"\n",encoding="utf-8")
    if conflicts:
        print("STUTTER_G_REVERSE_CONFLICTS " + ", ".join(conflicts))
        return 1
    (output / "e_removed.patch").write_bytes("".join(patch).encode("utf-8"))
    print(f"STUTTER_G_REVERSE_READY paths={len(paths)} output={output}")
    return 0


if __name__ == "__main__":
    parser=argparse.ArgumentParser()
    parser.add_argument("repo",type=Path)
    parser.add_argument("output",type=Path)
    args=parser.parse_args()
    raise SystemExit(prepare(args.repo.resolve(),args.output.resolve()))
