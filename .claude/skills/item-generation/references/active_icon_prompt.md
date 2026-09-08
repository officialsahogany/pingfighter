# Active Item Icon — Copy-Paste Prompt

Replace `[ITEM_NAME]`, `[CONCEPT]`, `[ACCENT_COLOR]` before sending to
Gemini MCP. See `SKILL.md` §4 for the rules behind this prompt.

For an existing asset, apply the collection manifest's landed size exceptions
before using this new-asset template. Fate Yut (`mystic_dice`) remains 32px;
this template does not authorize converting it back to 256px.

```
Premium high-fidelity Korean-fantasy game item icon for
"[ITEM_NAME]" — [CONCEPT].

Generation canvas: 1024 x 1024 px square. Deliver as a 256 x 256 RGBA
production PNG with genuinely transparent outer corners.
The isolated subject fills 68–82% of the canvas, centered with breathing
room.

Style:
- polished hand-painted game icon matching the quality of the project's
  Mugong and Chosik slot art
- isolated object directly on transparency; no octagonal or hexagonal
  tray, no pedestal, no plaque, no backing plate, no border, no floor
- smooth anti-aliased edges, controlled soft shading, crisp silhouette,
  rich material detail, restrained dark contour
- NO pixel art, NO photoreal product shot, NO full opaque square background

Subject rules:
- The silhouette must read as a usable consumable / gadget (a thing
  the player clicks to trigger an effect) — not a buff aura, not a
  body part, not a character limb.
- No text, no numerals, no watermarks inside the canvas.
- Apply one strong accent color [ACCENT_COLOR] to the effect-bearing
  face of the object and use material-appropriate highlights on the
  subject itself.

HUD-scale readability is mandatory from the first generation: the
item must remain identifiable at 24, 36, and 42px in-game. Keep the
silhouette strong, keep the central motif high-contrast, avoid muddy
midtones, and keep the prop readable without a shared tray or frame.

Create the icon on a perfectly flat solid [CHROMA_KEY] background for
background removal. The background must be one uniform color with no
shadows, gradients, texture, reflections, floor plane, or lighting
variation. Do not use [CHROMA_KEY] in the object. No cast
shadow, contact shadow, watermark, or text.
```

Accent-color examples:

| Effect | Accent color |
|---|---|
| Damage / explosive | red / orange-red |
| Utility / gadget | cyan / electric blue |
| Reward / gold | warm gold / yellow |
| Pandora / chaos | purple / magenta |
| Heal / medical | green / soft green |
| Poison / venom | neon green / toxic yellow |

## Output

Save the generated master outside the runtime tree, remove the chroma
key, downsample with high-quality alpha-aware filtering, and install as
`godot/assets/sprites/items/[item_name]_icon_hq_v1.png`. Do NOT
overwrite an existing icon or `items/unknown_item.png`.
