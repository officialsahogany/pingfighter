"""Prepare hash-verified QA inputs in .godot without changing sparse assets."""
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import subprocess


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--baseline", default="03d3ff860")
    parser.add_argument("--donor", type=Path)
    args = parser.parse_args()
    repo = Path(__file__).resolve().parents[2]
    cache = repo / "godot/.godot/pw9_stage5"
    baseline = cache / "baseline"
    baseline.mkdir(parents=True, exist_ok=True)
    names = ["state", "fire_machine_event", "pillar_background",
             "inferno_charge_fx_host", "inferno_trail_fx_host", "inferno_burst_fx_host"]
    manifest = []
    for name in names:
        filename = f"stage5_hongryun_{name}.gd"
        relative = "godot/scripts/stages/stage5/" + filename
        data = subprocess.check_output(["git", "show", args.baseline + ":" + relative], cwd=repo)
        (baseline / filename).write_bytes(data)
        manifest.append({"path": relative, "sha256": hashlib.sha256(data).hexdigest()})
    (baseline / "manifest.json").write_text(json.dumps(manifest, indent=2), encoding="utf-8")
    print(f"Prepared {len(manifest)} baseline scripts from {args.baseline}")
    if args.donor is None:
        return
    sources = cache / "verified_sources"
    sources.mkdir(parents=True, exist_ok=True)
    paths = [f"godot/assets/sprites/stage5/stage5_hongryun_boss_{pose}.png"
             for pose in ["sheet", "attack", "dash", "turn"]]
    paths.append("godot/assets/sprites/hud/stage5_hongryun_fireball_sheet_autosprite_v1.png")
    paths.extend("godot/assets/sprites/hud/" + name for name in [
        "stage5_hongryun_vase_lantern_sprites_imagegen_v2.png",
        "stage5_hongryun_snake_pot_imagegen_v1.png",
        "stage5_hongryun_cyber_snake_sheet_imagegen_v2.png",
    ])
    manifest = []
    for relative in paths:
        pointer = subprocess.check_output(["git", "show", args.baseline + ":" + relative], cwd=repo).decode()
        expected = pointer.split("oid sha256:")[1].split()[0]
        source = args.donor / relative
        actual = hashlib.sha256(source.read_bytes()).hexdigest()
        if actual != expected:
            raise ValueError(f"Donor differs from baseline: {relative}")
        target = sources / source.name
        shutil.copyfile(source, target)
        manifest.append({"path": "res://" + relative.removeprefix("godot/"),
                         "copy": "res://.godot/pw9_stage5/verified_sources/" + source.name,
                         "sha256": actual})
    (sources / "manifest.json").write_text(json.dumps(manifest, indent=2), encoding="utf-8")
    print(f"Prepared {len(manifest)} verified textures; assets and index untouched")


if __name__ == "__main__":
    main()
