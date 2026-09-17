# Active item tray reference chrome — 2026-09-17

## Scope and production ownership

The user's vertical active-item tray reference is implemented as shared fullscreen HUD chrome. It matches the earlier blue energy orb / red dash orb artwork: aged-gold double rim, deep teal interior, and red/jade flower caps.

Production route: `stage1_pillar_hud_scene_drawer` → `stage1_active_item_hud_scene_drawer` → `active_item_hud_renderer` → `active_item_hud_panel_renderer`. Existing slot, icon, interaction, cooldown, flight, and tooltip owners remain authoritative. The new frame replaces the old vertical panel underlay; it does not add another panel beneath it.

The wide-field slot rectangles, 42×42 slot wells, number badges, item ordering, hit areas, and HUD positions are unchanged. At 1334×750 the normal three-slot panel remains 50×136. The legacy 760-wide horizontal panel retains its original rendering. The shared renderer applies the artwork to wide-field vertical layouts across stages; real-window acceptance in this candidate covers Stage 2.

## Asset and import

- Source/runtime asset: `godot/assets/sprites/hud/active_item_tray_flower_imagegen_v1.png`
- Original generated RGBA: 1024×1536, copied without pixel edits, alpha cleanup, or resizing.
- SHA-256: `2b6c4ce5c8988a0f1be1b5c017a69119a23dced7a9a9fe52f45d4faaef80d585`
- Generator: built-in Codex ImageGen, one reference-guided generation using the user's attached active-item tray image.
- Generated source: `C:/Users/woduq/.codex/generated_images/01a0ada3-da4f-74d0-bb74-b1f6883c7366/exec-f2253215-a1ca-4967-8371-27c0056d2fa8.png`
- Exportable import sidecar: same asset path plus `.import`, UID `uid://btyw1p3f4kv7q`.
- VRAM compressed, high quality, no mipmaps. Windows Vulkan import materialized BPTC `CompressedTexture2D`. Exterior alpha is zero; the interior alpha is 253/255.
- `battle_core_texture_paths.gd` owns the resource path; `battle_resources.gd` includes it exactly once in imported core texture prewarm. Draw only looks up the prewarmed texture cache. No file load or image scan occurs during rendering.
- A missing cached texture uses the existing procedural panel. Retained HUD keys include texture identity so eviction and restoration redraw the panel.

## Measured source anchors

Prompt coordinates were generation guidance. These measured output coordinates are authoritative:

| Anchor | Source pixels |
| --- | --- |
| Canvas | 1024×1536 |
| Interior aperture | x338, y222, width352, height1080 |
| Visible art region including caps | x272, y40, width480, height1450 |
| Top / middle boundary | y240 |
| Middle / bottom boundary | y1275 |
| Alpha >16 bounding box | x274..749, y43..1488 |

The aperture maps into the existing panel with its four-pixel inset. Three runtime regions keep flower caps fixed while stretching the quiet middle rails. One cached geometry result is reused for unchanged dimensions.

Eight slots nearly fill the space between the right-side boss and player orbs. For that capacity the same source supplies compact straight caps without flowers: top y164..240, bottom y1275..1364, left x272..388, right x636..752, and a straight x355..365 span for the cap center. Seven runtime regions keep the bezel continuous and avoid painting over adjacent orb ornaments. This is region drawing from one coherent image, not a separately composited asset. Capacities 1–7 retain both flowers.

## Validation and handoff

Detailed command logs, capture paths, and final commit receipt are maintained outside the checkout at `D:/codex_tmp/active_item_tray_20260917/REPORT.md`.

Acceptance includes:

- Nine focused production-owner smokes: vertical layout, mouse interaction, ready state, visual prewarm, reorder, flight, retained HUD, HUD obstacle layout, and underside launch.
- Original 760-wide horizontal layout reverse leg.
- Source/import checks, capacities 1–8, unchanged slot containment, screen bounds, and clearance from neighboring orbs.
- Intentional RED fixture that disables compact caps: the geometry gate must reject eight-slot overlap. The production file is not modified for this counterproof.
- Headless scene load, touched-six-script warning scan, and `git diff --check`.
- Actual production boot/serve/rally Vulkan captures at 1334×750, 1920×1080, and 1600×1000.
- At 1334×750, registered item icons in three slots, hover tooltip, cooldown, eight slots, empty slots, return to three slots, missing-texture fallback, and restored artwork.
- Missing-cache pixel reverse leg verifies the gold rails disappear without a draw-time disk load.
- Retained-HUD-enabled Vulkan repeat at 1334×750.

All QA runs use the repository wrappers with their declared during-play allowance, BelowNormal priority, and unique logs. The user's main game/editor is left running. The new texture was imported through an owned miniature GUI editor project and its materialized import was copied into this isolated checkout; no headless import ran against the open main editor.

Full nightly testing, every stage's visual capture, and uncontended cold-entry performance measurements are outside this focused candidate. Existing exit-time ObjectDB leak warnings are kept separate from parser/load failures and from the acceptance result.

This is an isolated review candidate on `codex/stage2-courtyard-art-20260917`, parent `4839552abf0b81459d74eabb28ef266699f31df4`. Main-tree landing remains with the control tower.

## Exact generation prompt

```text
Use case: precise-object-edit. Asset type: transparent RGBA Korean fantasy active-item HUD tray for the game 환격전.
Input image 1 is the user's design reference: a narrow vertical dark teal and gold rectangular tray with one small red-and-jade flower and curled gold cloud scroll at the top and another at the bottom.
Redraw this reference as ONE clean isolated production-ready HUD frame, matching the gold/teal/red/jade material language. Remove the game scene, lantern, green horizontal line, item icons, number badges, selection highlight, and all text. Remove the internal horizontal dividers: the game will draw variable numbers of live item slots inside the frame.
Canvas 1024 x 1536. Straight-on orthographic 2D UI, crisp but softly hand-painted, restrained aged-gold double-line rectangular bezel, deep blue-green lacquer band, clean almost-black navy/teal opaque interior. The central rectangular body is about x320..704 and y270..1314, i.e. 384px wide and 1044px tall, to fit three square item slots at runtime. Keep thin straight vertical gold rails that can stretch vertically, with no ornaments or texture changes along the middle rails. Inner aperture inset about 30px from each side; visually quiet dark flat interior with no patterns. Top flower centered near (512,205) and bottom flower near (512,1380), red petals outlined in gold with jade leaves and minimal curled gold cloud strokes extending sideways, all inside x320..704. Top and bottom ornament caps should be compact, at most 100px tall each. Maintain unbroken straight rectangular top and bottom rails and clean closed corners.
Actual alpha transparency everywhere outside the single frame and its ornaments, not a checkerboard painted into pixels. No drop shadow, backdrop, glow cloud, bloom, floor plane, perspective, text, symbols, digits, items or separate pieces. This is an empty decorative tray only, not a mockup. The design must stay readable when the rectangular body is only 50px wide in the game. Keep the ornament count low and use big simple petal shapes, no excessive filigree.
```
