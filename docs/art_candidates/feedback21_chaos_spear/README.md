# 피드백21 — 혼천흑창 리디자인 imagegen 후보

상태: 진법 v4·장창 v2·파열 v3 `approved_wired`. 런타임 진법은 승인된 v4를 사용한다.

`docs/feedback21_chaos_spear_v3_approval_wiring.md` 승인에 따라 세 PNG를 후보 파일명 그대로 런타임에 승격했다. `viper_chaos_spear_fx_host.gd`는 `GLYPH_TEXTURE_PATH`·`IMPACT_BURST_TEXTURE_PATH`·`SPEAR_TEXTURE_PATH` 세 상수만 교체했으며, v1 세 장과 트레일·균열은 롤백용으로 보존했다. 블랙홀은 시트 식별자·자산 부재, 레거시 함수 본문, 런타임 상태를 사실 단언하는 별도 불변 씰로 보호한다.

## 진법 v4 승인 대기 제출

`docs/feedback21_chaos_spear_glyph_v4_ornament_directive.md`에 따라 진법만 다시 생성했다. v1의 3겹 밀도와 지름을 기준으로 바깥 전서풍 부적 획 띠, 중간 뇌문·운문 띠, 팔방 인장 8개와 방사 붓획 8줄, 비우지 않은 중앙 8각 성문, 마젠타 먹 튐을 구성했다. 파열 v3·장창 v2는 재생성하거나 수정하지 않았다.

| 역할 | imagegen 원본 | 승인 검토용 RGBA 정리본 |
| --- | --- | --- |
| 3겹 장식 진법 v4 | `viper_chaos_glyph_imagegen_v4_raw.png` | `viper_chaos_glyph_imagegen_v4.png` |

- `feedback21_chaos_spear_glyph_v1_v3_v4_compare.png`: v1·v3·v4를 같은 크기로 나란히 놓은 1536×560 어두운 배경 검토판.
- `feedback21_chaos_spear_glyph_v1_v3_v4_100px.png`: 각 진법을 정확히 100×100으로 축소한 가독성 검토판.
- 알파 `0.003` 기준 v4 점유 박스는 `920×902 @ (52,58)`이다. v1의 `908×908 @ (58,58)` 대비 폭 `+1.32%`, 높이 `-0.66%`로 지름 ±5% 계약 안쪽이다.
- 네 변 최대 알파는 모두 `0`이다. 중앙 픽셀 알파는 `178/255`(`69.80%`)로 비어 있지 않으면서 코어 70% 상한을 지킨다.
- 2026-09-03 관제탑 승인 후 v4를 런타임에 승격했다. 형제 v3 import 정책을 복제하고 프리웜 구조는 유지했으며 SHA·표본 lit 씰과 Vulkan 캡처를 갱신했다.

정확한 프롬프트는 `prompts_v4.md`, 생성 ID·SHA-256·후처리·불변 경계는 `manifest_v4.json`에 고정했다.

## 승인 배선

| 역할 | 런타임 경로 | SHA-256 |
| --- | --- | --- |
| 진법 | `res://assets/sprites/characters/viper/chaos_spear/viper_chaos_glyph_imagegen_v4.png` | `1ef94ea7b8eba2a53c488b2898328df1a6926f59e68edd551f1d2a3c8c9f7bbc` |
| 파열 | `res://assets/sprites/characters/viper/chaos_spear/viper_chaos_impact_burst_imagegen_v3.png` | `a9a465600a7018dbf3bb4134c532fa55da6898dd68770861a970e93e243a0e26` |
| 장창 | `res://assets/sprites/characters/viper/chaos_spear/viper_chaos_spear_silhouette_imagegen_v2.png` | `fd9dca91acda9d8b97aefa8e01f54c29d124a285e78c3fc8be50ca0bd6db9dfb` |

