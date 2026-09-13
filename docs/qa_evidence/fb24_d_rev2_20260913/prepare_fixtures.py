"""Reproduce baseline render and RED copies in task-local ignored directories."""
from pathlib import Path
import hashlib
import json
import subprocess

ROOT = Path(__file__).resolve().parents[3]
BASE = "d3a6ea52391f6acc425c1cd366bd6c9d84626210"
PREFIX = "scripts/stages/common/"
BEFORE = "res://.godot/fb24_d_rev2_before/"
REVERSE = "res://.godot/fb24_d_rev2_counterproof/"
BOOT = "scripts/core/battle_boot_resource_prewarm_controller.gd"
STAGE4 = "scripts/stages/stage4/stage4_ponk_boss_skill_hud_renderer.gd"
rows = []


def baseline(path):
    return subprocess.check_output(["git", "show", BASE + ":godot/" + path], cwd=ROOT).decode("utf-8")


def current(path):
    return (ROOT / "godot" / path).read_text(encoding="utf-8")


def emit(path, source, origin, transform):
    target = (ROOT / "godot" / path.removeprefix("res://")).resolve()
    assert target.is_relative_to((ROOT / "godot/.godot").resolve())
    target.parent.mkdir(parents=True, exist_ok=True)
    data = source.replace("\r\n", "\n").encode("utf-8")
    if target.exists():
        assert target.read_bytes().replace(b"\r\n", b"\n") == data, f"Different existing fixture: {target}"
    else:
        target.write_bytes(data)
    rows.append(dict(path=path, origin=origin, transform=transform, sha256=hashlib.sha256(data).hexdigest()))


emit(BEFORE + "spec.gd", baseline(PREFIX + "boss_skill_card_hud_spec.gd"), BASE, "none")
emit(BEFORE + "tray.gd", baseline(PREFIX + "boss_skill_card_tray_drawer.gd").replace(
    "res://" + PREFIX + "boss_skill_card_hud_spec.gd", BEFORE + "spec.gd"), BASE, "redirect spec dependency")
emit(BEFORE + "stage3.gd", baseline("scripts/stages/stage3/stage3_boss_skill_hud_renderer.gd").replace(
    "res://" + PREFIX + "boss_skill_card_hud_spec.gd", BEFORE + "spec.gd").replace(
    "res://" + PREFIX + "boss_skill_card_tray_drawer.gd", BEFORE + "tray.gd"), BASE, "redirect spec and tray dependencies")
emit(REVERSE + "boot_controller.gd", baseline(BOOT), BASE, "none")
emit(REVERSE + "boot_smoke.gd", baseline("tests/battle_boot_resource_prewarm_smoke.gd").replace(
    "res://" + BOOT, REVERSE + "boot_controller.gd"), BASE, "redirect controller dependency and source seal")
stage4 = current(STAGE4)
needle = "func prewarm_assets_step() -> bool:\n"
assert stage4.count(needle) == 1 and "if not Tray.prewarm_step():" not in stage4
emit(REVERSE + "stage4.gd", stage4.replace(needle, needle + "\tif not Tray.prewarm_step():\n\t\treturn false\n"),
     "candidate stage4", "restore only the removed tray gate")
emit(REVERSE + "stage4_smoke.gd", current("tests/stage4_boss_skill_hud_prewarm_smoke.gd").replace(
    "res://" + STAGE4, REVERSE + "stage4.gd"), "unchanged production smoke", "redirect renderer dependency only")
(Path(__file__).parent / "fixture_sources.json").write_text(json.dumps(rows, indent=2) + "\n", encoding="utf-8")
print("FB24_D_FIXTURES_OK", len(rows), "base=" + BASE)
