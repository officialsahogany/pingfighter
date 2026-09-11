# P2: Stage 1 first-window result texture prewarm

Acceptance: five consecutive Stage 1 first combat windows, each with
`process.frame.result_texture_prewarm max < 2000 us`. Record missing samples as
unobserved, never as zero. Preserve all attempted runs and the same display,
renderer, character, boss variant, loadout and first-window definition.

## Production cause and change

The supplied observations are shell delta 49 ms / result texture prewarm 34.9 ms,
with intermittent 91 / 308 / 22 / 35 ms and other runs without that spike.
Those old runs have not been independently remeasured by this change.

Boot step 18 previously deferred `prewarm_stage_clear_result_resources_step`
entirely to the intro. Its final substep contains the round-result texture
prewarm. Intro duration and the settlement asset workload therefore determined
whether the texture handoff finished before the first score. The scoreboard
coordinator could still consume a cold queue after 15/60 seconds of visible
scoreboard time.

Step 18 now calls the separate `prewarm_round_result_textures_step` barrier first.
It uses the existing character/stage/Stage-1-variant key and both score-order
spec lists, including chance-gem art. Settlement scene preparation keeps its
intro scheduling. The texture controller and the resource cache retain ownership;
normal score handling reuses the texture keys prepared during loading.

## Cache and timing receipts

BattlePerf logging or `PINGFIGHTER_RESULT_TEXTURE_PREWARM_TRACE=1` enables
`[ResultTexturePrewarm]` JSON lines. Completion logging is deferred outside the
`process.frame.result_texture_prewarm` sample. `get_diagnostics()` exposes the
current batch, including partial work, without printing.

| Field | Meaning |
| --- | --- |
| `phase` | `loading:<character>:<stage>:<variant>`, `score`, or explicit call |
| `spec_cache_hits` | The battle owner's keys already hold the expected texture |
| `project_cache_hits` | Shared ProjectResourceLoader cache supplies a texture to this owner |
| `engine_cached_requests` | ResourceLoader had the resource before a threaded request |
| `threaded_requests` | Accepted threaded requests, including an existing busy request |
| `requests[]` | Path, engine-cache state, request error and `load_threaded_request` CPU duration |
| `delay_updates` | Deliberate no-work score delay frames |
| `waiting_updates` | Updates that only poll an unfinished threaded request |
| `status_max_usec` | Maximum `load_threaded_get_status` CPU duration |
| `jobs[].harvest_usec` | `ResourceLoader.load_threaded_get` CPU duration |
| `jobs[].store_usec` | Total completion handoff CPU duration |
| `jobs[].project_store_usec` | Shared resource-cache store CPU duration |
| `jobs[].spec_store_usec` | Actual `store_texture_spec` callback CPU duration |

A ~0.04 ms sample alone does not distinguish a delay/poll from a cache hit.
Correlate the score batch receipt: warm spec hits with zero threaded requests
and an empty jobs list prove no completion handoff; waiting updates with pending
work prove only a cheap poll. Engine cache is process-local; OS file-cache and
GPU driver residency are not measured by these receipts. Fresh processes reset
the project/spec caches, while later entries in the same process can reuse them.

The current generic spec store assigns cache keys; its Smasher pixel wrapper
returns unchanged textures for result-sheet paths. Therefore the supplied GPU
upload attribution is not independently established by source alone. Separate
harvest/project-store/spec-store timings identify the expensive CPU boundary.

## Verification

Existing focused smoke files cover the production boot step holding on an
incomplete texture owner, selected context, completion handoff, continued intro
deferral of settlement assets, actual ResourceLoader texture completion, and
same-owner/shared-cache reverse conditions. No new CI smoke registration is needed.

Run the repository wrappers for:

- `battle_boot_resource_prewarm_smoke.gd`
- `battle_result_texture_prewarm_controller_owner_smoke.gd`
- `battle_resources_result_prewarm_defer_smoke.gd`
- `battle_result_prewarm_frame_coordinator_owner_smoke.gd`
- `battle_scene_bootstrap_result_prewarm_smoke.gd`
- `match_score_event_controller_smoke.gd`

