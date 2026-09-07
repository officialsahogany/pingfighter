"""Materialize immutable baseline draw probes in the ignored task cache; no runtime edits."""
from pathlib import Path
import argparse
import hashlib
import json
import re
import subprocess

BASE = "2757034e80cc5c9296e5ce6077e86a85d33093e3"
ROOT = Path(__file__).resolve().parents[2]
DEST = ROOT / "godot/.godot/fb23_d1_baseline"
FILES = {
    "active": "godot/scripts/items/active_item_timer_gauge_renderer.gd",
    "recovery": "godot/scripts/characters/smasher_recovery_renderer.gd",
}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output-dir", type=Path, default=DEST)
    args = parser.parse_args()
    destination = args.output_dir.resolve()
    cache_root = (ROOT / "godot/.godot").resolve()
    if not destination.is_relative_to(cache_root) or destination == cache_root:
        parser.error("baseline output must be a child of this project's ignored .godot directory")
    destination.mkdir(parents=True, exist_ok=True)
    report = {"base": BASE, "files": {}}
    for key, source_path in FILES.items():
        source = subprocess.check_output(["git", "show", f"{BASE}:{source_path}"], cwd=ROOT)
        text = source.decode("utf-8").replace("\r\n", "\n")
        text = text.replace("extends RefCounted", "extends RefCounted\n\nvar gauge_draw_ops := 0", 1)
        # Count submitted primitives, including the two already warmed one-texture icon helpers.
        pattern = r"^(\t+)(?=(?:canvas\.draw_|ImpactFlareTextureCache\.draw_glow|ImpactShockwaveTextureCache\.draw_full_ring))"
        text = re.sub(pattern, r"\1gauge_draw_ops += 1\n\1", text, flags=re.M)
        target = destination / f"{key}.gd"
        target.write_text(text, encoding="utf-8", newline="\n")
        report["files"][key] = {"source": source_path, "source_sha256": hashlib.sha256(source).hexdigest(),
                                "probe_sha256": hashlib.sha256(target.read_bytes()).hexdigest()}
    # The probe is a generated fixture, just like the instrumented historical
    # renderers it loads. Do not commit an executable script whose literal
    # dependencies exist only in a developer's cache.
    template = (ROOT / "godot/tools/sustained_timer_gauge_baseline_probe.gd.in").read_text(encoding="utf-8")
    res_dir = "res://" + destination.relative_to(ROOT / "godot").as_posix()
    probe = destination / "sustained_timer_gauge_baseline_probe.gd"
    probe.write_text(template.replace("__BASELINE_RES_DIR__", res_dir), encoding="utf-8", newline="\n")
    report["probe"] = {"res_path": f"{res_dir}/{probe.name}",
                       "sha256": hashlib.sha256(probe.read_bytes()).hexdigest()}
    (destination / "provenance.json").write_text(json.dumps(report, indent=2), encoding="utf-8")
    print(json.dumps(report))


if __name__ == "__main__":
    main()
