# Feedback22 EC Guardian Hatch UI candidate

Status: **rev2 approval pending**. This folder is review material only. Nothing under
`godot/assets/` or the runtime draw path points at this candidate.

## Intent

Replace the plain rectangular hatch-choice backplate with a Korean-fantasy
guardian-egg frame while retaining the live text, guardian card, input/hit
layout, and the approved UI-007 primary/secondary button chrome. The egg crest
and jade/gold/wood/hanji material language distinguish this choice from a
generic system dialog.

The 760x750 preview is a composition study, not a runtime screenshot. It reuses
the production Vulkan reference portrait and the exact UI-007 idle PNGs to make
the approval decision concrete. Runtime anchors, nine-slice regions, focus
states, hover/press states, localization fit, and Vulkan rendering must be
remeasured and validated only after explicit art approval.

## Original c01 ImageGen prompt

> Create a single wide ornate Korean-fantasy game UI panel for a Guardian Spirit
> egg hatch choice modal. Center a cracked glowing jade egg crest at the top.
> Use carved dark wood, aged black hanji, restrained antique gold trim, deep
> jade-green inlay, cloud and mountain motifs, small jade pendants, red tassels,
> and a broad lower mounting bed for two existing action buttons. Leave a large,
> calm central content field for live title, guardian portrait, description, and
> choices. High-end painterly 2D game UI, symmetrical, readable at 760x750,
> crisp hard silhouette. No words, letters, numbers, logos, button labels,
> characters, portraits, or duplicated buttons. Isolated panel only.

Selected edit prompt:

> Preserve the panel design exactly, remove every generated button or plaque
> from the lower mounting bed, and replace everything outside the panel with one
> perfectly flat solid #ff00ff magenta field. Keep all panel pixels opaque and
> crisp. No checkerboard, shadows, text, labels, or extra objects outside.

The selected source was processed with the repository chroma-key helper using
`--key magenta`. It produced an RGBA candidate with transparent corners and a
10 px safety margin around the measured alpha bounds.

## Rev1 verdict response

The accepted c01 identity was retained, but rev1 chooses verdict option **(a):
shorten the frame**. The preview panel height drops from 410 px to 305 px
(`25.61%`) and the source aspect changes from `1.586` to `2.1995`.

Rev1 built-in ImageGen edit prompt:

> Use case: precise-object-edit
> Asset type: approval-pending Korean-fantasy Guardian Spirit hatch modal
> chrome for a 760x750 Godot game canvas
> Input image: Image 1 is the exact accepted-identity edit target.
> Primary request: Keep the accepted jade egg crest, dark carved wood, black
> hanji, restrained antique-gold trim, deep jade-green inlay, turquoise jewels,
> red tassels, cloud and mountain motifs. Redesign only the vertical structure
> into a substantially shorter, denser modal frame: remove roughly the bottom
> third of the tall empty wooden slab, keeping a slim lower rail/apron instead.
>
> Composition: Keep the glowing cracked jade egg centered above the top rail.
> Directly below all top decoration, provide a wide uninterrupted dark
> header/content window where live title and subtitle can sit without touching
> the egg or green ornamental band. Provide one large calm dark content field
> below it. Reserve a clean horizontal action-button mounting row near the
> bottom with two equal symmetric button zones on one baseline and a clear
> center gap. The central red tassel/jade ornament must be much smaller and
> mounted entirely below the action row on the outside of the slim lower apron;
> it must never intrude into either button zone. Side tassels may remain outside
> the content window. Overall silhouette must be wide and compact,
> approximately 2.0:1 to 2.2:1 after background removal.
> Scene/backdrop: Everything outside the frame must be a perfectly flat solid
> #ff00ff magenta field with generous padding, no gradient, texture, shadow,
> checkerboard, or floor plane.
> Constraints: Preserve the original visual identity and high-quality painterly
> detail. Keep the interior dark enough for readable live text. No generated
> buttons or plaques: runtime will reuse the existing UI-007 button assets. No
> words, letters, numbers, icons, guardian portraits, gameplay screenshot,
> watermark, logo, duplicated frame, or extra objects. Do not add information
> panels or new features. Crisp hard silhouette suitable for chroma removal.

