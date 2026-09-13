# 피드백25 리뷰 — 6항목(+2.1) 분류·확정 원인·배치 색인 (관제탑 2026-09-13)

원문: `c:\Users\woduq\Desktop\환격전 건의 문서\피드백25.hwpx` (2026-09-13 10:10, 6항목 + 2.1, PDF 동일).
참조 이미지 5장 → `D:/tmp/fb25_ref/image1~5.png`, 추출 텍스트 `D:/tmp/fb25_ref/feedback25_text.txt`.
이미지 ↔ 항목: image1=1(교체할 무공 선택 현행) · image3=2(2F 명패 + 불씨 3 목업, 사용자 그림) · image2=3(스킬카드 4장이 초식 오브를 덮음) ·
image4=4(금기개함 현행) · image5=5(좌측 필러 보유 무공 소켓 안 작은 아이콘) · 6 은 이미지 없음.

기준 HEAD `57f45e2a1` (2026-09-13 발행 시점). 본 트리 더티 3,468경로(타 세션 WIP 대량).

## ★★ 본 트리 분할 WIP 경고 (전 배치 공통)

본 트리에 **미커밋** "Perk and Tower renderer decomposition (2026-09-13, working-tree candidate)" 가 있다
(`docs/godot_module_ownership_ledger.md` 워킹본 머리, 파일 mtime 04:06~05:10):
- `scripts/hud/runtime_perk_overlay_renderer.gd` 9,209줄 → 3,153줄(+979/−7,035), 신규 `runtime_perk_reward_swap_renderer.gd`(교체 모달 소유)·
  `runtime_perk_reward_screen_renderer.gd`·`runtime_perk_reward_upgrade_renderer.gd` 등 hud 37경로 +2,983/−7,652.
- `scripts/tower_ascent/tower_ascent_flow_renderer.gd` 9,135줄 → 2,618줄, 신규 `tower_map_presentation_renderer.gd`(풀스크린 지도·층 명패 소유)·
  `tower_campfire_presentation_renderer.gd`·`tower_common_node_renderer.gd` 등.
HEAD 기준 격리 후보는 이 코드를 못 본다(★[[directive-target-may-be-main-tree-wip]]). 항목 1(교체 모달)·2(층 명패)·6(승리 흐름 인접)이 그 파일에 닿는다.

**접촉 규칙(모든 배치)**: 새 로직은 **신규 단일 목적 파일**에 두고, 위 두 god 파일에는 위임 호출 **≤ 10줄 헝크**만 넣는다. 분할이 먼저 착지하면 관제탑이
위임 줄을 새 소유자(`runtime_perk_reward_swap_renderer.gd` / `tower_map_presentation_renderer.gd`)로 옮겨 착지한다. 후보가 god 파일 안에서 함수 본문을
길게 고치면 반송.
**사용자 결정 필요**: 분할 WIP 의 소유 세션과 착지 예정 시점. 곧 착지면 A1·B 는 착지 후 HEAD 를 기준으로 시작하는 편이 싸다.

## 배치 색인

| 배치 | 레인 | 항목 | 지시문 |
|---|---|---|---|
| A | Codex UI 크롬 재사용·배선 | 1 · 5 | `docs/feedback25_a_swap_modal_and_owned_socket_codex_handoff.md` |
| B | Codex 규칙·지도 런타임 스파인 | 2 · 2.1 | `docs/feedback25_b_floor_ember_charge_codex_handoff.md` |
| C | Codex imagegen 아트 + 배선 | 4(크롬·타임라인) | `docs/feedback25_c_forbidden_casket_chest_ui_codex_handoff.md` |
| E | Claude 절차 FX | 2(비행·충전 연출) · 4(개함 연출) · 6 | `docs/feedback25_e_claude_procedural_fx_handoff.md` |
| D rev2 R5 | Codex(기존 rev2 세션) | 3 | `docs/feedback24_d_rev2_boss_card_tray_orb_cluster_avoidance_codex_handoff.md` R5 절 |

