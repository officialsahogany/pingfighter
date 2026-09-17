# 흑경술사 묵현 — Stage 5 third boss

Implemented in the shared working tree without staging or committing.
Start HEAD: `9f7bcf023744207984f9709e8fc7436a3d17810f`.
The shared checkout subsequently advanced to
`4e0caf88497b99a5bf5e4ca84534ce6f4d153cef`; that change was not authored here.

Runtime ID `mukhyeon`, Tower slot `floor_05_mukhyeon`. Hongryun and Danhong
remain available. See [combat design](../../stage5_mukhyeon_design.md) and
[sprite contract](../../sprites/stage5_mukhyeon_sprite_contract.md).

## Assets

- AutoSprite v2 chibi base replaces the rejected tall v1 concept. All body
  jobs share that padded base; the hand mirror and tassel retain laterality.
- Nine separate body buffers, paired-mirror and shard FX, and an idle-derived
  portrait: twelve runtime PNGs. Cast deliberately shares attack source motion;
  the provider reported zero remaining credits before a dedicated cast job.
  No extra credits were purchased and the failed cast job was not retried.
- Offline fixed transforms, explicit source atlas coordinates and monotonic
  frame extraction. The runtime manifest pins source/output hashes and grids.
  Every cell was reviewed at game size, and all twelve output hashes/grids
  and zero edge-alpha counts were checked.
- Import wrapper exit 0: `mukhyeon_asset_import: ok`, verified BelowNormal,
  twelve desktop VRAM textures materialized.

## Evidence before final contact-width polish

- Focused wrapper exit 0: PASS=3 FAIL=0 TOTAL=3. Combat has 56 checks;
  production integration covers real update ownership, slot identity,
  imported assets, HUD, replay, map portrait and detached-FX/result cleanup.
- Common cooldown audit: 18 bosses, 51 cards, 45 timed skills over six
  production frames with no injected contacts. All 19 contact-triggered
  cards declare matching trigger contracts.
- Deliberate RED removed only the real stepper's Mukhyeon state lookup.
  Unchanged combat smoke failed with wrapper exit 1 and six errors covering
  portal commit/destination, shard interception, duplicate commits and
  simultaneous player contact. The exact line was restored; combat passed.
- Focused warning wrapper exit 0: 22 scripts, no GDScript warnings.
- Windowed Vulkan wrapper exit 0, terminal
  `Tower-ascent boss-entry Vulkan visual QA passed: floor_05_mukhyeon`.
  Actual Hongryun-to-Mukhyeon Tower loading and twelve 1280x720 captures cover
  entry, portal/shard warnings and active/consumed states, charge, cleanup,
  defeat and result. Retained under `qa/runtime_v1_*.png`.
- Regression invocation: nine tests passed (Mukhyeon combat; Danhong combat
  and integration; Hongryun contact-Starpoint and round lifecycle; Ure combat
  with 37 checks and integration; seven-locale names; floor contracts).
  The tenth path was mistyped as `tower_ascent_map_iconography_smoke.gd`;
  wrapper correctly failed with file-not-found. The actual file is
  `tower_map_iconography_contract_smoke.gd`; its rerun is pending below.
- Working-tree CI/pre-push lists match exactly: 455 unique existing test paths.
  This is working-tree inventory evidence, not a committed-tree or nightly seal.

The standalone capture emits its pre-existing ObjectDB shutdown leak warning,
also seen on Danhong/Biyeon/Ure routes. It is not a zero-leak harness result.
No uncontended performance comparison or full nightly suite was run.

## Final verification

The visible mirror glass motivated narrowing portal half-width from 38 to 20.
A negative test now covers a ball outside that glass (57 total combat checks).
At 17:28:34 KST another session acquired the exclusive performance lane.
The headless-load wrapper refused to launch; no token, flag or process was
changed. Final combat, warning, headless-load and Vulkan reruns are pending
lane release. Earlier evidence must not be represented as final-polish proof.
The flag remained present through 17:39 KST after repeated checks and more
than ten minutes of waiting. Only this task's waiting shell was cancelled;
no Godot process or measurement flag was touched. There is no unattended
validation job left running. Resume with the final four focused tests named
below, focused warning scan, headless load and the Mukhyeon Vulkan route.

Final focused paths: `stage5_mukhyeon_combat_smoke.gd`,
`stage5_mukhyeon_integration_smoke.gd`,
`tower_map_iconography_contract_smoke.gd`,
`tower_ascent_boss_registry_smoke.gd`.
The prior Ure final polish now has its 37-check combat and production
integration passes; its final warning/load/Vulkan follow-up remains pending.

Scoped tracked diff checks pass. Full-tree diff check reports only existing
trailing whitespace in `godot/assets/fonts/NanumBrushScript-OFL.txt` lines 2,24.
The index is empty. No commit or push was made.
