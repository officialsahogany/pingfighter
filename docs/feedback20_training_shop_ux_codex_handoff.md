# 지시문 피드백20 배치 DA — 수련장 카드 호버·누적 표기·상점 페이드 텍스트

발행: 2026-09-02 관제탑. 기준 HEAD `f1a28ebe5`. 원문 피드백20 항목 1·2·19.
그림 정본: `D:\tmp\fb20_ref\image1.png`(수련장 화면), `image6.png`(수련카드 누적 잘림),
`image2.png`(상점 -275 금화). 원문 텍스트 `D:\tmp\fb20_ref\feedback20_text.txt`.

격리 워크트리 `D:\codex_tmp\bosspong_feedback20_da_f1a28ebe5`, 브랜치
`codex/feedback20-da-training-shop-20260902`. **본 트리 편집·통합·푸시 금지.**
착수 전 `docs/agent_operating_posture.md`, `.claude/rules/godot-ui-vfx-quality.md`,
`.claude/rules/godot-runtime-traps.md` 를 읽어라.

## DA-1 (원문 1) — 수련카드 호버 시 능력치 게이지: 보유분만 깜빡, 임시 풀채움 제거

현재 수련카드에 마우스를 올리면 우측 플레이어 능력치 패널의 해당 게이지가 **끝까지
임시로 꽉 찬 것처럼** 보인다. 사용자 판정: 별로다. 원하는 것은 **현재 보유한 게이지
분량만 깜빡이는** 강조다.

- 피드백18 BC-4(`17deebb81`)가 만든 hover 강조 경로를 그대로 쓰되, 프리뷰 채움을
  없애고 보유분 구간에 밝기 펄스만 남겨라. UI-008(바깥 사각 테두리 금지) 유지.
- 씰: BC-4 의 Vulkan 픽셀 씰(`tower_training_relayout_visual_qa.gd` 의
  `_assert_hover_pixel_contract`)을 갱신 — 보유분 바깥 픽셀 델타 0, 보유분 안쪽 액센트
  이동 > 0, 그리고 **"풀채움 픽셀이 0"** 을 새 단언으로 추가한다. 역방향 RED 레그 동반.

## DA-2 (원문 19) — 수련카드 "(누적~" 잘림: 카드 본문에서 빼고 호버 툴팁으로

`image6.png` 처럼 카드 본문의 `몸집 크기 2% 증가 (누적` 이 잘린다. 사용자 요구: 누적
정보를 **기본 카드 정보에 쓰지 말고**, 카드 호버 시 툴팁에 `총 N회, 누적 +X% 증가`
형식으로 보여라.

- 카드 본문은 효과 한 줄만(잘림 0). 툴팁 문구 7로케일 등재(`language_settings_data.gd`).
- 누적 문구 소유 후보: `godot/scripts/characters/physique_training_catalog.gd`(문구),
  카드 렌더러는 tower_ascent 수련장 렌더러(직접 추적). GRT-021(행 예산)·GRT-022(공유
  레이아웃 빌더 그린 자리≠클릭 자리)·UI-009(실측 내부 창 rect, 글리프 넘침 0).
- 씰: headless 로 카드 본문 wrap 캐시에 "(누적" 부재 + 툴팁에 총횟수·누적 존재, 그리고
  실창 캡처 1장(잘림 없음) 첨부.

## DA-3 (원문 2) — 상점 거래 페이드아웃 텍스트 `-275 금화` → `-275 [금화 아이콘]`

피드백18 BB-2(`34ba3ef5e`)가 붙인 금화 플로트 텍스트를 `-275` 숫자 + **기존 금화
아이콘 비트맵**을 인라인으로 그리는 형태로 바꿔라(`image2.png`). 새 아이콘을 만들지
말고 상단 HUD 가 쓰는 금화 아이콘 자산을 재사용한다.

- 숫자+아이콘은 로케일 중립이므로 "금화" 단어 번역 의존을 제거한다. 판매(+) 도 동일.
- GRT-038(TextureRect min-size 클램프 — 스케일 아이콘은 draw_texture_rect 로), GRT-043
  (플로트가 상시 드로우가 되지 않게 수명 종료 시 정리).
- 씰: BB-2 씰(`tower_ascent_shop_node_smoke.gd`)의 플로트 문자열 단언을 "숫자 + 아이콘
  텍스처 1회 드로우" 로 교체, 실창 캡처 1장.

## 공통 완료 기준

표준 게이트 전체(집중 스모크 + 역방향 RED, touched 경고 스캔, headless load, CI/pre-push
락스텝 무손실, `git diff --check`) + 실창 Vulkan 캡처(DA-1 호버 전후, DA-2 카드+툴팁,
DA-3 플로트). 신규/갱신 씰은 CI·pre-push 두 목록에 같은 자리로 등재. 격리 후보 커밋 tip 을
회신하라. 착지는 관제탑이 한다.
