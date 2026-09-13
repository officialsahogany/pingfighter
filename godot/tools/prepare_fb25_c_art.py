"""Approved C1 bytes -> isolated editor import project -> hash-verified C2 cache.

No headless import, no donor mutations, no full project cache copy.
"""
import argparse
import hashlib
import json
from pathlib import Path
import re
import shutil

ROOT = Path(__file__).resolve().parents[2]
PROJECT = ROOT / "godot"
C1 = ROOT / "docs/art_candidates/feedback25_forbidden_casket"
QA = ROOT / "docs/qa_evidence/fb25_c_forbidden_casket_20260913"
STAGE = PROJECT / ".godot/fb25_c_editor_import"
REL = Path("assets/ui/feedback25_c")


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def copy(source, target):
    if shutil.disk_usage(PROJECT).free - source.stat().st_size < 80 * 1024**3:
        raise RuntimeError("80 GiB reserve gate")
    if Path("D:/tmp/stutter_audit_0902/LANE_BUSY.flag").exists():
        raise RuntimeError("Foreign measurement lane is busy")
    target.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(source, target)
    assert digest(source) == digest(target)


def main(finish):
    QA.mkdir(parents=True, exist_ok=True)
    if not finish:
        STAGE.mkdir(parents=True, exist_ok=True)
        (STAGE / "project.godot").write_text('config_version=5\n[rendering]\nrenderer/rendering_method="mobile"\ntextures/vram_compression/import_s3tc_bptc=true\n', encoding="utf-8")
    rows = []
    for source in sorted((C1 / "candidate").glob("*.png")):
        stage_source = STAGE / REL / source.name
        target = PROJECT / REL / source.name
        if not finish:
            copy(source, stage_source)
            # Editor owns remap/UID/ctex materialization; this is only an import preset.
            stage_source.with_suffix(".png.import").write_text('[remap]\nimporter="texture"\ntype="CompressedTexture2D"\n[params]\ncompress/mode=2\ncompress/high_quality=true\nmipmaps/generate=true\nprocess/fix_alpha_border=true\nprocess/premult_alpha=false\n', encoding="utf-8")
            continue
        assert digest(source) == digest(stage_source), "approved pixels drifted"
        sidecar = stage_source.with_suffix(".png.import")
        text = sidecar.read_text(encoding="utf-8")
        assert "compress/mode=2" in text and '"vram_texture": true' in text
        copy(source, target)
        copy(sidecar, target.with_suffix(".png.import"))
        artifacts = []
        for path in sorted(set(re.findall(r'"(res://\.godot/imported/[^"\n]+)"', text))):
            relative = path.removeprefix("res://")
            copy(STAGE / relative, PROJECT / relative)
            artifacts.append({"path": relative, "sha256": digest(PROJECT / relative), "bytes": (PROJECT / relative).stat().st_size})
        rows.append({"source": str(REL / source.name), "sha256": digest(target), "sidecar_sha256": digest(sidecar), "artifacts": artifacts})
    if finish:
        (QA / "import_materialization.json").write_text(json.dumps({"editor_import": True, "headless_import": False, "assets": rows}, indent=2) + "\n", encoding="utf-8")
    print("FB25_C_ART", "materialized" if finish else "editor_project_prepared", len(rows) if finish else 4)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--finish", action="store_true")
    main(parser.parse_args().finish)
