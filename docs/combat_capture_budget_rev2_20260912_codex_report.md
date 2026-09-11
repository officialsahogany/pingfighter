# S5 capture budget rev2 candidate

Branch: `codex/combat-capture-budget-20260911`.
Parent: `2dd9fc7499805c6847d05c86a40ae9f3a571d48e`.
Worktree: `E:/codex_tmp/bosspong_combat_capture_budget_17b5f021`.
Main was not edited or integrated. Landing and fresh real-play acceptance remain
with the control tower. This report supersedes the rev1 atomic-live-capture design.

## Diagnosis and implementation

`D:/tmp/live_play_20260910_loadout/run9b_0256.log` has 36 capture windows,
35 windows for most child labels. Whole-log maxima in microseconds:
capture 20363, graph 10592, snapshot 9755, owners 6172, score_identity 2771,
build 833, fingerprint 3710, base_copy 4690. These are observed maxima, not
controlled before/after measurements. In particular, base_copy also exceeds
the requested 4 ms child-label criterion and was included in this repair.

The production gate now advances graph / build / snapshot / score identity /
owners / assemble / base copy / fingerprint / admission copy / admission in
separate coordinator frames. Run, node, stage, score, graph revision and active
scoreboard are checked before every advance, including repeated cursor slices.
Loss of that frozen scoreboard boundary cancels capture and retains the dirty
serve barrier. Immediate shutdown still drains all stages synchronously.

Graph capture borrows a shallow graph view, patches the active nodes/edges into
that view, and creates an independent graph image with the existing 2 ms copy
cursor. The gate reuses that immutable image for the same run and revision.
The revision includes the map render revision plus a conservative synchronization
serial: existing graph synchronization calls invalidate reuse even if their
caller made no effective change. Resolution, phase activation, restore/reset,
and explicit graph synchronization therefore invalidate or cancel capture.
The combat export accepts this private graph image instead of repeating graph
deep copies. Default stable export and run-state ownership remain unchanged.

Owner capture now has a resumable field cursor with the same manifest, guardian
projection, RNG conversion, cooldown projection and Rect2 conversion. Its
synchronous API drains that same cursor for existing restore/validation callers.
The durable base also uses a 2 ms copy cursor, retaining the generation captured
with its immutable source. Failure, retry, deletion and shutdown contracts remain.

`tower_combat_fingerprint_budget.gd` streams the existing v1 Variant binary
encoding into SHA256. Native encoding supplies typed-container headers and leaf
bytes; traversal yields at the deadline. No checksum/schema/version change or
save migration is required. Existing disk validation still uses the original
native `Checkpoint.fingerprint` and accepts the cursor-produced digest.

These are cooperative budgets. An individual native copy/serialization call or
OS descheduling cannot be preempted by GDScript; the implementation does not
establish a hard wall-clock upper bound. No real-play 4 ms acceptance is claimed.

## Functional evidence

Logs: `D:/tmp/combat_capture_budget_20260911/`.
Godot 4.6.2 console engine; repository wrappers, verified BelowNormal priority,
unique logs, private save slots. The C-drive validation project uses source
junctions to this isolated worktree and task-local verified import caches.

| Check | Terminal evidence | Actual wrapper exit |
| --- | --- | --- |
| `rev2_final_off.log` | S5 write 186 / read 162 / wait 181 / supervisor 16, all failures=[] | 0 |
| `rev2_final_on.log` | S5 write 186 / read 162 / wait 181 / supervisor 16, all failures=[] | 0 |
| `rev2_final_s2.log` | S2_CHECKS assertions=255 failures=[] | 0 |
| `rev2_final_cursor.log` | budget/fingerprint 18; score labels 6; PASS=2 FAIL=0 TOTAL=2 | 0 |
| `rev2_final_warning.log` | 10 scripts, no GDScript warnings | 0 |
| `rev2_final_load.log` | graceful headless shutdown complete; load passed | 0 |
| `rev2_reverse_inline.log` | write failures=30; supervisor detects child exit/terminal failure | 1, intentional RED |

The strengthened lifetime test changes node, stage, score, graph revision,
scoreboard activity, run identity and scene ownership at different partial
stages. It verifies cancellation without admission, dirty serve blocking,
immediate graceful drain and deletion barriers. Repeated scores verify unchanged
graph revision reuse. The reader retains all character and stages 1-7 logical
owner/once-receipt coverage, including smasher and Stage 2 reaction consumption.
Fingerprint checks compare against the original native digest for empty,
typed/nested and 12000-entry images, including checkpoint exclusion and Korean
strings. Expired deadlines force repeated advances.

Earlier attempts are retained: `rev2_s5_off.log` failed four obsolete two-frame
graph-completion assumptions; `rev2_s5_off2.log` failed the first synthetic
lifetime case because it had not armed the newly required scoreboard hold.
The fixture now waits for an exact stage and explicitly models that production
prerequisite. `rev2_s5_off3.log` passed before the additional base-copy repair.

## Diagnostic timing, not acceptance

Final OFF and ON each cover three ordinary scores. Across those samples:

| Child label suffix | OFF max us | ON max us |
| --- | ---: | ---: |
| graph | 2097 | 2023 |
| graph_skip | 16 | 17 |
| build | 93 | 109 |
| snapshot | 298 | 281 |
| score_identity | 203 | 176 |
| owners | 1407 | 1405 |
| assemble | 61 | 22 |
| base_copy | 3912 | 2777 |
| fingerprint | 2180 | 2494 |
| admission_copy | 2152 | 3824 |
| admission | 255 | 491 |

Parent capture maxima: OFF 3966 us, ON 3874 us. Both had 91 capture calls over
three scores; graph copied once and skipped twice. All source logs are retained.
The large synthetic cursor check also observed a 6313 us slice under concurrent
validation; it is explicitly preserved, not excluded as a favorable-leg policy.

These runs overlap other validation and are headless functional fixtures, not
the user's real smasher loadout or real-play frame population. No exclusive
performance lane was acquired. They cannot be compared to run9b to claim a
percentage improvement, or sign off all real-play child labels <=4 ms. Fresh
real-play logs (including smasher) remain the acceptance evidence.
