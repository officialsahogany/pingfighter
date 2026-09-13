# Feedback25 batch E2 candidate — forbidden casket open FX

Base: C `3a268b227d81e6d7b52d1cd34cb1ff71d34ce7cd`.
Branch: `claude/fb25-e2-casket-fx-20260913`.
Worktree: `C:/codex_gate_trees/fb25_e3_fx_20260913` (reused landed E3/E1 tree).
Control tower owns landing. No main source edit, integration, push or headless import.

Captures come from `godot/tools/run_fb25_e2_casket_fx_qa.ps1` (real Vulkan window,
2020x1246, `content_scale_mode` DISABLED, production overlay route
`BattleSceneOverlayFrameController -> MythicItemRuntime -> Pandora runtime -> renderer ->
chrome + pandora_casket_open_fx_host`). Full-resolution originals stay in the ignored
`.godot/fb25_e2_visual_*` folder; the repository keeps 50% PNGs only.

- `2020x1246_seam_light.png`: `t = 0.6` (RATTLE). Warm seam band on C's painted lid
  front edge + 3 rising rays; band bbox lit pixels 2928; no burst yet.
- `2020x1246_open_burst.png`: `t = 0.8` (OPENING). Baked ray flare (strong-lit 11382 in
  the inner bbox), pearl sweep, gold fountain and dust puff; sweep-only frame differs
  from the host-hidden frame in 1073 pixels inside the body rect and 0 outside (clip).
- `2020x1246_box_sparks.png`: `t = 1.2` (LAUNCH). Three spark pops fired, interior
  afterglow (opening bbox lit 4889), item boxes in flight (C).
- `capture_receipts.json`: per-capture layer counts, event counters and pixel receipts.

See `docs/feedback25_e2_casket_open_fx_implementation_report.md` for the gate lines.
