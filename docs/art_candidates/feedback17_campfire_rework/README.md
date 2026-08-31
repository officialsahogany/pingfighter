# Feedback 17 W campfire rework candidate C01

> **APPROVED AND PROMOTED — CONTROL-TOWER C01 APPROVAL**
>
> The complete C01 bundle is promoted under
> `res://assets/sprites/tower/noncombat/campfire_presentation/`. W1 and W3 now
> use an atomic catalog prewarm, fixed-grid flame playback, and the production
> Tower flow/renderer. The prior procedural scene remains only as the complete
> missing-bundle fallback. W2 continues to use the approved UI-007 button set.

## Scope and references

- `references/current_campfire_menu.png` and
  `references/current_campfire_result.png` record the procedural production
  baseline supplied in `D:\tmp\fb17_ref`.
- The already landed Feedback 15 C01 campfire candidate was used only as a
  visual/edit anchor. It remains unpromoted and is not silently reused as the
  Feedback 17 result.
- This candidate changes the visual proposal to the required two-stage read:
  dormant logs/hearth only, three light-based dokkaebi wisps converging on
  click, then a five-color looping flame.

## Review set

- `candidate/campfire_background_imagegen_c01_760x750.png`: opaque near-square
  ink-wash mountain campsite background.
- `candidate/campfire_body_unlit_imagegen_c01_512.png`: transparent unlit
  hearth and crossed-log body.
- `candidate/campfire_ignition_wisp_{cyan,violet,jade}_imagegen_c01_256.png`:
  three transparent, separable ignition VFX pieces.
- `candidate/campfire_five_color_flame_loop_autosprite_c01_4x4_16f_256.png`:
  transparent AutoSprite flame atlas. It is bit-identical to the successful
  downloaded source sheet.
- `qa/state_01_dormant_760x750.png`, `qa/state_02_click_ignition_760x750.png`,
  and `qa/state_03_five_color_loop_760x750.png`: review composites only, not
  production screenshots.
- `qa/five_color_flame_loop_c01.gif` and
  `qa/five_color_flame_contact_sheet_4x4_16f.png`: playback and cell review.

The AutoSprite MP4 is retained byte-for-byte as
`source/campfire_five_color_flame_autosprite_c01_video.mp4.bin`, because the
repository ignores `*.mp4`. Its content is still an MP4; rename a review copy
to `.mp4` if direct playback is needed.

## W1 production runtime contract

- Dormant: draw only the static unlit body in the existing `FIRE_RECT`.
- Click ignition: keep cyan, violet, and jade/gold wisps as three modular
  sprites. Tween their positions from three distinct approach points to the
  hearth center while modulating alpha/scale. Use local light/glow only; no
  line FX and no gameplay RNG.
- Loop: after convergence, hide/reset the wisps and play the five-color flame
  row-major from frame 0 at a proposed 0.08 seconds per frame.
- Grid authority: exactly 4 columns x 4 rows, 16 frames, 256 x 256 cells,
  1024 x 1024 atlas. Never infer this from image dimensions.
- Lifecycle: phase reset, node close, route cancel, scoreboard transition, and
  run reset must stop the loop and clear all three wisps. Re-entry starts from
  dormant frame/state with no detached FX retained.
- Prewarm/import: a small campfire asset catalog owned by the Tower flow state
  resolves the bundle before the first visible campfire frame,
  and pass cached textures to the renderer. The large flame atlas and painted
  background are proposed as VRAM-compressed, high-quality BPTC/ASTC imports;
  no decoding, atlas slicing, or resource lookup belongs in `_draw()`.
- Fallback: retain the current procedural renderer until the entire approved
  bundle is ready. Do not construct a heavy overlay owner merely to prewarm
  these textures (GRT-042).

## W3 production runtime contract

- The approved source must be authored/imported at the exact 760 x 750
  gameplay canvas and drawn once as the campfire scene background.
- The painted bitmap owns every edge and corner. A full-screen flat rectangle
  must not be drawn behind transparent decorative margins; a flat fill may be
  used only as a missing-bitmap fallback (GRT-057 / UI-002).
- Runtime title, dialogue, and action labels remain live text. No labels or
  buttons are baked into the image.

## Generation prompts

The prompts below are retained for provenance. The generators were the built-in
image generator for static bitmap pieces and AutoSprite for the final animated
flame sheet. Ephemeral signed URLs and credentials are intentionally omitted.

### Built-in imagegen — dormant body

```text
Use case: precise-object-edit
Asset type: approval-pending transparent standalone campfire body for a Korean-fantasy Godot choice scene
Input image: edit target and style anchor; preserve its premium hand-painted aged-brass, dark-bronze, charcoal-wood material language and crisp game-UI readability.
Primary request: turn this into the clearly UNLIT initial state of a ceremonial campfire. Show compact crossed dark wooden logs and a shallow antique-brass hearth/bowl only. The bowl is empty and cold, with no flame. Make the logs more readable than in the input while preserving the symmetrical front-facing silhouette and refined Korean geometric engraving language.
Composition/framing: one centered object on a square canvas, generous transparent padding on all sides, stable visual center reserved above the logs for a separate animated flame overlay.
Lighting/mood: cool dormant metal and wood, extremely faint neutral rim light only.
Constraints: genuinely transparent background; no flame, ember, smoke, sparks, colored light, glow, halo, ground shadow, circular UI button, title, text, menu, logo, watermark, detached ornament, or pixels touching the canvas edge. Preserve a crisp alpha silhouette suitable for downscaling.
```

