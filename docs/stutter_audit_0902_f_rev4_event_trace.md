# Batch F rev4 event and tick attribution

Source baseline: `b13911a97fb20f962f0ef096c914c9474fbeb0ef`. Measurement worktree:
`D:/codex_tmp/bosspong_g_gate_4e6817c99`. All 17,931 materialized tracked files
matched committed blobs, committed LFS objects, or text differing only in EOL.
The raw-content receipt is `gate_exact_head_receipt.json` in
`D:/tmp/stutter_audit_0902/f_rev4_b13911a97_20260906`.
Some committed raw binaries already have LFS attributes; Git's clean filter
reports them modified even when their bytes match the committed blob. No asset
was replaced to hide this baseline representation discrepancy.

## Diagnostic ownership

`battle_perf_event_trace.gd` is a disabled static diagnostic ingress. The battle
probe attaches the existing frame ring's integer event sink after loading and
detaches before capture, dumping, and teardown. Production owners still own
all gameplay, audio, effects, RNG, and state changes. No callback owns the game.

Events: score 3, serve 9, rally contact 10, boss cast 11, item grant 12,
successful item use 13, companion contact 14, VFX payload creation 15,
GameAudio stream playback start 16. Audio marker IDs identify their actual
`play()` call site; generic pitch helpers do not uniquely identify an asset.
VFX markers cover the common impact/ball payload factories, not every bespoke
stage FX producer. Unmarked events must not be reported as absent.

Boss IDs 100–108: Dalji spinning top, Dalji whip, speed defense, quake,
water cannon, Kuromi overdrive, Ponk illusion, magnetic field, meditation.
IDs 109–113: Kuromi eating, awakening, tail whip, tear shower, curse chest.
The default stage bosses are covered; alternate boss variants are outside
this trace's declaration. No forced RNG seed is introduced into play.

The ring retains each physics component per individual tick, independently
of its existing frame totals. It reports event overwrite counts and accepts
up to 128 explicit component labels instead of silently truncating at 96.
The probe uses 16,000 frames, 32,000 ticks, and 131,072 events. Dumps happen
after the observation interval; capacity/coverage must be audited per leg.

## Validation before measurement

- Production ring smoke: wrapper process exit 0 and terminal `ok`.
- Removed event-route fixture: wrapper exit 1; expected 2 actual contact
  events, observed 0. Preserved as `trace_reverse_01.log`.
- Same production VFX payload and next global RNG result with tracing ON/OFF.
- Separate first/catch-up tick component values 7,100/700 microseconds.
- Standard warning wrapper, one call for all 26 touched GDScripts: exit 0.
- Standard headless-load wrapper: exit 0, graceful shutdown terminal.
- Initial QA driver warning invocation included a PS1 path and was rejected
  before scanning. `trace_warning_01.log` is preserved; corrected driver
  invocation is `trace_warning_02.log`. These are not performance evidence.

Canonical observations keep LOG/SAMPLES on and DETAIL off. `-CanonicalRing`
is the single ON/OFF control, requiring `-Canonical`. The event and tick
recording cost is included in this comparison. No performance acceptance is
claimed until the requested independent measurements are analyzed.

F-PROD-04 missing Mokrin method and main-tree `battle_field_fx_scope.gd:30`
remain separately recorded, outside this candidate's scope.

## Initial ON/OFF decision and attribution extension

`ring_overhead_01`: S2 OFF1 47/50, ON1 42/56, OFF2 35/52, ON2 36/44
eligible doubling windows. Absolute paired count differences 5 and 1 do not
meet the required two-pair condition. Ring ON is not admitted as canonical
acceptance evidence. All four collected with engine/wrapper exit 0, serious 0,
companion 0. Their canonical denominators differ; none is silently changed
to 59. Boot gates were 246.941, 99.909, 235.275, and 57.790 seconds.

