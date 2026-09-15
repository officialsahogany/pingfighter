"""PW-4 selective HEAD resource hydration, without imports or full seeding.

Only literal preload/ext_resource references or engine-reported missing paths
are admitted. Donor sources and sidecars must match this HEAD; imports get a
copy SHA-256 check. All writes stay in this task's existing gate tree.
"""
import argparse
import hashlib
import json
from pathlib import Path
import re
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[2]
PROJECT = ROOT / "godot"
DONOR = Path("D:/main/bosspong/godot")
MAX_COPY = 6 * 1024**3


def digest(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--log", action="append", default=[])
    parser.add_argument("--preloads", action="store_true")
    parser.add_argument("paths", nargs="*")
    args = parser.parse_args()
    paths = set(args.paths)
    if args.preloads:
        for directory in ["scripts", "scenes"]:
            for source in (PROJECT / directory).rglob("*"):
                if source.suffix not in [".gd", ".tscn", ".tres"]:
                    continue
                text = source.read_text(encoding="utf-8-sig")
                paths.update(re.findall(r'(?:preload\(\s*|path=)"res://([^"\n]+)"', text))
    for log in args.log:
        raw = Path(log).read_bytes()
        text = raw.decode("utf-16" if raw.startswith(b"\xff\xfe") else "utf-8-sig", errors="replace")
        text = text.replace("\r", "").replace("\n", "")
        paths.update(re.findall(r'res://((?:assets|addons)/[^"\'<>\r\n]*?\.(?:png|webp|ttf|otf|wav|ogg|mp3|tres|res|json|gdshader))', text))
    paths = {p for p in paths if not p.startswith(".godot/") and not p.endswith((".gd", ".tscn", ".gdshader"))}
    common = Path(subprocess.check_output(["git", "rev-parse", "--git-common-dir"], cwd=ROOT, text=True).strip())
    if not common.is_absolute():
        common = (ROOT / common).resolve()
    copied_bytes = 0
    rows = []
    for relative in sorted(paths):
        target = (PROJECT / relative).resolve()
        if not target.is_relative_to(PROJECT):
            raise ValueError(relative)
        blob = subprocess.run(["git", "show", "HEAD:godot/" + relative], cwd=ROOT, capture_output=True)
        if blob.returncode:
            rows.append({"path": relative, "status": "absent_from_HEAD"})
            continue
        oid = re.search(rb"oid sha256:([0-9a-f]{64})", blob.stdout)
        donor = DONOR / relative
        source = None
        if oid:
            expected = oid[1].decode()
            source = common / "lfs/objects" / expected[:2] / expected[2:4] / expected
            if not source.is_file() or digest(source) != expected:
                source = donor
            if not source.is_file() or digest(source) != expected:
                rows.append({"path": relative, "status": "no_HEAD_source"})
                continue
            size = source.stat().st_size
        else:
            expected = hashlib.sha256(blob.stdout).hexdigest()
            size = len(blob.stdout)
        if not target.is_file() or digest(target) != expected:
            if copied_bytes + size > MAX_COPY or shutil.disk_usage(ROOT).free < size + 10 * 1024**3:
                raise RuntimeError("PW-4 selective resource budget exceeded")
            target.parent.mkdir(parents=True, exist_ok=True)
            if source:
                shutil.copyfile(source, target)
            else:
                target.write_bytes(blob.stdout)
            if digest(target) != expected:
                raise RuntimeError("source copy hash mismatch")
            copied_bytes += size
        side = subprocess.run(["git", "show", "HEAD:godot/" + relative + ".import"], cwd=ROOT, capture_output=True)
        imports = []
        if side.returncode == 0:
            sidecar = Path(str(target) + ".import")
            sidecar.write_bytes(side.stdout)
            donor_side = Path(str(donor) + ".import")
            if donor.is_file() and digest(donor) == expected and donor_side.is_file() and donor_side.read_bytes().replace(b"\r\n", b"\n") == side.stdout.replace(b"\r\n", b"\n"):
                for name in set(re.findall(r'"res://(\.godot/imported/[^"\n]+)"', side.stdout.decode("utf-8-sig"))):
                    src, dst = DONOR / name, PROJECT / name
                    if not src.is_file():
                        continue
                    if not dst.is_file() or digest(dst) != digest(src):
                        size = src.stat().st_size
                        if copied_bytes + size > MAX_COPY or shutil.disk_usage(ROOT).free < size + 10 * 1024**3:
                            raise RuntimeError("PW-4 selective cache budget exceeded")
                        dst.parent.mkdir(parents=True, exist_ok=True)
                        shutil.copyfile(src, dst)
                        if digest(src) != digest(dst):
                            raise RuntimeError("import copy hash mismatch")
                        copied_bytes += size
                    imports.append(name)
        rows.append({"path": relative, "status": "prepared", "sha256": expected, "imports": imports})
    output = PROJECT / ".godot/pw4"
    output.mkdir(parents=True, exist_ok=True)
    import time
    receipt = output / ("hydrate_%s.json" % time.time_ns())
    receipt.write_text(json.dumps({"copied_bytes": copied_bytes, "rows": rows}, indent=2), encoding="utf-8")
    print(json.dumps({"paths": len(rows), "copied_bytes": copied_bytes, "unresolved": [r for r in rows if r["status"] != "prepared"], "receipt": str(receipt)}))


if __name__ == "__main__":
    main()
