# Painted boss skill-card tray — 2026-09-17

## Scope

The user's skill-card HUD reference is a dark teal rectangular tray with a thin gold double rim, angular corner keys, and centered flower/cloud flourishes above and below. This candidate replaces the shared tray bitmap with simplified hand-painted chrome in that design. Existing live cards, dividers, cooldown fills, activation/sort motion, hover tooltips, and HUD obstacle geometry remain owned by their existing renderers.

## Asset and provenance

- Runtime PNG: `godot/assets/ui/hud/boss_skill_card_tray_painterly_imagegen_v2.png`
- Generator: built-in Codex ImageGen. The user's three-card screenshot supplied design; the previous empty frame supplied runtime geometry.
- Original: `C:/Users/woduq/.codex/generated_images/01a0ada3-da4f-74d0-bb74-b1f6883c7366/exec-5efd8beb-5ec6-4a98-abae-971b6a2d602a.png`
- Actual output: **1254×1254 RGBA**, copied unmodified. No repaint, resize, alpha replacement, or offline crop.
- SHA-256: `23782dfbc6f23d791fe0a265e571341671b08537ca5c9986b5db2e03a72f1795`
- Alpha >128 bounds: `(114,69)..(1140,1211)`. Source regions exclude transparent padding.
- VRAM BPTC, mipmaps enabled, UID `uid://dmqsmi47ylrp4`.
- Both the materialized `.png.import` and its referenced `.ctex` were verified before staging.
- Import used a separate owned miniature windowed editor at BelowNormal priority; the user's main editor/cache was not changed or stopped.
- One coherent source image, not a multi-cell animation atlas. No baked skill pictures, numbers, or internal dividers.

## Source anchors and runtime ownership

Nine-patch boundaries in actual source pixels:

| Axis | Start | Inner start | Inner end | End |
| --- | ---: | ---: | ---: | ---: |
| X | 112 | 208 | 1050 | 1142 |
| Y | 66 | 305 | 944 | 1214 |

The source caps contain both floral ornaments and angular corner keys. Only undecorated middle rail sections stretch vertically. Destination boundaries remain the existing tray/stack rectangles from `boss_skill_card_hud_spec.gd`; no card sizes, positions, hit areas, or obstacle bounds change.

`boss_skill_card_tray_drawer.gd` selects the versioned PNG and existing nine-patch draw path. It remains shared by Stage 1 variants, Stage 2 wide HUD, and Stage 3–8 consumers where they draw a tray. The Stage 8 no-card stub stays empty. Stage 2's narrow/mobile route remains unchanged. Existing retained-HUD dispatch is preserved.

The existing boot prewarm step and stage prewarm callers load the imported asset. Threaded fallback now explicitly prefers the import. Drawing only uses the prewarmed static texture; the old bitmap is not layered under the new one.

## Validation and delivery

Evidence and final SHA: `D:/codex_tmp/skill_card_tray_20260917/REPORT.md`.

Focused existing smokes cover shared stage layout, 3/4/5/7-card fitting, wide and legacy anchors, HUD collisions, cooldown/smoothing/motion, sort order, shared Lingpet cards, variant art and missing-ID fallback, and reencounter prewarm. Touched-script warnings, headless load and scoped diff checks accompany the production Vulkan capture.

The extended real Stage 2 QA checks that boot publishes the imported compressed texture. At 1334×750 it captures the painted tray, removes only its cached draw texture, checks that the gold rails disappear while card count/obstacle bounds remain unchanged and no hot load occurs, then restores the texture and verifies the rails return. Serve/rally, cooldown, and retained-HUD checks run through the actual production scene.

Completed results: 11 focused smokes passed; headless load and both touched-script warning checks passed. Real Vulkan boot/serve/rally passed at 1334×750, 1920×1080, 1600×1000 and 2560×1080, plus 1334×750 with retained HUD enabled. All inspected trays retain three cards and zero overlap with top chrome. Missing-art/restore rail counts were 114 → 0 → 114 gold pixels.

One additional smoke, `stage1_boss_card_reencounter_prewarm_smoke.gd`, failed on the pre-existing eager Dalji renderer creation during Gaksi/Podo prewarm. The sole changed runtime module was temporarily returned by a focused patch to its exact parent blob (`21c2e41f2d57b1814858cf2db795f96612ed9497`); the same two assertions failed again. The candidate was then restored byte-for-byte (`72d863109f8c0f718d894ef3952723793a5cc23d`). This baseline failure is deferred, not reported as a passing suite. Existing unknown Writhe preset and ObjectDB shutdown warnings also appear in the prior accepted top-bar captures.

This candidate is isolated on `codex/stage2-courtyard-art-20260917`, parent `2e580855068f38aded31f6f6e954f7558fa08f89`. Landing belongs to the control tower; main-tree edits and push are outside this task. Full nightly, all-stage live Vulkan screenshots and an uncontended cold-performance seal are not claimed.

## Exact built-in generation prompt

```text
Use case: precise-object-edit. Production HUD art for the Korean fantasy 2D game 환격전.

Reference roles: the user's nearly square screenshot of THREE horizontal skill cards inside a gold rectangular frame is the DESIGN reference. The other tall empty black/brass source frame is the existing GEOMETRY / runtime-slicing reference, not the desired style.

Create ONE new coherent empty skill-card tray frame matching the user's design: thin warm aged-gold double-line rectangular rim, dark teal lacquer inset band, clean quiet almost-black blue-green interior, modest angular Korean corner key details, and a small painted lotus/flower-and-cloud flourish centered above and below. The flower petals are warm ochre gold with a tiny cinnabar accent and muted jade leaves. The curled cloud strokes are broad and simple. Keep the ornament sizes restrained; the frame must remain readable at about 140px wide in gameplay.

STYLE: stylized hand-painted 2D raster Korean folklore UI, simple large painted shapes, soft restrained brush shading, low detail, clean silhouette. Match the newly painted teal/gold HUD family. No photoreal bronze, realistic rough-metal texture, 3D bevel rendering, strong chrome reflections, bloom, noisy scratches, excessive filigree or tiny carved details. Gold edges may remain clear for UI readability but should look painted, not shiny manufactured metal.

Canvas 1024 x 1024 with actual transparent alpha outside the frame and ornaments. Centered front-facing orthographic frame. Main rectangular body approximately x130..894 and y185..845. Narrow vertical rails about 45px each, flat quiet interior from x175..849 and y225..805. Top floral cap approximately x350..674 and y75..178; bottom matching cap approximately x350..674 and y853..956. Keep all four frame corners closed and uncut, all artwork inside canvas with padding. Top and bottom horizontal rules must be straight and consistent. The middle of the two vertical rails must have no ornaments, so runtime can stretch them for changing card counts. Top and bottom ornaments should be compact and centered.

REMOVE the reference's three card images and the two internal horizontal dividers. Do NOT paint any skill icons, numbers, badges, cooldowns, text, pictograms, dragons, cards, branches, forest background, square subslots, or embedded screenshot. The game supplies all live horizontal cards and separators; this asset must be ONE empty rectangular interior surrounded by a frame only. Opaque nearly-black teal interior; genuine alpha transparency everywhere outside, not a painted checkerboard. No drop shadow, floor plane, backdrop, watermark or separate pieces.
```
