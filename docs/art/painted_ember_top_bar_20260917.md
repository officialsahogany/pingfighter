# Painted Ember top bar with cloud motifs — 2026-09-17

## Art direction and scope

The user requested the reference's teal/gold top Ember HUD with motifs in empty space, then asked whether the current work still followed the previously agreed painterly style. The direction remains large simple color masses, soft painterly shading, restrained detail, and Korean folklore materials. Backgrounds stay softer; readable HUD silhouettes stay clearer. This candidate repaints the top strip and adds quiet cloud motifs. It does not claim that all existing orb fills, icons, digits, and other HUD artwork have already been converted to one painterly style.

The new connected strip replaces the old dark-brown chrome with deep teal lacquer, painted aged-gold edges, compact red/jade flowers, and a muted cloud motif. Live flames, socket silhouettes, digits, currency, key hints, tooltips, and state ownership are preserved. No flame animation or gameplay rules were rewritten.

## Asset and provenance

- Runtime PNG: `godot/assets/ui/hud/top_bar_painterly_cloud_imagegen_v2.png`
- Generator: built-in Codex ImageGen, one edit generation using the user's top-HUD screenshot for design and the previous connected strip for geometry.
- Original generation: `C:/Users/woduq/.codex/generated_images/01a0ada3-da4f-74d0-bb74-b1f6883c7366/exec-dd1ae6f0-744b-4bd3-824f-61be2620b540.png`
- Original RGBA dimensions: **1920×819**. The requested dimensions were guidance; runtime anchors use the actual output.
- SHA-256: `c119034228d660aac71392fe76f94c6d4d3ed9b1892f730df3a82f910aa3294d`
- PNG copied unmodified: no post-generation repaint, resampling, crop, alpha replacement, or image compositing.
- Alpha >128 bounds: `(5,349)..(1915,465)`; faint alpha outside that region is excluded by runtime source regions.
- VRAM BPTC import, mipmaps enabled, `CompressedTexture2D`, UID `uid://bamjj2c8jja2g`. Materialized ctex size: **2,103,268 bytes**.
- Imported via an isolated miniature windowed editor with BelowNormal priority. The user's main editor/cache was not imported into or stopped.
- This is one coherent image with named source regions, not an animation sheet.

## Source anchors and live alignment

The existing logical board, windows, currency divider, flame groove, hint hit areas, and full-width/top-edge geometry remain authoritative. `regions.source` retains those historical logical coordinates; **`regions.art_source`** is the new pixel source actually drawn. The artwork is fitted to the established live rectangles. Only the quiet one-pixel rail columns span long stretches.

| New source | Rectangle (x, y, width, height) |
| --- | --- |
| Center board including flowers | 708, 342, 504, 122 |
| Left two-cell currency plaque | 4, 342, 500, 122 |
| Right cloud plaque | 1411, 342, 504, 122 |
| Left flat rail column | 520, 355, 1, 107 |
| Right flat rail column | 1228, 355, 1, 107 |
| Reusable cloud motif with quiet teal padding | 1515, 374, 275, 74 |
| Measured score aperture 1 | 797, 373, 148, 73 |
| Measured score aperture 2 | 977, 373, 149, 73 |
| Left tip / inner joint | 4,342,60,122 / 443,342,61,122 |
| Right inner joint / tip | 1411,342,63,122 / 1855,342,60,122 |

The source's cloud padding uses the same quiet teal family as the strip and draws at alpha 0.55. No separate opaque panel, text, flame, currency icon, or button is baked into the added motif.

## Runtime owners and cache behavior

- `battle_core_texture_paths.gd` selects the versioned PNG. The existing single imported core-prewarm specification in `battle_resources.gd` loads it.
- `ember_top_bar_chrome.gd` maps painted regions and caches cloud placement. Rendering only reads the texture cache.
- `scoreboard_top_mini_renderer.gd` supplies protected rectangles from the existing map/info hint layout and actual full flame-row bounds.
- Available rail intervals subtract the score board, visible plaques/end caps, hints, and **maximum** flame capacity, with padding. A short remaining interval receives no cloud. Clouds stay within the top band.
- `scoreboard_top_mini_retained_host.gd` includes player/boss maximum capacity indices 32/33 in the static chrome part's existing 36-field key. Current-life changes do not rebuild static chrome; capacity growth and shrink do.
- The existing 11-argument HUD draw interface and presentation flow are unchanged: `ember_run_life_state` → `ember_round_presentation` → `stakes.ember_row` → `scoreboard_top_mini_renderer` → `ember_top_mini_row_renderer`.
- No new Signal, gameplay RNG call, dynamic image scan, runtime image edit, hot disk load, or large cache construction was added.

