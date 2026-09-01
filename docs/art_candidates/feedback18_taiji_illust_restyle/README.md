# Feedback 18 BE-1 Taiji Elder illustration restyle C01

Status: **APPROVED AND PROMOTED** by the control tower on 2026-09-01.

The approved scene was promoted by replacing the bytes behind the stable
production filename. This preserves the catalog path, `uid://d3k4elu5j21l5`,
all four path consumers, prewarm ownership, and the procedural fallback. The
1696x954 C01 scene is 1,617,984 pixels, so its import moved from the former
lossless policy to high-quality VRAM compression.

## Scope and authority

- Baseline snapshot: `be4480204104f8c3463e0e0913dcac1e7135df30`, the latest
  HEAD observed when this isolated branch was created and a descendant of
  `cd803b2be`.
- Canonical identity/composition source:
  `godot/assets/sprites/tower/noncombat/taiji_elder_dialogue_scene_imagegen_v1.png`.
- Supplied live-layout reference:
  `references/feedback18_image7_dialogue_scene_reference.png`.
- Production owner:
  `godot/scripts/tower_ascent/tower_noncombat_node_background_catalog.gd`,
  consumed by `tower_ascent_flow_renderer.gd` and
  `tower_rpg_dialogue_renderer.gd`.
- Runtime promotion: the scene bytes and adjacent import policy changed. The
  catalog path, procedural fallback, prewarm path, and dialogue chrome remain
  intact.

## Review set

| Role | Path | Notes |
| --- | --- | --- |
| Original built-in imagegen character output | `source/taiji_elder_character_imagegen_c01_original.png` | Generator provenance; its nominal magenta backdrop is not the accepted keyed master |
| Normalized keyed master | `source/taiji_elder_character_imagegen_c01_chroma_magenta.png` | Exact flat `#ff00ff` border, rebuilt after canonical keying/despill |
| Clean isolated character layer | `candidate/taiji_elder_character_imagegen_c01_alpha.png` | Transparent, safety-padded approval candidate |
| Original built-in imagegen scene composite | `source/taiji_elder_dialogue_scene_imagegen_c01_original.png` | Character C01 composited against the canonical night landscape |
| Runtime-size scene candidate | `candidate/taiji_elder_dialogue_scene_imagegen_c01_1696x954.png` | Approved 1696x954 delivery geometry |
| Direct style comparison | `qa/taiji_elder_current_vs_c01.png` | Current on the left, C01 on the right |
| Alpha composite audit | `qa/taiji_elder_character_alpha_dark_light.png` | Dark and light background edge check |
| Dialogue-layout preview | `qa/taiji_elder_c01_dialogue_layout_preview.png` | Synthetic review composite using the production chrome textures and logical rects; not a Godot capture |
| Machine-readable QA | `qa/qa_report.json` | Dimensions, hashes, alpha/chroma checks, background-preservation metric, and approval state |

The C01 redraw preserves the Taiji halo, high white topknot, long white beard,
dark navy-black gold/teal dopo, upright viewer-left staff, yin-yang chest
medallion, calm elderly expression, left-standing crop, and dialogue-safe
center/right negative space. The rendering changes to clean anime lineart and
2D cel shading as requested.

## Chroma and alpha preparation

The generator was explicitly prompted for exact flat `#ff00ff`, but the raw
bitmap returned a slightly varying magenta field. It is retained unchanged for
provenance and is not treated as the accepted keyed source.

`qa/build_review_artifacts.py` performs the candidate preparation:

1. Run the canonical
   `.claude/skills/sprite-generation/chroma_key.py --key magenta --pad 24`.
2. Add a 24px transparent safety pad so every stored alpha edge is empty.
3. Correct 538 remaining magenta-dominant character pixels: the small staff
   charm returns to the established teal family, while thin white-hair matte
   fragments receive nearest opaque-body RGB with alpha unchanged.
4. Rebuild the normalized raw-key master over exact `#ff00ff`.
5. Resize the scene composite deterministically to the current 1696x954
   production dimensions.

The robe intentionally continues past the bottom of the dialogue composition,
matching the current crop. The isolated master stores a safety pad around that
source cutline; a future layer placement must put it below the viewport crop so
the cutline cannot become visible.

## Candidate QA

