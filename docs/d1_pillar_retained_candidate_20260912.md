# D1 pillar HUD candidate — 2026-09-12

This is an isolated implementation candidate, **not a live-performance PASS**.
Base: `2abe6084293e4d85be9e30c54826808da5b189dc`.
Branch: `codex/d1-pillar-retained-20260912`.
Worktree: `E:/codex_tmp/bosspong_d1_pillar_20260912`.
Evidence: `E:/codex_tmp/d1_evidence_20260912`.
The main checkout was not edited, staged, reset or integrated by this task.

## Change and ownership

All stage pillar HUD adapters converge on `stage1_pillar_ui_renderer`. Its
normal gauge, dash, sensor and skill-slot renderers now submit ordered commands
to a fixed 96-CanvasItem pool prepared in stage resource prewarm. The pool is
canvas-local; it is never created in `_draw` or the first visible battle frame.

- Static: cluster underlay, gauge background/frame/glass/jade/text, dash atlas
  body/frame/glass/bell/count/block tint, skill sockets/icons/symbols, sensor
  bezel, and fallback currency chrome/text. Keys include geometry, textures,
  font, colors, status, tokens, slots, readiness, rounded text and cache
  materialization as applicable. Nested mutable inputs are snapshotted.
- Dynamic: liquid/fill, cooldown and duration masks, ready/activation/boost
  feedback, sensor progress, and transitional frame spin. Cache completion and
  a state change invalidate the affected static command, not the whole HUD.
- Existing top-mini score/currency retention is unchanged. Boss-card rails,
  active-item trays, combo/firearm drawing, and special Horn/Odin alternate
  panels are not newly split by D1. This candidate does not claim that every
  static element inside those separate owners is retained.
- Inline fallback preserves ordering during modal/hint/cutin/spawn/serve and
  pointer-tooltip presentations. An unprepared/oversized consumer also keeps
  the immediate route. A skipped parent HUD submission hides the layers in
  the same render and clears orb FX. Pending FX attachment is canvas-local.
- `PILLAR_HUD_RETAINED_REVERSE=1` restores the immediate route for fresh-process
  comparisons. `--reverse-static-redraw` deliberately violates the redraw seal.

`draw.shell.total` is deferred until children finish and includes parent CPU,
retained-host visibility bookkeeping and child callbacks. The new
`draw.pillar.retained.total` attributes the moved work separately. Nested HUD
labels and their maxima must not be added together or treated as shell totals.

## Functional and pixel evidence

| Gate | Result | Evidence |
|---|---|---|
| Focused production-renderer smokes | 7 PASS, 1 baseline FAIL; wrapper exit 1 | `smoke_final.log` |
| D1 mutation/ownership/accounting smoke | PASS; wrapper exit 0 | `smoke_suite_02.log`, `smoke_final_accounting.log` |
| Headless application load | PASS; wrapper exit 0, graceful shutdown marker | `headless_second.log` |
| Touched GDScript warnings | 14/14 clean; wrapper exit 0, follow-up QA/host scans | `warning_final_01.log`, `warning_final_qa.log`, `warning_final_host.log` |
| Windowed Vulkan pixels | Three states, each 0 changed pixels; wrapper exit 0 | `vulkan_base/`, `vulkan_09/`, `source_pixel_seal.json` |
| Actual engine redraws | N=60, static=0, dynamic=840 | `vulkan_09_wrapper.log` |
| Reverse invalidation observation | 228 static draws over 12 frames | `vulkan_09_wrapper.log` |
| Intentional RED counterproof | N=60, static=1140; engine/wrapper exit 1 | `vulkan_red_wrapper.log` |
| HUD/FX hide, return, later overlay order | PASS; overlay pixel difference 0 | `vulkan_09_wrapper.log` |
| Harness and generated skill mirror | PASS; exit 0 after materializing ignored mirror | `harness_02.log` |

Pixel comparison uses real production HUD renderers/textures on a frozen
2020x1246 Vulkan Mobile canvas (Godot 4.6.2, RTX 5070), not an image mockup.
The five original renderer sources were temporarily restored to the exact base
inside the isolated worktree using reversible patches, then candidate sources
were restored and hash-verified. Every pixel in each full captured canvas was
compared, including the corresponding pillar areas. See
`source_pixel_reverse_receipt.json` for source hashes. Cases cover gauge/token
changes, slot replacement, cooldown/duration, sensor readiness and currency.
This proves those common HUD cases, not a complete S2-S4 battle-scene render.

All attempts are preserved. Early failures exposed glass-cache materialization,
FX hide/ownership and test-source-routing issues and were corrected. `vulkan_08`
terminated before its completion marker with shutdown resource diagnostics;
its engine exit 0 is **not** a passed seal (wrapper exit 1). `vulkan_09` completed
all seals and exited 0. No positive timing leg is selected as acceptance.

## Baseline failure and performance disposition

The existing `scoreboard_top_mini_retained_host_smoke.gd` cannot compile the base
`ember_top_mini_row_renderer.gd`: line 173 declares `frame` a second time in the
same scope. Its working-file Git blob equals the base blob
`8771268168de25a6843cde2325fdb729959bcff6`. The isolated focused scan identifies
the duplicate directly (`ember_baseline_scan.log`, wrapper exit 1 despite engine
exit 0). D1 did not alter this file. The main-menu headless load does not prove
that this battle dependency compiles.

The supplied run9/run9b logs were read and all parsed windows retained in
`run9_windows.json`. Run9 records Viper and complete loadout rows, including the
four skills `shadow_step`, `marshal_kick`, `blade_rush`, `wall_leap_raid` and
active slots `long_boost`, `campfire`, `banana`, `holy_barrier` at the first
recorded entry. Later entry rows must be matched separately; the frozen HUD
fixture is not that full loadout or its combat/VFX workload.

**UNRUN / NOT ACCEPTED:** valid live-play `draw.shell.total max <=9ms` and S2-S4
doubling reduction >=15 percentage points. A main-tree editor and interactive
game were active during this task; they were preserved. Routine validators ran
through guarded wrappers at BelowNormal priority with unique logs. No exclusive
performance lane was claimed and no contended run was admitted as performance
evidence. The fixture OFF/ON/ON/OFF samples are diagnostic only; every sample
and outlier is retained. They cannot sign off the live-play target.

Reentry requires a compiling battle baseline, the requested admitted exclusive
lane, and matching per-stage run9 loadout/display/content windows in fresh
OFF/ON and reverse legs. Until that comparison passes, D1 remains a candidate
with partial HUD-owner coverage and must not be reported as landed or as a
completed performance repair. Nightly and full CI were not run locally.