런타임 PNG 세 장은 Git LFS 대상이다. 커밋에는 131–132바이트 LFS 포인터가 저장되고, 정상 smudge된 작업 트리에는 위 SHA의 실제 PNG 바이트가 놓인다. `.import`는 형제 v1과 동일한 lossless `compress/mode=0`, mipmap 비활성 정책이다.

### 진법 v4 Vulkan 승인 캡처

- `qa/feedback21_chaos_spear_startup_glyph_spear_v4_1180x680.png`: 발동 진법 v4+창, 자색 픽셀 표본 `17,729`.
- `qa/feedback21_chaos_spear_impact_burst_glyph_v4_1180x680.png`: 꽂힘 파열+진법 v4, 자색 픽셀 표본 `19,456`.

두 캡처는 1180×680 실제 창, Vulkan Forward Mobile, NVIDIA GeForce RTX 5070에서 생산 host 경로를 통과해 생성했다. 배선 씰의 진법 8px 표본 lit 핀은 `9,024`이며, v4 경로를 보존된 v3 경로로 바꾼 소스 사본은 승인 경로 판정을 RED로 만든다. 파열 v3·장창 v2 SHA와 표본 lit, 블랙홀 불변 씰은 유지했다.

### 진법 v3 Vulkan 승인 캡처

- `qa/feedback21_chaos_spear_startup_glyph_spear_1180x680.png`: 발동 진법+창, 자색 픽셀 표본 `13,888`.
- `qa/feedback21_chaos_spear_flight_spear_trail_1180x680.png`: 비행 창+기존 v1 트레일, 자색 픽셀 표본 `2,254`.
- `qa/feedback21_chaos_spear_impact_burst_glyph_1180x680.png`: 파열+진법 검토, 자색 픽셀 표본 `20,184`.

세 캡처는 1180×680 실제 창, Vulkan Forward Mobile, NVIDIA GeForce RTX 5070에서 생성했다. 발동·비행은 생산 host 상태를 그대로 캡처했다. 현행 impact 상태는 진법 Sprite2D를 숨기므로, 꽂힘 검토판만 `const 3건만` 제약을 지키기 위해 생산 host가 이미 prewarm한 동일 Sprite2D와 ADD 머티리얼을 QA 한정으로 다시 보이게 했다. 런타임 phase 동작은 변경하지 않았다.

`draw_chaos_startup`·`draw_chaos_impact`·`draw_chaos_spear` Vulkan 픽셀 씰은 각각 `8,892`·`40,016`·`2,104` lit pixels를 기록했다. `draw_chaos_impact` 호출을 제거한 환경 사본은 lit `0`으로 RED가 되어 역방향 감지력을 확인했다.

## 판정 후 v3 제출

| 역할 | imagegen 원본 | 승인 검토용 RGBA 정리본 |
| --- | --- | --- |
| 속이 빈 동양 진법 고리 | `viper_chaos_glyph_imagegen_v3_raw.png` | `viper_chaos_glyph_imagegen_v3.png` |
| 보랏빛 수묵 방사 파열 | `viper_chaos_impact_burst_imagegen_v3_raw.png` | `viper_chaos_impact_burst_imagegen_v3.png` |
| 승인된 흑철 장창 | 재생성 없음 | `viper_chaos_spear_silhouette_imagegen_v2.png` 유지 |

v3 원본 두 장은 built-in `image_gen`이 저장한 1254×1254 RGB 파일이다. 투명 배경을 요청했지만 밝은 체크무늬가 RGB에 합성되어 나왔으므로 원본은 provenance로 보존하고, 1024×1024 RGBA 정리본을 별도로 만들었다. 정리본은 밝은 무채색 체크무늬를 알파로 분리했으며 네 변의 최대 알파는 모두 `0`이다. 파열 정리본은 ADD 미리보기에서 발견한 중앙 알파 핀홀만 반경 18px의 불투명 코어와 반경 42px까지의 선형 감쇠로 복구했다.

### v3 미감·계측 자료

