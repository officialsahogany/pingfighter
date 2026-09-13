# 지시문 피드백25 배치 A — 교체할 무공 선택 모달을 D2 크롬으로 / 보유 무공 소켓 아이콘 채움 (Codex)

발행: 관제탑 2026-09-13. 원문: `피드백25.hwpx` 1·5. 참조 `D:/tmp/fb25_ref/image1.png`(교체 모달 현행), `image5.png`(소켓).
색인 `docs/feedback25_review_and_batch_index.md`.
기준 HEAD: 발행 커밋 이후 최신 HEAD(`57f45e2a1` 이후). 격리 워크트리 신규 `codex/fb25-a-swap-socket-20260913`.
**금지**: 본 트리 편집·통합·푸시·헤드리스 import. 자기 브랜치에 **커밋** 후 SHA 보고. 완전 체크아웃 + 형제 트리 임포트 캐시 씨딩.
★★색인의 "본 트리 분할 WIP 경고" 를 먼저 읽을 것 — `runtime_perk_overlay_renderer.gd` 에는 위임 헝크 ≤ 10줄만.

## A1 — 승리 보상 "교체할 무공 선택" 모달을 환격전 크롬으로, 6번째 카드 홀로 떨어짐 제거 (원문 1)

관제탑 확정 현황:
- 그리기 `runtime_perk_overlay_renderer.gd:4091-4160 draw_tower_reward_mugong_swap_modal`: 전체 어둠 `draw_rect` → `RuntimePerkTraditionalChrome.draw_status_ledger`
  원장 판 → 제목/새 무공/힌트 텍스트 → 옵션 `:4738-4790 _draw_tower_reward_mugong_swap_option`(바탕 사각 + 테두리 + 선택 시 **노란 사각 테두리** =
  UI-008 위반, 아이콘은 `build_unlock_swap_option_content_layout` 의 icon_rect 에 `_draw_icon`) → `_draw_tower_reward_modal_button` 뒤로가기(통일 버튼).
- 레이아웃/히트 `tower_reward_pick_mugong_swap_layout.gd`(`MAX_COLUMNS 5`, 행 중앙 정렬) — 후보 6이면 5+1(image1), 7이면 5+2. 후보 수 = 교체 가능한 보유
  무공(`tower_reward_pick_state.gd:1095-1146 _begin_mugong_replacement`, 기본 슬롯 6·최대 7 `runtime_perk_catalog.gd:19-20`).
- 입력 `tower_reward_pick_state.gd:1147-1253` 은 렌더러의 `build_tower_reward_mugong_swap_layout` / `get_tower_reward_mugong_swap_option_index_at` /
  `is_tower_reward_mugong_swap_cancel_at`(`:3046-3076`) 만 본다 → 레이아웃 딕셔너리 키(`option_rects`·`cancel_rect`)만 유지하면 입력은 무변경.
- 전투 중 "초식 교체 / 화기 슬롯 교체"(`_draw_unlock_swap_dialog :5757-5766`)는 피드백23 D2 크롬 `unlock_swap_chrome_drawer.gd`
  (판 `d2_panel` 1920×793 먹그림 두루마리 + `d2_card` + `d2_selection` 발광 + `d2_socket`, 붓글씨 제목, `_text` 2줄 맞춤) + `runtime_perk_unlock_swap_layout.gd:12-38`
  (판 폭 736×scale, 안쪽 창 1650×360 소스, **단일 행·카드 수에 비례 축소** `side = min(content.h, (content.w - gap*(n-1))/n)`)를 쓴다.

지시:
1. **크롬 재사용**: 새 파일 `scripts/hud/tower_reward_mugong_swap_chrome_drawer.gd`(RefCounted) 가 `UnlockSwapChromeDrawer` 의 텍스처 4장·붓 폰트·`_text`
   를 **공유**(같은 정적 캐시 또는 인스턴스 주입 — 텍스처를 두 번 로드하지 말 것, GRT-005 슬롯 공유)해 교체 모달을 그린다. 판·카드·소켓·선택 발광·
   호버 발광 규칙은 D2 와 동일. 제목 = `mugong_swap_title`(붓글씨, 7로케일 `title_font(locale)` 규칙), 부제 = `mugong_swap_new_label`, 힌트 = `mugong_swap_hint`.
   `runtime_perk_overlay_renderer.draw_tower_reward_mugong_swap_modal` 본문은 새 드로어 위임 호출로 바꾼다(헝크 ≤ 10줄, `_draw_tower_reward_mugong_swap_option` 은 삭제 대신
   미사용으로 남겨도 됨 — 분할 WIP 충돌 최소화). 새 텍스처·새 imagegen 없음(있어야 한다고 판단되면 먼저 보고).
