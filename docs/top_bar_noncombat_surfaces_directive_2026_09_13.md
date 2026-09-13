# F2 — 상단 띠를 승리 보상·노드 지도·경로 조준(공 발사)에서도 유지 (Codex 지시문, 2026-09-13)

기준선: 본 트리 `665cea0b4`(F1 착지) 이후 최신 HEAD. **격리 워크트리·격리 브랜치에서 작업하고
커밋해 SHA 를 보고하라. 본 트리(`D:/main/bosspong`) 편집·통합·푸시 금지. 착지는 관제탑.**
F1 트리(`E:\codex_tmp\bosspong_f1_node_modal_20260913`, 임포트 캐시 시딩 완료)를 HEAD 로 올려 재사용해도 된다.

## 사용자 요구 (2026-09-13, 스크린샷 3장)

> 전투 노드 승리보상, 노드지도, npc노드 일보고난뒤 노드경로공발사에는 현재 없음

즉 전투 노드·NPC 노드(F1)에 이어 아래 세 화면에서도 상단 띠(c07 크롬 + 불씨 판 + 금화·무혼 명판 +
지도 M / 정보창 TAB 힌트)가 **같은 자리·같은 모양으로** 유지돼야 한다.

| # | 화면 | 현재 | 원인 |
| --- | --- | --- | --- |
| A | 승리 보상(보상 카드 선택) | 띠 없음. 금화 452·무혼 13 이 좌상단 폴백 자리, 제목 옆에 무혼 13 이 또 있음 | `stage1_top_mini_scoreboard_scene_drawer.gd:_should_show_top_mini_scoreboard` 가 `victory_loot_phase_state.is_reward_pick_active()` 면 false → 띠·명판 모두 숨기고 `_draw_gold_hud` 폴백 |
| B | 노드 지도(MAP_OVERLAY = 전투 중 M, MAP_TRANSITION = 경로 이동) | 띠 없음 | 풀스크린 지도가 필러 단계 뒤에 뷰포트 전체를 덮음. F1 후행 패스(`battle_scene_drawer.gd:928`)는 NODE_MODAL 한정 |
| C | 경로 조준(ROUTE_AIM, NPC 노드 뒤 공 발사) | 띠 대신 레거시 "0 \| 0" 미니판 + 좌상단 금화 폴백 | 매치 종료 reset 으로 `match_score_state.is_ember_mode()==false`, 런 투영 `ember_run_hud_projection.cached_projection` 은 NODE_MODAL 에서만 non-null → `ember_mode=false` 로 레거시 렌더러 |

## ★현행 구조 (관제탑 실측 — 재조사 금지)

- 프레임 순서 `battle_scene_drawer.draw`: 필러(85) → 플레이필드 → 후행 필러 HUD → HUD 오버레이·툴팁(103) →
  보상 카드 `_draw_tower_reward_pick`(109) → 풀스크린 지도/노드 모달 `_draw_tower_ascent_fullscreen_map`(120) →
  **F1 후행 띠 패스**(124, NODE_MODAL 만) → 전환 페이드(129).
- 후행 패스는 `stage1_pillar_hud_scene_drawer.draw_top_bar(..., immediate=true)` → `scoreboard_renderer.draw_top_mini_immediate`.
  필러 단계의 띠·통화·툴팁은 `EmberRunHudProjection.is_node_modal(registry)` 로 건너뛴다
  (`stage1_pillar_hud_scene_drawer.gd draw / draw_active_item_hud`, `battle_scene_drawer.gd:103`).
- 런 투영: `scripts/hud/ember_run_hud_projection.gd` — `is_node_modal` && 불씨 룰 && 런 시작 → `player_current/max` 만 채움, 보스 창 -1(공백).
- 보상 화면 제목: `runtime_perk_reward_screen_renderer.gd:191` `title_pos = layout.title_pos (기본 view_size.x*0.5, 72)`,
  `build_tower_reward_balance_rows(title_pos, …)` 가 제목 오른쪽에 무혼 잔액 행을 붙인다(구매 흡수 이펙트의 도착점).
  뷰포트 기준 y=72 라 1080p 띠(y 2~64)와 겹친다.
