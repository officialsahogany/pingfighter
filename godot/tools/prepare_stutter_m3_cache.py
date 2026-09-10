"""Copy only hash-matched import artifacts into this isolated M3 project.

No cache links, donor writes, import invocations, or reserve overrides.
A separate editor may stay open: both sources and importer artifacts are hashed;
only the independently owned destination cache is written. Stop
bulk I/O when a windowed game/QA or a measurement lane appears.
"""
import argparse
import hashlib
import json
import os
import pathlib
import re
import shutil
import subprocess
import time

LAST_CHECK = 0.0


def check_environment(force=False):
    global LAST_CHECK
    if not force and time.monotonic() - LAST_CHECK < 5:
        return
    LAST_CHECK = time.monotonic()
    flag = pathlib.Path(r"D:\tmp\stutter_audit_0902\LANE_BUSY.flag")
    if flag.exists() and flag.read_text().strip() != os.environ.get("PINGFIGHTER_MEASUREMENT_LANE_TOKEN", ""):
        raise RuntimeError("M3 bulk I/O paused: foreign measurement lane occupied")
    command = r"@(Get-CimInstance Win32_Process -Filter \"Name LIKE 'Godot%' OR Name LIKE 'DiskHearts%' OR Name LIKE 'Lingpia%' OR Name LIKE 'PingFighter%'\" | Where-Object { $_.CommandLine -notmatch '(?i)(?:^|\s)--headless(?:\s|$)' -and $_.CommandLine -notmatch '(?i)(?:^|\s)--editor(?:\s|$)' }).Count"
    command = command.replace(r'\"', '"')
    count = subprocess.check_output(["powershell.exe", "-NoProfile", "-Command", command], text=True).strip()
    if count != "0":
        raise RuntimeError("M3 bulk I/O paused: game/windowed QA active")


def digest(path):
    result = hashlib.sha256()
    with path.open("rb") as stream:
        while block := stream.read(4 * 1024 * 1024):
            check_environment()
            result.update(block)
    return result.hexdigest()


def physical(path):
    for item in [path, *path.parents]:
        if item.is_symlink() or item.is_junction():
            raise RuntimeError("Cache paths must have independent physical backing: " + str(item))


