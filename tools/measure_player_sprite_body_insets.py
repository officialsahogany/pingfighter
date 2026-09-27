"""Measure per-sheet transparent side margins for every player body sprite sheet.

The battle player sprite is drawn into a square cell (usually 160x160) that is
centred on the physics paddle rect, so the visible body sits inside a
transparent margin. That margin scales with `player_paddle_scale`, which is why
a bigger paddle visibly pushes the character further away from the playfield
wall. `player_sprite_wall_slide.gd` cancels the margin near the walls, and it
needs to know how wide the margin actually is for the sheet being drawn.

Alpha scanning at runtime would mean decompressing every sheet, so the margins
are measured here and emitted as a generated const table instead.

Usage (from the repo root):

    py tools/measure_player_sprite_body_insets.py

Re-run it whenever a player body sheet is added, replaced, or re-cropped, then
commit the regenerated `godot/scripts/resources/player_sprite_body_insets.gd`.
`player_sprite_body_insets_smoke.gd` fails when a registered sheet is missing
from the table.
"""

from __future__ import annotations

import glob
import os
import re
import sys

from PIL import Image

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GODOT_ROOT = os.path.join(REPO_ROOT, "godot")
OUTPUT_PATH = os.path.join(
    GODOT_ROOT, "scripts", "resources", "player_sprite_body_insets.gd"
)

# Only player-owned sheets matter -- boss sheets never anchor to the player
# paddle rect.
SOURCE_GLOBS = (
    "scripts/resources/battle_smasher_sprite_paths.gd",
    "scripts/resources/battle_viper_sprite_paths.gd",
    "scripts/resources/battle_commando_sprite_paths.gd",
    "scripts/resources/battle_blacksmith_sprite_paths.gd",
    "scripts/resources/battle_optimus_sprite_paths.gd",
    "scripts/core/smasher_25d_sheet_override.gd",
)

# ANY non-zero alpha counts as drawn. The anchor backs a "no pixel crosses the
# wall" contract, and the playfield is not clipped, so a visibility threshold
# would silently license a leak whose size nobody has looked at. Measured cost
# of strict alpha>0 over an alpha>8 floor: 0px on every live idle/walk sheet and
# at most 3px anywhere (26 of 76 sheets affected, median 2px).
ALPHA_FLOOR = 0

# The anchor is the narrowest RAW drawn-bbox margin across the sheet's frames.
#
# It cannot be anything looser. The battle draw order is
# `_draw_pillar_scene -> _draw_transformed_playfield_scene -> post-playfield
# pillar HUD` (battle_scene_drawer.draw), and `draw_set_transform` does not
# clip -- so any player pixel pushed past the playfield wall lands ON TOP of the
# pillar background and stays visible. Measured at alpha>160 the offending
# pixels are fully opaque on every shipped sheet, so there is no "faint enough
# to leak" allowance either.
#
# Per FRAME it may be tighter, and that is how a sheet reaches the wall on every
# frame: anchoring on the frame's own bbox keeps the leak at zero by
# construction. The cost is that the sprite then translates by the frame-to-
# frame inset delta -- the drawn edge is pinned and the BODY moves instead. That
# is invisible while the delta is small and reads as jitter once it is not, so a
# sheet only gets per-frame anchoring when its worst adjacent-frame delta
# (looping) fits MAX_PER_FRAME_MOTION_PX; otherwise it keeps the sheet anchor
# and accepts the residual.
#
# NOTE: a playfield clip does NOT solve the residual. A clip only lets the
# anchor sit looser than the raw bbox without leaking; the residual is per-frame
# variation, which is unaffected. A feet/torso band anchor was measured too --
# it stabilises idle sheets (viper idle 12px -> 1px) but makes walking and
# sprinting sheets far worse (5px -> 27px, 23px -> 60px) because legs swing.
# How far the sprite may translate between adjacent animation frames before
# per-frame anchoring reads as body jitter instead of wall contact.
MAX_PER_FRAME_MOTION_PX = 6

RES_PATH_RE = re.compile(r'"res://(assets/sprites/[^"]+\.png)"')

