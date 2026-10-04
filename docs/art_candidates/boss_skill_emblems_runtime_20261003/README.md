# Accepted boss skill emblems: isolated runtime candidate

The user accepted all 54 symbols and the common plate on 2026-10-03.
This candidate places those exact PNG bytes in
`godot/assets/sprites/hud/boss_skill_emblems/`, imports losslessly with mipmaps,
and provides the catalog API in HANDOFF section 9.

## Provenance and geometry

- Base: `15da728f15a267dfa12b66c356cb897197fb070c`, the main HEAD resolved when the new worktree was created.
- Branch: `codex/boss-skill-emblems-runtime-20261003`.
- Accepted source: `codex/boss-skill-emblems-a-20261003`, commit
  `0f2d8641ae14eba345c8fb1d94e426a80a057e43`, B8 merged manifest.
- Runtime filenames use the first runtime version, `_imagegen_v1.png`.
  Each manifest entry retains its actual accepted candidate path, including
  the seven B8 redraws and the B1 patrol-guards replacement.
- Plate: 192x256; symbols: 256x256 RGBA. Inner window: `(34,72,124,130)`;
  ring anchor: `(95,228)`. Alpha bounds use `(x,y,width,height)`.
- Consumer geometry: a 30x40 game-coordinate plate, with the cropped symbol
  fitted to 96% of the inner window while preserving aspect ratio.

The asset JSON manifest records accepted hashes and provenance. The GDScript
metadata companion in `scripts/stages/common/` avoids JSON parsing or disk access from query methods.
The catalog smoke checks that the two representations agree.

## Loading and consumers

`boss_skill_emblem_catalog.gd` owns the metadata, stage ID groups, immutable
texture cache and loading queue. `has_emblem`, `peek_emblem`, `peek_plate`,
and geometry getters only read memory. Unknown IDs do not request resources
or schedule the plate. A known load failure is recorded once and returns null.

`battle_boot_resource_prewarm_controller.gd` common step 11 admits the current
stage's IDs and pumps one imported texture at a time behind the loading barrier.
It uses `ProjectResourceLoader.prewarm_texture_threaded_step` with synchronous
fallback disabled. The existing plan indices stay unchanged. Stages 1 and 2
include their tower replacement opponents; repeated IDs for the two stage-7
forms share one texture. Every returned texture is a private `CanvasTexture`
with `TEXTURE_FILTER_LINEAR_WITH_MIPMAPS` and an imported diffuse texture.

The B7 gauge drawing connection remains owned by the separate Claude task.
This change does not replace the rail card art or add emblems to rail cards.

## Reproducible checks

From this worktree's `godot/` directory:

```powershell
py -3 ./tools/verify_boss_skill_emblems.py --report <evidence>/sources.json
./tools/run_smoke_tests.ps1 -Tests @('res://tests/boss_skill_emblem_catalog_smoke.gd', 'res://tests/battle_boot_resource_prewarm_smoke.gd')
./tools/run_warning_scan.ps1 -Paths @('scripts/stages/common/boss_skill_emblem_catalog.gd', 'scripts/core/battle_boot_resource_prewarm_controller.gd', 'scripts/stages/common/boss_skill_emblem_manifest.gd', 'tests/boss_skill_emblem_catalog_smoke.gd', 'tests/battle_boot_resource_prewarm_smoke.gd', 'tools/boss_skill_emblem_visual_qa.gd')
./tools/run_headless_load_check.ps1
./tools/run_boss_skill_emblem_visual_qa.ps1 -EvidenceRoot <evidence>/vulkan
git diff --check
```

The focused smoke exercises the actual production step-11 dispatch for all
seven stages, with existing unrelated card owners supplied as ready fixtures.
It checks cold/unknown queries, stage coverage, repeated/reverse-stage calls,
55 imported CanvasTextures, private filters, mip chains, accepted checksums
and JSON/GDScript agreement. The Vulkan QA uses the real step-11 owners
without those ready fixtures. It captures three pages at each of 1920x1080
and 3840x2160, with a 43x58 / 86x115 plate on light and dark backgrounds.
The 4K SubViewport is rendered at 4K and displayed inside a 1920x1080 window.
Plate-only counterframes prove that all 216 symbol samples contribute pixels;
rendering must leave catalog loader counters unchanged.

