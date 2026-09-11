# P2 rev1: Stage 1 score-result variant context

Candidate base: `73c911437d0c24c8d14b5be2b46163cafe1285cb`.
Branch: `codex/p2-result-variant-rev1-20260911`.
Worktree: `D:\codex_tmp\bosspong_p2_rev1_73c911437`.
No main-worktree source edits, integration, or push were performed.

## Production change and ownership

`match_score_event_controller.handle_score_event` accepts a score and queues its
result texture context. `_build_score_result_texture_context` now reads
`deps.owner.stage1_boss_variant` for both scoring sides. This is the same live
scene property read by
`battle_boot_resource_prewarm_controller.prewarm_round_result_textures_step`.
The resource facade retains responsibility for alias normalization. Invalid
scoring sides still return an empty context; ownerless calls retain Dalji.
No owner boundary or renderer implementation changed.

Previously the missing field selected the facade's Dalji default. After a Podo
or Gaksi loading barrier, the score queue therefore requested Dalji's two result
sheets. The reverse fixture removes just this field from the real score-event
controller; it does not replace the resource loader or draw path.

## Result-sheet and cache evidence

The fixture runs the production loading barrier, accepted score handler,
scoreboard, frame prewarm coordinator, actor-context builder, and Stage 1 boss
renderer with real imported sheets. Only score totals and the scene owner are
fixtures. It covers nonterminal player and boss scores at scoreboard timer 0.5 s.
This is a production-component-path check, not an autonomous full match.

| Vulkan leg | Scoring side | threaded | jobs | spec hits | project hits |
| --- | --- | ---: | ---: | ---: | ---: |
| Podo fixed | player / boss | 0 / 0 | 0 / 0 | 4 / 8 | 0 / 0 |
| Gaksi fixed | player / boss | 0 / 0 | 0 / 0 | 4 / 8 | 0 / 0 |
| Podo missing-field reverse, fresh process | player / boss | 2 / 0 | 2 / 0 | 2 / 6 | 0 / 2 |
| Gaksi missing-field reverse, fresh process | player / boss | 2 / 0 | 2 / 0 | 2 / 6 | 0 / 2 |

Each reverse first score stores `dalji_boss_defeat.png` and
`dalji_boss_victory.png` into the generic cache keys. Before drawing,
`battle_draw_actor_context.build` already supplies the correct scene variant to
`battle_draw_actor_result_context.sync_cached_result_textures`, restoring both
keys from the loading-prepared project cache. The actual renderer selects the
correct Podo/Gaksi victory/defeat texture, 3 columns and 8 frames, in every leg.
Vulkan captures show Podo and Gaksi, including the poisoned-cache reverse legs.
Corresponding 760x350 row crops have **0 changed pixels** between fixed and
reverse captures. No Dalji visual defect was reproduced in this draw path, so
there is no speculative renderer patch.

The reverse second score has `threaded=0, jobs=0, project_cache_hits=2`: the wrong
Dalji paths are now warm in the process cache. This directly demonstrates how
the missing-context bug can have a cheap subsequent update. The fixed path has
the correct sheets already in the spec cache. Hit counters count checks, not
unique sheets. Resource cache observations do not establish driver/GPU cache
residency; the reported run8 21.6 ms and earlier 0.04 ms timings were not
reproduced as timing claims by this component fixture.

## Validation receipt (2026-09-11)

Godot 4.6.2, mobile/Vulkan, NVIDIA GeForce RTX 5070, 760x750 capture. Wrappers
declare `-AllowDuringPlay`, verify BelowNormal priority, restore it in `finally`,
and use unique engine logs. The foreign measurement flag was absent at launch.
An existing editor remained open; no headless import was run. Assets and derived
imports were copied only after base source and `.import` hash checks, into the
task-local cache with a declared 2 GiB cap.

- Focused wrapper: **exit 0**, `PASS=3 FAIL=0 TOTAL=3`; score controller,
  result prewarm owner, and new variant smoke all emitted their `: ok` lines.
- Touched warning scan: **exit 0**, 3/3 scripts, no GDScript warnings/errors.
- Scoped/staged `git diff --check`: **exit 0**.
- Immutable focused inventory: **exit 1** in both candidate and exact base.
  Both report `missing=5 allowed=5 new=0 stale=1 errors=1`: the unrelated,
  restored `serin_click_runtime_smoke.gd` is still in the base allowlist.
  Candidate adds one existing test to both lists (476 -> 477) with no new
  missing or stale entry. This pre-existing aggregate failure is not repaired
  by the P2 candidate.
- Fixed Vulkan wrapper: **exit 0**, `engine_exit=0 errors=0 leaks=0`, terminal
  `P2_VARIANT_QA_OK exit=0`.
- Both fresh-process reverse wrappers: **exit 1**, `engine_exit=1 errors=2
  leaks=0`; only the first-score threaded/job assertions fail, as intended.
- Headless whole-project load: **wrapper exit 1, engine exit 0**, graceful
  shutdown marker present. Environment RED: sparse-tree menu/intro assets and
  derived imports are absent (first error: `main_menu_ink_cloud_mask.tres`).
  Hydration stopped at the 80 GiB storage reserve; D: free was 75.97 GiB.
  This gate is not GREEN. Full-match first-window `<2 ms` for five consecutive
  runs and the nightly suite remain **unrun**.

Early fixture captures had an incorrect project stretch size and temporary
RefCounted shutdown leaks. Final fixture explicitly sizes the content viewport,
keeps draw/capture helpers in named references, releases resources, and clears
the project cache. All earlier logs/captures remain available; they are not
included as final green receipts.

## Evidence and reproduction

Untracked raw logs, hydration hashes, and `summary.json` are in
`C:\codex_gate_trees\p2_result_variant_20260911_evidence`.
Final captures and JSON receipts are under `godot/.godot/p2_variant_qa/`:

- `all_3528_20260911124432053` (fixed four cases), PNG SHA-256
  `68df7c42ddead788c2ec7626b536af3ad8edb550867b3eb02d455fe7d7e3c4bb`.
- `podo_47904_20260911124509150` (reverse), PNG SHA-256
  `2809efe4a8af32dc3beaf282ed4b7dbac45b13c7e52cd30c9637f07c669e3c48`.
- `gaksi_28184_20260911124607181` (reverse), PNG SHA-256
  `60b59bdfa536916303a3473aec4476eadecc70b84777182341b4f79a4a53b6df`.

Run `godot/tools/run_stage1_result_texture_variant_qa.ps1` for fixed Vulkan QA.
Add `-Variant podo -Reverse` or `-Variant gaksi -Reverse` for the intentional
RED. Use separate processes so each reverse first score is process-cache cold.
The new headless smoke is registered in both focused CI and pre-push lists.