### Built-in imagegen — camp background

```text
Use case: precise-object-edit
Asset type: approval-pending fullscreen background for a Korean-fantasy Godot campfire choice scene
Input image: edit target and visual style anchor. Preserve the deep indigo/blue-black ink-wash mountains, quiet mist, sparse amber motes, aged-gold Korean ornament language, painterly premium game-UI finish, and completely opaque backdrop.
Primary request: recompose the landscape for a nearly square 760:750 gameplay canvas. Make the scene feel naturally authored for this near-square framing rather than cropped from widescreen. Keep a dark, low-detail central upper-middle safe area for a separate campfire object, an uncluttered title band near the top, and a low-contrast lower 40 percent for live dialogue and three runtime choice buttons.
Scene: remote mountain campsite at midnight, layered distant ink-wash ridges, subtle mist valley, restrained rocks and ground at the bottom. No visible fire or characters.
Composition/framing: near-square portrait-ish canvas matching 760:750. Important mountains and ornament remain fully visible inside all edges. Corner ornament may be sparse and silhouette-following; do not create a thick baked UI panel or frame.
Lighting/mood: cool quiet night, premium mysterious rest-stop atmosphere, tiny warm motes only.
Constraints: opaque background only; no campfire, brazier, logs, people, animals, title, Korean or other text, buttons, menus, dialogue boxes, logos, watermark, neon cyan, modern sci-fi objects, transparent margins, flat rectangular halo, or pasted-on UI panel.
```

### Built-in imagegen — three ignition wisps

The same compact transparent-VFX contract was applied independently to three
pieces, changing only palette and silhouette:

```text
Create one centered Korean-fantasy dokkaebi ignition wisp as a transparent standalone game VFX piece. Premium hand-painted, compact readable silhouette, soft light-based glow contained inside generous transparent padding, no cast shadow. No campfire, logs, smoke trail, line effect, scenery, UI, text, logo, watermark, border, or pixels touching the canvas edge.
Variant cyan: tall aqua-blue flame spirit with a pale core and restrained tiny eyes.
Variant violet: round violet-magenta spirit with a pale core and a few compact detached flamelets that remain well inside the canvas.
Variant jade: flowing jade-green and warm-gold spirit with a pale core and a distinct sideways-swept silhouette.
```

### AutoSprite — five-color flame

Preview/anchor prompt:

```text
Centered Korean-fantasy campfire flame: five interwoven colors, amber, jade, cyan, violet, rose; pale-gold core; compact premium game VFX; no logs, smoke, text, border, or scenery.
```

Animation prompt:

```text
Seamless gentle flicker. Keep all five colors interwoven and readable; pale-gold core breathes; fixed center, scale, and silhouette. No camera motion, smoke, sparks, debris, or new objects.
```

Requested settings: `isLooping=true`, `videoTier=turbo`, `durationSec=2`,
`frameSize=256`, `maxFrames=16`, `removeBg=ultra`.

## Provenance

- Dormant body imagegen output:
  `exec-50af2f27-c2a0-4630-bc7b-3fe77fefc436.png`.
- Background imagegen output:
  `exec-baad611f-9d6e-437d-ae1a-86415215604b.png`.
- Cyan wisp imagegen output:
  `exec-ca623546-2be7-47dd-9033-3342c85e30ee.png`.
- Violet wisp imagegen output:
  `exec-b340300f-85d3-4082-944e-19772e06103d.png`.
- Jade wisp imagegen output:
  `exec-1691b7b9-3fb6-40f6-be91-84f9048c9d79.png`.
- AutoSprite asset ID: `cmthoz2dx000du6wjp7rcavfg`.
- AutoSprite animation job ID:
  `wf_af5844d2-8b27-4551-86fa-6773da2cc3c9`.
- AutoSprite spritesheet ID: `cmthp2a1o0001yw1e17mrr6ik`.
- AutoSprite credits used: 6 total (preview 1, animation 5).

## Candidate QA result

Machine-readable detail is in `qa/qa_report.json` and is reproducible with
`qa/build_review_artifacts.py`.

- Background: exact 760 x 750 RGB and fully opaque.
- Body and all three wisps: zero nontransparent edge pixels after deterministic
  premultiplied-alpha resizing and edge cleanup.
- Flame: all 16 cells nonempty; zero cell-edge alpha; every adjacent pair
  differs by at least 6,420 pixels.
- Flame center span is 0.213px horizontally and 0.231px vertically.
- Frame 15 -> 0 changed-pixel count is 23,273, 1.438x the adjacent median.
  This is acceptable for review, but human GIF and eventual Vulkan playback
  remain the approval authority.

## Promotion and acceptance

- Control-tower approval covers the complete C01 bundle: dormant body, three
  wisps, 4x4/16-frame five-color flame, and 760x750 background.
- All six production textures have VRAM-compressed high-quality BPTC/ASTC
  `.import` declarations and load as `CompressedTexture2D` in the focused
  production smoke.
- Stage entry atomically prewarms the bundle through
  `tower_campfire_presentation_asset_catalog.gd`; the renderer performs no
  resource lookup or atlas slicing in its draw path (GRT-042).
- The painted 760x750 texture owns the production background; no flat fill is
  retained behind its margins in bitmap mode (GRT-057).
- Actual production-path Vulkan captures are retained under
  `docs/qa_evidence/feedback17_campfire_rework/vulkan_760x750/` for dormant,
  wisp-gather, and five-color loop states.
