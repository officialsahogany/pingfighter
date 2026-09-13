# Feedback25 batch B candidate

Base: F2 `1f09d2bdd37936a82c1ffbe647719f3d22214264`.
Branch: `codex/fb25-b-floor-ember-20260913`.
Worktree: `E:/codex_tmp/bosspong_top_bar_cost_20260912`.
The previous D1 session's exact 22-path, unverified WIP was preserved separately
on `codex/d1-top-bar-cost-seal-20260912` as
`c1760a172b23ac6c91de0d36f6a7c30701b8ff2a`. No asset ghost modifications were staged.
Control tower owns landing. No main source edit, integration, push or headless import.

## Rev1 — adjacent slot order and evidence size (2026-09-13)

Follow-up to `482e3b4ee96416188e2a10ee088d699a368ccfce` on the same branch and
worktree. Per the control tower's rev1 handoff, the next flame now lights beside
the existing lit flames, then continues outward. Target slot is `from + index`,
the pickup envelope is `from + arrived - 1`, and the lit mask is
`slot < before + arrived`. On the player row this is screen right-to-left.
The E1 key/type contract and temporary `play_starpoint_collect` cue are unchanged;
dedicated charge SFX still awaits the user's asset.

Updated positive assertions in `godot/tests/fb25_b_floor_ember_charge_smoke.gd`
lines 101–104 check slots 0 and 1 lit / slots 2 and 3 dark, the 1→2 pickup envelope,
and descending E1 target x coordinates. Running these assertions against the
previous runtime produced the intended **wrapper exit 1**. After repair the
production smoke passes **57 checks**, `Smoke summary: PASS=1 FAIL=0 TOTAL=1`,
**wrapper exit 0**. The existing formula/hold reverse runner is unchanged:
line 41 still requires `amount 2 -> 3` or
`phase exit clears display override without a HUD query`. Both copied mutations
produce expected RED/exit 1; the reverse wrapper exits 0 and production hashes
remain unchanged. The phase-exit assertion is now at smoke line 138.

The existing noncombat surface smoke also passes, `PASS=1 FAIL=0 TOTAL=1`,
wrapper exit 0. Five touched scripts pass the focused warning scan (wrapper exit 0). Vulkan QA
passes (wrapper exit 0), including actual HUD target geometry at both original
resolutions and the 14 zero-count F2 framebuffer comparisons. At charge +0.75 s,
the recaptured middle frame shows two contiguous blue flames: existing slot 0
and adjacent slot 1. The 2020-wide first three target x positions are
837.562, 805.702 and 773.842, matching that order. Economy is 4 while display is 2.

Only four 50% PNGs remain in the repository, all **1010×623** and below the
1,500,000-byte limit. The QA producer now always stores full-size originals in
the ignored raw directory and publishes only these four reduced images; reruns
do not republish 4K PNGs. `capture_receipts.json` remains and records the original
framebuffer sizes and corrected targets.

| Published PNG | Bytes |
| --- | ---: |
| `2020x1246_preview_plus2.png` | 1,326,038 |
| `2020x1246_preview_plus3.png` | 1,326,040 |
| `2020x1246_charge_middle.png` | 1,326,080 |
| `2020x1246_charge_end.png` | 1,326,450 |
| Total | 5,304,608 |

Original evidence and rev1 logs are retained relative to `godot/.godot/`:

- Before repair: `fb25_b_rev1_originals_20260913051411533/`, eight original PNGs,
  two receipt files and `preserved_hashes.json`; all copied bytes verified.
- Recaptured originals: `fb25_b_visual_47740_20260913051653072/`, including the
  full-size `2020x1246_charge_middle.png`, 4K originals and engine log.
- Old-order RED: `fb25_b_rev1_order_red.log`.
- Positive smoke: `fb25_b_rev1_smoke_retry.log`.
- Noncombat regression: `fb25_b_rev1_noncombat_retry.log`.
- Reverse: `fb25_b_rev1_reverse.log` and
  `fb25_b_reverse_47484_20260913051625944/{formula,hold}.log`.
