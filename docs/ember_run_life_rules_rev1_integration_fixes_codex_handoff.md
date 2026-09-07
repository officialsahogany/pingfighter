# 지시문 불씨 배치 1 rev1 — 착지 검수 결함 3건 + 배치 2 통합 배선 (Codex)

발행: 관제탑 2026-09-07. 대상: `codex/ember-run-life-rules-20260907` tip `c14b40e36`(기준 1bf183cbc). 관제탑 검수(나이틀리 클린 스냅샷에 HEAD 드리프트 +
후보 오버레이, 씰 31종 + 접촉 .gd 92 경고 0) 결과 **26 GREEN / RED 5** 중 2건(`tower_ascent_rest_node_smoke`, `tower_reward_pick_upgrade_rework_smoke`)은 기준 HEAD
에서도 동일 재현(선재)이고, **3건은 후보 결함** 이다. 같은 브랜치 위에 rev1 커밋으로 고쳐 보고한다. 본 트리 편집·통합·푸시 금지.
현재 본 트리 HEAD 는 `9a2e1c9bd`(C rev1 `60f54f491` 포함). 기준은 유지해도 되나 아래 2번은 C rev1 이 바꾼 씰과 얽히므로 **HEAD 를 브랜치에 병합하거나 최소한
`tower_ascent_vertical_slice_smoke.gd` 는 HEAD 본을 기준으로** 고친다.

## 결함 1 — `is_match_won()` 게이트 없는 호출이 테스트 페이크에서 런타임 오류
- `battle_scene_match_flow_driver.gd:226, :385, :494` 가 `scoreboard_state.is_match_won()` 를 `has_method` 없이 호출. 후보 자신의
  `tests/victory_highlight_replay_smoke.gd` `FakeScoreboard`(:71) 에 메서드가 없어 `_try_start_victory_loot_phase:494` 에서 "Nonexistent function" → RED
  (README 는 `FakeScoreState` 만 보완했다). HEAD 의 `tests/tower_ascent_vertical_slice_smoke.gd` `FakeScoreboard`(:118, C rev1) 도 같은 이유로 RED.
- 수리: 생산 경로는 그대로 두고(스코어보드 상태는 항상 메서드를 가진다) **테스트 페이크에 `is_match_won()`(과 필요 시 `get_win_goal()`) 추가**.
  `rg "class Fake.*Score" godot/tests` 로 스코어보드/점수 페이크 전수를 훑어 같은 누락을 한 번에 닫는다. 생산 코드에 `has_method` 게이트를 추가해 숨기지 않는다.

## 결함 2 — `export_economy()` 확장으로 `tower_ascent_run_state_smoke` 정확 등식 RED
- 후보가 `export_economy()` 에 불씨 필드 9개를 추가했는데 씰(:28-36 "run economy must clamp negative inputs without inventing another currency")은 미갱신.
- 수리: 씰을 갱신하되 의도를 유지한다 — 금화/무혼/보석/기원 키는 정확 등식, 불씨 키는 **기본값(7/7·빈 이력·0)** 을 명시 단언. "새 통화를 지어내지 않는다"는
  기존 단언은 불씨 키를 허용 목록에 넣은 형태로 남긴다.

## 결함 3 — 배치 2 통합 배선 누락(드로우 deps)
- 배치 2(`claude/ember-round-presentation-20260907` @ 0871ec0b5)는 `deps.get("ember_run_life_state")` 로 드로우 deps 에서 읽는다(`battle_playfield_overlay_drawer.gd`
  → `EmberRoundPresentation.draw_overlay(canvas, w, h, draw_context, draw_deps)`). 배치 1 은 `battle_draw_scene_context.gd` 의 두 빌더(:57 부근, :115 부근)에
  `"ember_run_life_state": _get_instance(registry, "ember_run_life_state")` 를 넣지 않았다 → 두 배치를 합쳐도 연출이 조용히 draw 0.
- 수리: 두 빌더에 키 추가. 그 빌더의 `get_instance` 키가 프리웜 키 목록과 1:1 이어야 하는 씰이 있으면(`battle_scene_update_prewarm_plan` 의 draw/effects 키 세트,
  `stutter_b_boot_warmup_smoke`) 목록도 동반(GRT-042, 41619c086 회귀 교훈). 씰: 실제 `battle_draw_scene_context` 빌더 결과에 키가 존재·비null(불씨 모드)임을 단언.
- 계약 확정(배치 2 회신 반영): 정산 이력 API 이름은 `get_ember_history()` 로 고정. 0 도달 홀드 상한 900ms 유지(배치 2 는 총 880ms 로 맞춤).

## 함께 처리
- README 의 "F 수정5·R1 착지 뒤" 조건: 관제탑이 착지 순서를 결정한다. rev1 은 순서와 무관하게 준비하되, HEAD 를 병합했다면 `battle_scene_match_event_driver.gd:350`
  reset 순서 근처의 승리 후처리 헝크를 다시 대조해 보고.
- 본 트리 워킹 3-way 에서 충돌이 나는 4파일(`battle_loading_screen_renderer.gd`, `loading_cameo_catalog.gd` — 타 세션 `tip_grip_style` WIP 와 인자 목록 겹침,
  `tower_ascent_flow_renderer.gd` 픽업 비주얼 WIP, `tests/match_flow_driver_smoke.gd` — WIP 가 `FakeTowerScoreboardState` 141줄 삭제)은 관제탑이 착지 때 푼다. 후보는
  변경 최소화만: 로딩 팁/카메오 인자 추가는 **키워드 사전 인자 1개** 로 바꿔 위치 인자 충돌을 피할 수 있으면 그렇게.
- 신규 .gd 의 `.uid` 형제 파일이 없으면 에디터 포커스 재임포트로 생성해 함께 커밋(헤드리스는 생성하지 않음).

## 보고
결함 3건의 씰 라인(정/역), 페이크 전수 목록, 프리웜 키 동등 씰 라인, rev1 tip SHA·접촉 경로. 선재 RED 2건은 그대로 분리 기록.