# Sheets that are legitimately unmeasurable, with the reason. This is an
# EXPLICIT allowlist on purpose: without it every skip is self-amnestying, and a
# new body sheet authored on an unsupported grid would silently ship with no
# wall slide at all. The generator FAILS on an unlisted skip.
EXPECTED_SKIPS = {
    # Not body sheets -- a stretched shield prop and the detached weapon props
    # the commando renderer composites over the body.
    "assets/sprites/characters/blacksmith/byeori_thor_plate_autosprite_v1_512x192_clean.png": "prop, not a body sheet",
    "assets/sprites/characters/commando/weapons/commando_weapon_overlay_ak47.png": "weapon prop overlay",
    "assets/sprites/characters/commando/weapons/commando_weapon_overlay_bazooka.png": "weapon prop overlay",
    "assets/sprites/characters/commando/weapons/commando_weapon_overlay_bowling_trap.png": "weapon prop overlay",
    "assets/sprites/characters/commando/weapons/commando_weapon_overlay_net_gun.png": "weapon prop overlay",
    "assets/sprites/characters/commando/weapons/commando_weapon_overlay_suicide_drone.png": "weapon prop overlay",
    "assets/sprites/characters/commando/weapons_b2/commando_weapon_b2_ak47.png": "weapon prop overlay",
    "assets/sprites/characters/commando/weapons_b2/commando_weapon_b2_bazooka.png": "weapon prop overlay",
    "assets/sprites/characters/commando/weapons_b2/commando_weapon_b2_bowling_trap.png": "weapon prop overlay",
    "assets/sprites/characters/commando/weapons_b2/commando_weapon_b2_net_gun.png": "weapon prop overlay",
    "assets/sprites/characters/commando/weapons_b2/commando_weapon_b2_pistol.png": "weapon prop overlay",
    "assets/sprites/characters/commando/weapons_b2/commando_weapon_b2_suicide_drone.png": "weapon prop overlay",
    "assets/sprites/characters/commando/weapons_b2_perspective/commando_weapon_b2v2_ak47.png": "weapon prop overlay",
    "assets/sprites/characters/commando/weapons_b2_perspective/commando_weapon_b2v2_bazooka.png": "weapon prop overlay",
    "assets/sprites/characters/commando/weapons_b2_perspective/commando_weapon_b2v2_bowling_trap.png": "weapon prop overlay",
    "assets/sprites/characters/commando/weapons_b2_perspective/commando_weapon_b2v2_net_gun.png": "weapon prop overlay",
    "assets/sprites/characters/commando/weapons_b2_perspective/commando_weapon_b2v2_pistol.png": "weapon prop overlay",
    "assets/sprites/characters/commando/weapons_b2_perspective/commando_weapon_b2v2_suicide_drone.png": "weapon prop overlay",
    # Horan twin-stick aim: the hand cannon is rotated about the fist anchor by
    # the renderer, not a body sheet.
    "assets/sprites/characters/commando/painted/commando_weapon_aim_hand_cannon_v1.png": "weapon prop overlay",
    "assets/sprites/characters/commando/weapons_hwangyeok/commando_weapon_aim_dan_chongtong_v1.png": "weapon prop overlay",
    "assets/sprites/characters/commando/weapons_hwangyeok/commando_weapon_aim_saman_sokchong_v1.png": "weapon prop overlay",
    "assets/sprites/characters/commando/weapons_hwangyeok/commando_weapon_aim_yeonju_chongtong_v1.png": "weapon prop overlay",
    "assets/sprites/characters/commando/weapons_hwangyeok/commando_weapon_aim_tumang_chongtong_v1.png": "weapon prop overlay",
    "assets/sprites/characters/commando/weapons_hwangyeok/commando_weapon_aim_singi_hwajeon_v1.png": "weapon prop overlay",
    "assets/sprites/characters/commando/weapons_hwangyeok/commando_weapon_aim_byeokryeok_wangu_v1.png": "weapon prop overlay",
    "assets/sprites/characters/commando/weapons_hwangyeok/commando_weapon_aim_jillyeo_potong_v1.png": "weapon prop overlay",
    "assets/sprites/characters/commando/weapons_hwangyeok/commando_weapon_aim_hwajo_roe_v1.png": "weapon prop overlay",
    # Optimus is still a placeholder character -- these paths are reserved and
    # the art does not exist yet. Delete the entry when the sheet lands.
    "assets/sprites/characters/optimus/optimus_attack_left_sheet.png": "reserved path, art not authored",
    "assets/sprites/characters/optimus/optimus_attack_right_sheet.png": "reserved path, art not authored",
    "assets/sprites/characters/optimus/optimus_walk_left_sheet.png": "reserved path, art not authored",
    "assets/sprites/characters/optimus/optimus_walk_right_sheet.png": "reserved path, art not authored",
    "assets/sprites/characters/optimus/overlays/optimus_accessory_overlay_sheet.png": "reserved path, art not authored",
    "assets/sprites/characters/optimus/overlays/optimus_back_unit_overlay_sheet.png": "reserved path, art not authored",
    "assets/sprites/characters/optimus/overlays/optimus_core_glow_overlay_sheet.png": "reserved path, art not authored",
    "assets/sprites/characters/optimus/overlays/optimus_outfit_accent_overlay_sheet.png": "reserved path, art not authored",
    "assets/sprites/characters/optimus/overlays/optimus_paddle_energy_overlay_sheet.png": "reserved path, art not authored",
}

