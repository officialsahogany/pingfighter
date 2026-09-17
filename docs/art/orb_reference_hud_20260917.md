# 기력 / 활주 구슬 레퍼런스 HUD

사용자가 제공한 파란 기력구슬(구름 날개, 위·아래 꽃, 청옥)과 붉은 활주구슬(사방 꽃, 금테) 디자인을 공용 HUD에 연결했다. 기존 초식 아이콘, 슬롯 위치, 충전량, 횟수, 재충전, 방울, 차단 동작과 보스 보라색 구분은 유지한다.

## 이미지 출처와 생성 브리프

Codex built-in `image_gen`으로 사용자 첨부 이미지의 디자인을 참고하여 생성했다. 아래는 최종 생성 지시의 정리이며 원문 프롬프트 전문은 아니다. PNG는 생성 결과를 수정하거나 재샘플링하지 않고 그대로 복사했다.

- 기력: transparent RGBA ornamental Korean fantasy game HUD collar; dark teal and aged gold circular ring, red/jade floral ornaments at top and bottom, one blue teardrop jade accent at twelve o'clock, broad gold cloud wings left and right. Clear transparent circular opening. No globe, text, numerals, skill icons, background, shadow plate, or checkerboard baked into pixels. Front-facing and readable at game size.
- 활주: transparent RGBA 3-column by 2-row atlas, six separate 512×512 cells; identical circle geometry and cardinal red/jade flower ornaments with dark teal/gold rim. Player row red ready / burgundy exhausted / charcoal blocked; boss row violet ready / plum exhausted / charcoal blocked. Opaque glass interiors. No text, count, central bell, dividers, or background. Refinement removed the blue jade gems from the dash atlas to match the supplied red-orb reference.

Source directory: `C:/Users/woduq/.codex/generated_images/01a0ada3-da4f-74d0-bb74-b1f6883c7366/`.

| Runtime asset | Accepted source | Canvas / contract | SHA-256 |
| --- | --- | --- | --- |
| `godot/assets/sprites/orbs/gauge_orb_cloud_frame_imagegen_v1.png` | `exec-7c5663db-0af6-4ecb-94fc-9fc8f6a49b7e.png` | 1254×1254 RGBA | `66f0bd759a03abc720694d710f4adcb6701e9ab67a67fb6ce4e5519b81167e6b` |
| `godot/assets/sprites/orbs/dash_orb_hud_state_atlas_imagegen_v2.png` | `exec-7716414f-7b30-4b57-b53a-ae944deabb00.png` | 1536×1024; 3 columns, 2 rows, 6 frames | `584dddd9d522c96ce5a36a3bd7c71af30ee021b3495e1c551a8b3d4711b129b6` |

Both ship with VRAM/BPTC import sidecars (`compress/mode=2`, high quality, no mipmaps). Import artifacts were materialized in an independent temporary GUI editor project, leaving the user's editor running.

## Alignment and runtime owner

The gauge opening is centered at source `(625.38,595.83)`, radius `327.1`. Map that opening to the existing live content radius `63.25` at the unchanged nominal orb radius `55`. Alpha ≥16 bounds are `(10,124)-(1242,1096)`. Its top jade is already baked into the collar; skip the separate legacy ornament and keep the cloud collar upright. Alternate frame textures preserve the old rotating frame and separate jade fallback. Retained ornament keys include frame texture identity.

For six skill slots, the leftmost 200 source pixels of the cloud wing are omitted with a draw-region selection, leaving the circle, center and other ornaments anchored. The lowest slot's frame-safe edge remains clear. Returning to five slots restores the complete source. The live slot count reaches the gauge through the existing context builder and participates in retained frame invalidation.

The dash atlas declares 512×512 cells, ready/exhausted/blocked columns, player/boss rows. It draws on a 187px canvas at nominal radius 55; visible horizontal diameter is 164px in Vulkan versus the prior 162px. Measured source clear-face radius is 129, guarded glass radius 124, live liquid/divider radius 127. Live overlays must not touch the ring. The old frame asset remains available for the missing-atlas fallback.

The existing horizontal timer stack derives spacing from the full atlas quad; it consequently moves 3 field pixels left while keeping its 12px clearance. Orb anchors, skill positions and gameplay collision geometry remain unchanged.

`BattleCoreTexturePaths` owns both paths, `BattleResources` prewarms imported textures. `stage1_pillar_hud_scene_drawer` → `stage1_pillar_ui_renderer` → `pillar_status_orb_renderer` → gauge / dash body renderers remains the production route, shared across stages. No image scan, crop, texture allocation or sync load was added to frame callbacks. HUD anchors and collision geometry owners were not changed.

The shared width QA previously sliced fixed 240px atlas cells. It now reads the production grid and measures visible alpha bounds rather than mistaking transparent canvas padding for the ornament.

## Validation evidence

Evidence is stored outside the repository at `D:/codex_tmp/orb_reference_hud_20260917/`. Focused smokes cover imports/prewarm, six atlas states, missing-texture fallback, liquid clipping, bell rendering, existing skill sockets, stability and retained HUD behavior. Windowed Vulkan gallery checks ready/partial/empty states, blocked states, ring pixels and apparent diameter. Production Stage 2 captures exercise actual boot/resource/context/render paths at 1334×750, 1920×1080 and 1600×1000; extra fixtures cover full gauge and five/six-slot transitions. See the final evidence report for exact pass/fail status and capture paths.

This candidate is prepared in the isolated `codex/stage2-courtyard-art-20260917` branch. Main-tree landing and push are separate coordination actions.
