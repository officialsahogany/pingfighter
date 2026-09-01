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

## UI-005 — Card-shaped UI follows the reward-pick card spec

- Every mugong/chosik card surface (upgrade modal, Taiji exchange, fallen
  monk, tower reward pick) uses ONE canonical card spec: the reward-pick
  card's design, size, frame, and large-icon-over-nameplate layout
  (reference capture: `D:\tmp\fb14_ref\image6.png`).
- New card UIs reuse the shared card builder/constants instead of inventing
  a sibling layout; deviations need an explicit control-tower approval.
- Icons on cards are large-format (about half the card width or more),
  never small medallions floating in empty parchment.

## UI-006 — NPC dialogue windows share ONE bitmap chrome

- Every NPC dialogue surface (Taiji elder, campfire monologue, future NPC
  nodes) uses the canonical imagegen dialogue chrome: gilded frame, top
  nameplate, bottom-right advance marker (reference:
  `D:\tmp\fb16_ref\image6.png`). Body text stays live (typing + click
  contract); only the chrome is bitmap.
- New NPC dialogue work reuses this chrome and the shared RPG dialogue
  typing contract — no one-off dialogue frames.

## UI-007 — Buttons share ONE unified spec

- All 환격전 buttons (confirm/cancel/back/selection counters) use the
  unified imagegen button spec established by the fusion-screen button
  set: same frame family, idle/hover/press states, same typography scale.
- New buttons reuse the shared button drawer/spec; one-off button styles
  need explicit control-tower approval.

## UI-008 — Hover/focus indication is never a bare outline box

- Never indicate hover, focus, or selection with a flat rectangular outline
  (e.g. a yellow border box around a medallion or icon). Sibling rule of
  GRT-057 and the "no cheap stroke outlines" VFX principle.
- Indicate state inside the artwork's silhouette instead: glow/brightness
  lift, scale pulse, underglow, or the existing premium hover styles.
- Seal: hover capture asserts zero rectangular-corner pixel delta outside
  the silhouette plus a positive brightness delta inside it.

## UI-009 — Ship UI only after a visual fit pass

- Every new or updated UI surface gets a deliberate visual inspection on a
  real capture before it ships: no glyph overflow outside inner content
  windows, no text or icons overlapping chrome art, breathing room between
  symbols and borders, elements seated in their painted sockets.
- Painted chrome layout uses the asset's MEASURED inner content-window rect
  as the authority — never the texture rect (the 태극노인 nameplate regression
  shipped through a texture-rect seal). Record the inner rect as constants
  beside the asset, and write containment seals against that inner rect.
- Reports attach the inspected capture; a surface with visible overlap or
  misfit is not done (UI-002 sibling).

## UI-004 — Verify through production entry points under LOD

- Decoration and input seals must pass through the production drawer or
  input controller, not by calling a renderer/router directly.
- Static pillar HUD LOD and high-refresh LOD are forced on some machines;
  new glow/ring/pulse work needs a reduced variant that still draws under
  static LOD, with a capture taken in that state.
