"""Generate or check the ignored Codex mirror of the canonical repository skills."""

from __future__ import annotations

import argparse
from pathlib import Path
import sys


REPO_ROOT = Path(__file__).resolve().parents[1]
TEXT_SUFFIXES = {".md", ".py", ".ps1", ".json", ".yaml", ".yml", ".toml", ".txt"}


def normalized(path: Path, data: bytes) -> bytes:
    # Preserve wording, numbers, indentation and Markdown hard breaks.
    # Only encoding markers and platform line endings are interchangeable.
    if path.suffix.lower() not in TEXT_SUFFIXES:
        return data
    text = data.decode("utf-8-sig")
    return text.replace("\r\n", "\n").replace("\r", "\n").encode("utf-8")


def assert_plain_path(path: Path) -> None:
    for part in (path, *path.parents):
        if part.is_symlink() or (hasattr(part, "is_junction") and part.is_junction()):
            raise ValueError(f"linked path is not a skill mirror target: {part}")


def inventory(root: Path) -> dict[Path, bytes]:
    assert_plain_path(root)
    if not root.exists():
        return {}
    if not root.is_dir():
        raise ValueError(f"not a directory: {root}")
    result = {}
    for path in sorted(root.rglob("*")):
        relative = path.relative_to(root)
        if "__pycache__" in relative.parts or path.suffix == ".pyc":
            continue
        assert_plain_path(path)
        if path.is_file():
            result[relative] = path.read_bytes()
    return result


def synchronize(source: Path, mirror: Path, *, write: bool = False) -> int:
    # Inspect un-resolved paths first so resolving cannot hide links/junctions.
    assert_plain_path(source.absolute())
    assert_plain_path(mirror.absolute())
    source = source.resolve()
    mirror = mirror.resolve()
    if source == mirror or source in mirror.parents or mirror in source.parents:
        raise ValueError("source and mirror must be separate, non-nested directories")
    expected = inventory(source)
    if not any(p.name == "SKILL.md" and len(p.parts) == 2 for p in expected):
        raise ValueError(f"canonical source has no skill entrypoints: {source}")
    actual = inventory(mirror)
    extra = sorted(actual.keys() - expected.keys())
    missing = sorted(expected.keys() - actual.keys())
    changed = sorted(
        p for p in expected.keys() & actual.keys()
        if normalized(p, expected[p]) != normalized(p, actual[p])
    )
    for kind, paths in (("missing", missing), ("changed", changed), ("extra", extra)):
        for path in paths:
            print(f"{kind}: {path.as_posix()}")
    # Never delete or partially update a mirror with unexplained local files.
    if extra:
        print("agent skill mirror: failed; review extra files before regeneration")
        return 1
    if write:
        for relative in missing + changed:
            target = mirror / relative
            assert_plain_path(target)
            target.parent.mkdir(parents=True, exist_ok=True)
            # Preserve the source payload; normalization is only a comparison rule.
            target.write_bytes(expected[relative])
        remaining = inventory(mirror)
        if remaining.keys() != expected.keys() or any(
            normalized(p, data) != normalized(p, remaining[p])
            for p, data in expected.items()
        ):
            raise ValueError("mirror changed during regeneration; recheck before use")
    elif missing or changed:
        print("agent skill mirror: failed; run tools/sync_agent_skills.py --write")
        return 1
    print(f"agent skill mirror: ok ({len(expected)} files)")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    action = parser.add_mutually_exclusive_group()
    action.add_argument("--write", action="store_true", help="generate missing or changed files")
    action.add_argument("--check", action="store_true", help="read-only comparison (default)")
    parser.add_argument("--source-root", type=Path, default=REPO_ROOT / ".claude/skills")
    parser.add_argument("--mirror-root", type=Path, default=REPO_ROOT / ".agents/skills")
    args = parser.parse_args()
    try:
        return synchronize(args.source_root, args.mirror_root, write=args.write)
    except (OSError, ValueError) as error:
        print(f"agent skill mirror: failed: {error}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    raise SystemExit(main())
