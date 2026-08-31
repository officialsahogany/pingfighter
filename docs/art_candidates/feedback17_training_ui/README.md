# Feedback17 AB1 training UI art candidate C01

> **APPROVED AND PROMOTED**
>
> Control-tower approval landed at `70df71154`. C01 was promoted from baseline
> `c3c102ce2bc7806dad95020b96da5fddb85d0837` as one atomic runtime family.

## Production promotion (2026-09-01)

The four approved layers now live under
`godot/assets/ui/tower_training_screen/c01/`, with tracked VRAM-compressed
`.png.import` sidecars and an explicit runtime manifest. The production catalog
prewarms all four textures before first draw (GRT-042); any missing or rejected
member restores the complete legacy training presentation instead of mixing
families.

The existing action model still owns card count and content. One reusable C01
card chrome is repeated for the actual visible actions, with production-path
coverage at 1, 3, and 4 cards. Titles, balances, card copy, stats, and the
UI-007 end-work button label remain live seven-locale text. Transparent card,
stage, and stats margins receive no flat backing rectangle (GRT-057).

Runtime evidence:

- `qa/training_ui_after_runtime_vulkan_2020x1246.png`: final real-window mobile
  Vulkan capture at 2020 x 1246.
- `godot/tests/feedback17_ab1_training_ui_wiring_smoke.gd`: production draw,
  exact hashes/imports, 1/3/4 cards, live localization, UI-007, GRT-042 and
  GRT-057 seals, plus the deliberate removed-bundle RED fixture.
- `.github/workflows/godot-ci.yml` and
  `godot/tools/run_pre_push_checks.ps1`: identical focused smoke registration.

## Candidate outcome

C01 turns the supplied square training-screen direction into a reusable,
text-free layer set instead of a flattened screenshot:

| Layer | Candidate | Size | Intended role after approval |
| --- | --- | ---: | --- |
| Background | `candidate/training_ui_background_imagegen_c01_1254.png` | 1254 x 1254 | Full training-screen backdrop and outer frame |
| Training card chrome | `candidate/training_ui_card_chrome_imagegen_c01.png` | 540 x 252 | Repeated four times in the existing card rail |
| Training stage panel | `candidate/training_ui_stage_panel_imagegen_c01.png` | 620 x 419 | Frame and dark interior for the live player/dummy stage |
| Training stats panel | `candidate/training_ui_stats_panel_imagegen_c01.png` | 623 x 471 | Hanji ledger behind live stat rows |

The card remains a compact horizontal parchment scroll, matching the current
`비천보 수련` reference. That is the explicit AB1 exception to blindly turning
the training service card into the tall reward-pick card: UI-005 quality and
hierarchy are carried forward, while the training screen's distinct parchment
identity and existing hit/layout geometry remain intact.

No button was generated. The blank CTA in the review composite is the already
approved UI-007 `hwangyeok_unified_button_v1` primary-idle frame, cropped from
`images/art_candidates/feedback16_q3_unified_buttons/
candidate_a_approved_normalized_3x2.png`. Its six-state runtime manifest and
9-patch owner remain the only proposed button source.

## Reference roles

- `references/image14_training_layout_reference.png`: target square
  composition and relative region hierarchy.
- `references/image9_bicheonbo_current_card_reference.png`: current training
  card identity that must survive the quality upgrade.
- `references/image5_premium_fusion_reference.png`: premium dark-lacquer,
  ink-wash, and restrained-gold quality reference.
- `references/image11_premium_confirmation_reference.png`: premium hanji,
  scroll, and gilded-frame material reference.

The reference text, icons, characters, dummy, stat bars, and numbers are not
candidate pixels. Every player-facing string remains live localized runtime
text.

## Layout and source measurements

`qa/qa_report.json` is the machine-readable authority. The review builder fits
the component sources into the unchanged 760 x 750 production geometry:

- card grid: `[52, 150, 245, 476]`, four rows, 6px row gap
- stage: `[312, 150, 405, 210]`
- stats: `[312, 372, 405, 254]`
- end-work button: `[246, 638, 268, 40]`

The first card is the reusable visual source. The generated source sheet also
contains three sibling copies so consistency can be judged before approval.
Measured source alpha bboxes are retained in the QA report rather than inferred
from source dimensions.

All three transparent candidates have 12px alpha padding, alpha-zero corners,
zero opaque edge pixels, and zero strong chroma-green pixels with alpha over
32. The source green sheet was cleaned with the canonical repository command:

