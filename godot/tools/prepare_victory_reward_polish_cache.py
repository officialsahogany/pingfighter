"""Copy only source/import/checksum-matched donor artifacts; never run an importer."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import shutil


def digest(path, algorithm="sha256"):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, algorithm).hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--donor", type=Path, required=True)
    parser.add_argument("--reserve-gib", type=float, default=80)
    parser.add_argument("--max-gib", type=float, default=2)
    parser.add_argument("--logs", nargs="*", type=Path, default=[])
    parser.add_argument("--paths", nargs="*", default=[])
    parser.add_argument("--folders", nargs="*", default=[])
    parser.add_argument("--preloads", action="store_true")
    args = parser.parse_args()
    project = Path(__file__).resolve().parents[1]
    donor = args.donor.resolve()
    if project == donor or project.is_relative_to(donor):
        raise ValueError("Donor must remain read-only")
    paths = set(args.paths)
    for folder in args.folders:
        directory = (project / folder).resolve()
        if not directory.is_relative_to(project):
            raise ValueError("Folder escapes project")
        paths.update(str(p.relative_to(project)).replace("\\", "/")[:-7] for p in directory.rglob("*.import"))
    if args.preloads:
        for folder in ("scripts", "scenes", "tests", "tools"):
            for script in (project / folder).rglob("*.gd"):
                paths.update(re.findall(r'preload\(\s*"res://([^"\n]+)"', script.read_text(encoding="utf-8-sig")))
    for log in args.logs:
        raw = log.read_bytes()
        text = raw.decode("utf-16" if raw.startswith(b"\xff\xfe") else "utf-8-sig", errors="replace")
        text = text.replace("\r", "").replace("\n", "")
        paths.update(re.findall(r"res://([^\"'\s:()]+?\.(?:png|jpg|svg|ttf|otf|wav|mp3|ogg))", text))
    cache = project / ".godot/imported"
    cache.mkdir(parents=True, exist_ok=True)
    existing_bytes = sum(p.stat().st_size for p in cache.iterdir() if p.is_file())
    rows = []
    for relative in sorted(paths):
        relative = relative.removeprefix("res://")
        source = (project / relative).resolve()
        if not source.is_relative_to(project) or ".godot" in source.relative_to(project).parts:
            continue
        imp = Path(str(source) + ".import")
        original = donor / relative
        donor_imp = Path(str(original) + ".import")
        if not imp.is_file():
            continue
        row = {"path": relative, "copied": []}
        rows.append(row)
        if not source.is_file() or not original.is_file() or not donor_imp.is_file():
            row["status"] = "missing_source_or_sidecar"
            continue
        text = imp.read_text(encoding="utf-8-sig")
        if text != donor_imp.read_text(encoding="utf-8-sig") or digest(source) != digest(original):
            row["status"] = "source_or_sidecar_mismatch"
            continue
        artifacts = set(re.findall(r'res://(\.godot/imported/[^"\r\n]+)', text))
        metadata = {re.match(r'(.+?-[0-9a-f]{32})', p)[1] + ".md5" for p in artifacts}
        source_md5 = digest(source, "md5")
        if any(not (donor / p).is_file() or f'source_md5="{source_md5}"' not in (donor / p).read_text() for p in metadata):
            row["status"] = "source_md5_mismatch"
            continue
        row["source_sha256"] = digest(source)
        row["status"] = "matched"
        for relative_artifact in sorted(artifacts | metadata):
            src, dst = donor / relative_artifact, project / relative_artifact
            if not src.is_file():
                row["status"] = "missing_artifact"
                continue
            if src.is_symlink() or dst.is_symlink():
                raise ValueError("Linked cache artifacts are prohibited")
            if dst.is_file():
                if digest(src) != digest(dst):
                    raise ValueError("Preserve differing existing cache: " + str(dst))
                continue
            size = src.stat().st_size
            if existing_bytes + size > args.max_gib * 1024**3:
                raise ValueError("Declared cache budget exceeded")
            if shutil.disk_usage(project).free - size < args.reserve_gib * 1024**3:
                raise ValueError("Storage reserve would be crossed")
            shutil.copyfile(src, dst)
            if digest(src) != digest(dst):
                raise ValueError("Artifact changed during copy")
            existing_bytes += size
            row["copied"].append({"path": relative_artifact, "bytes": size, "sha256": digest(dst)})
    receipt = project / ".godot/victory_reward_cache"
    receipt.mkdir(exist_ok=True)
    import time
    output = receipt / (str(time.time_ns()) + ".json")
    output.write_text(json.dumps(rows, ensure_ascii=False, indent=2), encoding="utf-8")
    print(json.dumps({"receipt": str(output), "cache_bytes": existing_bytes, "copied": sum(len(r["copied"]) for r in rows), "unmatched": [r for r in rows if r["status"] != "matched"]}, ensure_ascii=False))


if __name__ == "__main__":
    main()
