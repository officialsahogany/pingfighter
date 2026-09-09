# 지시문 승리 보상·정산 결과 화면에서 M 지도 미리보기 (Codex)

발행: 관제탑 2026-09-09. 사용자 실플레이 지적(9/9): **승리 보상 화면에서 M 을 눌러도 지도가 열리지 않는다.** 사용자 확정 범위: 승리 보상 화면과 정산(스테이지 클리어 결과) 화면 **둘 다** M 으로 지도를 볼 수 있어야 한다.
기준 HEAD: `b6bf6343c`(불씨 배치 3 착지본). 브랜치 `codex/victory-reward-map-preview-20260909`. **작업 트리는 신규 생성하지 말고 마지막 절의 재사용 지정을 따른다.**
**금지**: 본 트리 편집·통합·푸시. 자기 브랜치 커밋 후 보고(미검증이어도 커밋). 레인 가드 준수(차단된 씰만 재실행). 새 아트·새 서사 금지.

## 관제탑 확정 진단 — 키 인식 실패가 아니라 라우터 우선순위 소비

M 은 InputMap 액션이 아니라 생 `InputEventKey` 이며 생산 경로는 두 곳뿐이다(전수 grep 확인): 열기 `battle_tower_map_overlay_input_router.gd:7 MAP_OVERLAY_KEY := KEY_M`, 닫기 `tower_ascent_flow_map_overlay_runtime.gd:134`. 스냅샷형 입력 리더가 M 을 먹는 GRT-019 경로는 **없다**.

`battle_scene_input_controller.handle_unhandled_input` 에서 지도 라우터는 **`:111`** 에 있는데, 그 앞의 두 라우터가 먼저 무조건 소비한다.

- `:102` → `_handle_victory_loot_input`(`:352-379`). `victory_loot_phase_state.is_reward_pick_active()`(`victory_loot_phase_state.gd:402-407`)가 참이면 **키 종류와 무관하게** `_mark_handled(owner)` 후 `return true`. 그런데 `tower_reward_pick_state.handle_input`(`tower_reward_pick_state.gd:250-295`)이 다루는 키는 좌우·A/D·엔터·스페이스/ESC 뿐이고 **`KEY_M` 은 0회** 등장한다. M 은 아무도 처리하지 않은 채 버려진다.
- `:98` → `battle_terminal_screen_input_router._handle_stage_clear_result`(`:50-70`). `stage_clear_result_screen.active`(`stage_clear_result_screen.gd:8, :59-60`)가 참이면 같은 방식으로 무조건 소비.

**대칭이 깨진 자리가 결함이다.** 무공 선택 화면에는 읽기 전용 지도 미리보기 탈출구가 있다 — `battle_scene_input_controller.gd:477-492` `_handle_runtime_perk_choice_input` → `handle_runtime_perk_choice_preview_shortcut`(`battle_tower_map_overlay_input_router.gd:33-53`) → `_open_map_overlay(..., read_only=true)`. 승리 보상·정산 화면에는 같은 분기가 없다.

**읽기 전용이 유일하게 성립하는 방식이다.** 일반 열기는 `tower_ascent_flow_map_overlay_runtime.gd:31` 의 `or (not read_only and _floor_reveal_state.is_pending())` 에 걸린다. 층 공개는 경로 확정 시 예약되어(`tower_ascent_flow_map_progress.gd:931` 외) 전투 내내 pending 이므로 승리 보상·정산 시점에도 살아 있다. 무공 선택 경로가 이미 read_only 를 쓰는 이유가 이것이다.

## 규칙

1. 승리 보상 화면(`is_reward_pick_active()` 참)에서 M → **읽기 전용 지도 미리보기**를 연다. 삽입 위치는 `_handle_victory_loot_input` 의 무조건 소비 **앞**, 기존 `is_reward_pick_external_modal_active()` 조기 반환 뒤. 무공 선택 경로와 **같은 라우터·같은 read_only 진입점**을 재사용한다(별도 사본 금지).
2. 정산 결과 화면(`stage_clear_result_screen.active` 참)에서 M → 같은 읽기 전용 미리보기. 삽입 위치는 `_handle_stage_clear_result` 의 무조건 소비 앞, 기존 `_is_runtime_perk_choice_active` 분기 뒤. `battle_terminal_screen_input_router` 는 현재 멤버가 없는 순수 `RefCounted` 이므로 지도 라우터를 `battle_scene_input_controller` 와 **동일한 구성 패턴**으로 갖춘다.
3. 닫기는 기존 계약 그대로 — M 재입력 또는 ESC. 닫은 뒤 **원래 화면과 선택 상태가 그대로 복귀**해야 한다. 보상 카드 선택 인덱스·구매 이력·정산 스크롤 위치가 미리보기로 인해 바뀌면 안 된다.
4. 미리보기가 열리지 **않는** 경우(플래그 off·flow_owner 부재·모달 계약 미충족)에는 현행대로 M 을 조용히 삼킨다. 새로 아래 라우터로 흘려보내지 않는다.
5. 물리 차단은 그대로 유지한다. `battle_physics_gate_coordinator.gd:80-82` 의 결과 화면 게이트와 보상 픽 프리즈(`feedback12_r3_victory_reward_freeze_smoke`)는 미리보기 개폐와 무관하게 계속 참이어야 한다.
6. GRT-058 준수. 새 진입점은 형제 모달의 훅을 자동 상속하지 않는다. `tower_ascent_modal_lifecycle.gd:13-32` 의 `runtime_perk_state` 4메서드 계약을 read_only 경로가 어떻게 통과/우회하는지 명시하고, enter/exit 짝이 맞는지 두 화면 각각에서 확인한다.
7. `main.gd` 무편집. 게임플레이 RNG 불변. 라우터 소스 순서를 바꾸지 말 것 — `battle_terminal_screen_input_router_owner_smoke.gd:193-206` 과 `gaksital_vision_input_exclusivity_smoke.gd:830-834` 가 순서를 봉인하고 있다.

