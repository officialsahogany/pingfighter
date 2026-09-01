# Feedback 18 BA campfire finish candidate

Status: **APPROVED AND PROMOTED** by the control tower on 2026-09-01.

This bundle addresses BA-2 after measuring the landed Feedback 17 C01 flame.
The production renderer already advances a row-major 4x4 atlas at 0.08 seconds
per frame; the defect is in the source sheet, not the playback path. All 16
landed cells share the exact alpha bounding box `(40,16)-(216,241)`. Adjacent
alpha-mask XOR falls to 11 pixels and outer-band changed pixels fall to 286,
so the center color flickers while the whole silhouette reads as stationary.

The BA C01 AutoSprite regeneration keeps the original asset identity and the
4x4/16-frame/256px contract, but asks the full outer contour and every colored
flame tongue to whip, lean, stretch, and contract. Its measured adjacent-pair
minimums are:

- RGBA changed pixels: 14,277
- alpha-mask XOR pixels: 604
- outer silhouette-band changed pixels: 3,211
- top / bottom / left / right alpha XOR: 36 / 53 / 136 / 125
- alpha bbox edge spans across the loop: 3 / 10 / 4 / 1 pixels

Every frame is nonempty and every cell edge remains fully transparent. The
contact sheet, GIF, anchored 760x750 candidate preview, four-key loop strip,
and machine-readable measurements live under `qa/`.

## AutoSprite provenance

- Existing asset ID: `cmthoz2dx000du6wjp7rcavfg`
- BA animation job ID: `wf_818a3f0b-b0ac-45a1-8123-0a93e33ddf13`
- BA spritesheet ID: `cmthy0vr3000flaem4dwivfos`
- Cost: 5 credits
- Settings: seamless loop, turbo, 2 seconds, 256px, 16 frames, ultra removal
- Prompt: `Seamless vigorous flicker. Whole outer contour and colored tongues whip, lean, stretch, contract every frame. Large tip and side shape changes. Lock base, center, scale. No smoke, sparks, camera.`

## Promotion receipt

The approved sheet is promoted at
`res://assets/sprites/tower/noncombat/campfire_presentation/campfire_five_color_flame_loop_autosprite_v1_4x4_16f_256.png`.
The stable production filename preserves the catalog and procedural fallback,
and its adjacent `.import` remains VRAM-compressed.

The BA-2 promotion procedure includes this mandatory coupling check: update
`feedback17_w_campfire_rework_smoke.gd` to inspect the promoted `res://` asset
and remove every dependency on this disposable `docs/art_candidates/` path.
The focused seal retains a deliberate stationary-frame RED fixture, and the
real-window Vulkan QA records the production loop at frames 0/4/8/12.