def copy_metadata(source, target, receipt_path):
    receipt = json.loads(receipt_path.read_text(encoding="utf-8"))
    if not receipt["complete"] or receipt["source"] != str(source) or receipt["target"] != str(target):
        raise RuntimeError("A completed copy receipt for these exact roots is required")
    if shutil.disk_usage(target).free < 80 * 1024**3 + 16 * 1024**2:
        raise RuntimeError("Unchanged 80 GiB reserve required for import metadata")
    metadata, seen, asset_md5 = [], set(), {}
    for row in receipt["artifacts"]:
        check_environment()
        prefix = re.match(r"(.+-[0-9a-f]{32})\.", row["name"])
        if not prefix or prefix[1] in seen:
            continue
        seen.add(prefix[1])
        name = prefix[1] + ".md5"
        origin, destination = source / ".godot/imported" / name, target / ".godot/imported" / name
        if not origin.is_file():
            continue
        physical(origin)
        physical(destination)
        relative = row["source_asset"]
        sidecar = target / (relative + ".import")
        if digest(sidecar) != row["import_sha256"] or digest(source / (relative + ".import")) != row["donor_import_sha256"]:
            raise RuntimeError("Import settings changed before metadata copy: " + relative)
        if relative not in asset_md5:
            asset = target / relative
            with asset.open("rb") as stream:
                result = hashlib.md5()
                while block := stream.read(4 * 1024 * 1024):
                    check_environment()
                    result.update(block)
            asset_md5[relative] = result.hexdigest()
        content = origin.read_bytes()
        expected = re.search(rb'source_md5="([0-9a-f]{32})"', content)
        if not expected or expected[1].decode() != asset_md5[relative]:
            raise RuntimeError("Donor metadata does not match the isolated source: " + relative)
        if destination.exists() and destination.read_bytes() != content:
            raise RuntimeError("Preserve differing existing metadata: " + str(destination))
        destination.write_bytes(content)
        metadata.append({"name": name, "sha256": hashlib.sha256(content).hexdigest(), "source_md5": asset_md5[relative]})
    receipt["metadata"] = metadata
    receipt_path.write_text(json.dumps(receipt, indent=2) + "\n", encoding="utf-8")
    print("M3_CACHE_METADATA_OK files=%d" % len(metadata), flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=pathlib.Path, required=True)
    parser.add_argument("--target", type=pathlib.Path, required=True)
    parser.add_argument("--receipt", type=pathlib.Path, required=True)
    parser.add_argument("--apply", action="store_true")
    parser.add_argument("--metadata", action="store_true", help="Copy source-verified importer checksums from a completed receipt")
    parser.add_argument("--only-assets", nargs="+", help="Bounded source-relative asset list for focused load/QA preparation")
    args = parser.parse_args()
    source, target = args.source.absolute(), args.target.absolute()
    if source == target or target.parent.name != "bosspong_m3_loadout_03d23dc9d":
        parser.error("M3 requires its named isolated target and a distinct donor")
    physical(source)
    physical(target)
    check_environment(True)
    if args.metadata:
        if args.apply:
            parser.error("Use --metadata separately after --apply completes")
        copy_metadata(source, target, args.receipt)
        return
    rows, mismatched, seen = [], [], set()
    sidecars = target.rglob("*.import")
    if args.only_assets:
        if any(pathlib.PurePosixPath(name).is_absolute() or ".." in pathlib.PurePosixPath(name).parts
               or ":" in name or "\\" in name for name in args.only_assets):
            parser.error("Focused assets must be relative paths inside the project")
        sidecars = [target / (name + ".import") for name in sorted(set(args.only_assets))]
    for sidecar in sidecars:
        if ".godot" in sidecar.relative_to(target).parts:
            continue
        check_environment()
        relative = sidecar.relative_to(target)
        donor = source / relative
        asset, donor_asset = pathlib.Path(str(sidecar)[:-7]), pathlib.Path(str(donor)[:-7])
        if not donor.is_file() or not donor_asset.is_file() or not asset.is_file():
            mismatched.append(str(relative))
            continue
        if sidecar.read_bytes().replace(b"\r\n", b"\n") != donor.read_bytes().replace(b"\r\n", b"\n"):
            mismatched.append(str(relative))
            continue
        if asset.stat().st_size != donor_asset.stat().st_size:
            mismatched.append(str(relative))
            continue
        asset_hash = digest(asset)
        if asset_hash != digest(donor_asset):
            mismatched.append(str(relative))
            continue
        for name in set(re.findall(r'res://\.godot/imported/([^"\r\n]+)', sidecar.read_text(encoding="utf-8"))):
            if name in seen:
                continue
            seen.add(name)
            origin = source / ".godot/imported" / name
            destination = target / ".godot/imported" / name
            if not origin.is_file():
                mismatched.append(str(relative) + ": missing " + name)
                continue
            if "/" in name or "\\" in name or ".." in name:
                raise ValueError("Invalid flat import artifact: " + name)
            rows.append({"name": name, "bytes": origin.stat().st_size,
                         "source_asset": str(asset.relative_to(target)), "source_sha256": asset_hash,
                         "import_sha256": digest(sidecar), "donor_import_sha256": digest(donor),
                         "import_match": "exact" if sidecar.read_bytes() == donor.read_bytes() else "EOL_only",
                         "target_exists": destination.is_file()})
    additional = sum((r["bytes"] + 131071) // 131072 * 131072 for r in rows if not r["target_exists"])
    largest = max((r["bytes"] for r in rows), default=0)
    free = shutil.disk_usage(target).free
    receipt = {"source": str(source), "target": str(target), "additional_bytes": additional,
               "staging_bytes": largest, "free_before": free, "reserve_bytes": 80 * 1024**3,
               "allowed": free - additional - largest >= 80 * 1024**3,
               "artifacts": rows, "unmatched_imports": mismatched, "copied": 0,
               "copied_bytes": 0, "complete": False}
    args.receipt.parent.mkdir(parents=True, exist_ok=True)
    def save():
        args.receipt.write_text(json.dumps(receipt, indent=2) + "\n", encoding="utf-8")
    save()
    print("M3_CACHE_PLAN artifacts=%d bytes=%d unmatched=%d allowed=%s" % (
        len(rows), additional, len(mismatched), receipt["allowed"]), flush=True)
    if not args.apply:
        return
    if not receipt["allowed"]:
        raise RuntimeError("M3 cache copy exceeds the unchanged 80 GiB reserve")
    cache = target / ".godot/imported"
    cache.mkdir(parents=True, exist_ok=True)
    for index, row in enumerate(rows):
        check_environment()
        origin, destination = source / ".godot/imported" / row["name"], cache / row["name"]
        physical(origin)
        physical(destination)
        source_hash = digest(origin)
        if destination.is_file() and digest(destination) == source_hash:
            row["sha256"] = source_hash
            continue
        if destination.exists():
            raise RuntimeError("Preserve differing existing M3 cache: " + str(destination))
        shutil.copyfile(origin, destination)
        if digest(destination) != source_hash or digest(origin) != source_hash:
            raise RuntimeError("Cache changed during copy: " + str(origin))
        row["sha256"] = source_hash
        receipt["copied"] += 1
        receipt["copied_bytes"] += row["bytes"]
        if index % 250 == 0:
            save()
            print("M3_CACHE_COPY %d/%d" % (index, len(rows)), flush=True)
    receipt["complete"] = True
    receipt["free_after"] = shutil.disk_usage(target).free
    save()
    print("M3_CACHE_COPY_OK copied=%d bytes=%d" % (receipt["copied"], receipt["copied_bytes"]), flush=True)


if __name__ == "__main__":
    main()