- 스크린-스페이스 페이즈 정본: `tower_ascent_screen_space_surface_policy.gd` FLOW_PHASES = MAP_OVERLAY·MAP_TRANSITION·NODE_MODAL.
- 힌트 라우터: `battle_tower_map_overlay_input_router.gd` (M = `open_map_overlay`, 퍽 선택 중엔 `open_read_only_map_preview`),
  `battle_character_info_input_router.gd` (TAB). 히트 사각은 마지막 draw_top_mini 가 발행.
- 760×750 창(레터박스 없음, `game_offset.y < 20`)에서는 전투 중에도 띠가 없다 — 이 지시문 범위 밖.

## 작업

### F2-1. 런 투영 일반화 (C 의 원인 제거)

`ember_run_hud_projection.gd` 의 게이트를 "NODE_MODAL" 에서 **"탑 flow 활성 && 전투 불씨 투영이 없음"** 으로 넓힌다:
`EmberScoreDisplay.cached_projection(registry, score)` 가 null(= `score.is_ember_mode()==false` 또는 rules 비활성)이고
런이 시작돼 있으면 런 투영을 돌려준다. 전투 중(COMBAT + ember_mode)은 지금처럼 전투 투영이 우선이라 변화 없음.
`is_node_modal` 은 후행 패스 게이트용으로 그대로 두고, 새 정적 함수 `is_run_projection_phase(registry)` 로 분리해
호출자(`stage1_top_mini_scoreboard_scene_drawer`, `stage1_pillar_hud_scene_drawer.prepare_top_bar_currency`)가 그걸 읽게 한다.
보스 창은 계속 -1(공백)·우측 화염 0.

### F2-2. 후행 띠 패스를 모든 스크린-스페이스 페이즈 + 보상 화면으로 확장 (A·B)

- `_draw_top_bar_over_screen_space_surface` 게이트 = `is_node_modal` **또는** `TowerAscentScreenSpaceSurfacePolicy.uses_screen_space_flow_phase(phase, transition_model)`
  **또는** `victory_loot_phase_state.is_reward_pick_active()`. 위치는 그대로(120 뒤·129 앞) — 보상 카드(109)와 지도(120) 모두 그 아래다.
- 같은 조건으로 필러 단계의 띠·통화·툴팁을 건너뛴다(F1 의 `is_node_modal` 분기 3곳을 공용 `should_defer_top_bar(registry)` 로 통일).
  프레임당 띠 드로우는 여전히 정확히 1회.
- `_should_show_top_mini_scoreboard` 에서 `is_reward_pick_active` 숨김을 제거한다. `runtime_perk_state.is_choice_active`(퍽 선택) 숨김은
  **그대로 둔다**(사용자 결정 대기 — 보고서에 그 화면 스크린샷 1장만 첨부).
- MAP_TRANSITION 의 blackout 세그먼트(`battle_fade_out`/`map_fade_out`)는 페이드(129)가 띠 위를 덮으므로 별도 처리 없음.
  `is_map_overlay_closing` 프레임도 같은 순서(현재 120 에 이미 포함).

### F2-3. 보상 화면 제목·잔액 행 이동 (A 의 겹침)

- 띠가 그려지는 프레임에는 `title_pos.y` 를 **띠 아래**로 내린다: `TopBarChrome.build_layout(...).board_rect` 의 bottom + 12·layout_scale.
  띠 레이아웃은 `scoreboard_renderer` 가 마지막 draw 에서 남긴 값(`get_top_bar_layout()` 같은 read-only 접근자를 추가)을 쓰고,
  없으면 기존 72 유지. 카드 열·능력치 패널 등 나머지 레이아웃은 제목을 앵커로 쓰는 항목만 같이 내려간다(`layout` 딕셔너리 소유자 확인).