This section and `qa/qa_report.json` retain the generation-time,
pre-approval QA receipt. The later control-tower approval and runtime promotion
are recorded separately in the promotion receipt below; rebuilding the review
bundle is not a runtime promotion step.

The following command is the historical generation-time receipt. Do not rerun
it after promotion: its `CURRENT_SCENE` comparison input is the stable runtime
path whose bytes are now C01, so doing so would overwrite the pre-approval QA
comparison. Reproduction requires the pre-promotion scene from baseline
`be4480204104f8c3463e0e0913dcac1e7135df30`.

```powershell
py docs/art_candidates/feedback18_taiji_illust_restyle/qa/build_review_artifacts.py
```

Expected terminal lines:

```text
feedback18_taiji_illust_candidate_qa: character=949x989 scene=1696x954
feedback18_taiji_illust_candidate_qa: chroma_border=exact alpha_edges=clean visible_magenta=0
feedback18_taiji_illust_candidate_qa: background_right_mae=2.431109 dialogue_layout_preview=1
feedback18_taiji_illust_candidate_qa: approval_required=1 runtime_wiring=0 promotion=blocked
feedback18_taiji_illust_candidate_qa: ok
```

Deliberate border-counterproof (this intentionally exits nonzero, then a normal
rebuild restores the candidate outputs):

```powershell
$env:FEEDBACK18_TAIJI_QA_CORRUPT_CHROMA_BORDER = "1"
try {
    py docs/art_candidates/feedback18_taiji_illust_restyle/qa/build_review_artifacts.py
} finally {
    Remove-Item Env:FEEDBACK18_TAIJI_QA_CORRUPT_CHROMA_BORDER
}
```

Expected RED terminal line:

```text
normalized chroma source border is not exact #ff00ff
```

Current result:

- Character alpha bbox: see `qa/qa_report.json`; all four stored image edges
  contain zero nontransparent pixels.
- Visible magenta at alpha greater than 32: `0`.
- Normalized chroma border: exact `#ff00ff`.
- Full scene: exact 1696x954, opaque.
- Right-side landscape preservation (`x >= 900`): mean absolute RGB difference
  `2.431109 / 255` against the current production scene. This region contains
  the moon, mountains, waterfalls, rope charms, and lantern and confirms the
  style change remains character-local to review tolerance.
- The dialogue preview uses the production panel/nameplate/advance-marker
  bitmaps and the canonical 760x750 logical rects scaled into the supplied
  2917x1653 layout. It is supporting composition evidence only, not live visual
  acceptance.

## Generation prompts

All raster generation used the built-in image generator. No AutoSprite sheet
was requested or produced because BE-1 is a single still dialogue
illustration. The accepted source filenames from the built-in generator are
recorded in `manifest.json`; signed URLs and credentials are omitted.

### 1. Isolated character source

```text
Use case: style-transfer
Asset type: approval-pending isolated character illustration layer for a Korean-fantasy Godot visual-novel dialogue scene
Input images: Image 1 is the canonical Taiji Elder identity, silhouette, pose, crop, and left-side composition reference. Image 2 is the actual dialogue-scene placement reference showing the relationship to the lower nameplate and dialogue box. Do not reproduce either image's landscape, moon, lantern, title, nameplate, dialogue box, or text.
Primary request: Redraw ONLY the Taiji Elder character in the 환격전 character-illustration style while preserving his identity and current screen silhouette. He is a dignified Korean-fantasy Taoist elder over eighty, standing front-facing with a gentle wise expression. Preserve the circular yin-yang Taiji halo centered behind his topknot, white hair tied in a high topknot, long flowing white eyebrows, mustache and beard, dark navy-black traditional dopo robe with restrained aged-gold and deep-teal trim, the large round yin-yang medallion at his chest, and the tall gnarled wooden staff held upright on the viewer-left side.
Scene/backdrop: perfectly flat solid #ff00ff magenta chroma-key background from edge to edge. No scenery, ground, floor plane, shadow, gradient, texture, halo wash, or vignette in the background.
Style/medium: Japanese bishoujo game CG, clean anime lineart, 2d cel shading, soft facial expression, large expressive eyes, simple hair rendering, visual novel illustration, appealing anime proportions, production-quality anime artwork, minimal texture detail, clear silhouette, hand-drawn feeling, light pastel palette. Apply this as an elegant anime visual-novel character illustration for an elderly male sage; keep his age, dignity, wrinkles, beard, and Korean-fantasy identity unmistakable. Crisp clean linework and controlled cel shading, not photorealistic and not painterly.
Composition/framing: exact same left-standing presentation and approximate crop as Image 1. Landscape 16:9 canvas. Character occupies the left approximately 43 percent of the canvas, with the staff near the left edge and the right robe sleeve ending before the center. Preserve generous empty magenta space on the right for the existing scene composition. Keep the top of the Taiji halo fully inside the canvas; robe may continue naturally beyond the bottom edge exactly as in the current dialogue composition. Face, chest medallion, staff hand, and upper torso remain fully readable. No camera tilt or perspective change.
Lighting/mood: soft cool moonlit rim with restrained warm gold accents, calm mystical night mood contained on the character only; no glow spilling into the chroma background.
Constraints: change only the rendering style. Preserve character identity, apparent age, pose, gaze, anatomy, prop placement, Taiji halo geometry, costume silhouette, body scale, and left-side crop. Exactly one character. No extra people, animals, spirits, weapons, or accessories. No text, pseudo-text, title, UI, frame, border, nameplate, dialogue box, logo, signature, or watermark. Background must remain uniformly exact #ff00ff to every canvas edge. Do not use magenta, pink, rose, red-violet, or purple-magenta anywhere in the character, costume, halo, staff, lighting, or effects. No cast shadow. No pixels of the character or halo may touch the top, left, or right canvas edges.
```

