---
paths:
  - "godot/**"
---

# Godot UI / VFX Quality Rules (feedback13 standing guidance)

Path-scoped essence for new player-facing UI and boss-card behavior. These
are standing contracts from user feedback (2026-08-30); owner documents and
GRT entries still win for their runtime domains.

## UI-001 — New UI must react to hover and press

- Every new clickable surface (buttons, cards, tabs, close/back arrows) ships
  with a hover state and a press state in the same commit. A plain rectangle
  with text is not done.
- Reuse the existing premium panel/button styles; do not invent a one-off.
- Seal: a focused smoke that drives hover in/out through the production
  input path, plus a pixel capture pair (idle / hover).

## UI-002 — New UI ships at premium quality, not placeholder

- Match the accepted reference quality of the shop / reward-pick / spring
  screens (gilded frames, ink-wash backdrops, rank ornaments, glowing primary
  action). Reference mockups live under `D:\tmp\fb13_ref\` when a directive
  cites them.
- Bitmap chrome routes through `.claude/skills/ui-hud-generation/SKILL.md`;
  procedural fallback is a stopgap that must be reported, not silently kept.
- Korean copy: no em dash, ellipsis is `..`, sync all seven locales.

## UI-003 — Boss skill-card cooldowns advance every frame

- A boss skill card's cooldown is owned by a single per-frame update path
  (Dalji is the reference model). Cooldowns never advance only on ball
  contact, score events, or other sparse triggers.
- Card "ready" must share the exact activation predicate with the real
  trigger (see GRT-060 and the hit-trigger gate contract); display-only
  readiness is a defect.
- Seal: `boss_skill_card_cooldown_contract_smoke` must cover every boss with
  a "no-contact N frames -> cooldown decreased" leg and a reversal RED.

## UI-004 — Verify through production entry points under LOD

- Decoration and input seals must pass through the production drawer or
  input controller, not by calling a renderer/router directly.
- Static pillar HUD LOD and high-refresh LOD are forced on some machines;
  new glow/ring/pulse work needs a reduced variant that still draws under
  static LOD, with a capture taken in that state.