- Warning: `fb25_b_rev1_warning.log`; Vulkan: `fb25_b_rev1_visual.log`.

The first concurrent smoke wrapper hit a shared `codex_logs` directory cleanup
race before running the batch B test. That attempt is not a functional failure;
the test was rerun after the other wrappers completed. Its log remains
`fb25_b_rev1_smoke.log`. Full headless boot is **not rerun in rev1**, as the handoff
assigns its known cache/environment RED to the control tower's landing tree.
Status remains `review_pending`; no integration or push.

## Implementation

B1 shares one normal/event victory predicate with settlement. It deduplicates
node IDs and uses `segment_floor` before `floor`. The cached next-floor preview
refreshes only at ledger changes, run preparation and restore. Requested healing
is `clamp(1 + fights, 2, 4)`; existing max clamping and `ember_history.delta`
record the actual grant without a schema increment.

B2 draws one blue flame and `+N` on the next floor's fullscreen plaque, clipped
to map content, with deterministic 2.4-second breathing from the map clock.
The renderer change is ten added lines (two existing signature/call lines changed).
`last_floor_ember_badge_anchor` retains `floor: int`, `center: Vector2` (flame
center), and `plaque_rect: Rect2`. Legacy map plaques have no badge.

B3 freezes the request when arrive-vanish begins, pays once when the charge begins,
then advances the display hold at each arrival. New player slots light next to
the existing lit slots and continue outward (screen right-to-left); the HUD's
continuous slot mask agrees with E1 targets.
Click, Enter, Space and joypad A skip after 0.25 seconds, confirming the remainder
and presenting only its final arrival. Natural completion, skip, phase exit,
reset and restore release the hold. Mid-charge snapshots are non-stable and the
persistable exporter returns empty through the following map fade, until arrival
completion. The original completion grant remains an idempotent fallback.

Temporary audio cue: **`play_starpoint_collect`**, one-shot; a dedicated charge
sound awaits the user's asset. E1 flight/ignition FX is not included. This candidate
already lights the production HUD without E1.

## Timing

The original transition takes 3.73 seconds. Charge starts at 3.45 seconds.

| Actual count | Added charge | Total transition |
| ---: | ---: | ---: |
| 0 | 0.00 s | 3.73 s |
| 2 | 1.28 s | 5.01 s |
| 3 | 1.44 s | 5.17 s |
| 4 | 1.60 s | 5.33 s |

Arrival times relative to charge start: `0.72 + i * 0.16` seconds.

## E1 contract

`flow.get_floor_ember_charge_visual_model()` returns the same Dictionary instance.
Consumers treat it as read-only. Buffer sizing occurs on transition boundaries;
sampling changes scalar fields/arrival flags, and target geometry updates only
when the actual HUD receipt changes. No image scans, loading or gameplay RNG.

| Key | Type | Meaning |
| --- | --- | --- |
| `active` | `bool` | Charge segment active |
| `count` | `int` | Actual `to - from` grant |
| `elapsed_sec` | `float` | Time since charge start |
| `origin` | `Vector2` | B2 flame center, otherwise projected plaque right center |
| `targets` | `PackedVector2Array` | New HUD flame centers, adjacent slot first then outward (screen right-to-left) |
| `arrival_times` | `PackedFloat32Array` | Relative arrival times |
| `arrived` | `PackedByteArray` | Display-synchronized 0/1 flags |
| `skipped` | `bool` | User skipped this charge |
| `hud_available` | `bool` | Production row drew in the current/preceding process frame |

The existing row draw supplies geometry without recomputing its layout in the
charge sampler. If unavailable, targets fall back to the viewport's top center.
The badge disappears on payment; `origin` remains captured for E1.

## Initial B validation (`482e3b4ee`, historical)

Functional and pixel gates are GREEN. Full headless boot is **environment RED**;
this is an isolated implementation candidate, not a fully accepted or landed change.

