# Feedback15 N4 boss 활주구슬 HUD art candidate

Status: **approval-only / runtime not wired**.

The production HUD keeps the procedural round fallback until the control tower
explicitly approves this candidate. The candidate is not registered in
`battle_core_texture_paths.gd`, `battle_resources.gd`, the HUD texture
context, or PSO prewarm.

## Candidate

- Review PNG:
  `images/ui/hud/boss_hwaljubangul_frame_imagegen_v1_candidate.png`
- Mode: built-in `image_gen`, stylized concept
- Style authority:
  `godot/assets/sprites/orbs/dash_token_frame_imagegen_v3.png`
- Problem/scale reference:
  `D:\tmp\fb15_ref\image11.png` by inspected content. The handoff labels it
  image12, but the files on disk are shifted by one and image11 contains the
  faceted purple boss orb.

The raw 1254x1254 generation touched its left alpha bound. It was therefore not
promoted as-is. The review PNG places those pixels without resampling on a
1344x1344 transparent canvas and centers the alpha bounds.

QA:

- size: 1344x1344
- alpha bounds: x=60..1283, y=71..1272
- margins: left/right=60, top/bottom=71
- all four corner alpha values: 0
- center alpha: 0

## Final prompt

```text
Use case: stylized-concept
Asset type: approval-only transparent game HUD orb-frame candidate for the boss glide-orb (활주구슬)
Input images: Image 1 is the material, ornament, line-weight, and circular-silhouette style authority from the shipped player dash orb; Image 2 is only the in-game problem/scale reference showing the faceted purple boss orb, and must not preserve its polygonal silhouette or embedded HUD contents.
Primary request: create one perfectly round, centered boss glide-orb collar/ring for 환격전. Match Image 1's readable Korean-fantasy dancheong language: aged brass and dark lacquer, restrained gold highlights, clean carved ornament, with subtle deep-amethyst and muted violet accents to distinguish the boss. Keep it original and clearly related to Image 1 without copying every motif.
Composition/framing: square asset, one closed concentric circular ring, generous transparent padding, balanced radial symmetry, clean silhouette that remains circular and readable when displayed around 110-160 pixels.
Background: genuinely transparent outside the ring and genuinely transparent through the entire center hole.
Constraints: exact circular geometry with smooth continuous curves; transparent center large enough for the live liquid gauge and 1/2 text; no fill inside the hole; no orb liquid, number, text, label, bell, icon, character, gameplay screenshot, watermark, logo, cast shadow, floor plane, corners, tabs, spikes, octagonal or polygonal facets.
Avoid: faceted edges, low-poly geometry, irregular ellipse, bulky fantasy armor, Diablo styling, cyberpunk neon, purple disk filling the center, and any opaque background.
```
