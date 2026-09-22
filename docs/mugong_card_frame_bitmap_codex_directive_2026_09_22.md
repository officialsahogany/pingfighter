# 무공 카드 테두리 비트맵 프레임 (코덱스 imagegen 지시, 2026-09-22)

발행: 2026-09-22 관제탑. 사용자 레퍼런스
`docs/art_candidates/mugong_card_frame_20260922/reference/user_card_reference_cheolpogyeol.jpg`
(철포결 카드: 짙은 청록 옻칠 테두리 + 금선 두 줄 + 금 모서리 꺾쇠 + 붉은 매듭 꽃 장식, 안쪽 한지,
격자 능력치 표, 하단 수묵 산수) 를 따라 **모든 무공 카드 면의 테두리 크롬**을 환격전 UI 계열
(`godot/assets/ui/runtime_perk/tower_reward_upgrade_chrome_imagegen_v1.png` 오른쪽 프레임과 같은 옻칠
청록/금 가족)으로 통일한다.

현재 본 트리에는 관제탑이 같은 팔레트로 **절차 크롬 대체판**을 넣어 두었다
(`godot/scripts/hud/runtime_perk_traditional_chrome.gd` `draw_card_base`/`draw_nameplate`/
`_draw_card_corner_ornaments`, 상수 `LACQUER_GREEN*`/`GOLD*`; 캡처
`.../reference/procedural_stopgap_760_*.png`). 이 지시는 그 대체판을 **비트맵 9-patch 프레임**으로 갈아 끼우는
자산 1벌을 만든다. 그림만 만들고 런타임 배선은 하지 않는다.

## 무엇을 그리나

1. `mugong_card_frame_idle.png` — 카드 프레임 9-patch. 짙은 청록 옻칠 띠(레퍼런스 `#1a3a32` 근처, 위쪽이 아주
   조금 밝은 옻칠 광택), 띠 바깥에 가는 금선, 안쪽(한지 경계)에 굵은 금선, 네 귀에 금색 꺾쇠 + 작은 붉은
   매듭 꽃(레퍼런스 코너). 띠 안은 **완전 투명**(한지 면은 런타임이 `runtime_perk_hanji_card_surface_imagegen_v2.png`
   로 그린다). 띠 바깥도 투명.
2. `mugong_card_frame_selected.png` — 같은 9-patch, 띠가 한 톤 밝은 청록 + 금선이 살짝 발광(빛으로, 선 둘레
   글로우 금지). 상·하 가운데에 옥(비취) 보석 1개씩(강화 모달 프레임의 보석과 같은 문법).
3. `mugong_card_frame_premium.png` — 절세무공/전설용. 띠는 같은 청록, 금선 대신 더 밝은 금(`#eccd80`) + 코너
   꽃이 금색. (절제: 금박 남발 금지, 띠 색을 바꾸지 않는다.)
4. `mugong_card_nameplate.png` — 명패 3-slice(좌 캡·가운데 반복·우 캡). 옻칠 청록 판에 금 테, 양 끝이
   레퍼런스 나무패처럼 살짝 뾰족.

절제 원칙(`docs/art/art_direction.md`): 큰 색 덩어리, 세부 최소, 32~56px 카드 축소에서 띠·금선·코너가 읽혀야 한다.
값·글자를 그리지 않는다. 한지 질감·산수는 그리지 않는다(런타임 소유).

## 계약

- 생산 크기: 프레임 9-patch 원본 **768×944 RGBA**(카드 비율 218:257 ≈ 0.85). 띠 두께 **28px**(런타임에서
  카드 218px 폭에 놓일 때 8px, 2020 뷰 575px 폭에서 21px). 9-patch 마진은 네 변 모두 **36px**로 잘라 늘려도
  코너 장식이 늘어나지 않게 코너 그림은 36px 안에 담는다. 명패는 **640×96**, 캡 폭 48px.
- 투명 계약: 띠 안쪽 사각형(36px 마진 안)은 alpha 0. 바깥 모서리 밖 alpha 0. 알파>0 외곽 접촉 0픽셀.
- **안쪽 내용창 실측**: 프레임의 한지 경계 안쪽 사각(픽셀)을 재서 README 에 상수로 기록한다(UI-009: 텍스처
  rect 가 아니라 실측 내용창이 배치 정본). 런타임 종이면 인셋 `CARD_PAPER_INSET := 8.0`(218px 카드 기준)과
  일치하도록 띠 두께/마진을 맞춘다.
- import: `compress/mode=0`, mipmaps 없음(형제 UI 크롬과 동일). `.png.import` 는 에디터 재임포트로 만들고
  uid/해시를 손으로 쓰지 않는다(9/20 사고: BOM·복사 해시·임의 uid 3결함).
- 경로: `godot/assets/ui/runtime_perk/mugong_card_frame/{idle,selected,premium,nameplate}_imagegen_v1.png`
  + 매니페스트 `mugong_card_frame_imagegen_v1_manifest.json`(프롬프트 전문·크기·마진·내용창·sha256).
- 산출 폴더: `docs/art_candidates/mugong_card_frame_20260922/` (`candidates/`·`source/`·`qa/`·README).
  검토판: 원본 + **760 뷰 3장 카드 폭(218px)·2020 뷰 폭(575px)으로 축소해 한지 위에 얹은 합성** + 레퍼런스와
  나란히 + 어두운/밝은 배경. 선택/프리미엄 변형은 idle 옆에 나란히.
- 생성기: Codex 내장 imagegen. 프롬프트 전체 기록. 그림 재작성 없이 크기·여백·9-patch 정규화만.
- 검증: 격리 트리 task-local editor import → imported load → Vulkan 실창 표시 캡처(카드 폭 218/575) → 집중
  warning scan. 자산 전용 검증이며 게임 화면 배선 검증을 대신하지 않는다.
- **런타임 배선은 하지 않는다**: `draw_card_base` 에 9-patch 소비 분기(텍스처 있으면 blit, 없으면 현행 절차
  크롬 폴백)·프리웜(`runtime_perk_overlay_renderer.prewarm_assets`)·씰·캡처는 관제탑이 착지 뒤 배선한다.

## 프롬프트 뼈대(imagegen, idle)

"ornate rectangular game card frame, Korean Joseon lacquerware style: deep teal-green lacquer band with a subtle
sheen, a thin antique gold line along the outer edge and a thicker gold line along the inner edge, gold L-shaped
corner brackets, a small red silk knot flower (maedeup) at each corner, painterly but clean, large flat color masses,
restrained detail; the inside of the frame is fully transparent, outside the frame is fully transparent; no text,
no paper texture, no scene; portrait rectangle 768x944, PNG with alpha".

## 보고

`docs/art_candidates/mugong_card_frame_20260922/README.md` 에 프롬프트·크기·9-patch 마진·실측 내용창 상수·sha256·
검토판 경로를 적고, 브랜치·base·커밋 SHA 를 보고한다. 착지·본 트리 편집·푸시는 하지 않는다.
