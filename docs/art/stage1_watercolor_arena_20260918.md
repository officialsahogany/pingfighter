# 스테이지1 수채화풍 황토 결투장 — 2026-09-18

사용자 첨부 화면의 구도를 유지한 스테이지1 배경 리파인. 공통 [아트 방향](art_direction.md)을 따르며, 따뜻한 조선 마당·정원형 아레나를 제작한 뒤 후속 요청에 따라 중앙의 밝은 노랑·주황을 차분한 황토·갈색으로 눌렀다.

## 화면과 화풍

- 넓은 황토 마당의 흙무늬를 큰 색면과 부드러운 색 번짐으로 정리했다. 사진 텍스처, 자갈 반복, 과한 균열이나 중앙 문양은 사용하지 않았다.
- 돌담·기와, 양옆 깃발, 장독, 석등·꽃·풀은 외곽에 모았다. 중앙과 상하 캐릭터 이동 영역은 흙바닥으로 열어 두었다.
- 첫 생성본은 땅의 작은 붓자국이 많아 반려하고, 두 번째에서 중앙의 잘게 끊기는 무늬를 줄였다. 전체 블러가 아닌 색 경계와 그림자의 수채화 처리를 요구했다.
- HUD·캐릭터·공·이펙트를 배경에 굽지 않았다. 전장 좌표와 HUD 배치는 그대로다.
- 후속 사용자 요청으로 배경 전체의 표시 밝기를 추가15% 낮췄다. 원본 v2의 RGB에0.85를 곱해 중앙·외곽·상하 띠·진입 미리보기를 동일하게 어둡게 한다. 원본 그림의 구도·질감과 알파는 보존하며, HUD·캐릭터·공에는 이 배율을 적용하지 않는다.
- 기존 중앙선·반지름88 원·반지름4 중심점은 같은 좌표에 별도로 그린다. 색만 연한 크림색으로 바꾸고 알파0.68로 배경과 어울리게 했다.
- 새 바닥 위에서는 기존 장식용 파란 격자 입자와 전기 중앙선 반짝임을 생략한다. 벽 접촉·범퍼 등 전투 피드백은 기존 경로를 유지한다.

## 에셋과 연결

- 런타임: `godot/assets/sprites/stage1/stage1_ochre_arena_watercolor_imagegen_v2.png`
- 채택 원본: `C:/Users/woduq/.codex/generated_images/01a0af1b-4b12-7d02-bf61-de5812817a71/exec-9e2f285a-2768-4421-ba9f-c5e3b7186a2a.png`
- built-in ImageGen으로 제작·편집. 최종1672×941 RGB, 전체 불투명. 픽셀 리터치·후처리 없이 그대로 복사했다. 원본의1px 높이 차이는 기존 전장 전체 사각형에 맞춰 표시한다.
- SHA256: `d2527c6520de2293557bd61499462b37de081289d7dcf2fb8b9e7b3b0dadaddb`
- 비교용 초기 승인본 v1(1672×940)과 원본 `exec-49a42f2e-c8d5-48f2-a829-9bf53ff5cc2c.png`도 보존했다. v1 SHA256: `681ca1e8743b219013110c1ffb16b2c5f4ec966ee1cd7d079318319711d6a9c8`.
- 임포트: 고품질 VRAM 압축, mipmap, size_limit2048. 파일이 작아도 첫 전투 화면에서 읽거나 업로드하지 않고 스테이지 사전 준비 단계에서 로드한다.
- `stage1_watercolor_arena.gd`: 에셋 사전 로딩, 전체 전장 배경, 상하 여백, 중앙 마커. `ART_MODULATE=Color(0.85,0.85,0.85,1)`가 배경 표시 밝기의 공통 소유자다.
- `stage1_playfield_renderer.gd`: 전폭 전장에서는 새 배경 우선. 산적 이벤트 우선 분기, 760 레거시 경계, 아트 부재 시 기존 바닥을 유지한다.
- `stage_landing_intro.gd`: 같은 준비된 텍스처와 중앙 마커를 사용한다. 생성·디스크 로드가 없는 조회 경로다.
- HUD 후속 수정은 별도 작업 범위다. 이 배경 변경에 기존 HUD WIP를 함께 커밋하지 않는다.

## 정확한 생성 프롬프트

### 1차 — 화면에서 배경만 제작

