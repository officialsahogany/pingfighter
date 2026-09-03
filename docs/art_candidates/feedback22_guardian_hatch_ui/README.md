# Feedback22 EC Guardian Hatch UI candidate

Status: **approval pending**. This folder is review material only. Nothing under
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

## Selected ImageGen prompt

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

## Files

- `source/guardian_hatch_modal_chrome_imagegen_c01_source.png`: selected flat
  magenta ImageGen source, retained for iteration.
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

## Approval boundary

Approval of this bitmap authorizes a later runtime-wiring pass; it does not
approve the current mockup coordinates as final. Rejection or requested changes
leave the current procedural fallback untouched.
