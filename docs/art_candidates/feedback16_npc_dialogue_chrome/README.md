# Feedback16 U1 NPC dialogue chrome art candidate C01

> **APPROVED AND PROMOTED — 2026-09-01**
>
> The control tower approved `feedback16_npc_dialogue_chrome_c01`. Its three
> selected layers are promoted under `godot/assets/ui/npc_dialogue_chrome/`,
> imported as VRAM textures, and wired through the shared dialogue renderer.
> The prior procedural chrome remains the complete missing-bundle fallback.

## Contract represented by this candidate

U1's chrome is split into three coordinated bitmap layers so the current live
dialogue behavior can remain unchanged:

| Layer | Candidate | Approved runtime use |
| --- | --- | --- |
| Body panel | `candidate/npc_dialogue_panel_imagegen_c01.png` | Taiji elder and campfire, while typing and revealed |
| NPC nameplate | `candidate/npc_dialogue_nameplate_imagegen_c01_768.png` | Named NPC dialogue only; omitted for the campfire monologue |
| Advance marker | `candidate/npc_dialogue_advance_marker_imagegen_c01_256.png` | Revealed text only; hidden while typing |

This separation is intentional. Baking the marker into the panel would break
the live `typing` gate, and baking the nameplate into the panel would give the
campfire monologue an empty plaque. The speaker and body copy remain live
Godot text; no generated text is present in the candidate PNGs.

The control tower already installed UI-006 at baseline `697c2a850`; this
candidate does not edit or duplicate that rule.

## Reference role

- `references/image6_npc_dialogue_chrome_reference.png` is the composition and
  material-language reference: a dark lacquer body, restrained gilded frame,
  overlapping upper nameplate, and lower-right advance marker.
- Its character, landscape, baked title, name, and body copy are not candidate
  assets and were not cropped for runtime use.
- Reference SHA-256:
  `282e02e41979faacdc3b73c5aedbb89b3a6181e40fe3c58f0e98c55e61755bf1`.

## Candidate measurements

Machine-readable measurements live in `qa/qa_report.json`.

- Panel: 1796 x 548 RGBA; alpha bbox `[16, 16, 1780, 532]`; 16px
  transparent margin on every side; SHA-256
  `7ecc5acad7234bb3823e1432285c2c2c7ad8254ffba3579b67713d1794ee53fe`.
- Nameplate: 768 x 304 RGBA; alpha bbox `[40, 22, 709, 271]`; SHA-256
  `006465cb2643d3b57ed1c650829b6e566be796bb792eaa2ff715bbc66337962d`.
- Advance marker: 256 x 256 RGBA; alpha bbox `[48, 47, 200, 198]`;
  SHA-256
  `b6ff0a23f7059e1e61791558271cf33e5d0e1b169f15500cf5660c5d0e64d7ce`.
- All three candidates have alpha-zero corners, zero nontransparent edge
  pixels, and zero strong-green pixels with alpha greater than 32.

Approved 760 x 750 placement, retained by the runtime:

- panel target rect: `[48, 520, 664, 170]`
- nameplate visual rect: `[60, 480, 224, 58]`
- advance-marker rect: `[627, 640, 42, 42]`
- current live name rect: `[72, 488, 190, 48]`
- current live body rect: `[76, 550, 608, 104]`
- current live prompt rect: `[620, 648, 56, 28]`

The approved review composites used independent X/Y fitting, and the runtime
retains that exact placement. No 9-patch source margins are promoted for C01;
corner and rail integrity are verified by the real Vulkan capture gate.

## Source and transform provenance

The final component sources are:

- panel source:
  `source/npc_dialogue_panel_imagegen_c01_source.png`, built-in imagegen output
  `exec-2822ac42-31a5-4517-85e2-6b9b2ebc02f4.png`, SHA-256
  `6a814ed4eb7d93bbe712c9d4ae19cf4b4761a3e7b8e74f3cb465df73c32cbc96`
- nameplate source:
  `source/npc_dialogue_nameplate_imagegen_c01_source.png`, built-in imagegen
  output `exec-ecb971ea-2fa0-484d-a485-a1b5c60f898e.png`, SHA-256
  `c23a07fe94677cdf354eec73a8ba0d04257de7e411bb2d4495a878fccc06748c`
- advance-marker source:
  `source/npc_dialogue_advance_marker_imagegen_c01_source.png`, built-in
  imagegen output `exec-c490d13e-97ce-4680-86b6-5f8c4906ad01.png`, SHA-256
  `8e7a02e63b8f5649e24cfd8f2b0d739f0f2283b2961c330e7b15b6be7edd132b`