```text
Use case: style-transfer.
Asset type: production background-only bitmap for a top-down 2D Korean fantasy arena, exact 1334x750 landscape canvas, opaque full bleed.
Input image: the attached current game screenshot is a COMPOSITION AND PALETTE REFERENCE. Extract/recreate ONLY the arena environment, REMOVE all HUD, panels, circular UI, numbers, top bar, character sprites, ball, butterflies, projectile/effects, center line/circle/dot. These will be drawn separately by the game. No UI or figures or drawn arena markings anywhere in the image.
Primary request: retain the reference's very broad level Joseon ochre-earth courtyard and restrained peripheral garden arrangement, refine it to softer stylized hand-painted watercolor-like game art. The center must read immediately as a wide warm earthen duel/training ground. Simplify the reference's excessive broken dabs/stone-like ground marks into large, softly merging washes of warm ochre, muted beige, dusty earth brown, soft clay orange.
Composition: orthographic near-top-down view, no horizon, no dramatic perspective, no tilted playing surface. Center 75% width and 70% height open and flat, uninterrupted low-contrast dirt. The upper and lower player lanes near x50%, y12% and y88% must also remain empty ground. Sparse large peripheral groups only within the outermost roughly 7% side strips and 10% top/bottom strips: low aged stone boundary, small Korean giwa roof/wall glimpse near top edges, one Korean cloth banner at each far upper side, a couple earthen onggi jars near a corner, Korean stone lanterns at side corners, moss and small subdued grass clumps, a few soft pink blossom branches entering from corners. Avoid dense small repeated objects. No structures encroaching on the playable center.
Style: stylized hand-painted 2D game background; clear simplified silhouettes; slightly watercolor-like pigment bleed and soft blended edges in EARTH washes, ground shadows, vegetation edges, and only a faint peripheral haze. Soft pigments soaking into paper, restrained brushwork, NO oil impasto, NO noisy grain, NO photoreal dirt, NO tiny repeated gravel/cracks. More watercolor softness than the screenshot, but do NOT blur the whole image and do NOT fog out the center. Broad soil transitions remain readable, object silhouettes remain clear.
Lighting and palette: warm pleasant daylight with calm Korean fantasy elegance, moderate value and saturation compatible with deep teal and antique-gold HUD. Center warm ochre/dusty clay, modest earthy shadow patches at edges only, stone aged warm gray, muted moss greens, sparse soft pink accents. No dark horror forest, no intense bloom, no bright palace spectacle, no Japanese torii or raked zen garden.
Strict output: ONE background image only, 1334x750, all opaque; no text, labels, logos, UI, people, creatures, balls, symbols, court centerline/circle/markers, checkerboard, framing margin or vignette. Preserve broad arena shape and generous clear gameplay space; peripheral objects must stay subordinate.
```

### 채택본 — 수채화 번짐과 중앙 단순화

```text
Use case: style-transfer. Edit this background-only Korean ochre courtyard. Keep EXACT camera, arena footprint, boundary wall, lantern and banner positions, corner blossom and pottery group count, and warm ochre palette. Do not add, remove, or move structures. The sole change is PAINT HANDLING: the current dirt is far too full of sharp little angular/chipped leaf-like dabs. Replace at least 75% of those small hard ground dabs with BROAD soft overlapping watercolor washes: wet-on-damp pigment bleed, softly pooled warm tan/ochre/clay color, continuous open soil, low contrast large color masses, a whisper of paper. Do not blur the whole picture; redraw the soil material as clean handpainted watercolor. No visible gravel or sand grains, no cracked patches. Center 70% must be calm and easy to play on, with just 3-5 broad irregular soft tonal washes, no focal pattern. Outer ground shadows and foliage transitions should also softly seep into the ochre, preserving readable stone/roof/banner/lantern silhouettes and warm daylight. Art should feel delicately brushed and slightly translucent in paint technique while the final bitmap stays opaque. Restrained soft watercolor finish, not thick dry oil brush, not chalky jagged strokes, not noise, not photoreal. Keep all HUD/characters/balls/effects/text/centerline/circle ABSENT. Exact same wide landscape aspect and framing; if possible output1334x750. Background only.
```

## 검증

실행 로그, 전후 화면, 가져오기 상태와 완료 판정은 `D:/codex_tmp/stage1_watercolor_arena_20260918/REPORT.md`에 기록한다.

최종 v2 압축 가져오기(BPTC/ASTC, source_md5 일치), 기능 스모크7개, 커밋 후보 소스 검사,
경고6파일 및 headless load가 통과했다. 중앙 마커를 제거한 격리 돌연변이는 해당 검사에서 실패했다.
생산 Vulkan은1672×941·2048×1154·1600×1000·2560×1080에서 통과했고, 실제 화면의
중앙·하단 흙·상단 소품·왼쪽 외곽 전후 휘도 비율은0.8490–0.8498로 추가15% 감소를 확인했다.
전체 nightly·전 스테이지·독점 환경 냉간 성능 검증은 포함하지 않는다.

## 후속 요청 — 차분한 중앙 흙빛

중앙의 밝은 황색·주황색을 줄이고 흙갈색을 섞었다. 외곽 돌담·깃발·장독·석등·꽃의 배치와 실루엣을 유지했다. 중앙은 넓은 수채화 얼룩을 남기고 잔무늬의 대비를 낮췄다.

중앙 ROI(x20–80%, y20–80%)의 RGB 휘도 평균은 v1 0.6660→v2 0.6198(약6.9% 감소), HSV 채도 평균은 약11.7% 감소했다. 외곽10% 띠의 고주파 질감 RMS는 약1.8% 감소하여 기존 밀도를 유지한다.
중앙 고주파 RMS는 약31.9% 감소했다. 이는 Gaussian radius3을 뺀 픽셀 지표이며 사용자 요청의 시각적 질감 강도10–20%와 동일한 척도가 아니다. 질감 수치를 정확히10–20% 달성했다고 판정하지 않는다. 실제 전투 화면에서 큰 얼룩·부드러운 붓질·가독성을 함께 확인한다.
측정 코드와 전체 수치는 `D:/codex_tmp/stage1_watercolor_muted_20260918/measure.py`, `measurements.json`에 있다.