The standard chroma helper produced the retained `_alpha.png` source. A
reproducible cleanup pass then removed 26 visible semi-transparent magenta edge
pixels from the final rev1 candidate; the raw alpha sibling is preserved.

UI-009 measured preview windows are recorded in `qa/qa_report_rev1.json`.
The title and subtitle use the left side of the dark header window, outside the
egg-decoration exclusion. Both exact UI-007 buttons use `y=436`, with the
center tassel isolated in `(335, 433, 425, 510)`. The restored `마리보` row and
`ESC: 흡수` hint each have a dedicated fitted rect.

The normal preview uses production strings `라호세트 / 황사진옥 / 마리보`.
The long-string preview uses real catalog strings
`네쿠링 / 백골궁수진 / 파루키라스`; every measured text bbox remains inside
its target rect.

## Rev2 verdict response

Rev2 preserves every accepted identity and lower-frame fix from rev1, while
rebuilding the upper structure around a true title-only band. The jade egg and
all vines, rails, jewels, pillars, and tassels sit outside the measured source
window `(165, 220, 1507, 390)`. Its inward-rounded 760x750 preview contract is
`(112, 279, 648, 345)`.

The preview frame is `670x327`: 22 px (`7.21%`) taller than rev1, but still 83
px (`20.24%`) shorter than the old 410 px c01 composition. The extra height is
used by the dedicated title band and larger content, not an empty lower slab.

Rev2 built-in ImageGen edit prompt:

> Use case: precise-object-edit
> Asset type: approval-pending Korean-fantasy Guardian Spirit hatch modal
> chrome for a 760x750 Godot game canvas
> Input images: Image 1 is the exact rev1 edit target and visual-identity
> authority.
> Primary request: Preserve the accepted rev1 identity and compact lower
> structure, but rebuild the upper portion so it contains a physically
> separate, clearly empty title band. The title band must be a wide
> uninterrupted dark black-hanji rectangle located below the raised egg crest
> and above the main content panel. Make this band visibly deeper than rev1 so
> a live title and subtitle can both sit inside it at readable size with
> generous top, bottom, and left padding.
> Upper separation: Move the jade egg, lotus, vines, gold rail, jewels, corner
> curls, and every other ornament upward and completely outside the title band.
> No border line, pillar, vine, jewel, glow, egg edge, or ornamental stroke may
> cross through the title band's interior. The band's inner safe window should
> span most of the frame width and be approximately 150 to 190 source pixels
> tall. Keep a clean dark left area for live text; all decoration stays beyond
> its perimeter.
> Accepted invariants: Keep the cracked glowing jade egg crest, dark carved
> wood, black hanji, restrained antique-gold trim, deep jade-green inlay,
> turquoise jewels, red tassels, cloud and mountain motifs, two symmetric lower
> button mounting zones on one baseline, and the small central tassel isolated
> in the gap below/between those zones. Keep the broad main content field. Keep
> the overall frame compact at approximately 2.0:1 to 2.15:1; do not restore
> the tall empty lower wooden slab.
> Content clearance: Keep the left and right hanging red tassels and jade rings
> outside the inner title and main-content windows so they do not consume usable
> text width. Keep the two lower button mounting zones large and uncluttered.
> Keep the bottom-right interior clear enough for a small live ESC hint.
> Scene/backdrop: Everything outside the frame must be one perfectly flat solid
> #ff00ff magenta field with generous padding, no gradient, texture, shadow,
> checkerboard, or floor plane.
> Constraints: Change only the structural spacing needed for the dedicated
> title band and readable content clearance. Preserve the accepted materials,
> palette, symmetry, painterly quality, and lower-frame identity. No generated
> buttons, plaques, words, letters, numbers, icons, guardian portraits,
> gameplay screenshot, watermark, logo, duplicated frame, or extra information
> panels. Crisp hard silhouette suitable for chroma removal.

The same luminance-threshold measurement is used for the production Vulkan
BEFORE glyphs and isolated rev2 glyph probes. All six granular rows clear the
BEFORE floor: Guardian name and both button labels are `21→22px`, both button
descriptions are `13→14px`, and the `마리보` row is `12→13px`.

## Files

- `source/guardian_hatch_modal_chrome_imagegen_c03_rev2_source.png`: selected
  rev2 built-in ImageGen edit on a flat magenta field.