- `feedback21_chaos_spear_v3_dark_preview.png`: 어두운 배경의 진법·파열 후보.
- `feedback21_chaos_spear_v3_light_preview.png`: 밝은 배경의 같은 후보.
- `feedback21_chaos_spear_v3_100px_preview.png`: 실제 100px 축소 가독성 검토.
- `feedback21_chaos_spear_v3_v1_overlay_compare.png`: 열은 진법·파열, 행은 v1·v3·50:50 오버레이.
- `feedback21_chaos_spear_v3_impact_in_engine_add_preview.png`: 실제 `_make_texture_layer_material()`을 사용한 1180×680 비헤드리스 Vulkan 합성 검토.

알파 `0.003` 기준 진법 v3 점유 박스는 `934×918 @ (46,56)`으로 v1보다 폭 `+2.86%`, 높이 `+1.10%`다. 중앙 픽셀과 중앙 128×128·256×256 영역의 최대 알파는 모두 `0`이다. 파열 v3는 `948×966 @ (42,28)`으로 v1보다 폭 `+1.72%`, 높이 `+4.09%`이며, 어두운 무채색 픽셀은 RGB 완전 일치와 채널 오차 2 기준 모두 `0`이다. 두 후보 모두 지름 ±5% 계약 안쪽이다.

### 실제 런타임 합성 계약

진법과 파열 Sprite2D는 모두 `godot/scripts/characters/viper_chaos_spear_fx_host.gd`의 `_make_texture_layer_material()`을 사용한다. 이 함수가 반환하는 ShaderMaterial의 텍스처 셰이더는 `render_mode blend_add, unshaded`이므로 실제 합성은 MIX가 아니라 ADD다. `feedback21_chaos_spear_v3_impact_in_engine_add_preview.png`의 오른쪽 패널은 이 함수로 만든 실제 머티리얼을 사용한 결과이며, 왼쪽 알파/MIX 비교판보다 중앙 발광과 보랏빛 수묵 실루엣이 유지됨을 확인했다.

정확한 프롬프트는 `prompts_v3.md`, 생성 ID·SHA-256·계측값은 `manifest_v3.json`에 고정했다.

## 최초 v2 제출 이력

| 역할 | imagegen 원본 | 승인 검토용 RGBA 정리본 |
| --- | --- | --- |
| 꽂힘 진법 원반 (`GLYPH_TEXTURE_PATH`의 미래 후보) | `viper_chaos_glyph_imagegen_v2_raw.png` | `viper_chaos_glyph_imagegen_v2.png` |
| 발동·꽂힘 수묵 방사 파열 (`IMPACT_BURST_TEXTURE_PATH`의 미래 후보) | `viper_chaos_impact_burst_imagegen_v2_raw.png` | `viper_chaos_impact_burst_imagegen_v2.png` |
| 흑철 장창 (`SPEAR_TEXTURE_PATH`의 미래 후보) | `viper_chaos_spear_silhouette_imagegen_v2_raw.png` | `viper_chaos_spear_silhouette_imagegen_v2.png` |

원본 세 장은 built-in `image_gen`이 저장한 1254×1254 RGB 파일이다. 투명 배경을 명시했지만 체크무늬가 RGB에 합성되어 나왔으므로 원본은 provenance로 보존하고, FFmpeg 8.1.1로 밝은 무채색 체크무늬만 알파 마스크로 분리한 1024×1024 RGBA 정리본을 별도로 만들었다. 정리본 네 변의 최대 알파는 모두 `0`이다.

## 미감 검토판

- `feedback21_chaos_spear_candidates_dark_preview.png`: 검정에 가까운 배경, 왼쪽부터 진법·파열·장창.
- `feedback21_chaos_spear_candidates_light_preview.png`: 밝은 회색 배경, 같은 순서.
- `feedback21_chaos_spear_v1_overlay_compare.png`: 열은 진법·파열·장창, 행은 위에서 v1·v2·50:50 오버레이.

## 앵커·점유 박스 계측

알파가 `0.003`을 넘는 픽셀의 FFmpeg `cropdetect` 결과다.