## 씰

기존 `tests/tower_ascent_map_overlay_input_smoke.gd` 를 확장한다(`:217-257` 의 무공 선택 읽기 전용 레그가 본보기). 실제 `BattleSceneInputController.handle_unhandled_input` 을 관통시킬 것. 상태만 세우고 헬퍼를 직접 부르는 레그는 증거로 인정하지 않는다.

- (a) `is_reward_pick_active()` 참 + M → 읽기 전용 지도 열림, 재입력 M 으로 닫힘, **닫은 뒤 보상 선택 인덱스 무변화**
- (b) `stage_clear_result_screen.active` 참 + M → 동일, ESC 로도 닫힘, 정산 화면 상태 무변화
- (c) 두 화면 각각에서 M 이 아닌 키(좌우·엔터·스페이스)는 **현행 그대로** 각 화면이 처리하고 지도가 열리지 않음
- (d) 층 공개 pending 상태에서 read_only 가 아닌 열기는 여전히 거부됨(`tower_ascent_flow_map_overlay_runtime.gd:31` 회귀)
- (e) 물리 게이트가 미리보기 개폐 전후로 계속 차단
- **역방향**: 새 분기를 제거하면 (a)(b) 가 RED. 분기를 무조건 소비 **뒤로** 옮기면 (a)(b) 가 RED(도달 불가 증명).

회귀 필수: `tower_ascent_map_overlay_input_smoke`, `battle_terminal_screen_input_router_owner_smoke`, `battle_overlay_input_priority_preservation_smoke`, `gaksital_vision_input_exclusivity_smoke`, `tower_reward_pick_smoke`, `feedback12_r3_victory_reward_freeze_smoke`, `tower_map_seed_authority_smoke`.
CI/pre-push 등재는 신규 씰 파일이 생길 때만(락스텝). 기존 씰 확장이면 등재 변화 0.

## QA

실창 Vulkan(760×750·2020×1246): 승리 보상 화면에서 M → 지도, 닫은 뒤 보상 카드 3장이 같은 선택 상태로 복귀, 정산 화면에서 M → 지도, 닫은 뒤 복귀. 로그 SCRIPT ERROR 0.
표준 게이트: 접촉 `.gd` 경고 스캔, headless load, `git diff --check`.

## 선재 사항(수리 대상 아님, 건드리지 말 것)

`stage_clear_result_show_flow_handler_smoke` 는 HEAD 에서 RED 다(`FakeRegistry` 에 `get_instance` 부재, `stage_clear_result_show_state_data.gd:20`). 9/3 PASS → 9/6 FAIL 로 확인된 선재 회귀이며 별건이다. 이 배치에서 고치지 말고 분리 기록만 한다.
`match_score_event_controller_smoke` 타임아웃, `scoreboard_hwangyeokjeon_scroll_smoke` 도 선재(9/6 전체 스모크 기록).

## 범위 밖

패배 정산·기회 보석 컨티뉴 화면(`_handle_defeat_settlement`·`_handle_defeat_chance_gems_continue`), 층 공개 pending 의미 변경, 일반(비 read_only) 열기 조건 완화, 보상 로직·불씨 규칙, 지도 렌더 자체.

## 보고

씰 라인(정·역), 삽입한 파일:라인 두 곳, 닫은 뒤 선택 상태 무변화 증거, 물리 게이트 유지 증거, 캡처 4장, 브랜치 tip SHA·접촉 경로.

## 작업 트리 — 신규 생성 금지, 종료된 트리 재사용 (관제탑 지정 2026-09-09)

D: 여유 86.6GiB 로 저장공간 가드(잔여 80GiB 기준)가 신규 트리 생성을 막는다. 아래 트리를 **재사용**한다. 재사용은 생성이 아니라 가드 대상이 아니고, 12GiB 임포트 캐시가 이미 데워져 있어 새 트리의 캐시 시딩도 건너뛴다.

- 경로: `D:/codex_tmp/bosspong_fb23_perf_r1_91f719e5e`
- 상태(관제탑 실측 2026-09-09): 직전 점유였던 불씨 배치 3 이 본 트리 `b6bf6343c` 로 **착지 완료**되어 작업이 끝났다. dirty 0, staged 0, 3시간 내 쓰기 0. 미추적 91건은 전부 `.import`/`.uid` 생성물(소스 0건).
  기존 브랜치 `codex/ember-scoreboard-currency-20260908`(tip `5f913a575`)과 그 이전 `codex/fb23-perf-r1-91f719e5e-20260907`(tip `9fbdb1a3b`)은 모두 보존되므로 커밋 손실이 없다.

절차:
1. 본 트리에서 잠금 해제 — `git -C D:/main/bosspong worktree unlock D:/codex_tmp/bosspong_fb23_perf_r1_91f719e5e` (잠겨 있지 않으면 `is not locked` 가 나오며 정상이다).
2. 재사용 트리 안에서 새 브랜치 — `git -C D:/codex_tmp/bosspong_fb23_perf_r1_91f719e5e switch -c codex/victory-reward-map-preview-20260909 b6bf6343c`.
3. 미추적 `.import`/`.uid` 91건은 **지우지 말고 그대로 둔다**(임포트 캐시). `git clean` 금지.
4. 이후는 지시문 본문대로. 본 트리 편집·통합·푸시 금지는 그대로다.
