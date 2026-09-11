# M6: defer victory highlight promotion

Candidate base: `73c911437d0c24c8d14b5be2b46163cafe1285cb`.
Branch: `codex/m6-highlight-budget-20260911`.
Worktree: `C:/codex_gate_trees/m6_highlight_20260911`.
Evidence: `C:/codex_gate_trees/m6_highlight_evidence_20260911`.

Follow-up: [M6 rev2 goal capture timing and frame retirement](m6_highlight_goal_capture_rev2.md)
documents the remaining run9 score spike, child labels, preserved GPU-frame timing,
and the separate pixel-buffer retirement cursor.

## M6 rev1

Approved parent: `f79c0e76918761de1c199502fdad3a43a4691659`.
Revision evidence is in the `rev1/` subdirectory of the evidence path above.

CI and pre-push now register `victory_highlight_promotion_budget_smoke.gd` and
`victory_highlight_score_route_smoke.gd` in the same order. The boot/frame-lane
prewarm owner supplies the registry's existing `battle_perf_logger` to the
recorder, including when GPU frame capture is unavailable. Each subsequent
process-frame drain brackets `advance_promotions` with `begin_sample` and
`finish_sample("process.frame.victory_highlight_promotion", started)`.
The accepted-score frame fence, shared 2000-usec budget, synchronous read APIs
and clip contents are unchanged.

The promotion smoke also exercises the production prewarm binding, paired
begin/end tokens around actual copying, exact label, same-frame deferral, and
absence of samples after completion or cancellation. Its existing no-logger
and eager/deferred equality cases remain active.

`rev1/harness.log` passes the harness, including focused-list order/duplicate
checks (exit 0). `inventory_regression.log` passes all 19 fixture cases (exit 0).
The immutable inventory check retains a baseline RED: both the approved parent
(`inventory_parent.log`, 476 tests) and the revision (`inventory_tree.log`,
478 tests) exit 1 solely because `serin_click_runtime_smoke.gd` remains in the
allowlist after its restoration. Both report `missing=5 allowed=5 new=0 stale=1`.
That separate batch's allowlist is unchanged. This is not a full CI/nightly pass.

`rev1/focused_final.log` records `PASS=4 FAIL=0 TOTAL=4`, wrapper exit 0: both
M6 smokes, frame-lane revival and the existing combat-label smoke. This includes
all four equality comparisons and score-route before/after/after/before legs.
`negative_label.log` injects an incorrect production label and fails the exact
label assertion; `negative_content.log` injects sample damage and fails equality.
Both are intentional engine/wrapper exit 1, `PASS=0 FAIL=1 TOTAL=1`. The temporary
label patch was restored byte-for-byte before the final GREEN run.
`warning.log` checks all three changed GDScripts without warnings, exit 0.
`load.log` ends with graceful shutdown and `Godot headless load check passed.`,
wrapper exit 0. No visible behavior changed; the earlier candidate's render
evidence remains applicable.

The earlier `focused.log` retains `PASS=3 FAIL=1 TOTAL=4`, exit 1: the fourth
smoke was blocked before launch when another session acquired the performance
lane. Initial counterproof/load attempts were also blocked before engine launch.
Validation resumed after the owner released the lane; ownership was not changed
or bypassed.

Per the rev1 instruction, the control tower owns real-battle `max < 1ms`
acceptance using the next play logs. The original attempted performance legs
below are retained as historical evidence, not a prerequisite for this revision.
This revision remains on the isolated candidate branch; it does not land or push.

## Production change

`match_score_event_controller.handle_score_event` measures
`physics.score_event.victory_highlight_record` around the existing recorder
call. Previously `_promote_player_goal` scanned both rings and duplicated every
selected visual/event dictionary, plus the hold sample, before returning.

Promotion now records the ring heads/counts and scalar clip metadata. A binary
search over ordered capture timestamps preserves the old empty/stale admission
result without copying samples. A pending job resumes on subsequent
`SceneTree.process_frame` signals under one shared 2000-usec deadline. Each
individual slot is the smallest non-preemptible unit. Newly accepted jobs are
excluded from their score's process frame, including when an older job exists.

The recording rings retain their history across goals. Before a writer or
texture eviction mutates a slot, pending cursors consume that threatened slot.
This also covers event-ring wrap during another score. It avoids both aliasing
and the loss of overlapping history that an empty-ring swap would cause.
Reset and release cancel pending jobs and disconnect the frame signal.

Selected clips retain their original schema, ordering, time filtering, texture
references, metadata, selection rules and hold sample. Frame capture still
receives goal metadata immediately. Synchronous read APIs finish pending work
for early/tool consumers; production scoreboard time normally completes it
before playback selection. The change does not alter score rules, gameplay RNG,
actor resolution, frame-capture policy, replay drawing or saves.