순서·의존: **F2(상단 띠, 6319e5893 발행·회신 대기) → B → E1** (B 의 HUD 도착점은 F2 가 MAP_TRANSITION 에 띠를 그려야 존재한다).
**C 아트 승인 → C 배선 → E2**. **E3 은 독립(먼저 착수)**. A 는 독립. R5 는 rev2 회신에 포함.
A·B·C·E 접촉 파일은 거의 겹치지 않는다: 겹침은 (a) B 와 E1 이 같은 시각 모델 계약(아래 B 지시문 §B3 계약)을 사이에 둔다 (b) C 와 E2 가
`pandora_legacy_selection_state.timer_frames` 타임라인을 공유한다. 통합 순서 A → B → C → E.

## 항목별 확정 원인 요약

1. **교체할 무공 선택 모달** — `runtime_perk_overlay_renderer.gd:4091-4160 draw_tower_reward_mugong_swap_modal` + `:4738-4790 _draw_tower_reward_mugong_swap_option`
   이 `draw_rect` 3겹(바탕·테두리·선택 노란 테두리 = UI-008 위반) + `RuntimePerkTraditionalChrome.draw_status_ledger` 원장 판. 레이아웃
   `tower_reward_pick_mugong_swap_layout.gd` 는 `MAX_COLUMNS 5` 라 후보 6(기본 슬롯 `BASE_PERK_SLOT_LIMIT 6`, 최대 7 `runtime_perk_catalog.gd:19-20`)이면
   6번째가 둘째 줄에 홀로 떨어진다(image1). 같은 화면 계열의 전투 중 "초식 교체/화기 슬롯 교체" 는 이미 피드백23 D2 imagegen 크롬
   (`unlock_swap_chrome_drawer.gd` + `assets/ui/feedback23_d/d2_{panel,card,selection,socket}_imagegen_c01.png`, 레이아웃 `runtime_perk_unlock_swap_layout.gd`
   단일 행·카드 수 비례 축소)을 쓴다 → 그 크롬을 재사용해 1행 ≤7 로 → A1.
2. **층 명패 불씨 예고 + 도착 충전 연출 + 2.1 수량 규칙** — 층 전환 회복은 `tower_ascent_run_state.gd:475-483 try_grant_floor_transition_ember` 가
   `apply_ember_delta(2, "floor")` 고정 +2, 호출은 지도 이동 완료 `tower_ascent_flow_ending_progress.gd:595 _complete_map_transition_scoped`
   (map_fade_out 뒤·노드 진입 직전). 층 게이트 명패("NF")는 풀스크린 지도의 층 대표 보스(gatekeeper) 행 y 에 그려진다
   (`tower_ascent_flow_renderer.gd:2158-2200 _draw_fullscreen_floor_guides` → `:3616-3640 _draw_floor_plaque`, 밴드 `:1444-1492`), 즉 명패 위치 = 층 대표 보스
   노드 = `segment_floor` 가 오르는 도착점이라 "그 위치에 닿았을 때 충전" 은 현행 지급 시점과 같다. 이전 층 전투 수는 `_completed_nodes`
   (`combat_victory`, `flow_map_progress.gd:1009`) + 이벤트 전투 방문 원장(정산이 쓰는 `flow_ending_progress.gd:412-445 _build_settlement_defeated` 술어)에서
   `TowerAscentTuning.ember_floor(node)==이전 층` 으로 센다. 이동 세그먼트는 `tower_ascent_transition_fade_state.gd:7-13`
   (battle_fade_out 0.25 → map_fade_in 0.25 → [층 소개 홀드] → camera_zoom_in 1.0 → travel 1.6 → arrive_vanish 0.35 → map_fade_out 0.28). 상단 HUD 불씨 줄은
   MAP_TRANSITION 에 **아직 없다**(F2 가 그린다) → B(규칙·명패 배지·충전 세그먼트·시각 모델) + E1(비행·점등 FX).
