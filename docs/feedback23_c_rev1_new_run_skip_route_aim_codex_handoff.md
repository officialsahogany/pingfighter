# 지시문 FB23-C rev1 — 새 런 첫 지도에서 경로 발사(ROUTE_AIM) 제거, 1층 제목 뒤 첫 노드 자동 진입 (Codex)

발행: 관제탑 2026-09-07. 사용자 지적(9/7): C 착지(`b1f90ecce`)의 새 런 흐름은 서막 → 지도(1층 제목) → **공 발사로 첫 노드 경로 선택** → 전투인데,
처음부터 경로 발사가 나오는 것이 부자연스럽다. 원문 피드백23 12번은 "스토리 → 노드 지도 화면에서 1층 알림 텍스트 → 첫 노드에 진입 → 전투" 이고,
**경로 선택 공 발사는 전투 노드 승리 후에만** 나와야 한다.
기준 HEAD: 발행 커밋의 부모. 격리 워크트리 신규 `codex/fb23-c-rev1-new-run-entry-20260907`. **금지**: 본 트리 편집·통합·푸시. 자기 브랜치 커밋 후 보고.
레인 플래그 있으면 Godot 게이트 대기(표준 래퍼가 기동 직전마다 재검사한다). 본 트리 스모크는 타 세션 WIP 컴파일 연쇄가 있으니 격리 트리 게이트가 정본.

## 관제탑 확정 현황 (앵커)
- 새 런 진입: `scripts/tower_ascent/tower_ascent_flow_runtime.gd` `prepare_new_run_map :4`, `has_pending_new_run_map :14`, `begin_new_run_map :31`
  (`_enter_route_aim()` + `open_map_overlay()` → `_floor_reveal_state.begin_if_needed(1, 0)`), `_mark_new_run_map_visible :64`(실제 지도 draw 에서 제목 시계 시작).
- 경로 발사: `tower_ascent_flow_map_progress.gd` `_enter_route_aim :601`, 그래프 밖 출발점 `NEW_RUN_ENTRY_ID`(`run_entry`) → 타깃 `entry_node_id` 단일(:170-173),
  `entry_node_id` 는 phase 에서(:577). 도착 처리·전투 준비는 기존 `MAP_TRANSITION` 경로.
- 호출자: `battle_scene_stage_intro_flow_lifecycle.gd` → `battle_scene_match_flow_driver.try_start_tower_new_run_map` → `begin_new_run_map`.
- 씰: `tests/tower_ascent_vertical_slice_smoke.gd` `[FB23CNewRun] prologue_to_map=true floor1_visible_frames=120 first_combat_transitions=1 ball_spawn_before_map=0`,
  `tests/tower_floor_entry_title_production_smoke.gd`. QA `tools/feedback23_c_production_qa.gd`(new_run 케이스 캡처 3: first_map_title·first_node_flight·first_node_combat).
- 1층 제목은 D 크롬(`_floor_title_chrome`) + E2 모션(`tower_ascent_floor_reveal_presentation`) 경로. 1층 진입 노드 = 대표 보스(달지, gatekeeper 플래그).

## 규칙
1. 새 런 흐름 = 시작 카드 → (선택) 서막 → **지도 오버레이 + 1층 제목(2.0초·1회·클릭 스킵·암전 노출 0, FB2-9 계약 그대로)** → 제목 종료 시 오버레이가 닫히면서
   **`entry_node_id` 노드로 자동 진입**(기존 `MAP_TRANSITION` 도착 처리·전투 준비·저장 경계 그대로) → 전투. **ROUTE_AIM·경로 픽업·서브 입력 없음.**
2. 승리 후는 현행 그대로(지도 → 경로 발사 → 다음 노드). F5 직접 진입(새 런 토큰 없음)은 현행 랜딩 유지.
3. `run_entry` 출발점·첫 노드 발사 코드는 새 런 경로에서 분리한다. 다른 소비자가 없으면 삭제(죽은 분기 금지), 있으면 이유를 보고.
4. 제목 스킵(클릭)도 같은 자동 진입으로 이어진다. 제목 중 입력은 스킵 외에 아무것도 하지 않는다(모달 물리 차단 유지).
5. 인트로 프레임 컨트롤러가 활성 지도 동안 로딩 hold 를 다시 열지 않는 현행 보장 유지. 첫 지도 콜드 프레임(C 보고 244.8ms)은 이 배치 범위 밖이되 악화 금지.
6. `main.gd` 무편집. 게임플레이 RNG 불변(자동 진입은 입력 없는 결정적 경로).

## 씰
- `tower_ascent_vertical_slice_smoke` 새 런 레그 갱신: `[FB23CNewRun] prologue_to_map=true floor1_visible_frames=120 route_aim_before_first_combat=0
  first_combat_transitions=1 ball_spawn_before_map=0 entry_node_is_first_combat=true`. 역방향: 자동 진입을 제거(경로 발사 복원)하면 `route_aim_before_first_combat=1` 로 RED.
- `tower_floor_entry_title_production_smoke` 1층 1회·2.0초·스킵 레그 유지 통과. 제목 스킵 → 자동 진입 레그 추가.
- 저장/복원: 제목 표시 중과 자동 진입 직후의 저장 경계에서 복원해도 제목 재생 없음·첫 노드로 재진입(기존 MAP_TRANSITION 저장 가능 경계 씰 확장).
- CI/pre-push 등재 변화 0(기존 씰 확장). 실제 입력 리더 경로 관통 레그 1개(제목 클릭 스킵).

## QA
- `feedback23_c_production_qa.gd` new_run 케이스: 캡처 2장(지도+1층 제목, 첫 노드 전투 서브 대기)으로 갱신, `first_node_flight` 제거. 실제 입력(클릭 스킵) 1회 포함.
  Vulkan 2020×1246. 로그의 SCRIPT ERROR 0.
- 표준 게이트: 접촉 .gd 경고 스캔, headless load, diff --check.

## 범위 밖
층 제목 아트·모션(D/E2), 포웅귀 쿨다운(C1), 경로 발사 화면 자체, 불씨 규칙(별도 배치).

## 보고
씰 라인(정/역), 저장 경계 라인, 캡처 2장, 삭제한 코드 범위(파일:라인), 브랜치 tip SHA·접촉 경로.
