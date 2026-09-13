# Feedback25 batch E1 candidate — floor Ember flight FX

Base: B `14a8a35420d78edbe77ddc2a38e65184ce153e57`.
Branch: `claude/fb25-e1-ember-flight-20260913`.
Worktree: `C:/codex_gate_trees/fb25_e3_fx_20260913` (reused landed E3 tree).
Control tower owns landing. No main source edit, integration, push or headless import.

Captures come from `godot/tools/run_fb25_e1_floor_ember_qa.ps1` (real Vulkan window,
2020x1246, `content_scale_mode` DISABLED, production `battle_scene_drawer` + batch B
fixture + the real `tower_floor_ember_charge_fx_host`). Full-resolution originals stay
in the ignored `.godot/fb25_e1_visual_*` folder; the repository keeps 50% PNGs only.

- `2020x1246_charge_lift.png`: `elapsed = 0.18 s`, the paid badge is gone (B) and the
  E1 badge flame lifts at the receipt origin (1179.4, 151.9). Badge bbox lit 576.
- `2020x1246_charge_middle.png`: `elapsed = 0.78 s`, flight 0 has landed (adjacent
  slot lit by B, E1 arrival halo pop), flights 1 and 2 airborne. Sprite bbox lit
  pixels 1538; 3334 framebuffer pixels differ from the same frame with the host hidden.
- `2020x1246_charge_end.png`: `elapsed = 1.45 s`, segment closed, host retired
  (`active_layer_count() == 0`, invisible); all three target slots lit.
- `capture_receipts.json`: per-capture model/host receipt (origin, targets, arrival
  flags, sprite boxes with lit counts, host-hidden diff).

See `docs/feedback25_e1_floor_ember_fx_implementation_report.md` for the gate lines.
