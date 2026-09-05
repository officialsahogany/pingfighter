# Stutter audit E-rev1 implementation note

Superseded in E-rev2: the loading pacing controller and all restore hooks are
removed. Loading preserves the display owner's cap/VSync and uses the existing
adaptive warmup budget. Batch harvesting, lookahead and parallel intro prewarm
below remain active. See `stutter_audit_0902_e_rev2_codex_result_20260905.md`.

## Owners

- `battle_loading_frame_pacing_controller.gd` owns the loading-only render cap
  and VSync snapshot. It never calls `BattleViewLayout.apply_render_fps_cap`, so
  the display setting and physics-tick owners are not mutated.
- `battle_scene_intro_frame_controller.gd` restores that snapshot at the first
  presentation edge that replaces the loading screen. `battle_frame_flow_controller.gd`
  repeats the idempotent normal restore at `battle_playable`; shell teardown is
  the independent cancel/error restore.
- `project_resource_loader.gd` scans every batch request for readiness, then
  admits all ready paths to one retained background harvest worker within the
  2.5ms loading work budget.
- `battle_boot_warmup_controller.gd` submits the next module group's scripts
  while the current group waits. During step 16 it also asks
  `battle_boot_resource_prewarm_controller.gd` to discover and request texture
  constants used by step 17, up to the existing eight-request window.
- The intro frame controller advances stage-clear result assets and
  non-first-frame overflow-choice art inside unchanged start-card, prologue,
  landing, and ball-spawn presentation time. Both scoreboard lanes remain as
  idempotent fallbacks if a slow worker outlives the intro.

## Cross-step sequence exceptions

Lookahead is request-only. The following operations remain strictly in their
existing ordered consumers and are never executed speculatively:

- selected-character runtime-node construction;
- tower offer resolution and owner-dependent runtime-node construction;
- Stage 7 prebattle video activation;
- frame-gated PSO prewarmer draws.

These exceptions are mirrored by
`STAGE_RUNTIME_LOOKAHEAD_SEQUENCE_EXCEPTIONS` in the production owner and sealed
by the focused E-rev1 smoke.