The focused `res://tests/support/result_texture_loading_barrier_fixture.gd`
inherits the same production step-18 assertions from the broad boot smoke. It
can be passed to `run_smoke_tests.ps1 -Tests` when unrelated boot baseline errors
need separate reporting; the full suite still retains those assertions.

Run touched `.gd` warning scan, headless load and scoped `git diff --check`.
The negative control temporarily removes only the new step-18 barrier and must
fail the loading-hold/context assertions; restore that hunk and rerun GREEN.

Performance acceptance requires the original run/display/loadout conditions and
an admitted uncontended measurement lane. A concurrent-play Vulkan diagnostic
can verify the runtime route but does not certify the five-run performance gate.

## Executed evidence (2026-09-11)

Evidence root: `D:/tmp/result_texture_p2_20260911/`. HEAD observed at final audit:
`17b5f0210c9a51a42245f89e1b257b06c34ee79e`. Changes are uncommitted in the shared
working tree; unrelated WIP and the empty index were preserved.

| Gate | Actual result |
| --- | --- |
| Focused P2 + five consumer smokes | `PASS=6 FAIL=0 TOTAL=6`, wrapper process exit 0, `final_smoke.log` |
| Barrier removal counterproof | P2 fixture fails the loading-hold/context assertions, wrapper exit 1, `reverse_and_baseline.log`; barrier restored before final GREEN |
| Broad boot smoke | Eight perk-overlay assertions fail; original HEAD test with the new scheduling barrier absent reproduces exactly the same eight messages; separate baseline, not P2 GREEN |
| Touched GDScript warnings | Five scripts initially, final controller + support fixture after diagnostic changes: no warnings, exits 0; `warning_retry.log`, `final_warning.log` |
| Headless load | Graceful shutdown terminal + `Godot headless load check passed.`, exit 0, `headless.log` |
| Scoped diff whitespace | Exit 0 |
| Exclusive five-run admission | `S57_ADMISSION_BLOCKED ... measurement_started=false`, exit 3, editor PID 12064; `admission.log` |

Two fresh-process Vulkan Forward Mobile diagnostics used a 760x750 measurement
window, Smasher/Dalji, and the existing default repeated-serve fixture for 12
seconds. Each wrapper returned exit 0 with `companion_processes=1` and
`acceptance=diagnostic_only`; routine checks also ran during this diagnostic
session. They are not uncontended, original-condition five-run evidence.

| Diagnostic capture directory under `godot/.godot/codex_captures/` | Measured result prewarm max | Samples | Score batch |
| --- | ---: | ---: | --- |
| `stutter_f_probe_battle_51600_20260911092803820` | 65 us | 2 | 8 spec hits, 0 requests, 0 handoffs |
| `stutter_f_probe_battle_30592_20260911093202918` | 52 us | 2 | 8 spec hits, 0 requests, 0 handoffs |

The first diagnostic's loading batch starts at process frame 2098 and completes
at 2125, before the playable marker; the second completes at 2071 (start 2055).
Each has eight cold project/spec/engine paths and eight successful texture
handoffs. In the final diagnostic, request max=12 us, status max=6 us,
harvest max=11 us, and spec-store max=8 us. The loading-owner aggregate still
reaches 72.652 ms (first diagnostic: 162.804 ms), so that aggregate must not be
misreported as the GPU upload or the measured spec-store duration. The old
reported 34.9 ms completion stall was not reproduced or independently attributed.

`final.png` from the first Vulkan diagnostic was inspected: the actual Stage 1
scoreboard and result poses render. The score receipts demonstrate the low-cost
case directly: one delay update followed by an already-populated spec cache.
Original run1-run7 logs/display/loadout and an uncontended lane remain necessary
for the requested five consecutive first-window acceptance. **Performance gate:
UNVERIFIED, accepted runs 0/5.**
