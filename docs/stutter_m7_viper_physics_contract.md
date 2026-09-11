# M7 Viper physics revision gates

Base: `73c911437d0c24c8d14b5be2b46163cafe1285cb`.
Branch: `codex/m7-viper-physics-20260911`.
Evidence: `D:/tmp/m7_viper_20260911`.

## Production ownership and attribution

`battle_scene_actor_update_driver` calls `viper_player_controller.update`;
it owns config copying, skill activation, jetpack, shared movement and the
after-movement observer. `battle_scene_ball_update_driver` calls
`ball_update_controller.update`. Its context merges, skill motion and the
shared collision/movement owners remain in their original order.

`physics.viper.m7.player.*` splits config copying, skill runner, jetpack,
glide config, shared movement and the observer. `skill_runner.*` separates
lockon, immutable constants, command tracking and each activation delegate.
`jetpack.*` separates effective perk capacity, vertical state, and audio/FX.
`ball.context.*` distinguishes every merged owner, including the Viper
jetpack and skill projection. `ball.skill_motion` is the existing Viper
ball runner. `observer.cached_lookup` / `observer.availability` split the
callback below both frame-flow observer labels. Parent/child durations must
not be added to each other.

The run8 S1 Viper samples, weighted by each label's own `n`, give 713.642 us
player controller and 616.903 us ball controller. Their sample populations
differ (10198 vs 8203), so this sum is a historical scope indicator, not a
paired per-frame acceptance result. Pre/post frame-flow observers average
15.775 / 12.776 us. Their inactive wall-leap path already returns immediately;
there is no evidence for attributing the 1.3 ms total to those observers.

## Changed work and preserved live state

- Skill runtime observes seven raw inputs for a narrow jetpack projection.
  The prior full snapshot fallback remains for adapters and baseline mode.
- Ball collision projection compares its complete scalar/vector dependency
  tuple, including wall-leap state and whether clone entries exist. Nonempty
  clone collections always rebuild; nested same-size edits, movement, and
  last removal cannot be hidden by a size/hash cache. Public dictionaries
  retain independent nested storage. Direct writes and round resets are
  observed on the next query; caches belong to each runtime instance.
- Jetpack capacity projects the coefficient only when the effective level
  changes. Its authoritative level query still runs and supports levels
  above five, owner replacement, bonuses and debug writes.
- The immutable activation constants bundle is retained per runtime and
  returned as an independent shallow dictionary. Its nested arrays were
  already immutable script constants in the original implementation.
- Activation delegates are skipped only behind their proven no-op guards:
  no core-flip ticket, empty dual command buffer, no blade follow-up edge,
  no chaos startup/three-entry command, or no shadow-step edge.
  Partial dual buffers still expire through the existing delegate.

Input sequence frames, held-input timers, dash/grace timing, movement, hits,
RNG, audio cleanup, particles and effect-host cleanup continue at their
original rate. In particular EMP/ignition cleanup delegates are retained,
and both wall-leap observers remain live while the skill owns movement.
No player-facing stat or visual quality is intentionally changed.

## Seals

`stutter_m7_viper_revision_smoke.gd` compares the cached collision projection
against the original production builder, including direct writes, dynamic
timers, all wall states, same-size clone mutations, last removal, reset and
caller mutation. The narrow jetpack view is compared with the full snapshot;
capacity checks cover levels 0/1/5/9 and owner replacement.
`STUTTER_M7_REVERSE=1` forges a consumed collision revision after changing
the production timer; the same parity assertion must fail. The reverse hook
is in the test, not in production behavior.

Existing jetpack, shadow-step, blade-rush and wall-leap smokes cover the
activation, input, motion, forced return, reset and opposite branches.
Focused CI and pre-push register the new seal together.

`stutter_m7_viper_profile.gd` is an owner-level diagnostic with ground and
thrust/glide stimuli, 200 warmup + 2000 measured updates. It has no rendered
match and cannot establish shell doubling or live performance acceptance.

## Live paired acceptance (unrun)

The implemented collector is `tools/stutter_m7_viper_live_probe.gd` with
`tools/run_stutter_m7_viper_live.ps1`; `tools/analyze_stutter_m7_pairs.py`
enforces the frozen external `live_pair_policy.json`. Its normal start-card/map
entry supplies the real durable Tower base. Direct main-scene pilots lacked
that base and are retained as invalid diagnostics. The collector injects keys;
it does not teleport balls, reset scores, suppress spawns or forge save receipts.

Reference engine/display: 4.6.2, Forward+ Vulkan, RTX5070, fullscreen 3840x2160,
144Hz monitor, render/physics72, vsync off. Use run8 entry1 skills/perks and
authoritative Tower map seed549586487 (podo). Entry2 adds wall_leap_raid and
three active items and is a separate population. Current base source assets
are not a reconstruction of historical dirty run8 art.

Order: P1 A->B, P2 B->A, P3 A->B. Each leg is a fresh 90-second match window.
`STUTTER_M7_BASELINE=1` selects original projections/delegates; 0 is candidate.
Both acceptance arms use PROFILE=0, keeping ordinary production labels and
the normal logger flush interval. Optional child timers were used in pilots
for attribution. This policy was declared before the first paired leg.

The collector retains child sample dictionaries across the logger's parent-map
clear and harvests their remaining deltas. Frame eligibility requires current
and previous active combat, no serve wait/modal, one shell delta sample and
positive player and ball controller call counts. Keep every raw row. Require
at least1800 valid frames. Doubling is shell delta>=27776us at72Hz, with the
same valid population for numerator and denominator. All three B legs must
have <=20% doubling and <=500us mean player+ball per valid process frame.
Report separate call-conditioned means and catch-up counts as well.

Source/probe hashes, loadout and display must match; valid population ratio
within each pair must be0.75..1.3334. A foreign lane flag blocks regardless of
age. The wrapper atomically acquires its own token, explicitly declares
AllowDuringPlay, verifies BelowNormal and restores caller priority in finally.
No source/cache copying during legs. Non-editor companions invalidate
admission. Existing editor PID must match within each pair, CPU<0.20 core
per leg and difference<0.10 core. Every overlapping Git/LFS logical-IO sample
must be available and below32MiB/s. These are observed contention conditions,
not proof that no other OS activity exists. Retain invalid pairs and retry
both legs only for invalid admission, never to replace a slow valid result.

PilotB7 completed natural S1 scores and durable checkpoints: 2493 valid frames,
514.920us player +500.245us ball per frame, with one doubling frame. This
PROFILE=1 unpaired diagnostic does not meet the500us target or establish an
improvement from historical40% doubling. Shared dash update alone averaged
about105us/call and is now split below shared movement; it computes recharge
and recovery stats every tick before token/motion updates. Motion and timer
owners remain live. Do not infer that all controller cost is Viper projection.

The80GiB-respecting minimal S1 asset snapshot was materialized with matching
source/import/derived receipts; prior large-copy storage rejection is retained.
Current remaining admission blocker is a foreign LANE_BUSY.flag created at
2026-09-11 22:23:48 KST. The final collector warning/relaunch and three paired
legs remain unrun. See the candidate report for exact gate versions and logs.