| Gate | Wrapper exit | Evidence |
| --- | ---: | --- |
| `run_smoke_tests.ps1 -Tests res://tests/fb25_b_floor_ember_charge_smoke.gd` | 0 | 56 checks, zero failures; `Smoke summary: PASS=1 FAIL=0 TOTAL=1` |
| Existing run rules, noncombat surfaces, settlement and settlement renderer smokes | 0 | `Smoke summary: PASS=4 FAIL=0 TOTAL=4` |
| `run_fb25_b_floor_ember_reverse.ps1` | 0 | Copied fixed-2 formula and uncleared hold each produce expected assertion + test FAILED + wrapper exit 1; production hashes unchanged |
| `run_warning_scan.ps1 -Paths` (all 23 touched/new scripts) | 0 | No GDScript warnings or serious errors |
| `run_fb25_b_floor_ember_qa.ps1` | 0 | Actual Vulkan root framebuffer: eight captures, two requested resolutions; single late top band on every surface |
| Zero-count baseline comparison | 0 (Vulkan wrapper) | Immutable F2 fade script loaded from Git; equal original visual fields and identical full framebuffer bytes at seven timeline points per resolution (14/14) |
| `tools/verify_agent_harness.ps1` | 0 | Mirror 64 files, 10 verifier fixtures; `agent harness verification: ok` |
| `run_headless_load_check.ps1` | **1** | Engine 0 and graceful shutdown, but missing baseline character-select assets/imports emit serious errors |

Headless cache diagnosis: 75 resource paths need an estimated **3,431,183,428
bytes** of source/import materialization. E: free at admission was 87,373,643,776
bytes, leaving only 1,474,297,856 bytes above the **80 GiB** reserve. No additional
bulk materialization was admitted. The missing resources are character Live2D,
character-select backdrops and mandalas; this batch changes none of them. The
reserve policy and foreign measurement lane were preserved. Full boot must be
rerun in a hydrated candidate environment before final acceptance.

The pixel fixture uses the production battle drawer, flow renderer, screen-space
policy, scoreboard bridge and mini row. It starts a real route transition after
normal victory commits, then sets the existing floor-reveal receipt to floor 2
to inspect the post-reveal arrival interval. The reveal effect itself is unchanged.
Actual rendering found and fixed the new `ember_charge` segment missing from the
screen-space policy; otherwise the map and late top band disappeared mid-charge.

`capture_receipts.json` records plaque origin, HUD target centers, arrival flags,
economy and the actual draw trace. Middle is charge +0.75 s: economy 4, displayed
2, arrival flags `[1,0,0]`; end is +1.44 s: displayed 4, hold released. Both hide
the paid badge. Preview badge versus hidden-badge pixel counts were 1,801/1,812 at
2020x1246 and 6,367/6,368 at 3840x2160 for +2/+3. Rev1 preserves the original PNGs
under `.godot/` and publishes only four 1010x623 PNGs (50% of 2020x1246) here;
4K PNGs are excluded. Filenames and receipts retain the source resolution.
`zero_count_pixel_receipts.json` records
the 14 immutable-baseline comparisons.

Retained local logs (relative to `godot/.godot/`):

- Production: `fb25_b_smoke_20260913030151880.log`.
- Regressions: `fb25_b_regressions.log`.
- Reverse: `fb25_b_reverse_46316_20260913025522094/{formula,hold}.log`.
- Warning: `fb25_b_warning_latest.log`.
- Vulkan: `fb25_b_visual_22036_20260913030546946/{engine,wrapper_output}.log`;
  hidden-badge PNGs and original F2 script remain beside them.
- Harness: `fb25_b_harness_final.log`.
- Environment RED: `fb25_b_load_20260913025521871.log` and
  `fb25_load_cache_plan.json`.

Earlier parse/cache/fixture failures and rejected captures remain under the same
ignored task log area; they are not acceptance. No full nightly, manual real-play
or controlled performance acceptance is claimed. The exact staged tree inventory
and final diff checks are recorded in `gate_results.json` alongside log hashes.