## Verification

- `focused_a2.log`: six focused smokes, `PASS=6 FAIL=0 TOTAL=6`, wrapper exit 0.
- `frame_deferral_a1.log`: exact eager/deferred equality in four comparisons,
  including overlapping goals, both ring wraps, texture expiry, final/selected
  clips, hold samples, retained clips after reset and physics-frame scheduling.
- `focused_final.log`: final cursor/score-route tests, including zero/tiny
  budgets and reset while a goal is pending, `PASS=2 FAIL=0`, wrapper exit 0.
  Its complete before/after/after/before maxima are 173/27/27/216 usec; both
  sets of synthetic legs are retained, with no outlier exclusion.
- `negative_a2.log`: deliberate sample corruption produces `M6_PARITY_FAIL`,
  engine and wrapper exit 1. The earlier timed-out corruption attempt remains
  in `negative.log` and is not used as the final counterproof.
  `negative_final.log` repeats the same content failure against the final test
  source, `PASS=0 FAIL=1`, engine/wrapper exit 1 as intended.
- `route_a1.log`: real `handle_score_event` owner path in a synthetic fixture,
  before/after/after/before, 12 scores per leg. Label maxima: 144/53/34/108 usec.
  This diagnostic does not establish real-battle performance acceptance.
- `warning_final.log`: all seven changed/new GDScripts passed without warnings.
- `pixel_a1.log`: existing non-headless replay clip pixel QA passed on Vulkan
  Forward+, NVIDIA RTX 5070. This verifies the existing 760x750 clip contract.
- `load_a3.log`: headless load wrapper exit 0, graceful shutdown and terminal
  `Godot headless load check passed.` Earlier resource-materialization failures
  remain in `load_initial.log` and `load_a2.log` as environment failures.

The eager oracle in `tests/fixtures/victory_highlight_eager_recorder.gd` freezes
the original promotion function from the base commit. The differential tests
compare all dictionary fields and texture object identities, not just counts.

## Real-battle acceptance

Blocked by remaining battle-only resource materialization, not accepted.
The prepared production probe uses stage 1, Han Miryang/smasher,
default equipment, natural ball scoring, A/D tracking and space serves.
Display: Vulkan Forward+ at 2020x1246. Every score in the window contributes to
the production label's maximum. The fixed admission policy allows only the
already-open editor PID 12064; any additional companion invalidates that leg.
The standard wrapper verifies BelowNormal for its real engine PID and uses
unique logs and isolated userdata. All attempts and source hashes are retained.

`live_after_a1.json` records a pre-launch wrapper rejection because explicit
display verification was missing; no engine measurement began. The next attempt
uses `M1DisplayProfile` without changing the display/companion policy.
`live_after_a2.json` records wrapper exit 1 with unchanged source hashes and only
the declared editor companion. Battle bootstrap lacked additional committed
source/import assets. Its owned engine was stopped after the errors made the
leg inadmissible; the user's editor and other sessions were untouched. This is
an environment RED, not an optimization regression or a valid real-battle leg.

The next hash-verified preparation plan needs 1,456,104,906 bytes of import
artifacts and up to 1,859,863,072 bytes of raw sources. C: then fell to
87,364,157,440 free bytes, so the first copy failed the unchanged 80GiB reserve
before copying anything. D:/E: were already below that reserve. Main's newer
art differs from the candidate for 27 source/import entries; those must be
resolved from a matching frozen donor or committed LFS object, never imported
from mismatching main assets. No headless import was attempted beside the editor.

No real-battle `max < 1ms` claim or main-tree landing is made by the synthetic
numbers above. The original reported 7.7ms outlier has not been reproduced.
Real-battle forward/reverse legs remain required; the completed reversed order
above is the synthetic production score-route diagnostic only.

## Isolation and storage

No main-tree edits, integration or push. Initial full materialization was denied
by the 80GiB reserve. The no-smudge Git-blob checkout was separately budgeted
(2,803,601,408 allocated source bytes, 20% margin, 4GiB declared cache).
Only matching source/.import/cache artifacts were prepared; receipts retain
SHA-256 and byte counts. No import process ran beside the user's editor.

The task's independent cache was temporarily backed on D:, then copied and
hash-verified into this worktree's `.godot/imported_c` when C: space recovered.
The owned `.godot/imported` junction points only to that private directory.
The old task-owned backing was removed after verification. Donors were read
only. The 80GiB reserve was maintained for every admitted copy; the proposed
exception was not used. Source materialization is excluded from the commit.