## Verification and landing

Evidence and final SHA: `D:/codex_tmp/painted_ember_20260917/REPORT.md`.

Focused validation covers ten production-owner smokes, retained current/max state transitions, max capacities 0/3/7/12, protected-space cloud placement, live digit containment inside measured painted apertures, 760 legacy geometry/fallbacks, map/info hints, currency tooltips, NPC/noncombat visibility, headless load, six touched GDScript warnings, and scoped diff checks.

Real Stage 2 production boot/serve/rally Vulkan captures cover 1334×750, 1920×1080, 1600×1000, and 2560×1080. The 1334×750 run additionally shows 7/3, partially depleted, 12/12, empty, and restored states; a retained-HUD-enabled repeat verifies the same transitions. Existing tray and orb QA runs in the same scene.

The intentional RED fixture ignores only the live hint/flame exclusions in a copied chrome module under ignored `.godot`. The new overlap checks reject it. Production files stay unchanged during that counterproof.

Full nightly, an uncontended performance seal, all-stage Vulkan captures, and a new 760-specific real-window art capture are not claimed. Existing shutdown ObjectDB leak warnings remain separately recorded. Main-tree edits, integration, and push are outside this candidate; landing belongs to the control tower.

Parent: `bbf7e10a642f3fb56034e3c7a8f932a79d4ab388`. Branch: `codex/stage2-courtyard-art-20260917`.

## Exact built-in generation prompt

```text
Use case: precise-object-edit. Create the new production top HUD chrome for the Korean fantasy 2D game 환격전.

Reference roles: the extremely thin game screenshot with blue/orange flames, two central scores, and gold cloud motifs is the DESIGN / MOOD reference. The other image is the existing long source strip with an empty left two-cell plaque, two empty center score windows, and a right decorative plaque; it is the GEOMETRY reference only.

Restyle that existing source strip into one coherent softly hand-painted raster UI asset. Keep the geometry reference's proportions, corner positions, two center apertures, left two-cell currency plaque, and flat rails. No numbers, icons, flames, letters or screenshot scenery baked into the art. Desired final canvas 2400 x 256, very wide and low, the complete HUD strip with a little transparent padding on every side. The long body spans about x16..2384, y42..220. Center score body approximately x910..1490 with two black-teal rectangular empty wells. Left two-cell plaque approximately x20..620. Right decorative plaque approximately x1780..2380.

STYLE is the priority: stylized hand-painted Korean fantasy, large simple painted color masses, restrained soft brush marks, low detail. This must look painted, not a glossy rendered metal UI. Quiet dark blue-green lacquer interior (deep teal, NOT dark brown), subdued ochre/aged-gold thin double edges, matte broad warm highlights. No shiny chrome, photoreal metal, strong bevels, bloom, heavy glow, tiny filigree, or sharp speckled texture. A few simple cinnabar-red and jade-green flower petal accents at the ends and either side of the center score module, matching the supplied screenshot. Replace the old large brass rings and dangling knots with flatter compact red/jade flower accents. Keep the full frame low and straight, with clean closed edges.

In the right decorative plaque, put ONE broad traditional Korean curling-cloud outline, painted in muted dull gold/olive, much dimmer than the frame edges. Give it ample flat dark-teal padding; no borders or dividers crossing the cloud. This cloud motif will also be reused in empty rail spans at runtime. Keep the long middle rail segments completely flat dark teal with thin straight gold top and bottom rules so they can stretch horizontally without distortion. Avoid noise and repetitive texture. The two center score windows and left currency cells must stay clean and dark for live numbers.

True RGBA transparency outside the frame, not painted green or checkerboard. Interior wells are opaque nearly-black teal. No cast shadow, ground plane, text, logos, symbols, digits, flames, buttons, items, additional loose pieces, or extra strips. One single connected top HUD strip only. Keep the artwork legible when its body is rendered only 41px tall. Preserve a crisp silhouette while keeping the interior shading soft and painterly.
```