처음 보정은 중앙이 너무 어두웠고, 중간 보정은 잔무늬가 과하게 돌아왔다. 최종본은 색·질감의 균형을 다시 조정했다. 이후 질감 복원 실험은 딱딱한 자국이 늘어 채택하지 않았다.

### 정확한 후속 편집 프롬프트

#### 1. 탁한 흙빛

```text
Use case: precise-object-edit / subtle color-and-texture refinement.
Edit the supplied approved background image only. Keep its exact 1672x940 canvas, overhead camera, all object shapes/positions/counts, courtyard outline, roof/stone wall, banners, jars, stone lanterns, blossoms and plants unchanged. No new objects, no cropping, no composition change.
Make ONLY these restrained adjustments:
1. The open central playing area should be slightly dimmer, approximately 6-8% lower perceived brightness. Reduce bright yellow and glowing light orange in the soil; mix in muted dusty earth-brown and subdued ochre. Preserve warm daylight and warm yellow-earth identity, NOT a dark/cold/gray scene. A calm elegant Joseon earthen duel courtyard with a little more material depth, not a bright golden sports ground.
2. In the central approximately x20%-80%, y20%-80%, reduce visibility/contrast of small soil brushwork and mottles by just 10-20%. Keep soft watercolor stain shapes and broad organic pigment washes. Smoother and more spacious, not flat solid color and not blurred/foggy.
3. Feather these material adjustments very gradually toward the outer ground. Keep the present brushwork, mottled earth, and texture richness at the perimeter. Do not darken the whole frame with a vignette or add an obvious radial spotlight. Existing object silhouettes and details remain crisp enough and otherwise unchanged.
Surface style stays stylized hand-painted with watercolor-like pigment bleed, low-noise gentle transitions. No oil impasto, no sand/gravel/grain added, no cracks, no new pattern. The center remains clear for characters and projectiles.
Maintain the exact original peripheral composition and natural relationships of color. No HUD, text, characters, balls, effects, center line, circle or dot; those are game overlays. Output one opaque RGB/RGBA background at the SAME aspect and dimensions, no borders or labels.
```

#### 2. 밝기와 질감 균형

```text
Use case: precise-object-edit.
Image 1 is the ORIGINAL approved arena and the primary edit target. Image 2 is a first color correction which went too far: too dark and too smooth. Make a restrained halfway correction, closer to Image 1. Final should be approximately 55% original Image 1 character plus 45% Image 2 muted-earth treatment, NOT simply reproduce Image 2.
Change only soil color and subtle texture contrast. Keep EXACT canvas 1672x940, viewpoint, composition, every prop silhouette, plant, wall, flag, jar, lantern and object location from Image 1. No additional objects.
Central open soil should be only 6-8% dimmer than Image 1, warm muted ochre with a touch of dusty brown. Reduce the yellow/light-orange glow slightly. It must be noticeably LIGHTER than Image 2, warm daylight, elegant Joseon courtyard, not gloomy or gray.
In the central x20%-80%, y20%-80%, retain about 85% of Image 1 fine watercolor soil stain/brushwork contrast. Image 2 erased about a third, too much. Restore some of those subtle small organic soil details so the reduction relative to Image 1 is just 10-20%. Keep broad soft pigment washes and soft edges, no fog or blur.
The outer 10-15% perimeter should retain Image 1 brightness, texture, colors and detail almost exactly. Make the transition invisible and gradual, without vignette, spotlight or boundary. Keep the same stylized hand-painted watercolor surface, no added noise or oil texture.
No HUD, characters, ball, central line/circle/dot, text or labels. One opaque standalone game background, exact same framing and aspect ratio.
```

#### 3. 채택한 중앙 마감

```text
Use case: precise-object-edit. Input is the current 1672x941 Joseon arena background. Preserve EVERY object, edge, silhouette, layout, and all perimeter colors/detail. No redesign.
Perform ONLY a tiny central-soil finish adjustment:
- The broad central open soil x20%-80%, y20%-80% needs its small mottled/brushwork texture contrast reduced by approximately 12%, with gradual feathering toward the perimeter. Keep nearly all texture shapes, make their light/dark difference a little quieter. NO blur, no fog, no flat blank fill.
- Simultaneously lift the central average soil brightness by about 4%, but keep the same muted earthy brown-ochre hue and restrained saturation. Do not reintroduce yellow glow or bright orange. Aim center average RGB approximately (0.80,0.58,0.35).
- Leave outermost 15% region visually unchanged in texture richness, brightness, colors and objects.
This is a subtle final material correction, not a new painting. The final should look almost identical to the input, just subtly smoother and slightly lighter in the central dirt. Soft watercolor earth, warm calm elegant Joseon courtyard, clear large open gameplay area.
Do not add HUD, characters, effects, lines, circle, markings, labels, objects, noise, gravel. Keep exact wide canvas and composition. Opaque background only.
```
