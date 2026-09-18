# 청풍검객 비연 — accepted runtime candidate

Implemented in the dirty main worktree for the request to add a second floor-4
boss. Runtime id `biyeon`, Tower slot `floor_04_biyeon`. No commit or push.
Gameplay ownership and tuning: [design](../../stage4_biyeon_design.md).

## Source and sprite acceptance

- AutoSprite character `cmtrsoizc0019122bo3010rvw`; all body motions use the same
  padded frontal base. Provider asset/job ids and authoritative source grids are
  in `source_manifest.json`. No provider URLs or credentials are stored.
- Nine body sheets: idle, neutral frontal walk for each lateral direction,
  attack, dash, victory, defeat, stun, cast. Eight frames in explicit 4x2 cells,
  384x512 each. Walk source is 16 frames; chronological indices
  `[0,2,4,6,8,10,12,15]` are selected without motion synthesis or mirroring.
- One fixed transform across every body frame: scale 1.024, source anchor
  `(256,374)`, target anchor `(192,410)`. A 132x176 game-unit canvas gives the
  Menhera body class of approximately 88 visible units. No per-frame recentering.
- Wind: 16 frames, 4x4, 512x192 cells. Blade: 16 frames, 4x4, 112x256 cells.
  Portrait is an offline crop of the accepted idle identity. All twelve PNGs
  use VRAM compression, no mipmaps; source preprocessing found zero alpha pixels
  on cell boundaries. Provider alpha is retained, including jade cloth and ivory
  highlights; only alpha below 32 is cleared.
- `tools/art/prepare_biyeon_assets.py` deterministically reproduces the sheets.
  The runtime manifest pins source and output SHA256 values, explicit grids,
  cell bounds and fixed transforms. All frame previews in `qa/` were inspected
  at game size. Sword/scarf laterality, face, size, crouch and falling motion
  remain consistent. No new shader or procedural particle effect is authored.

## Runtime evidence — 2026-09-08

- `run_biyeon_asset_import.ps1`: exit 0, terminal `biyeon_asset_import: ok`,
  verified BelowNormal; all twelve imported desktop textures materialized.
- Final focused wrapper: exit 0, `PASS=5 FAIL=0 TOTAL=5`. Biyeon combat has 40
  checks. Integration executes effects -> pillar -> map, registered variant owner,
  real boss post-hit handler and background ball-motion application, imported
  body/HUD/portrait, replay/result identity, and registered FX cleanup. Ponk
  round-boundary and ball-interaction checks also pass.
- The common cooldown seal passes with 16 bosses / 45 cards, including 39 timed
  skills advancing across six real production frames with no contact injection.
- Reverse proof: temporarily remove the Biyeon stepper lookup, keeping all test
  assertions. Combat wrapper exits 1 with ten collision/commit failures. Restore
  that exact line; final combat returns `ok checks=40`. No reverse patch remains.
- Variant name suite passes all seven locales. Tower floor contract passes both
  standard/audition configurations and three negative legs; standard roster has
  16 unique visible encounters. Fresh floor-4 generation offers Ponk and Biyeon.
- Focused warning scan: 22 scripts, exit 0, no GDScript warnings. Headless load:
  exit 0 and terminal `Godot headless load check passed`. Scoped diff check passes.
- Real windowed Vulkan / RTX 5070 / 1280x720: production Ponk -> Biyeon Tower
  transition, entry, wind warning/active, blade warning/travel, strike, cleanup,
  defeat and result captures inspected. Wrapper exit 0 and terminal
  `Tower-ascent boss-entry Vulkan visual QA passed: floor_04_biyeon`.
  Accepted captures are `qa/runtime_*.png`. The first capture run exposed a QA-only
  nil size field; it was corrected to the real owner width/height and rerun.
- The standalone visual harness still prints the pre-existing ObjectDB shutdown
  leak warning also seen on the Danhong route. Its wrapper accepts the final run;
  this does not establish a zero-leak shutdown or performance acceptance.

## Existing failures kept separate

- `stage4_ponk_runtime_coordinator_smoke`: expects meditation's round reset to
  restore full cooldown. The unchanged concrete meditation owner preserves its
  cooldown; this fixture predates the current round-preservation contract.
- `stage4_ponk_fx_host_lifecycle_smoke`: the unchanged fake final-victory scoreboard
  lacks `is_match_won()`, required by the current production victory owner. Its
  downstream cleanup assertions therefore fail before reaching cleanup.
  Both tests preload the original Ponk concrete owners and do not depend on the
  new variant facade. Their files/owners were not changed for this task.
- An initial smoke command used a nonexistent `stage4_ponk_skill_smoke.gd` path;
  that invocation is not evidence. The actual focused Ponk tests are listed above.
- Full-worktree checks and unrelated dirty WIP are not a clean repository seal.
  No full nightly or uncontended performance measurement was run for this boss.
  Full `git diff --check` reports existing trailing whitespace in
  `godot/assets/fonts/NanumBrushScript-OFL.txt` lines 2 and 24; task paths pass.
  CI/pre-push smoke lists match at 446 entries after registration.
  Starting HEAD was `7241b944a81afee4046df9ff3ea8079876774c01`; concurrent work
  advanced HEAD to `79aa0226b3af4718da51e2b98b9f525fb17494fb` during this task.
