"""Materialize exact HEAD LFS assets and matching donor imports, never edit donor.

Only named resource paths are admitted; all writes stay inside this worktree.
Derived caches are ignored and source byte SHA is checked against the LFS oid.
"""
import argparse
import hashlib
import json
import pathlib
import re
import shutil
import subprocess

ROOT = pathlib.Path(__file__).resolve().parents[2]
PROJECT = ROOT / "godot"
DONOR = pathlib.Path("D:/main/bosspong/godot")
GIT = pathlib.Path(subprocess.check_output(["git", "rev-parse", "--git-common-dir"], cwd=ROOT, text=True).strip())
if not GIT.is_absolute():
    GIT = (ROOT / GIT).resolve()


def sha(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def reserve(size):
    flag = pathlib.Path("D:/tmp/stutter_audit_0902/LANE_BUSY.flag")
    if flag.exists():
        raise RuntimeError("Foreign measurement lane: cache admission stopped")
    if shutil.disk_usage(ROOT).free - size < 80 * 1024**3:
        raise RuntimeError("80 GiB reserve would be crossed")


def prepare(relative):
    relative = relative.removeprefix("res://").removeprefix("godot/")
    target = (PROJECT / relative).resolve()
    if not target.is_relative_to(PROJECT) or ".godot" in target.relative_to(PROJECT).parts:
        raise ValueError(relative)
    if not target.is_file():
        return {"path": relative, "status": "missing_source"}
    raw = target.read_bytes() if target.stat().st_size < 256 else b""
    oid = re.search(rb"oid sha256:([0-9a-f]{64})", raw)
    if oid:
        digest = oid[1].decode()
        source = GIT / "lfs/objects" / digest[:2] / digest[2:4] / digest
        if not source.is_file():
            source = DONOR / relative
        if not source.is_file() or sha(source) != digest:
            return {"path": relative, "status": "no_hash_matched_source"}
        reserve(source.stat().st_size)
        shutil.copyfile(source, target)
    sidecar = pathlib.Path(str(target) + ".import")
    origin = DONOR / relative
    origin_import = pathlib.Path(str(origin) + ".import")
    copied = []
    if sidecar.is_file() and origin_import.is_file() and origin.is_file():
        text = sidecar.read_text(encoding="utf-8-sig")
        if text == origin_import.read_text(encoding="utf-8-sig") and sha(target) == sha(origin):
            for path in re.findall(r'"(res://\.godot/imported/[^"\n]+)"', text):
                name = path.removeprefix("res://")
                src, dst = DONOR / name, PROJECT / name
                if src.is_file() and not dst.exists():
                    reserve(src.stat().st_size)
                    dst.parent.mkdir(parents=True, exist_ok=True)
                    shutil.copyfile(src, dst)
                    if sha(src) != sha(dst):
                        raise RuntimeError("Cache byte verification failed")
                    copied.append(name)
    return {"path": relative, "sha256": sha(target), "imports": copied, "status": "prepared"}


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("paths", nargs="*")
    parser.add_argument("--preloads", action="store_true")
    parser.add_argument("--errors", action="store_true")
    parser.add_argument("--baseline-ref", default="")
    parser.add_argument("--audit-materializations", action="store_true")
    parser.add_argument("--log", default=".godot/ember_top_bar_cache.json")
    args = parser.parse_args()
    if args.audit_materializations:
        status = subprocess.check_output(["git", "status", "--porcelain", "-z", "--", "godot/assets"], cwd=ROOT).decode().split("\0")
        paths = [row[3:] for row in status if row.startswith(" M ")]
        rows = []
        for path in paths:
            blob = subprocess.check_output(["git", "show", "HEAD:" + path], cwd=ROOT)
            oid = re.search(rb"oid sha256:([0-9a-f]{64})", blob) if len(blob) < 256 else None
            expected = oid[1].decode() if oid else hashlib.sha256(blob).hexdigest()
            actual = sha(ROOT / path)
            rows.append({"path": path, "expected": expected, "actual": actual, "equal": actual == expected})
        output = ROOT / "docs/qa_evidence/ember_top_bar_chrome_stage_b/materialization_preservation.json"
        output.write_text(json.dumps(rows, indent=2) + "\n")
        invalid = [r["path"] for r in rows if not r["equal"]]
        print("MATERIALIZED_ASSET_AUDIT", len(rows), "identical", len(rows)-len(invalid), "invalid", invalid)
        raise SystemExit(bool(invalid))
    if args.baseline_ref:
        names = ["scoreboard_top_mini_renderer.gd", "scoreboard_top_mini_normal_renderer.gd", "scoreboard_top_mini_deuce_renderer.gd", "ember_top_mini_row_renderer.gd"]
        out = PROJECT / ".godot/ember_b_baseline"
        out.mkdir(parents=True, exist_ok=True)
        for name in names:
            text = subprocess.check_output(["git", "show", args.baseline_ref + ":godot/scripts/hud/" + name], cwd=ROOT).decode("utf-8")
            for dependency in names[1:]:
                text = text.replace("res://scripts/hud/" + dependency, "res://.godot/ember_b_baseline/" + dependency)
            (out / name).write_text(text, encoding="utf-8")
        print("EMBER_PRE_B_REFERENCE", args.baseline_ref, "files=4 dependency-path-redirection-only")
        raise SystemExit(0)
    paths = set(args.paths)
    if args.errors:
        for log in (PROJECT / ".godot").glob("ember_b*.log"):
            raw = log.read_bytes()
            encoding = "utf-16" if raw.startswith(b"\xff\xfe") else "utf-8-sig"
            content = raw.decode(encoding, errors="replace").replace("\r", "").replace("\n", "")
            paths.update(re.findall(r'res://(assets/[^"\']+?\.(?:png|ttf|otf|wav|mp3|ogg))', content))
    if args.preloads:
        for script in PROJECT.rglob("*.gd"):
            if ".godot" not in script.parts:
                paths.update(re.findall(r'preload\(\s*"(res://[^"\n]+)"', script.read_text(encoding="utf-8-sig")))
        paths = {p for p in paths if not p.endswith((".gd", ".gdshader", ".tscn", ".tres"))}
    result = [prepare(p) for p in sorted(paths)]
    output = PROJECT / args.log
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(json.dumps(result, indent=2), encoding="utf-8")
    print("EMBER_CACHE", len(result), "paths", sum(len(r.get("imports", [])) for r in result), "imports", "missing", [r["path"] for r in result if r["status"] != "prepared"])
