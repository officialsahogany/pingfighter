# 우레·비연 4층 변형 보스 초식 카드 비트맵 6종 (코덱스 비트맵 지시)

발행: 2026-09-18 관제탑. 4층 변형 보스 우레·비연 레인이 착지했는데, 보스 초식 카드 HUD
(`stage4_ponk_boss_skill_hud_renderer._get_skill_texture_paths`)는 퐁크 3초식 경로만 알고 있어
우레·비연 카드 6장은 색 게이지 폴백(`_draw_skillcard_gauge` 의 texture == null 분기)으로 그려진다.
통합 씰 `stage4_ure_integration_smoke` / `stage4_biyeon_integration_smoke` 는 이 폴백 계약을
"variant skill bitmap not yet promoted: fallback gauge contract" 레그로 고정해 두었다. 이번 지시는
**카드 6장 + 로더 경로 배선 + 씰 레그 뒤집기**까지다(비트맵 레인이 로더/프리웜 경로를 함께 소유).

## 무엇을 그리나

- 우레(뇌고장군, `assets/sprites/stage4/ure/ure_portrait_autosprite_v1.png` 참고. 황토·금동·번개빛 팔레트, 북 모티프):
  - `ure_triple_thunder` 삼박낙뢰: 예고된 세 자리에 차례로 떨어지는 번개 세 줄기.
  - `ure_shock_wave` 진동파: 북을 쳐서 내려보내는 가로 충격파 띠.
  - `ure_drum_counter` 뇌고반격: 북채를 든 반격 자세, 발밑에 낙뢰 예고 문양.
- 비연(청풍검객, `assets/sprites/stage4/biyeon/biyeon_portrait_autosprite_v1.png` 참고. 청록·은백·바람결 팔레트, 검 모티프):
  - `biyeon_crosswind` 횡풍베기: 중앙에서 한쪽으로 꺾이는 바람 화살·낙엽.
  - `biyeon_leaf_blades` 낙엽삼섬: 부채꼴로 퍼지는 검기 세 줄.
  - `biyeon_gale_strike` 질풍일섬: 준비 자세에서 한 번에 뻗는 빠른 검격 잔상.
- 계열: 기존 `assets/sprites/hud/stage4_ponk_*_skillcard_imagegen_v1.png`(2016×540, 와이드 단일 카드) 와 같은 문법.
  퐁크 카드 3장과 나란히 두면 같은 세트로 읽혀야 한다(프레임·질감·명도 대역·글자 없음).
- 정체성 유지: 착지된 초상/시트의 인물 실루엣·팔레트를 따른다(재해석 금지).

## 계약

- 생산 크기 2016×540 RGBA(와이드 카드, `WIDE_SKILLCARD_ASPECT_MIN` 이상이라 전체 텍스처가 한 장으로 쓰인다). import 는
  형제(`stage4_ponk_illusion_ripple_skillcard_imagegen_v1.png.import`)와 동일 설정.
- 파일명·경로: `godot/assets/sprites/hud/stage4_{ure|biyeon}_<skill>_skillcard_imagegen_v1.png` (+ `.png.import`),
  `<skill>` 은 위 id 에서 접두 `ure_`/`biyeon_` 을 뗀 것(예 `stage4_ure_triple_thunder_skillcard_imagegen_v1.png`).
- 배선: `stage4_ponk_boss_skill_hud_assets.gd` 에 상수 6개 추가, `stage4_ponk_boss_skill_hud_renderer._get_skill_texture_paths`
  에 id 6개 분기 추가, `prewarm_assets_step` 은 퐁크 3장 뒤에 변형 6장을 이어 붙인다(전투 진입 프레임 콜드 로드 금지).
  두 통합 씰의 폴백 레그를 `!= null, "prewarmed skill bitmap"` 으로 되돌리고, 프리웜 스텝 수를 세는 형제 씰이 있으면 같이 갱신한다.
- 산출 폴더: `docs/art_candidates/stage4_variant_skillcards/`(candidates/·source/·qa/·README.md). 검토판: 퐁크 3 + 우레 3 + 비연 3 나란히,
  HUD 실제 카드 크기(760 창·1334 폭 창)로 축소한 캡처.
- 생성기: Codex 내장 imagegen. 프롬프트 전체 기록. 그림 재작성 없이 크기·여백 정규화만.
- 검증: 격리 트리 task-local editor import → imported load → F5 직접 진입(`floor_04_ure`, `floor_04_biyeon`)으로 카드 HUD
  Vulkan 캡처(폴백 게이지 0건) → 두 통합 씰 + `stage4_ponk_boss_skill_hud_*` 씰 → 집중 warning scan.

## 프롬프트 뼈대(imagegen)

"wide horizontal skill card illustration 2016x540, painterly Korean mythic-wuxia style matching the existing Ponk skill cards,
no text, no border text, dark vignette edges; (ure_triple_thunder) three lightning bolts striking marked spots in sequence
over an ochre temple floor; (ure_shock_wave) a war-drum general slamming a great drum, a horizontal shockwave band rolling
down; (ure_drum_counter) the drum general in a braced counter stance with drumsticks raised, a glowing lightning sigil under
his feet; (biyeon_crosswind) a teal wind gust bending sideways with drifting leaves; (biyeon_leaf_blades) three fan-shaped
sword-wind arcs spreading outward; (biyeon_gale_strike) a swordswoman's single fast slash with afterimage trails".

## 보고

`docs/art_candidates/stage4_variant_skillcards/README.md` 에 브랜치·base·커밋 SHA·검토판 경로를 보고한다. 격리 브랜치 커밋·SHA 보고·본 트리 편집 금지·착지는 관제탑.
