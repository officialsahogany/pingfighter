"""Materialize immutable baseline draw probes in the ignored task cache; no runtime edits."""
from pathlib import Path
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
    DEST.mkdir(parents=True, exist_ok=True)
    report = {"base": BASE, "files": {}}
    for key, source_path in FILES.items():
        source = subprocess.check_output(["git", "show", f"{BASE}:{source_path}"], cwd=ROOT)
        text = source.decode("utf-8").replace("\r\n", "\n")
        text = text.replace("extends RefCounted", "extends RefCounted\n\nvar gauge_draw_ops := 0", 1)
        # Count submitted primitives, including the two already warmed one-texture icon helpers.
        pattern = r"^(\t+)(?=(?:canvas\.draw_|ImpactFlareTextureCache\.draw_glow|ImpactShockwaveTextureCache\.draw_full_ring))"
        text = re.sub(pattern, r"\1gauge_draw_ops += 1\n\1", text, flags=re.M)
        target = DEST / f"{key}.gd"
        target.write_text(text, encoding="utf-8", newline="\n")
        report["files"][key] = {"source": source_path, "source_sha256": hashlib.sha256(source).hexdigest(),
                                "probe_sha256": hashlib.sha256(target.read_bytes()).hexdigest()}
    (DEST / "provenance.json").write_text(json.dumps(report, indent=2), encoding="utf-8")
    print(json.dumps(report))


if __name__ == "__main__":
    main()