2. **레이아웃**: `tower_reward_pick_mugong_swap_layout.build_layout` 을 D2 레이아웃(`UnlockSwapLayout.build_layout({"candidates": …}, view_size)`)에 위임해
   **1행 ≤ 7** 로 바꾸고, 반환 키 `panel_rect·option_rects·cancel_rect·title_pos·new_skill_pos·hint_pos·scale·card_size` 는 유지(입력 무변경 조건).
   뒤로가기 통일 버튼(UI-007)은 판 하단 테두리에 걸쳐 중앙(버튼 높이의 ~35% 가 판 밖) — 힌트 줄과 겹치지 않게 힌트는 버튼 위. `MAX_COLUMNS` 상수는 7.
3. **선택/호버 표시 = UI-008**: 사각 테두리 금지. `d2_selection` 알파 스프레드(선택 0.92 / 호버 0.5)만. 선택 인덱스는 `modal_model.selected_index`, 호버는
   `reward_hover_mouse_pos`(state 가 이미 보관) 를 모델에 실어 넘긴다.
4. **이름 맞춤(UI-009)**: 융합 무공 긴 이름("천기보도 + 천각심법 · …", image1 5번째)은 D2 `_text(wrap=true)` 2줄 맞춤, 카드 폭 0.90 안. 성급/등급 텍스트는
   이름 뒤가 아니라 둘째 줄 또는 생략(관제탑 권고: 소켓 아래 이름 1~2줄, 등급은 소켓 위 작은 먹 글자).
5. **아이콘**: D2 처럼 `icon_renderer.draw_icon_circular`(원형 폴리곤) 우선, 원형 소스 미프리웜이면 `draw_icon` 폴백. 융합 쌍 키(`FUSION_PAIR_KEY_PREFIX`)는
   `draw_icon` 경로만 되므로 폴백이 실제로 도는지 후보 7종(융합 1 포함)으로 확인.
6. **프리웜**: 교체 모달이 뜨는 화면(승리 보상 퍽 오버레이)의 프리웜 경로에 D2 텍스처 4장이 이미 들어 있는지 확인(`_unlock_swap_chrome.prewarm_assets_step` 은 오버레이
   렌더러 `:445` 에 있음). 없으면 같은 단계에 붙인다(GRT-003·042). 드로우 경로 프레임당 할당 0(문자열 포맷 캐시).
7. **씰** `tests/fb25_a_mugong_swap_modal_smoke.gd`: (a) 후보 5/6/7 × 760×750·2020×1246 에서 `option_rects` 가 **한 행**(모든 rect 의 y 동일)이고 판 안쪽 창
   안에 있으며 서로 겹치지 않음 (b) 입력 패리티: `get_tower_reward_mugong_swap_option_index_at(rect.get_center())==index`, 뒤로가기 rect 클릭 = cancel (c) 드로우
   영수증(`last_receipt`)에 panel 1·cards n·sockets n·selection ≥1, `draw_rect` 테두리 0(사각 스트로크 계수 0) (d) 텍스트 오버플로 0(`text_fits`) — 융합 긴 이름 픽스처 포함.
   역방향: `MAX_COLUMNS` 를 5 로 되돌린 사본에서 (a) RED. 기존 `tower_reward_pick_state` 계열·`unlock_swap` 계열 씰 GREEN.
8. **캡처**(Vulkan 실창, 2020×1246·3840×2160): 후보 6 · 후보 7(융합 이름 포함) · 호버 1장 · 선택 1장. 뒤로가기 버튼과 판 하단이 겹치는 모양 확대 1장.

## A2 — 좌측 필러 보유 무공 소켓 안 아이콘이 소켓보다 작아 빈 띠가 보임 (원문 5)

관제탑 확정 현황:
- `runtime_perk_hud_strip_renderer.gd:386-402`: 소켓 `Sockets.draw_owned(canvas, rect, …)` 는 셀 `rect` 전체에 `owned_mugong_socket_imagegen_v1.png`(894²) 를 그리고,
  아이콘은 `icon_renderer.draw_icon(…, rect.grow(-icon_inset), …)`, `icon_inset = 9*scale/(85/52)`. `draw_icon → _get_draw_rect(:1014-1028)` 은 `DRAW_SCALE`(기본 1.0)·
  종횡비 맞춤만 한다 — **소켓의 안쪽 창을 모른다**.