- `candidate/guardian_hatch_modal_chrome_imagegen_c03_rev2_alpha.png`: direct
  canonical chroma-key output.
- `candidate/guardian_hatch_modal_chrome_imagegen_c03_rev2.png`: active rev2
  approval candidate after the reproducible residual cleanup.
- `source/guardian_hatch_modal_chrome_imagegen_c02_rev1_source.png`: selected
  rev1 built-in ImageGen edit, retained as superseded provenance.
- `candidate/guardian_hatch_modal_chrome_imagegen_c02_rev1_alpha.png`: direct
  canonical chroma-key output.
- `candidate/guardian_hatch_modal_chrome_imagegen_c02_rev1.png`: active rev1
  approval candidate after the 26-pixel residual cleanup.
- `source/guardian_hatch_modal_chrome_imagegen_c01_source.png`: selected flat
  magenta c01 ImageGen source, retained as superseded provenance.
- `candidate/guardian_hatch_modal_chrome_imagegen_c01_alpha.png`: direct output
  of the canonical chroma-key helper.
- `candidate/guardian_hatch_modal_chrome_imagegen_c01.png`: approval candidate;
  byte-identical to the alpha-prepped output.
- `references/guardian_replace_absorb_choice_before.png`: production-path
  Vulkan capture of the current hatch modal.
- `references/hwangyeok_unified_button_*_idle_v1.png`: exact UI-007 button
  references used in the preview.
- `qa/guardian_hatch_modal_candidate_preview_760x750.png`: approval mockup.
- `qa/guardian_hatch_modal_before_vs_candidate_1520x750.png`: side-by-side.
- `qa/guardian_hatch_modal_runtime_vulkan_after_760x750.png`: production-path
  Vulkan evidence for the EC3 copy change; still uses the current procedural
  fallback because this candidate is not wired.
- `qa/qa_report.json`: hashes, dimensions, alpha checks, and wiring state.
- `qa/guardian_hatch_modal_before_vs_candidate_rev1_1520x750.png`: required
  production Vulkan BEFORE vs rev1 comparison.
- `qa/guardian_hatch_modal_candidate_rev1_760x750.png`: normal-string rev1.
- `qa/guardian_hatch_modal_candidate_rev1_long_strings_760x750.png`: real
  catalog long-string fit case.
- `qa/guardian_hatch_modal_rev1_normal_vs_long_1520x750.png`: normal vs long.
- `qa/qa_report_rev1.json`: rev1 hashes, measured windows, text bboxes,
  decoration exclusions, button baseline, and collision results.
- `qa/clean_rev1_chroma_residuals.py` and
  `qa/build_rev1_review_artifacts.py`: reproducible prep/QA scripts.
- `qa/guardian_hatch_modal_before_vs_candidate_rev2_1520x750.png`: production
  Vulkan BEFORE vs normal-string rev2.
- `qa/guardian_hatch_modal_before_vs_candidate_rev2_long_strings_1520x750.png`:
  production Vulkan BEFORE vs real long-string rev2.
- `qa/guardian_hatch_modal_candidate_rev2_760x750.png`: normal-string rev2.
- `qa/guardian_hatch_modal_candidate_rev2_long_strings_760x750.png`: real
  catalog long-string rev2.
- `qa/guardian_hatch_modal_rev2_normal_vs_long_1520x750.png`: normal vs long.
- `qa/qa_report_rev2.json`: title-band contract, pixel-height table, text
  bboxes, exclusions, hashes, and collision results.
- `qa/clean_rev2_chroma_residuals.py` and
  `qa/build_rev2_review_artifacts.py`: reproducible rev2 prep/QA scripts.

## Runtime promotion

관제탑은 2026-09-04 rev2 c03을 승인했다. 승인 PNG와 byte-identical한 생산본은
`godot/assets/ui/hud/guardian_hatch_modal_chrome_imagegen_v1.png`이며 SHA-256은
`7268e709ba6b5a3b26bf34de6859c451a60ffa3bdc1e38f88821106aed379049`다.
`lingpet_overflow_choice_overlay_host.gd`가 이 프레임을 staged prewarm 뒤 그리며,
측정 콘텐츠 창과 폴백 계약은 같은 경로의 `_manifest.json`에 고정한다. 텍스처가
없거나 잘못되면 기존 procedural 패널로 도달 가능하게 떨어진다.
