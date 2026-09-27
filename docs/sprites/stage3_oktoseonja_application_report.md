# 옥토선자 v4 칠한 치비 고프레임 적용 검증 (2026-09-28)

Status: implemented and verified on the isolated branch
`claude/oktoseonja-highframe-20260927` (base `b1bfd9a69`), worktree
`E:/claude_tmp/bosspong_oktoseonja_highframe_b1bfd9a`. Landing on the main
branch is the control tower's step. Handoff, changed files and the main-tree
WIP relationship: `docs/art_candidates/oktoseonja_highframe_20260927/README.md`
(관제탑 인계). Contract: `docs/sprites/stage3_oktoseonja.md`.

With this branch HEAD draws 옥토선자 from sprites for the first time; before it,
`stage3_variant_boss_renderer._draw_alice` drew the procedural ellipse.

## Evidence (isolated tree, standard wrappers, BelowNormal, unique logs)

| Gate | Result |
| --- | --- |
| Focused warning scan, 7 touched `.gd` | `Godot warning scan passed with no GDScript warnings.` (7/7) |
| `stage3_oktoseonja_sprite_smoke` | `PASS=1 FAIL=0 TOTAL=1`, 361 cells, F5 picker leg included |
| Focused regression, 42 smokes | `PASS=39 FAIL=3 TOTAL=42`; the 3 failures are base-commit baselines (below) |
| Counterproof runner, 31 variants | baseline GREEN, `red=31/31` |
| Headless project load | `Godot headless load check passed.` |
| `git diff --check` | clean |
| Visual QA tool, 1920x1080 Vulkan | `motions=14 frames=361`, bitmap vs fallback 454,252 changed pixels; `-RevertSpriteFixture` 0 changed pixels (expected failure) |
| F5 acceptance capture, 1920x1080 Vulkan | `QA_OKTO_ACCEPT ok`; 14/14 sheets `CompressedTexture2D` from `v4_painted/`; 35 captures |
| Scoreboard clearance (capture) | walk-apex ear tips game y 48.1 vs band 44; stun stars from game y 51.8 |
| 60 fps comparison video | `D:/tmp/boss_highframe_20260927/oktoseonja/oktoseonja_v1_8cell_vs_v4_highframe_60fps.mp4` (outside the repository) |
| VRAM | 14 sheets, 38,605,528 bytes BPTC |

Baseline failures, each reproduced without HF-O involvement:

- `stage3_map_port_smoke`: the Stage 3 연묘 (Menhera) battle sheets are absent
  at `b1bfd9a69` (only two result sheets exist under `stage3/yeonmyo/`), so the
  boss renderer asserts fail. HF-Y scope.
- `stage_actor_transient_cleanup_smoke`: `inactive Stage 8 actor renderer
  should clear transient canvas items`. Stage 8 owner; not touched here.
- `debug_menu_direct_switch_smoke`: F9 does not switch away from an open stage
  picker. The smoke uses a fake picker; it fails identically with the
  base-commit `stage_debug_picker.gd` swapped in.

`variant_boss_ball_path_snapshot_smoke` (recorded RED on 9/26 against the
Oktoseonja WIP) is GREEN on this branch. The RED reproduces only with the
main-tree 경화수월 cut-in WIP (`boss_full_skill_cutin_state` early return),
which this branch does not carry; its repair belongs to the cut-in lane.

## Acceptance captures

`docs/art_candidates/oktoseonja_highframe_20260927/oktoseonja_highframe_acceptance_board_v4.png`:
idle, walk across one hop cycle and its apex, the twirl, ball contact, both
casts, both dashes, a real status stun, point won/lost on the real scoreboard,
the real loot-phase match defeat (slump at 2.0 s, sulk at 3.8 s) and the
Stage 3 continue portal.

## Known limits

- Continue portal: the Stage 3 `boss_victory_sheet` spec (HF-Y lines of
  `battle_resources.gd`) draws the 연묘 victory sheet whatever the variant. The
  Oktoseonja high-grid sheets stay out of that key (directive §0.6). A
  variant-aware portal needs a change on the continue projection or result spec
  side, left to the control tower.
- The sheets load on every Stage 3 entry whatever the variant (the existing
  structure the 포웅귀 FX textures also use) and stay in the loader cache.
- The 경화수월 captures show HEAD's mirror-world background
  (`stage3_alice_mirror_presentation.gd`, unchanged).
