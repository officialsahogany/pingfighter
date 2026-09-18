# 뇌고장군 우레 — implementation and evidence

Third floor-4 boss, `ure` / `floor_04_ure`. Implemented in the dirty main
worktree without committing or pushing. [Gameplay design](../../stage4_ure_design.md).

## Source acceptance

- AutoSprite character `cmtrtsvaq000urtpam9bvnbw0`. All body motions were
  generated from the same padded frontal identity. Provider ids, jobs, raw
  grids and accepted/rejected records are in `source_manifest.json`.
- Nine body buffers, eight chronological frames each; 4x2 cells of 384x512.
  The walking source selects [0,2,4,6,8,10,12,15]; defeat v2 selects
  [0,3,5,7,9,11,13,15]. No synthetic motion, frame recentering or mirroring.
- A fixed walking-derived scale 0.8590604026845637 and target baseline
  (192,410) apply to every motion. The 132x176 canvas gives about 88 visible
  game units. Head, torso and drum retain identity and scale through the poses.
- First defeat was rejected for insufficient collapse; AutoSprite regenerated
  a visibly kneeling defeat. First ring was rejected for source-edge clipping;
  a padded source was reanimated and accepted. Rejected sources remain provenance
  and are not used by runtime.
- Ring: 4x4, 16 frames, 512x192 cells. Lightning: 4x4, 16 frames, 256x512 cells.
  Portrait comes from idle frame 0 crop [180,96,336,252].
- All gameplay-size frame sheets in `qa/` were visually inspected: readable
  face/drum, coherent body proportions, separate beat/cast/dash/result poses,
  no cell-edge clipping. Alpha below 32 is cleared; provider alpha otherwise
  remains intact. All twelve outputs have zero cell-edge alpha pixels.
- `tools/art/prepare_ure_assets.py` reproduces all outputs and the manifest
  with explicit grids and source/output SHA256. VRAM compressed, no mipmaps,
  largest atlas area 1024x2048. No new procedural shader/particle FX is authored.

## Runtime verification

- `run_ure_asset_import.ps1`: exit 0, terminal `ure_asset_import: ok`,
  verified BelowNormal, all twelve desktop textures materialized.
- Focused smoke wrapper: exit 0, `PASS=13 FAIL=0 TOTAL=13`. Includes Ure
  combat (36 checks), production integration, both Biyeon tests, Ponk
  round-boundary and ball-interaction tests, both Danhong tests, common cooldown,
  seven-locale names, floor/registry and map iconography.
- Common cooldown audit: 17 bosses, 48 cards, 41 time contracts; 42 timed
  skills advance across six real production frames without injected contacts.
  Floor contract covers standard/audition and three negative legs; the standard
  roster has 17 unique encounters and all three floor-4 slots are shipped.
- Reverse: temporarily remove only the Ure lookup from the real ball stepper.
  Unchanged combat assertions fail with wrapper exit 1 and three errors:
  interception commit, duplicate consumption, simultaneous player-contact priority.
  Restore the line; wrapper exits 0 with `ok checks=36`. No RED hunk remains.
- Focused warning wrapper: exit 0, 21 scripts, terminal
  `Godot warning scan passed with no GDScript warnings.`
- CI and pre-push inventories match at 451 entries.

- Headless load wrapper: exit 0, graceful application shutdown marker and
  `Godot headless load check passed.`
- First windowed Vulkan run: exit 0 and
  `Tower-ascent boss-entry Vulkan visual QA passed: floor_04_ure`.
  The actual Ponk -> Ure Tower transition, all skill phases, cleanup, defeat
  and result were inspected at 1280x720. The inspection found that ground
  warnings were partly obscured by the player and counter lightning activated
  the ordinary thunder card. The follow-up patch brightens bitmap warnings,
  adds a faint warning column, and keeps counter lightning on its own card.
  Final follow-up execution is recorded below.
A concurrent exclusive performance lane delayed the initial import on 2026-09-08;
it was not bypassed.

The standalone Vulkan harness emits the same ObjectDB shutdown leak warning
seen on the earlier Biyeon/Danhong routes. Its wrapper passes; the separate
production headless shutdown passes without that warning. This is functional
and visual evidence, not a zero-leak standalone harness or performance seal.
No full nightly or uncontended performance comparison was run.

## Final polish verification status

The first verified Vulkan captures are retained as `qa/runtime_v1_*.png`.
The follow-up changes affect warning bitmap opacity/size and the source card
of counter lightning; a new combat assertion covers the card ownership.
The previous 36-check result predates this additional assertion.

At 10:32:44 KST on 2026-09-08 another exclusive measurement window acquired
`D:/tmp/stutter_audit_0902/LANE_BUSY.flag`. Both standard final wrappers
refused to launch. The flag/token and other sessions were left untouched.
Final follow-up smoke, warning, load and Vulkan gates must be rerun after
that window releases; the earlier pass must not be presented as a pass of
the final polish.

Scoped diff checks pass. Full-worktree `git diff --check` reports existing
trailing whitespace in `godot/assets/fonts/NanumBrushScript-OFL.txt` lines
2 and 24. The index is unchanged/empty; HEAD remains
`23d60619d5d76512149fc5da220b8cc0d4b3734e`. No commit or push was made.

The shared worktree advanced from starting HEAD
`79aa0226b3af4718da51e2b98b9f525fb17494fb` to
`23d60619d5d76512149fc5da220b8cc0d4b3734e` during implementation.
Current shared locale and CI files lacked Biyeon registration from its earlier
accepted work; its name and two smoke registrations were retained alongside Ure.