The first combined composition and the marker-free/nameplate-bearing
intermediate are retained under `source/` for iteration provenance. They are
not runtime candidates. Green-key sources were cleaned with the canonical
`.claude/skills/sprite-generation/chroma_key.py` (`--key green --pad 16`).
The already-transparent nameplate and marker were alpha-bbox cropped,
premultiplied-alpha resized, and centered with transparent padding by
`qa/build_review_artifacts.py`.

## Candidate QA

Rebuild and validate the review artifacts from the repository root:

```powershell
py docs/art_candidates/feedback16_npc_dialogue_chrome/qa/build_review_artifacts.py
```

Expected terminal lines:

The candidate builder remains an art-artifact check. Its approval/wiring marker
now records the completed promotion, while production import/runtime proof is
owned by the focused U1 smoke and Vulkan QA.

```text
feedback16_npc_dialogue_chrome_candidate_qa: components=3 previews=3
feedback16_npc_dialogue_chrome_candidate_qa: alpha_edges=clean chroma_spill=0
feedback16_npc_dialogue_chrome_candidate_qa: approval_required=0 runtime_wiring=1
feedback16_npc_dialogue_chrome_candidate_qa: ok
```

Review composites:

- `qa/taiji_typing_candidate_preview_760x750.png`: nameplate present, marker
  absent.
- `qa/taiji_revealed_candidate_preview_760x750.png`: nameplate and marker
  present.
- `qa/campfire_revealed_candidate_preview_760x750.png`: no nameplate, marker
  present.

These are deterministic art-review composites on a neutral backdrop. They are
explicitly **not** Godot runtime captures and do not satisfy the handoff's
post-promotion Taiji/campfire Vulkan acceptance gate.

## Promotion record

The approved C01 promotion implements the following contract:

1. Promote the three selected assets into a versioned directory under
   `godot/assets/ui/npc_dialogue_chrome/`.
2. Add `.png.import` sidecars and verify the matching `.ctex` files. The UI
   import contract is VRAM compression (`compress/mode=2`), high quality,
   `metadata.vram_texture=true`, BPTC/ASTC enabled, and no mipmaps unless the
   approved runtime scale demonstrates a need.
3. Prewarm/cache the complete bundle outside draw. Do not load or decode in
   `_draw`.
4. Make `tower_rpg_dialogue_renderer.gd` choose the bitmap bundle as one
   all-or-nothing branch. If the required bundle is missing, draw the current
   complete procedural chrome fallback instead of mixing bitmap and procedural
   pieces.
5. Do not leave flat fill/shadow rects behind transparent painted margins
   (GRT-057). Any procedural rect remains inside the fallback branch only.
6. Preserve the current shared typewriter/input state. Draw the marker only
   when `typing == false`; draw the nameplate only when its live rect has area.
7. Add a focused production-path U1 smoke with a deliberate removed-bundle RED
   leg, register it in both CI and pre-push (currently 300/300, therefore
   301/301), run the existing Taiji/campfire behavior smokes, headless load,
   touched-path warning scan, diff check, and real windowed Vulkan captures for
   both consumers.

## Generation prompt set

All raster generation used the built-in imagegen path.

### 1. Combined composition C01

```text
Use case: stylized-concept
Asset type: production-ready reusable game UI chrome source sheet for 환격전 NPC dialogue
Input images: Image 1 is a composition and material-language reference only; do not reproduce its character, scenery, or text.
Primary request: Create one original, high-quality Korean-fantasy NPC dialogue window chrome matching the reference's visual hierarchy: a wide gilded dialogue frame, an integrated empty nameplate overlapping the upper-left rail, and a small ornate bottom-right advance marker. The frame will replace a procedural Godot dialogue panel while all name/body text remains live.
Scene/backdrop: perfectly flat solid #00ff00 chroma-key background, edge to edge, with no gradient, texture, shadow, reflection, floor, or scenery.
Subject: one isolated wide dialogue panel. Body silhouette is approximately 4:1, with an opaque near-black indigo lacquer/ink interior suitable behind cream Korean text. The empty nameplate is about 29% of body width and overlaps the top-left edge by roughly one quarter of its height. The advance marker is a compact gilded diamond with two downward chevrons at the bottom-right inside the panel.
Style/medium: polished hand-painted fantasy game UI asset; original 환격전 Korean-fantasy design; fine aged-brass/gold filigree, dark lacquer and ink, restrained hanji and cinnabar accents, crisp readable silhouette at game scale.
Composition/framing: centered landscape asset with generous chroma padding on every side; entire outer bevel and all corners visible; perfectly straight horizontal rails and symmetric corner construction; regular stretch-friendly center spans; no perspective.
Materials/textures: engraved aged brass, subtle dark lacquer grain only inside the panel, restrained ink-cloud or geometric Korean ornamental motifs contained within the silhouette.
Text: none. The nameplate must be completely empty. Do not draw letters, pseudo-text, numbers, glyphs, logos, or a title.
Constraints: opaque painted fill only inside the intended frame silhouette; background outside the silhouette must remain exact flat #00ff00; no cast shadow or rectangular halo outside; no portrait; no character; no landscape; no gameplay screenshot; no icons except the explicit advance chevrons; no watermark; do not use #00ff00 anywhere in the UI asset. Keep the border thin enough to leave a large clean live-text region. Make corners and rails suitable for later 9-patch slicing.
```