- 소켓 안쪽 검은 창은 관제탑 대략 실측으로 폭의 ~0.88, 중심 ≈ (0.50, ~0.46)(정밀값은 후보가 실측). 무공 아이콘 256² 의 불투명 bbox 는 0.87~0.97
  (관제탑 실측 36종), 그 안의 한지 원판 실루엣은 더 작다. 신화/소환 계열(image5 4번째, 청록)은 캔버스를 가득 채워 유독 크게 보인다.
- 보상 소켓은 같은 문제를 `485f0e6fb` 로 고쳤다: `fb24_socket_drawer.gd:29-40` `REWARD_INNER_DISC_WIDTH_RATIO 0.805·CENTER_Y 0.459·FILL 0.97` → `icon_rect(cell)`.
- 리테인드 필러 HUD(D1 rev5, `PILLAR_HUD_RETAINED_ENABLE=1` 옵트인)와 즉시 경로 모두 `draw_strip` 를 거친다 — 공용 함수 한 곳만 고친다.

지시:
1. **소켓 창 실측**: `owned_mugong_socket_imagegen_v1.png` 의 금테 안쪽 검은 원판(좌우/상하 금테 안쪽 가장자리)을 실측해 `OWNED_INNER_DISC_WIDTH_RATIO`·
   `OWNED_INNER_DISC_CENTER_RATIO(Vector2)` 를 `fb24_socket_drawer.gd` 에 상수화(UI-009: 텍스처 rect 가 아니라 **측정한 안쪽 창**이 정본). `owned_icon_rect(cell)` 추가,
   스트립은 `rect.grow(-icon_inset)` 대신 그것을 쓴다. 매니페스트(`owned_mugong_socket_imagegen_v1_manifest.json`)에 측정값 기록.
2. **아이콘 채움 정규화**: 아이콘마다 불투명 실루엣 크기가 다르므로 **프리웜 시** 아이콘 텍스처의 불투명 bbox(alpha>24) 를 1회 측정해 `content_ratio` 를 캐시하고
   (드로우 경로 측정 금지, GRT-003; 시트 아이콘은 셀 region 기준), 드로우는 `icon_rect = 창 × FILL(0.97) / content_ratio` 로 확대해 **실루엣이 창을 0.97 채우게** 한다.
   상한: 아이콘 rect 가 소켓 rect 를 넘지 않게 클램프. 이미 가득 찬 아이콘(청록)은 변화 ≈ 0. 측정 캐시는 `runtime_perk_icon_renderer` 의 기존 소스 캐시 옆
   (skill_id → ratio), 융합 쌍 키는 합성 텍스처 생성 시점에 같이 측정.
3. 같은 정규화를 **보상 소켓**(`icon_rect`)에도 적용할지: 적용하되 FILL 0.97 유지(사용자 승인 캡처 `485f0e6fb` 대비 픽셀 차이가 크면 보고만 하고 보류).
4. **씰** `tests/fb25_a_owned_socket_icon_fill_smoke.gd`: 스트립 픽스처(무공 3 + 신화 1)에서 각 아이콘의 그려진 실루엣 폭 / 창 폭 이 0.94~0.99 (드로우 rect × content_ratio 로 계산),
   4종 편차 ≤ 0.03. 역방향: content_ratio 를 1.0 고정한 사본에서 무공 아이콘 RED. 기존 `runtime_perk_hud_strip` 계열·`fb24_d_chrome_smoke` GREEN.
5. **캡처** 3840×2160(사용자 환경)·2020×1246: image5 와 같은 4소켓 상태 before/after, 소켓 1개 확대(창 가장자리와 아이콘 가장자리 여백 표기).

## 공통
표준 게이트 전체(접촉 .gd 경고 스캔 `-Paths`, headless load, `git diff --check`), CI/pre-push 락스텝(새 씰 2건 등재). 접촉 파일에 `runtime_perk_overlay_renderer.gd`·
`stage1_pillar_hud_scene_drawer.gd` 가 있으면 함수 단위 접촉 경로를 보고에 명시. 물리/드로우 경로 프레임당 할당 0.

## 보고
항목별 diff 요지, 씰 정/역 라인, 캡처 목록(A1 5·A2 3), 실측값(소켓 창 비율·아이콘 content_ratio 표), 브랜치 tip SHA·접촉 경로.