### 2. Scene review composite

```text
Use case: compositing
Asset type: approval-review composite for a Korean-fantasy Godot visual-novel dialogue scene
Input images: Image 1 is the canonical 16:9 night-mountain scene and exact composition authority. Image 2 is the newly generated Taiji Elder character design and exact style/identity authority.
Primary request: Replace only the existing photorealistic Taiji Elder in Image 1 with the anime visual-novel Taiji Elder from Image 2. Integrate Image 2's character cleanly at the same left-side position, apparent scale, pose, crop, staff placement, and Taiji-halo placement as the original elder in Image 1.
Scene/backdrop: preserve Image 1's moonlit Korean mountain landscape, mist, waterfalls, pine silhouettes, shrine lantern, rope charms, deep indigo palette, and every background object unchanged in design and placement. Remove all magenta from Image 2 completely.
Subject: exactly the Image 2 elderly male sage: clean anime lineart, 2d cel shading, soft wise expression, expressive eyes, simple white hair, white topknot and long beard, dark navy-black gold-and-teal dopo robe, gnarled upright staff on viewer-left, round yin-yang chest medallion, and circular Taiji halo.
Composition/framing: same landscape 16:9 frame as Image 1. Keep the elder on the left and preserve the large uncluttered center-right landscape area for runtime title and dialogue UI. His robe continues beyond the bottom edge as in Image 1. Keep the top halo fully visible.
Lighting/mood: match Image 1's cool moonlight and restrained warm lantern/gold accents while retaining Image 2's clean anime cel-shaded rendering.
Constraints: change only the character rendering. Do not add, remove, redesign, reposition, or restyle any landscape, moon, waterfall, lantern, trees, mountain, rope, charm, ground, or architectural detail. No magenta or chroma spill. No extra characters or objects. No title, Korean or other text, UI, frame, nameplate, dialogue box, logo, signature, or watermark. No rectangular shadow, glow panel, flat halo box, or visible cutout edge behind the character.
```

## Promotion receipt

- Runtime path:
  `res://assets/sprites/tower/noncombat/taiji_elder_dialogue_scene_imagegen_v1.png`
- Runtime SHA-256:
  `1e8f7be8c70c1dc925bbb9013a74af9a9dbe3539e26e55be2dea2a3d6813491a`
- Runtime geometry: 1696x954, opaque RGB8.
- Import: `compress/mode=2`, high quality, VRAM texture, no mipmaps.
- Wiring: stable catalog path and UID retained; the production flow still
  prewarms before the first visible frame and retains the complete procedural
  fallback.
- The isolated character alpha candidate remains in this review bundle. It was
  not promoted because production has no separate character-layer consumer.
- Real-window before/after evidence is stored under
  `docs/qa_evidence/feedback18_taiji_illust_restyle/vulkan_2020x1246/`.
