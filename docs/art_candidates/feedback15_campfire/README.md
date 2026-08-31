# Feedback 15 L4 campfire art candidate C01

> **NOT PROMOTED — CONTROL-TOWER APPROVAL REQUIRED**
>
> These files are review-only candidates. No file in this directory is wired
> to a `res://` production path, catalog, renderer, importer, or prewarm owner.

## Reference roles

- `references/image7_primary_style_reference.png`: primary reference for the
  deep navy field, restrained aged-gold combat-UI ornament, and crisp game
  readability.
- `references/image6_campfire_shape_reference.png`: secondary reference for the
  central circular bronze medallion and ceremonial brazier silhouette only.
  Its baked title, outer frame, background, and flame were not copied.

## Candidate set

- `candidate/campfire_background_imagegen_c01_1672x941.png`: opaque fullscreen
  background candidate.
- `candidate/campfire_brazier_imagegen_c01_512.png`: transparent static brazier
  candidate, without flame.
- `candidate/campfire_flame_loop_autosprite_c01_4x4_16f_256.png`: transparent
  AutoSprite-derived flame loop candidate. This is a bit-identical copy of the
  successful AutoSprite source sheet; no regenerated or interpolated frame was
  introduced.

Generated originals are retained under `source/`; review contact sheets,
sequential-frame evidence, composites, and machine-readable QA are under
`qa/`.

The AutoSprite source MP4 is preserved byte-for-byte as
`source/campfire_flame_autosprite_c01_video.mp4.bin` because the repository
globally ignores `*.mp4`. Its declared content type is `video/mp4`; rename a
review copy to `.mp4` to play it. The easier review loop is the tracked GIF in
`qa/`.

## Intended animation contract

- Grid: exactly 4 columns x 4 rows.
- Frames: exactly 16, row-major from left to right and top to bottom.
- Cell: 256 x 256 px; runtime atlas: 1024 x 1024 px.
- Cadence proposal: 0.08 seconds per frame; 1.28-second seamless loop.
- Blend proposal: normal alpha.
- Invariants: fixed center, scale, palette family, and silhouette envelope;
  frame 16 connects to frame 1; no alpha may touch a cell edge.

## Generation prompts

The prompts below are preserved verbatim for provenance. The transliteration
`Hwangyeokjeon` that appears in the generator input is not an adopted English
product title; the repository product remains `환격전`.

### Built-in imagegen background

```text
Use case: stylized-concept
Asset type: production-candidate fullscreen background for a Korean-fantasy Godot campfire choice scene
Input images: Image 1 is the PRIMARY style reference for the dark navy combat-field palette, restrained aged-gold UI ornament language, crisp high-contrast game readability, and overall Hwangyeokjeon visual identity. Image 2 is a SECONDARY mood/composition reference only for a distant nocturnal mountain atmosphere and warm-campfire focal lighting; do not copy its baked title, frame, or central fire object.
Primary request: create a new wide cinematic nighttime mountain background for a campfire node, with no campfire object in the image. Deep indigo and near-black navy sky, layered ink-wash mountain silhouettes, subtle mist and a sparse scattering of warm amber motes. Use restrained antique-gold Korean geometric corner accents as environmental ornament, not a complete UI border.
Style/medium: premium painterly Korean-fantasy game concept art, crisp enough for game UI, restrained detail, no photorealism and no pixel art.
Composition/framing: wide landscape around 16:9. Keep a dark, low-detail central safe area for a separate 172px campfire object. Keep the upper title band and lower 40 percent low-contrast and uncluttered for runtime dialogue and choice rows. All important scenery must remain inside a centered near-square safe crop.
Lighting/mood: quiet midnight rest stop; cool navy ambience with only a very subtle implied warm bounce near the center, but no visible flame or brazier.
Color palette: deep navy, blue-black, muted slate, tiny warm amber accents, aged brass-gold.
Constraints: background only; no people, animals, campfire, brazier, logs, medallion, title, Korean or other text, buttons, menus, prices, logos, watermark, full baked frame, neon cyan, modern sci-fi elements.
```

### Built-in imagegen brazier