| 자산 | v1 점유 박스 | v2 점유 박스 | 판정 |
| --- | --- | --- | --- |
| 진법 | `908×908 @ (58,58)` | `952×938 @ (36,44)` | 폭 `+4.85%`, 높이 `+3.30%`; 지름 ±5% 계약 안쪽 |
| 파열 | `932×928 @ (46,46)` | `956×958 @ (34,34)` | 폭 `+2.58%`, 높이 `+3.23%`; 지름 ±5% 계약 안쪽 |
| 장창 | `948×180 @ (32,418)` | `948×180 @ (32,418)` | 점유 박스 일치; v1 창끝 `x=980`, v2 `x=979`로 1px 차이 |

## 최초 v2 승인 경계 (이력)

- 런타임 소유자 `godot/scripts/characters/viper_chaos_spear_fx_host.gd`의 진법·파열·창 상수는 여전히 v1을 가리킨다.
- `TRAIL_TEXTURE_PATH`와 `CRACKS_TEXTURE_PATH`는 그대로다.
- 블랙홀 v2 배선은 후속 커밋 `5021f50cc`에서 분리 롤백되었다. 이 후보 커밋은 블랙홀 자산·렌더러·불변 씰을 건드리지 않는다.
- 이 커밋은 후보 문서/PNG만 포함한다. `.import`, 프리웜, SHA 씰, 픽셀 씰, Vulkan 런타임 캡처는 승인 후 별도 배선 단계의 게이트다.

## 최초 v2 생성 프롬프트

### 꽂힘 진법

```text
Use case: stylized-concept
Asset type: production-candidate 2D game VFX texture for the Korean fantasy action game 환격전
Input images:
- Image 1: current v1 glyph texture, geometry and anchor reference only.
- Image 2: gameplay screenshot reference for the planted magic-circle role and luminous intensity only; do not copy its Norse rune language.
Primary request: generate a redesigned planted Chaos-Heaven Black Spear glyph as one centered Eastern formation-disc VFX.
Scene/backdrop: genuinely transparent background with preserved alpha; no black, white, checkerboard, or scenery baked into the canvas.
Subject: a centered circular Eastern formation array built from broad layered filled light bands, abstract seal-script and talisman-like brush strokes that cannot be read as any real language, eight directional dots, subtle bagua-like radial balance, an ink-wash core, and restrained violet qi.
Style/medium: polished hand-painted 2D Korean mythic-wuxia game VFX, ominous yet elegant, readable at gameplay size, production asset rather than concept art.
Composition/framing: exact square 1024x1024 RGBA canvas; centered circular disc; preserve Image 1's center, anchor, circular diameter, and occupied bounding box within 5 percent; generous transparent edge padding; no cropping.
Lighting/mood: luminous filled multi-layer glow and broad aura, not cheap thin procedural outlines.
Color palette: hot magenta core #ff4ff0 through #b400ff, deep outer violet #5a1a8a, black-ink wash accents, only a very small restrained oxidized ochre-bronze #c99a3a accent.
Constraints: transparent alpha; single centered disc only; abstract non-linguistic strokes; no readable letters; no readable Korean, Chinese, Latin, or Norse characters; no text; no weapon; no character; no UI; no border frame; no watermark; no lightning zigzags; no gemstones; no glossy 3D rendering.
Avoid: Western occult circle, Nordic runes, alphabet-like glyphs, gold-dominant rings, thin neon wire outlines, murky all-dark effect, opaque background.
```

### 발동·꽂힘 수묵 방사 파열