- 제목 옆 무혼 잔액 행(`build_tower_reward_balance_rows`)은 **띠의 무혼 칸과 중복**이다. 행은 유지하되 구매 흡수 이펙트 도착점을
  띠 무혼 칸(`_sync_victory_hud_target` 이 이미 쓰는 currency layout `muhon_rect`)으로 바꾸고 제목 옆 행은 그리지 않는다.
  흡수 이펙트가 띠 칸에 정확히 도착하는지 캡처로 증명(구매 1회 시퀀스 3프레임).
- 좌상단 금화 폴백(`_draw_gold_hud` 즉시 경로)은 명판이 살아나면 자동으로 사라진다 — 보상 화면에서 0회임을 씰.

### F2-4. 힌트 활성 규칙

띠의 "지도 M"·"정보창 TAB" 힌트는 **그 화면에서 같은 키가 실제로 라우팅될 때만** 활성(히트 사각 발행)이고, 아니면 비활성 표시
(`EmberTopBarMapHint/InfoHint.draw` 에 `enabled` 인자 추가, 비활성은 알파 0.45·히트 사각 없음). 현행 라우팅을 화면별로 표로 보고서에 적어라:

| 화면 | M | TAB |
| --- | --- | --- |
| 승리 보상 | 라우팅되면 `open_read_only_map_preview`(퍽 선택과 동일), 아니면 비활성 | 라우팅되면 활성, 아니면 비활성 |
| MAP_OVERLAY / MAP_TRANSITION | 지도 위에서 M 은 닫기 — 힌트 클릭도 `close_map_overlay` 로 매핑하거나 비활성. 둘 중 택1 후 보고 | 비활성 |
| ROUTE_AIM | 현행 라우팅 그대로 | 현행 그대로 |

새 클릭 경로를 만들지 말 것 — 라우터의 기존 진입점만 쓴다.

### F2-5. 씰

- `tests/ember_top_bar_node_modal_over_surface_smoke.gd` 를 확장(또는 자매 `ember_top_bar_noncombat_surfaces_smoke.gd`):
  레그 = 승리 보상 / MAP_OVERLAY(전투 중, `score.is_ember_mode()==true` → 전투 투영 유지) / MAP_TRANSITION(reset 뒤, 런 투영) / ROUTE_AIM(런 투영, 레거시 렌더러 0회).
  각 레그: 띠 드로우 1회·필러 단계 0회·`last_top_bar_draw_count>0`·ROUTE_AIM 은 `normal_renderer`(레거시) 호출 0·금화 폴백 0.
  env 미설정이 기본 레그, `=1`+inline 레그 1개.
- 역방향: 런 투영 게이트를 NODE_MODAL 로 되돌리면 ROUTE_AIM 레그 RED. 보상 화면 숨김을 되돌리면 A 레그 RED.
- 픽셀(윈도우 Vulkan, `battle_scene_drawer.draw` 그대로): 1920×1080·2560×1440 에서 A·B(overlay·transition)·C 캡처, band 픽셀 > 1,500,
  A 는 제목 bbox 와 띠 bbox 의 gap ≥ 0. 증거 `docs/qa_evidence/ember_top_bar_noncombat_20260913/` (캡처는 축소본 50% 로 저장해 부피를 줄인다).
- 표준 게이트: headless load, `run_warning_scan -Paths`, `git diff --check`, CI/pre-push focused 목록 락스텝, `verify_agent_harness`.

### F2-6. 문서

`docs/godot_module_ownership_ledger.md` 의 F1 항목을 "비전투 탑 표면 전체" 로 갱신, `ember_run_hud_projection` 게이트 설명 갱신.

## 범위 밖 (사용자 결정 대기)

- 퍽 선택(`runtime_perk_state.is_choice_active`) 화면의 띠.
- 760×750 창(레터박스 없음)에서의 띠 부재.
- NPC 모달 제목/상점 헤더와 띠의 겹침(F1 잔여).

## 보고

화면별 드로우 1회 증명(샘플 수), 4 레그 GREEN 라인, 역방향 RED 라인 2개, 캡처 band 픽셀·제목 gap 표, 힌트 라우팅 표,
흡수 이펙트 도착 캡처, 브랜치 tip SHA.