```text
Use case: stylized-concept
Asset type: transparent standalone game UI prop for a Korean-fantasy campfire node
Input images: Image 1 is the PRIMARY style reference for Hwangyeokjeon's crisp dark-navy and aged-gold combat UI rendering. Image 2 is a SECONDARY shape reference for the ornate circular bronze-gold medallion and low ceremonial brazier at its center.
Primary request: create one centered, front-facing ceremonial campfire holder: an antique bronze and dark-gold circular medallion frame with restrained Korean geometric engravings, containing a small shallow brazier bowl and compact crossed dark wood supports. The bowl must be visibly EMPTY and unlit so a separate animated flame sprite can be overlaid.
Style/medium: premium hand-painted game UI prop, crisp silhouette, detailed aged metal, coherent with dark navy Korean-fantasy combat UI; not photorealistic, not pixel art.
Composition/framing: square canvas, single object centered, symmetric frontal view, generous transparent padding on all four sides. The circular frame and brazier occupy about 78 percent of the canvas. Keep the exact visual center above the empty bowl clear for a flame overlay.
Lighting/mood: subtle cool navy rim light and very faint warm reflected metal tone, but no fire illumination.
Color palette: aged brass, muted antique gold, dark bronze, charcoal wood, tiny deep-red enamel accents.
Constraints: genuinely transparent background; one object only; empty unlit bowl; no flame, smoke, sparks, glow aura, landscape, floor, cast shadow, title, text, menu, logo, watermark, detached ornaments, or pixels touching any canvas edge.
```

### AutoSprite flame anchor and motion

Anchor preview prompt:

```text
Single centered Korean-fantasy campfire flame, warm amber orange and pale-yellow core, painterly game VFX, compact silhouette, no brazier logs smoke text sparks or border
```

Animation prompt:

```text
Seamless natural campfire flicker. Flame tips sway gently and core breathes; fixed center, scale and silhouette envelope. No camera motion, zoom, smoke, sparks, debris or new objects.
```

Requested AutoSprite settings: `isLooping=true`, `videoTier=turbo`,
`durationSec=2`, `frameSize=256`, `maxFrames=16`, `removeBg=ultra`.

## Provenance

- Built-in imagegen background output:
  `exec-94fd4006-f9c3-47b9-a696-6a7bd451f4a1.png`.
- Built-in imagegen brazier output:
  `exec-89857942-9d26-4c76-b6c2-a64e62dd9206.png`.
- AutoSprite flame asset ID: `cmtghoq4d00155w3aut5zdi87`.
- AutoSprite animation job ID:
  `wf_3e7960c4-a192-4c00-ae96-5ce298b092fa`.
- AutoSprite spritesheet ID: `cmtghqidq000ipufnm3icc5pc`.

Ephemeral signed URLs and credentials are intentionally not recorded.

## Candidate QA result

Machine-readable detail is recorded in `qa/qa_report.json`.

- Background: 1672 x 941 RGB, SHA-256
  `101f10c7fb6c9519f7b9119d91e76203e13e8ebdbfe594dc045c1670a236bdcc`.
- Brazier: 512 x 512 RGBA; alpha bbox `[32, 22, 480, 478]`; zero
  nontransparent edge pixels.
- Flame: 1024 x 1024 RGBA; exact 4 x 4 / 16 x 256px cells; all 16 cells
  nonempty; zero nontransparent cell-edge pixels.
- Frame-center span: 1.2288px horizontally and 3.9580px vertically.
- Every adjacent pair differs; minimum adjacent changed-pixel count is 13,528
  and median is 14,269.
- Frame 15 -> frame 0 changed-pixel count is 15,192, or 1.064686x the
  adjacent median, supporting the requested loop seam pending human playback
  approval.
- Review composites for frames 00 and 01 differ in 8,967 pixels, with zero
  changed pixels outside the flame rectangle.
- GIF verification: 16 frames, 256 x 256, 80ms per frame, infinite loop.

## Approval gate

Approval must name this candidate or a replacement candidate explicitly.
Only after approval may an implementing commit move selected assets into a
production `godot/assets/...` path, create `.import` sidecars, wire catalogs or
renderers, or claim visual acceptance.