```text
Use case: stylized-concept
Asset type: production-candidate 2D game VFX texture for the Korean fantasy action game 환격전
Input images:
- Image 1: current v1 impact-burst texture, geometry and anchor reference only.
- Image 2: gameplay screenshot reference for the activation holy-light role and luminous intensity only; do not copy its Norse rune language or lightning shape.
Primary request: generate a redesigned Chaos-Heaven Black Spear activation and impact burst as one centered radial ink-brush rupture.
Scene/backdrop: genuinely transparent background with preserved alpha; no black, white, checkerboard, or scenery baked into the canvas.
Subject: a dense black-ink diffusion core rupturing outward into broad hand-brushed radial spikes and torn sumi-e strokes, with a compact hot magenta-white center, layered violet qi clouds, small sharp energy flecks, and restrained asymmetric brush texture. The silhouette should feel like martial qi exploding from an impaled point.
Style/medium: polished hand-painted 2D Korean mythic-wuxia game VFX, forceful and elegant, readable under additive blending at gameplay size, production asset rather than concept art.
Composition/framing: exact square 1024x1024 RGBA canvas; centered circular radial burst; preserve Image 1's center, anchor, overall diameter, and occupied bounding box within 5 percent; generous transparent edge padding; no cropping.
Lighting/mood: bright filled multi-layer radiance with a powerful core and broad glowing masses, never a cheap thin-line star.
Color palette: hot magenta core #ff4ff0 through #b400ff, deep outer violet #5a1a8a, black ink-wash mass; at most tiny restrained oxidized ochre-bronze #c99a3a motes.
Constraints: transparent alpha; single centered burst only; ink-brush radial rupture; no lightning zigzags; no rune ring; no circular alphabet; no readable letters or symbols; no text; no weapon; no character; no UI; no border; no watermark; no gemstones; no glossy 3D rendering.
Avoid: branching electricity, geometric eight-point star, Nordic magic circle, gold-dominant ring, thin neon wire outlines, murky all-dark effect, opaque background.
```

### 흑철 장창

```text
Use case: stylized-concept
Asset type: production-candidate 2D game weapon texture for the Korean fantasy action game 환격전
Input images:
- Image 1: current v1 spear texture, geometry, anchor, direction, and occupied-box reference only; redesign its Western jeweled wand language completely.
Primary request: generate one practical ominous Korean-fantasy black-iron long spear for Serin's Chaos-Heaven Black Spear skill.
Scene/backdrop: genuinely transparent background with preserved alpha; no black, white, checkerboard, shadow plane, or scenery baked into the canvas.
Subject: a long straight obsidian-black iron shaft made for a rugged Hwangyeok mountain bandit warrior, subtle engraved black-dragon and cloud motifs cut directly into the iron, a lean functional socket, and a sharp violet-qi spear blade. The weapon must feel dense, dangerous, martial, and usable—not ceremonial.
Style/medium: polished hand-painted 2D Korean mythic-wuxia game weapon asset, crisp readable silhouette at gameplay size, production texture rather than concept art.
Composition/framing: exact square 1024x1024 RGBA canvas; weapon perfectly horizontal, pointing right; preserve Image 1's centerline, full-length ratio, and occupied bounding box; real weapon length about 880 pixels across the 1024 canvas; preserve the spear-tip x position within 16 pixels of Image 1; shaft thickness may be up to 1.3 times Image 1; generous transparent margin; no cropping.
Materials/textures: matte black iron and dark obsidian sheen, restrained forged wear, subtle recessed dragon/cloud engraving, compact violet qi integrated around the blade rather than smoky clutter.
Color palette: black iron, charcoal, deep violet #5a1a8a, hot magenta blade energy #ff4ff0 through #b400ff; no gold.
Constraints: transparent alpha; one spear only; horizontal right-facing orientation; long straight shaft; practical grip and butt cap; no gemstones; no crystals; no gold ornament; no filigree; no readable letters; no rune symbols; no text; no character; no hand; no UI; no border; no watermark; no glossy 3D render.
Avoid: Western wizard wand, scepter, short staff, ornate ceremonial polearm, oversized fantasy blade, jeweled core, gold vines, curved shaft, diagonal pose, opaque background.
```

정확한 생성 ID, 원본/정리본/프리뷰 SHA-256과 후처리 계약은 `manifest.json`에 고정했다.