3. **스킬카드 4장+ 가 초식 오브를 덮음** — 피드백24 D rev2 가 이미 처방(스택을 필러 중앙 정렬 대신 위 한계~아래 한계 사이 맞춤, 공용 avoid rect)했고
   **미착지·회신 대기**(브랜치 없음). 사용자가 "위로 올려라" 를 명시 → rev2 에 R5 로 추가: 축소보다 **상향 이동 우선**, 4장 이상은 오브 AABB 위 ≥ 8px.
4. **금기개함** — `mythic_item_pandora_selection_renderer.gd`(187줄) 가 어두운 사각 카드 3장 + 제목/힌트 텍스트(`draw_rect` 만, image4).
   상태 `pandora_legacy_selection_state.gd`(`timer_frames`, 인트로 20프레임 알파), 런타임 `mythic_item_pandora_legacy_runtime.gd`(CARD_COUNT 3, 입력 :182-238,
   Esc = 0번 확정), 드로우/업데이트 `battle_scene_overlay_frame_controller.gd:119-127·:233-238`, 전광판 결과 뒤 시작 `battle_scene_match_flow_driver.gd:261-263`.
   → C(자개·금 큰 함 크롬 + 아이템 함 3개 + 개함 타임라인·입력 패리티) + E2(개함 광 폭발·자개 광택·먼지/불티 FX).
5. **보유 무공 소켓 안 아이콘이 작음** — `runtime_perk_hud_strip_renderer.gd:386-402` 가 소켓 텍스처를 셀 `rect` 에, 아이콘을 `rect.grow(-9*scale/(85/52))`
   에 그린다. 소켓 `owned_mugong_socket_imagegen_v1.png`(894²) 의 안쪽 검은 창은 폭의 약 0.88(관제탑 대략 실측, 정밀 실측은 후보 몫)이고 무공 아이콘
   256² 의 불투명 bbox 는 0.87~0.97 이며 한지 원판은 그 안에서 더 작다 → 창 대비 60~80% 로 읽힌다(image5). 보상 소켓 선례 `485f0e6fb`
   (`fb24_socket_drawer.gd:29-40 REWARD_INNER_DISC_* + icon_rect`)와 같은 방식으로 → A2.
6. **보스 소멸 연출** — 승리 흐름 `battle_scene_match_flow_driver.gd:384-401 _try_start_victory_presentation` → 불씨 모드 `start_ember_victory_transform`
   (E3 착지) → finish → `:518-525 _finish_victory_margin_transform` → `:464-509 _try_start_victory_highlight_or_loot`(하이라이트 재생 → 전리품 → 결과).
   무혼 변환 종료와 하이라이트 시작 사이에 비트가 없다. 보스 스프라이트 정본은 스테이지별 액터 렌더러(`stage1_boss_actor_renderer.gd:66 draw`,
   `:218 _select_sheet` 등)이고 하이라이트 리졸버(`victory_highlight_actor_resolver.gd:198-258`)는 걷기 시트만 텍스처로 풀고 나머지 포즈는 실루엣 →
   E3(승천 비트: 흐름 훅 + 시트 선택 스냅샷 + 디졸브 셰이더 + 파티클 + 프리웜/정리/씰).

## 관제탑 제안값 (사용자 확인 대상)

- 2.1 수량: `clampi(1 + 이전 층 전투 승리 수, 2, 4)` — 0전투(이론상만)는 2. "전투 노드" 에 **이벤트 전투(산적·원숭이)** 도 포함(정산 원장과 같은 술어).
- 2 배지 색: 사용자 목업은 붉은 물방울이지만 플레이어 불씨는 푸른 도깨비불(기획서 §2) → **푸른 불꽃 + 먹 숫자** 로 발행. 붉은색을 원하면 한 줄 회신.
- 6 적용 범위: 온라인 제외 **모든 보스전**(탑 런·F5 직접 진입 동일). 탑 런만 원하면 한 줄 회신.
- 1 카드 수: 후보 6~7 을 1행(D2 방식, 카드 폭 축소). 2행 3+3 은 D2 판의 안쪽 창(1650×360) 높이상 카드가 더 작아져 기각.

## 상태
2026-09-13 발행. 회신 대기: A·B·C·E·R5. F2 착지 뒤 B 착수 권고.
