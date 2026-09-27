"""Materialize pinned QA-only scripts and hash-matched derived import files."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--source-root", default="D:/main/bosspong")
    parser.add_argument("--base", default="6625b3ada45dbb4c1fa2490a4f38df67f0f88d2d")
    parser.add_argument("--old", default="2952b922ae370308729aa4a837c8fd81b3833d91")
    args = parser.parse_args()
    repo = Path(__file__).resolve().parents[2]
    source = Path(args.source_root).resolve()
    if repo == source:
        raise SystemExit("QA must run in its isolated worktree")
    output = repo / "godot/.godot/ember_batch6"
    output.mkdir(parents=True, exist_ok=True)

    def git(*command):
        return subprocess.check_output(["git", "-C", str(repo), *command])

    scripts = {}
    revision_output = repo / "godot/.godot/ember_batch6_rev1"
    revision_output.mkdir(parents=True, exist_ok=True)
    cache_data = git("show", "805df50a85b960b7b92c392b923aee60dee41070:godot/scripts/hud/ember_presentation_texture_cache.gd")
    (revision_output / "baseline_ember_cache.gd").write_bytes(cache_data)
    scripts["baseline_ember_cache_805df50a8"] = hashlib.sha256(cache_data).hexdigest()
    rev2_output = repo / "godot/.godot/ember_batch6_rev2"
    rev2_output.mkdir(parents=True, exist_ok=True)
    rev1_cache = git("show", "799b53cf4091221673b37208bdb03d3241f37dba:godot/scripts/hud/ember_presentation_texture_cache.gd")
    (rev2_output / "baseline_ember_cache.gd").write_bytes(rev1_cache)
    scripts["baseline_ember_cache_799b53cf4"] = hashlib.sha256(rev1_cache).hexdigest()
    baseline_files = set(git("ls-tree", "-r", "--name-only", args.base, "--", "godot/scripts/hud").decode().splitlines())
    for name in ("scoreboard_overlay_renderer", "scoreboard_overlay_score_panel_renderer", "scoreboard_overlay_frame_renderer", "scoreboard_overlay_ember_panel_renderer"):
        # The default pre-flame comparison predates this optional owner.
        # Later comparison commits include it and retain its redirected path.
        if name == "scoreboard_overlay_ember_panel_renderer" and f"godot/scripts/hud/{name}.gd" not in baseline_files:
            continue
        data = git("show", f"{args.base}:godot/scripts/hud/{name}.gd")
        scripts[name] = hashlib.sha256(data).hexdigest()
        if name == "scoreboard_overlay_renderer":
            data = data.replace(b"res://scripts/hud/scoreboard_overlay_score_panel_renderer.gd",
                                b"res://.godot/ember_batch6/baseline_scoreboard_overlay_score_panel_renderer.gd")
            data = data.replace(b"res://scripts/hud/scoreboard_overlay_frame_renderer.gd",
                                b"res://.godot/ember_batch6/baseline_scoreboard_overlay_frame_renderer.gd")
        if name == "scoreboard_overlay_score_panel_renderer":
            data = data.replace(b"res://scripts/hud/scoreboard_overlay_ember_panel_renderer.gd",
                                b"res://.godot/ember_batch6/baseline_scoreboard_overlay_ember_panel_renderer.gd")
        (output / f"baseline_{name}.gd").write_bytes(data)
    changed = git("diff", "--name-only", "--diff-filter=ACMR", args.old, args.base,
                  "--", "godot/assets", "godot/shaders").decode().splitlines()
    imports = set()
    for relative in changed:
        candidate = relative if relative.endswith(".import") else relative + ".import"
        if (repo / candidate).is_file():
            imports.add(candidate)
    copied, reused, skipped = [], [], []
    for relative in sorted(imports):
        local = repo / relative
        remote = source / relative
        asset = relative.removesuffix(".import")
        if (not remote.is_file() or local.read_text("utf-8") != remote.read_text("utf-8")
                or not (source / asset).is_file()
                or hashlib.sha256((repo / asset).read_bytes()).digest()
                != hashlib.sha256((source / asset).read_bytes()).digest()):
            skipped.append(relative)
            continue
        files = re.findall(r'"res://\.godot/imported/([^"/]+)"', local.read_text("utf-8"))
        files = sorted(set(files + [re.match(r"(.+-[a-f0-9]{32})", name).group(1) + ".md5" for name in files]))
        for name in files:
            remote_file = source / "godot/.godot/imported" / name
            local_file = repo / "godot/.godot/imported" / name
            if not remote_file.is_file():
                skipped.append(name)
                continue
            if local_file.is_file() and local_file.stat().st_size == remote_file.stat().st_size:
                if hashlib.sha256(local_file.read_bytes()).digest() == hashlib.sha256(remote_file.read_bytes()).digest():
                    reused.append(name)
                    continue
            result = subprocess.run(["robocopy", str(remote_file.parent), str(local_file.parent), name,
                                     "/R:0", "/W:0", "/NJH", "/NJS", "/NFL", "/NDL", "/NP"], capture_output=True)
            if result.returncode >= 8 or not local_file.is_file():
                raise RuntimeError(f"robocopy failed: {name} exit={result.returncode}")
            if hashlib.sha256(local_file.read_bytes()).digest() != hashlib.sha256(remote_file.read_bytes()).digest():
                raise RuntimeError(f"derived hash mismatch: {name}")
            copied.append(name)
    receipt = dict(base=args.base, old=args.old, source=str(source), scripts=scripts,
                   changed_paths=len(changed), imports=len(imports), copied=copied, reused=reused, skipped=skipped)
    (output / "preparation.json").write_text(json.dumps(receipt, indent=2), encoding="utf-8")
    print(f"EMBER_PANEL_PREPARED changed={len(changed)} imports={len(imports)} copied={len(copied)} reused={len(reused)} skipped={len(skipped)}")


if __name__ == "__main__":
    main()