```powershell
py .claude/skills/sprite-generation/chroma_key.py `
  docs/art_candidates/feedback17_training_ui/source/training_ui_chrome_imagegen_c01_source_green.png `
  docs/art_candidates/feedback17_training_ui/source/training_ui_chrome_imagegen_c01_alpha_full.png `
  --key green --pad 1536
```

The full 1254 x 1254 alpha canvas is intentionally retained so the component
layout and extraction bboxes stay reproducible.

## Review artifacts

- `qa/training_ui_candidate_preview_1254.png`: candidate background plus the
  extracted card/stage/stats chrome and the reused UI-007 primary button.
- `qa/training_ui_reference_vs_candidate_2508x1254.png`: supplied direction on
  the left and text-free reusable candidate on the right.
- `qa/training_ui_bicheonbo_vs_candidate_card.png`: current card identity and
  the upgraded empty chrome at equal review height.
- `qa/training_ui_before_runtime_vulkan_2020x1246.png`: real windowed Vulkan
  capture of the unchanged production training screen at baseline
  `b8eb9655f`, produced by the repository wrapper.
- `qa/training_ui_after_runtime_vulkan_2020x1246.png`: real windowed mobile
  Vulkan capture of the approved four-layer production wiring.
- `qa/training_ui_before_runtime_vs_candidate_2508x1254.png`: the real
  baseline capture contained on the left and the text-free candidate review
  composite on the right.

The explicitly named `before_runtime_vulkan` and `after_runtime_vulkan` files
are real Godot captures. The remaining images are deterministic art-review
composites rather than runtime acceptance evidence.

Rebuild and validate from the repository root:

```powershell
py docs/art_candidates/feedback17_training_ui/qa/build_review_artifacts.py
```

Expected terminal lines:

```text
feedback17_training_ui_candidate_qa: components=3 previews=4 runtime_before=1
feedback17_training_ui_candidate_qa: alpha_edges=clean chroma_spill=0
feedback17_training_ui_candidate_qa: ui007_reuse=1 generated_buttons=0
feedback17_training_ui_candidate_qa: approval_required=1 runtime_wiring=0
feedback17_training_ui_candidate_qa: ok
```

## Enforced runtime promotion contract

The promoted runtime keeps these boundaries:

1. Promote the approved family atomically under versioned Godot asset paths;
   add tracked `.png.import` sidecars and use VRAM compression.
2. Prewarm the complete approved family before the first visible training
   draw. Do not cold-create a heavy module for a cheap value (GRT-042), and do
   not load or decode in draw.
3. If any approved member is missing, retain the complete existing training
   presentation. Do not mix half of C01 with half of the old chrome.
4. Do not place flat fill or halo rectangles behind the transparent painted
   margins (GRT-057). Hover/focus must lift the art inside its silhouette, not
   add a bare outline box (UI-008).
5. Reuse `hwangyeok_unified_button_v1` for idle/hover/pressed primary and
   secondary actions. Keep draw rect equal to hit rect and labels live.
6. Keep title, balances, card names, levels, costs, descriptions, success
   caps, stats, and CTA copy as live seven-locale text.
7. Run the production-path training smoke with a removed-bundle RED leg,
   preserve CI/pre-push lockstep, run warning/headless/diff gates, and capture
   real windowed Vulkan before/after evidence at the accepted resolution.

## Built-in imagegen prompt set

All raster generation used the built-in `imagegen` path.

### 1. Background C01

```text
Use case: stylized-concept
Asset type: approval-pending square production game UI background plate for the 환격전 training-ground screen
Input images: Image 1 is the target 1:1 training-screen composition and layout authority; Image 2 is the current parchment training-card identity reference; Image 3 and Image 4 are premium-quality ink-wash, aged-gold, and lacquer material references only. Do not reproduce any text, characters, icons, cards, buttons, medallions, or gameplay objects from them.
Primary request: Create one original, full-bleed 1:1 Korean-fantasy training hall UI background plate. It must support live UI panels over it and feel as premium as the referenced fusion and confirmation screens.
Scene/backdrop: a warm layered hanji parchment field framed by dark lacquered wood, aged brass corner joinery, restrained cinnabar knots, and elegant ink-wash mountain/cloud motifs. Suggest a martial training hall through subtle timber and courtyard textures only, without drawing a character, dummy, weapon, or literal gameplay scene.
Style/medium: polished hand-painted fantasy game UI background, Korean ink-wash and hanji, original to 환격전; crisp at game scale; restrained rather than ornate overload.
Composition/framing: exact square front-facing plate, no perspective. A coherent outer wood-and-gold frame on all four edges, generous quiet negative space across the upper center for a live title and balances, muted central parchment behind future panels, slightly darker lower corners. Keep the inner field low-detail and high-readability. No interior card frames, stage-window frame, stats panel frame, or button art; those are separate live chrome layers.
Lighting/mood: warm parchment center with controlled dark perimeter, subtle aged-gold highlights, no neon.
Color palette: warm ivory hanji, charcoal ink, dark walnut lacquer, aged brass, sparse cinnabar red and desaturated jade accents.
Text: none.
Constraints: no letters, pseudo-text, calligraphy, numbers, seals containing glyphs, logos, watermark, characters, silhouettes of people, training dummy, weapons, UI cards, item icons, buttons, charts, or baked labels. No cast shadow outside the square. Keep all essential border detail inside the canvas and preserve a clean central field for runtime UI.
```

Built-in output: `exec-d4bf3616-1a8a-4acb-8524-bd6f94013866.png`.

### 2. Chrome source C01

```text
Use case: stylized-concept
Asset type: approval-pending transparent-ready production game UI chrome overlay for the 환격전 training-ground screen
Input images: Image 1 is the exact palette and outer-background companion reference; Image 2 is the target square training-screen layout authority; Image 3 is the current compact parchment training-card identity authority; Image 4 is the premium gilded ink-wash quality reference. Use their material language and hierarchy without copying any baked text, icons, characters, or symbols.
Primary request: Create one original square, front-facing UI chrome overlay on a perfectly flat solid #00ff00 chroma-key background. The overlay is designed for a fixed 760x750 runtime layout and must be separable into reusable pieces after key removal.
Composition/framing: leave the top 17% mostly empty for live title, subtitle, and two live currency balances. On the left, arrange exactly four identical compact horizontal parchment-scroll card frames in one vertical column, each roughly 2.1:1, with generous gaps. Each card has an empty round medallion socket near the upper-left, an empty dark ink-brush nameplate across the upper half, and a quiet parchment body for live level/cost/description/success text. On the right upper half, place one wide dark-lacquer training-stage window frame roughly 1.9:1 with a clean empty near-black interior, aged-brass corners, and no scenery. Directly below it, place one warm hanji stats-ledger panel of similar width and slightly taller height, with a thin premium gold/wood frame and a clean empty interior. Leave the bottom-center action area completely empty so the existing unified button asset can be drawn there at runtime.
Style/medium: polished hand-painted Korean-fantasy game UI chrome; warm hanji, dark walnut lacquer, charcoal ink, aged brass, restrained cinnabar tassels and desaturated jade knots; premium shop/reward/fusion quality; crisp silhouettes at game scale.
State/readability: card frame construction must be consistent across all four cards; no hover outline or rectangular glow. Preserve ample live-text safe areas. Straight rails, regular center spans, and corners suitable for later slicing.
Scene/backdrop: exact flat #00ff00 everywhere outside the chrome pieces, with no gradient, texture, shadow, reflection, floor, or scenery.
Text: none.
Constraints: exactly four card frames, one stage-window frame, one stats-ledger panel, and no other UI elements. No title, letters, pseudo-text, calligraphy, numbers, seals containing glyphs, logos, watermark, characters, people, training dummy, weapons, icons, charts, stat bars, buttons, click prompts, outer screen frame, baked background, cast shadow, or rectangular halo. Do not use #00ff00 anywhere inside the chrome. Keep every bevel, tassel, and glow fully inside the canvas with generous key-colored padding.
```

The first output was rejected because its stage crest contained a calligraphic
glyph. It was not promoted into this candidate directory.

### 3. Glyph-removal correction

```text
Use case: precise-object-edit
Asset type: corrected transparent-ready 환격전 training-screen UI chrome source
Input images: Image 1 is the exact edit target and visual authority.
Primary request: remove only the single dark calligraphic glyph inside the small aged-brass crest centered on the top rail of the upper-right dark stage-window frame. Replace that glyph with a tiny blank symmetrical geometric brass knot or plain faceted diamond that contains no writing.
Constraints: change only the interior of that one top-center crest. Preserve the exact square canvas, flat solid #00ff00 chroma-key background, four left parchment cards, their empty circular sockets and blank ink-brush nameplates, the upper-right dark stage frame, the lower-right parchment stats panel, all positions, dimensions, colors, materials, line weights, tassels, padding, and green gaps. Do not add or alter any text-like mark anywhere. No letters, pseudo-text, calligraphy, numbers, symbols, logo, watermark, characters, icons, buttons, scenery, cast shadow, or rectangular halo.
```

Selected built-in output: `exec-fc8255bc-272d-4070-9e0d-bbc702bc10f0.png`.