### 2. Remove the baked marker

```text
Use case: precise-object-edit
Asset type: marker-free base layer for a reusable 환격전 NPC dialogue chrome
Input images: Image 1 is the edit target and exact visual authority.
Primary request: remove only the glowing gold diamond double-chevron advance marker from the lower-right interior. Repaint that small area as the same uninterrupted near-black indigo lacquer/ink texture already surrounding it.
Constraints: change only the advance-marker area; preserve the exact wide frame silhouette, dimensions, straight rails, corner ornaments, cloud motifs, empty upper-left nameplate, tassels, colors, line weights, padding, and flat #00ff00 chroma-key background. Keep the nameplate completely empty. Add nothing. No text, pseudo-text, symbols, logo, watermark, character, scenery, cast shadow, or rectangular halo.
```

### 3. Standalone advance marker

```text
Use case: stylized-concept
Asset type: standalone transparent-ready advance marker layer for the matching 환격전 NPC dialogue chrome
Input images: Image 1 is the exact design and material reference; reproduce only its lower-right advance marker as an isolated companion asset, matching its aged-gold line weight, diamond silhouette, double downward chevrons, restrained warm glow, and dark-lacquer Korean-fantasy finish.
Primary request: one centered compact gilded diamond advance marker with exactly two downward chevrons, intended to appear only after typewriter text completes.
Scene/backdrop: perfectly flat solid #00ff00 chroma-key background edge to edge.
Composition/framing: square canvas; one marker centered; generous even key-colored padding on all sides; frontal, symmetric, no perspective; no pixels or glow touching an edge.
Constraints: one marker only; exactly one diamond outline and exactly two downward chevrons; preserve a compact readable silhouette at 28-40 game pixels; no dialogue frame, no nameplate, no words, pseudo-text, letters, numbers, character, scenery, extra icon, logo, watermark, cast shadow, floor, or rectangular halo; do not use #00ff00 inside the marker.
```

### 4. Remove the baked nameplate

```text
Use case: precise-object-edit
Asset type: nameplate-free and marker-free main panel layer for the canonical 환격전 NPC dialogue chrome
Input images: Image 1 is the edit target and exact visual authority.
Primary request: remove only the entire upper-left overlapping nameplate, including its border and two red tassels. Restore the dialogue panel's thin upper gold rail continuously across the newly exposed span and restore the outside area above that rail to the same perfectly flat solid #00ff00 chroma-key background.
Constraints: change only the nameplate/tassel region. Preserve the exact main dialogue panel silhouette, dimensions, dark indigo lacquer interior, straight rails, all four corner constructions, cloud motifs, colors, line weights, padding, and flat #00ff00 background. The result must be one uninterrupted wide body panel with no nameplate and no advance marker. Add nothing. No text, pseudo-text, symbols, logo, watermark, character, scenery, cast shadow, or rectangular halo.
```

### 5. Standalone nameplate

```text
Use case: stylized-concept
Asset type: standalone transparent-ready NPC nameplate layer for the matching 환격전 dialogue chrome
Input images: Image 1 is the exact visual and shape authority; isolate its upper-left empty nameplate as a matching companion asset.
Primary request: create one centered wide empty nameplate matching Image 1's aged-gold border, dark indigo lacquer interior, geometric Korean corner filigree, and restrained cinnabar tassel accents.
Scene/backdrop: perfectly flat solid #00ff00 chroma-key background edge to edge.
Composition/framing: landscape canvas; one front-facing empty nameplate centered; approximately 4:1 plate silhouette; generous even key-colored padding on every side; no perspective; all bevels and tassels fully visible and not touching edges.
Text: none. The plate interior must be completely empty.
Constraints: one nameplate only; no body dialogue panel, no advance marker, no words, pseudo-text, letters, numbers, character, scenery, logo, watermark, cast shadow, floor, or rectangular halo; do not use #00ff00 inside the nameplate.
```

## Approval record

The 2026-09-01 Batch E session explicitly approved
`feedback16_npc_dialogue_chrome_c01`. Runtime promotion does not change the
candidate sources or their hashes; the final focused/Vulkan evidence is owned
by the isolated implementation commit, not by the review composites above.