The two ON rings contain 231 doubled frames and no overwritten events.
They expose post-input-gate overflow prewarm costs up to 361.990 ms and
wall-clock gaps up to 2699.921 ms that shell components do not explain.
The existing logger generates and prints its periodic report after the shell
draw timer has stopped. A further diagnostic extension measures its boundary,
gap, spikes, spike-window, physics, and samples phases directly into the ring,
with event 17 (`log_flush`). It leaves the canonical sample dictionary and
its window reset unchanged. The probe also times its own begin print and
setup lookups. This extension is diagnostic-only; the failed initial ring
admission cannot authorize its use for acceptance.

The public logger smoke includes a controlled 12 ms boundary cost, requires
that cost in the ring, and verifies that diagnostic labels do not enter the
canonical sample dictionary. Full touched-path warning scan remains a single
standard-wrapper call (27 scripts).

## Eighteen-leg baseline and coverage correction

The fixed `f0c4f9a7c` diagnostic source collected S1=4, S2=6, S3=4, S4=4
valid legs. The full 215-row table and per-leg event/tick joins are in
`D:/tmp/stutter_audit_0902/f_rev4_b13911a97_20260906/f4_1_baseline_all_doubling_frames.csv`;
`f4_1_baseline_combined.json` retains coverage, counts, variance, and source tags.

| Stage | Doubled / eligible windows, in leg order | Doubled frames | First 20 seconds |
|---|---|---:|---:|
| S1 | 9/59, 8/55, 2/59, 1/59 | 109 | 39 |
| S2 | 5/59, 4/58, 3/59, 4/59, 1/59, 1/59 | 70 | 16 |
| S3 | 2/59, 1/59, 1/59, 11/59 | 15 | 6 |
| S4 | 1/59, 8/59, 4/59, 1/59 | 21 | 4 |

These are diagnostic counts, not acceptance. S1 leg 2 contains 96 doubled
frames but only 8 doubled eligible windows: dense slow clusters can reduce
the frame count below 100 and exclude whole windows. Never replace these
denominators with 59 or report the missing windows as clean.

The largest measured leaf is not automatically the initiating cause. S3 leg 4
has 10 of 11 doubled frames on a log flush, dominated by `diagnostic.logger.gap`.
S1 has measured intro-overflow work after playable, including a baseline
81.341 ms sample (the preceding overhead diagnostic reached 361.990 ms).
An explanation consisting entirely of independent random noise is therefore
inadequate. Common VFX occur in many normal frames; boss casts also occur
without doubles. No deterministic boss/VFX stall or audio/autosave/GC/shader
periodicity has been proved by those coincidences. Broad physics/draw slowdowns
and old multi-second wall gaps still need attribution; they are not labeled
confirmed random noise.

The old ring opened only at the first process boundary after capture began.
Its initial 0.12-second or longer prefix was unobserved; early events were
incorrectly assigned frame 0 by ID alone. The reader now checks event monotonic
time against each actual frame interval and retains unmatched boundary events
separately. The CSV contains every doubled frame the old ring observed, not
an invented complete trace of the missing prefix. The probe now explicitly
opens a partial first interval before dispatching input, records input-call
duration, and measures the production input owner. A reverse fixture restores
the missing boundary and fails on the absent first frame and tick.

Further diagnostic labels split the logger gap into hot-label formatting,
node scan, display lookup, and counters, and cover the remaining pillar UI
cluster/boost-host/hide gaps. Optional wrapper memory telemetry records its own
query duration and system paging/commit counters, identically in paired legs.
It is diagnostic instrumentation, not an FPS or physics setting change.

At 22:42 KST available physical memory was about 2.4 GiB and commit headroom
about 1.9 GiB while the owned engine had 6.6 GB private memory. This snapshot
does not retrospectively prove paging caused earlier stalls. Disk exhaustion
invalidated the original S3 leg 3; `disk_incident.md` and archive SHA256 receipts
preserve that failure and the lossless compression recovery. No other session
process was terminated or its files removed.
