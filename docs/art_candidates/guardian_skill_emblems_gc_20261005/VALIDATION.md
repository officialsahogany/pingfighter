# GC + R validation

All runtime checks used the isolated E: project at base `e3e5d1754b1102430ca99f4f9f0e2d661643fe5c`.
The guardian prewarm hunk was temporarily removed for baseline comparisons, verified against the exact HEAD blob, then restored to SHA-256 `60b130b8ba2db329153d857da3f633a715765ae851434bb75a341f32dc56f895`.

| Gate | Result |
|---|---|
| Offline art/source integrity | PASS, 123 checks |
| Isolated non-headless editor import | PASS, 24 new lossless/mipmapped PNG imports; reused boss imports verified by smoke |
| Production guardian catalog + boss catalog + boot prewarm | PASS, `Smoke summary: PASS=3 FAIL=0 TOTAL=3`; wrapper exit 0 |
| Missing-ID counterproof | Expected RED, `maribo_hydro_sphere` removed from metadata: coverage failure; wrapper exit 1; restored |
| Touched GDScript warning scan | PASS, 5 scripts; `Godot warning scan passed with no GDScript warnings.`; exit 0 |
| Full headless load | PASS, graceful shutdown marker and `Godot headless load check passed.`; exit 0 |
| Vulkan catalog rendering | 100/100 visible samples, 1080p and 4K; no loader work during rendering; serious errors 0 |
| Vulkan wrapper completion | **BLOCKED / baseline warning reproduced**: engine exit 0, wrapper exit 1 due to ObjectDB leak warning. Existing boss QA with the exact unchanged HEAD controller emits the same warning. Root cause remains unverified; full Vulkan gate is not claimed GREEN. |
| Harness verification | **BASELINE RED**: unchanged whole-tree search hook regression expects `grep -r needle /d/main` to be blocked. Two test failures, one verifier issue. No hook changes in this candidate. |
| Entry loading budget | Executed, **UNBUDGETED**; one valid fresh-process leg each, both contended, engine errors 0. Budget JSON unchanged. |

## Entry measurements

| Metric | Exact HEAD controller | Candidate | Observed difference |
|---|---:|---:|---:|
| read_mib | 1905.644835 | 1904.949829 | -0.695005 MiB |
| quiet_cpu_seconds | unavailable | unavailable | unavailable |
| CPU seconds, report-only | 43.296875 | 45.609375 | +2.312500 s |
| Wall seconds, report-only | 78.269027 | 81.067538 | +2.798511 s |

Both selected the podo opening, with different map seeds. Quiet samples: zero.
These are single-run diagnostics under shared-machine contention, not evidence of a performance improvement or a budget acceptance.
Earlier cache-incomplete runs are excluded. Full summaries are in `validation/budget_*_summary.json`; the comparison is in `validation/budget_comparison.json`.

## Evidence and boundaries

- Ten GC boards: `review/`; misreading and rules 1–9: `SELF_REVIEW.md`.
- Real Vulkan captures, pixel checks and strict-wrapper limitation: `validation/vulkan/`.
- Acceptance, negative-ID and baseline outputs: `validation/*_smoke.txt`, `headless_load.txt`, `warning_scan.txt`.
- Main editor remained open. New PNGs were imported by a separate non-headless editor in an isolated minimal project, then its verified import products were copied into this worktree. No headless import ran.
- Existing source/cache support used exact HEAD LFS content and hash-matched donor copies or isolated editor imports. No shared cache junctions.
- An initial standard headless wrapper used the shared user-data directory and quarantined two save files. Both absent original paths were restored byte-identically from that execution's quarantines, without overwriting newer saves; the quarantine copies remain. All later full-load checks used isolated APPDATA. Receipt: `D:/tmp/guardian_skill_emblems_20261004/validation/headless_save_restore_receipt.json`.
- The two GC revisions remain pending user acceptance. Claude gauge integration, landing, push and full-nightly claims are outside this candidate.
- The brief explicitly permits recorded blockers to count as completed handoff items. The two baseline RED gates above are retained as limitations.