## Validation results (2026-10-04 KST)

Evidence root: `D:/tmp/boss_skill_emblems_20261003/runtime_evidence/`.
The candidate remains `review_pending`; no main-tree edit, integration or push
was performed. The final commit and capture links are recorded in
`D:/tmp/boss_skill_emblems_20261003/GATE_RUNTIME_RESULT.md`.

| Check | Result and evidence under the evidence root |
|---|---|
| Accepted PNG bytes, RGBA, size, alpha bounds, fully transparent border, lossless/mipmap settings | PASS, 55/55; `sources_final.json` |
| Inventory and exact scope | PASS, 54 unique IDs from 57 inventory rows, 126 paths; `scope_audit.json` |
| Real imported textures and production stage dispatch | PASS, 55 CanvasTextures with actual mip chains; `catalog_restored_20261003161112136.log`, wrapper exit 0 |
| Reverse leg | Expected FAIL after replacing the production stage ID admission with an empty list; 0 materializations, wrapper exit 1; `catalog_owner_reverse_20261003161018179.log` |
| Restored production source | SHA-256 `4e06468a25932282f2f82c19a94f40645884153663a7f20215cfa842105ef0d9`, identical to the pre-probe controller |
| Adjacent boot prewarm smoke | PASS, wrapper exit 0, no shutdown leak warning in the final run; `boot_deferred_exit_20261003160903833.log` |
| Focused warning scan | PASS, 6/6 scripts, wrapper exit 0; `warnings_final_20261003161112139.log` |
| Headless project load | PASS, graceful shutdown marker and wrapper exit 0; `load_final_20261003155901134.log` |
| Windowed Vulkan pixels | PASS, 216/216 samples, six captures, zero draw-time catalog loader work; `vulkan/2780_20261003161148831/visual_qa.json` |
| Strict Vulkan wrapper | RED, exit 1 solely for an ObjectDB shutdown warning; native exit 0 and visual terminal marker present; see baseline below |

The boot smoke now yields frames while waiting for the newly asynchronous
stage-2/3/4 common step. Its staged-module assertions are retained. Its deferred
exit lets the final coroutine unwind before the SceneTree shuts down.
An earlier concurrent run timed out in the existing R8 active-item check;
the final serialized run passed without increasing that timeout.

### Baseline findings and limits

- The ObjectDB warning also occurs with the exact base controller's common
  step 11, without loading the emblem catalog. The diagnostic run completed
  with `BASELINE_COMMON11_OK emblem_catalog_loaded=false`, native exit 0,
  and two leaked RefCounted instances with reference count 0. Evidence:
  `baseline_vulkan_32520_20261003161340470/`. This reproduces the warning on
  existing code; its root cause remains unverified. The strict QA wrapper
  continues to reject the warning rather than silently classifying it as clean.
- The editor completed all emblem imports, but also reported an unrelated
  parser failure in `tests/smasher_void_phantom_smoke.gd`: three references to
  missing `BossAiState.VOID_PHANTOM_REVEAL_DASH_MAX_DISTANCE`. That test and
  `boss_ai_state.gd` match the base HEAD; blob hashes are in `scope_audit.json`.
  This is not a clean whole-project editor import or full-suite result.
- Editor-generated sidecar changes outside the 126-path allowlist remain
  unstaged. They are not part of this candidate.
- The six Vulkan boards preserve accepted pixels and show the specified
  crop, centering and ring placement on light/dark backgrounds: **부합**.
  No new style migration, live B7 gauge connection, or full gameplay acceptance
  is claimed. The 4K proof is a native 4K SubViewport in a 1080p window.