# Sheets whose cell grid cannot be inferred from the image size alone.
CELL_SIZE_OVERRIDES = {
    # Legacy smasher attack sheet: 4x2 grid of 344x384 source cells, drawn at a
    # normalised DEFAULT_PLAYER_ATTACK_DRAW_SIZE rect.
    "assets/sprites/smasher/smasher_attack_sheet.png": (344, 384),
}


def collect_sheet_paths() -> list[str]:
    found: set[str] = set()
    for rel_source in SOURCE_GLOBS:
        for source in glob.glob(os.path.join(GODOT_ROOT, rel_source)):
            with open(source, encoding="utf-8") as handle:
                found.update(RES_PATH_RE.findall(handle.read()))
    return sorted(found)


def resolve_cell_size(width: int, height: int) -> tuple[int, int] | None:
    """Return the (cell_w, cell_h) grid the runtime slices this sheet with."""
    if width % 160 == 0 and height % 160 == 0:
        return 160, 160
    # Legacy pygame-era horizontal strips (player_sprite_frame_width 250x120).
    if height == 120 and width % 250 == 0:
        return 250, 120
    return None


def measure(path: str, res_relative: str) -> dict | None:
    """Return the sheet's wall anchor plus the residual it leaves.

    `anchor` is the narrowest raw drawn-bbox margin across every cell, as a
    ratio of cell width. See the module-level note for why it may be neither
    looser nor per frame.

    `residual_px` is the widest frame-to-anchor gap in cell pixels: how far the
    drawn content stops short of the wall on this sheet's narrowest frame. It
    is a diagnostic, not a knob -- it reports how much of the sheet's own
    animation moves the art inside its cell.
    """
    with Image.open(path) as source:
        image = source.convert("RGBA")
    width, height = image.size
    grid = CELL_SIZE_OVERRIDES.get(res_relative) or resolve_cell_size(width, height)
    if grid is None:
        return None
    cell_w, cell_h = grid
    mask = image.split()[3].point(lambda value: 255 if value > ALPHA_FLOOR else 0)

    cols = width // cell_w
    cells: list[tuple[int, int] | None] = []
    for row in range(height // cell_h):
        for col in range(cols):
            box = (col * cell_w, row * cell_h, (col + 1) * cell_w, (row + 1) * cell_h)
            bounds = mask.crop(box).getbbox()
            cells.append(
                None
                if bounds is None
                else (bounds[0], cell_w - bounds[2], bounds[1], cell_h - bounds[3])
            )

    drawn = [cell for cell in cells if cell is not None]
    if not drawn:
        return None
    left_margins = [cell[0] for cell in drawn]
    right_margins = [cell[1] for cell in drawn]

    # 세로 여백은 회전 클램프용이다. 회전은 rect 중심 기준이라 그려진 내용의
    # 세로 크기가 가로 AABB 를 넓히므로, 가장 보수적인(내용이 가장 큰) 값을 쓴다.
    top_margins = [cell[2] for cell in drawn]
    bottom_margins = [cell[3] for cell in drawn]

    # 애니메이션 순서(루프 포함) 인접 프레임 이동량.
    motion = 0
    for index in range(len(drawn)):
        nxt = drawn[(index + 1) % len(drawn)]
        motion = max(motion, abs(nxt[0] - drawn[index][0]), abs(nxt[1] - drawn[index][1]))

    return {
        "anchor": (min(left_margins) / cell_w, min(right_margins) / cell_w),
        "residual_px": max(
            max(left_margins) - min(left_margins),
            max(right_margins) - min(right_margins),
        ),
        "vertical": (min(top_margins) / cell_h, min(bottom_margins) / cell_h),
        "motion_px": motion,
        "cols": cols,
        "cell": (cell_w, cell_h),
        "cells": [
            (-1.0, -1.0) if cell is None else (cell[0] / cell_w, cell[1] / cell_w)  # noqa: E501
            for cell in cells
        ],
    }


def main() -> int:
    entries: list[tuple[str, dict]] = []
    skipped_entries: list[tuple[str, str]] = []
    unexpected_skips: list[str] = []
    for res_relative in collect_sheet_paths():
        absolute = os.path.join(GODOT_ROOT, res_relative)
        reason = ""
        measured = None
        if not os.path.exists(absolute):
            reason = "missing"
        else:
            measured = measure(absolute, res_relative)
            if measured is None:
                reason = "not a body-sheet grid"
        if reason:
            allowed = EXPECTED_SKIPS.get(res_relative)
            if allowed is None:
                unexpected_skips.append(f"{res_relative} ({reason})")
            else:
                skipped_entries.append((res_relative, allowed))
            continue
        entries.append((res_relative, measured))

    if unexpected_skips:
        # Self-amnestying skips are how a new body sheet ships with no wall
        # slide at all. Refuse to emit a table that hides one.
        print("ERROR: unmeasurable sheets that are not in EXPECTED_SKIPS:", file=sys.stderr)
        for note in unexpected_skips:
            print(f"  {note}", file=sys.stderr)
        print(
            "Add each to EXPECTED_SKIPS with a reason, or fix the sheet grid.",
            file=sys.stderr,
        )
        return 1

    stale_allowlist = sorted(
        path
        for path in EXPECTED_SKIPS
        if path not in {skipped for skipped, _ in skipped_entries}
    )
    if stale_allowlist:
        # A stale entry is a re-amnesty channel: the sheet became measurable, but
        # the allowlist survives, so a later path break silently falls back to
        # "vetted skip" instead of failing. Close it historically.
        print("ERROR: EXPECTED_SKIPS entries that are no longer skipped:", file=sys.stderr)
        for path in stale_allowlist:
            print(f"  {path}", file=sys.stderr)
        print("Delete each entry -- a stale allowlist re-amnesties the sheet later.", file=sys.stderr)
        return 1

    lines = [
        "# GENERATED FILE -- do not hand-edit.",
        "# Regenerate with: py tools/measure_player_sprite_body_insets.py",
        "#",
        "# Wall anchor margin of each player body sprite sheet, as a ratio of the",
        "# sheet's cell width: one value per sheet per side, equal to the narrowest",
        "# raw drawn-bbox margin across its frames. It may be neither looser (the",
        "# playfield is not clipped, so a looser anchor paints over the pillar) nor",
        "# per frame (that translates the sprite by up to 32px between frames).",
        "#",
        "# SOURCE_SCRIPTS / SKIPPED_SHEETS let a coverage seal diff the real sheet",
        "# catalog against this table. SKIPPED_SHEETS is emitted only from the",
        "# tool's hand-authored EXPECTED_SKIPS allowlist -- an unmeasurable sheet",
        "# that nobody vetted fails the generator instead of landing here.",
        "#",
        "# SHEET_RESIDUAL_PX is a diagnostic: how far this sheet's narrowest frame",
        "# stops short of the wall, in cell pixels, at 1x paddle. It is the sheet's",
        "# own animation moving art inside the cell, not a wiring defect.",
        "extends RefCounted",
        "",
        "",
        "const SOURCE_SCRIPTS := [",
    ]
    for rel_source in SOURCE_GLOBS:
        lines.append('	"res://%s",' % rel_source)
    lines.append("]")
    lines.append("")
    lines.append("const MAX_PER_FRAME_MOTION_PX := %d" % MAX_PER_FRAME_MOTION_PX)
    lines.append("")
    lines.append("# Fallback anchor: the sheet's narrowest frame. Used as-is by sheets whose")
    lines.append("# per-frame motion exceeds the budget, and as the safety net everywhere.")
    lines.append("const SHEET_BODY_INSET_RATIOS := {")
    for res_relative, m in entries:
        lines.append(
            '	"res://%s": Vector2(%.5f, %.5f),' % (res_relative, m["anchor"][0], m["anchor"][1])
        )
    lines.append("}")
    lines.append("")
    lines.append("# Per-frame anchors, flat [left, right] per cell in row-major order, for the")
    lines.append("# sheets whose frame-to-frame motion fits the budget. Absent = stable anchor.")
    lines.append("# A cell with no drawn pixels is (-1, -1) and falls back to the sheet anchor.")
    lines.append("# Vertical margins (top, bottom) as a ratio of cell HEIGHT, narrowest across")
    lines.append("# frames. Only the rotation clamp needs these: rotating about the rect centre")
    lines.append("# turns the content's vertical extent into extra horizontal reach.")
    lines.append("const SHEET_VERTICAL_INSET_RATIOS := {")
    for res_relative, m in entries:
        lines.append(
            '	"res://%s": Vector2(%.5f, %.5f),'
            % (res_relative, m["vertical"][0], m["vertical"][1])
        )
    lines.append("}")
    lines.append("")
    lines.append("const SHEET_CELL_INSETS := {")
    for res_relative, m in entries:
        if m["motion_px"] > MAX_PER_FRAME_MOTION_PX:
            continue
        flat = ", ".join("%.5f" % value for cell in m["cells"] for value in cell)
        lines.append(
            '	"res://%s": {"cols": %d, "cell": Vector2(%.1f, %.1f), "insets": [%s]},'
            % (res_relative, m["cols"], m["cell"][0], m["cell"][1], flat)
        )
    lines.append("}")
    lines.append("")
    lines.append("# Diagnostics. residual = worst frame-to-anchor gap under the stable anchor;")
    lines.append("# motion = worst adjacent-frame sprite translation under per-frame anchoring.")
    lines.append("const SHEET_RESIDUAL_PX := {")
    for res_relative, m in entries:
        lines.append('	"res://%s": %d,' % (res_relative, m["residual_px"]))
    lines.append("}")
    lines.append("")
    lines.append("const SHEET_MOTION_PX := {")
    for res_relative, m in entries:
        lines.append('	"res://%s": %d,' % (res_relative, m["motion_px"]))
    lines.append("}")
    lines.append("")
    lines.append("# Vetted unmeasurable sheets (tool EXPECTED_SKIPS allowlist).")
    lines.append("const SKIPPED_SHEETS := {")
    for res_relative, reason in skipped_entries:
        lines.append('	"res://%s": "%s",' % (res_relative, reason))
    lines.append("}")
    lines.append("")

    with open(OUTPUT_PATH, "w", encoding="utf-8", newline="\n") as handle:
        handle.write("\n".join(lines))

    print(f"wrote {OUTPUT_PATH}")
    print(f"  {len(entries)} sheets measured, {len(skipped_entries)} vetted skips")
    per_frame = [row for row in entries if row[1]["motion_px"] <= MAX_PER_FRAME_MOTION_PX]
    print(f"  {len(per_frame)} per-frame anchored (residual 0), {len(entries) - len(per_frame)} stable")
    worst = sorted(
        (row for row in entries if row[1]["motion_px"] > MAX_PER_FRAME_MOTION_PX),
        key=lambda row: -row[1]["residual_px"],
    )[:4]
    for res_relative, m in worst:
        print(
            f"  stable: residual {m['residual_px']:>3}px motion {m['motion_px']:>3}px"
            f"  {os.path.basename(res_relative)}"
        )
    return 0


if __name__ == "__main__":
    sys.exit(main())
