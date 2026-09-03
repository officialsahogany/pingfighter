# 지시문 회귀수리 0903 배치 R5-B 수정1 — B3·B4 반송 재작업 (착지 묶음 확장)

- 발행: 관제탑 2026-09-03. 기준 HEAD `147e369f8` 이후 최신 HEAD. HEAD 락스텝 351/351.
- 격리 워크트리: `D:\codex_tmp\bosspong_r5b_rev1_<HEAD7>` (브랜치 `codex/r5b-rev1-20260903`).
- 금지: 본 트리 편집·통합·**커밋**·푸시. 사용자 실창·에디터 종료 금지.
- 선행 착지 반영: B1·B2 는 `147e369f8` 로 착지 완료다. 기준 HEAD 는 그 이후다.

## 이미 통과한 것 (재작업 대상 아님)

- **B1 승인**: 물자투하 호스트 1파일로 대상 13종 전부 GREEN, 형제 25종 중 24 GREEN.
  잔여 1종 `commando_supply_drop_item_candidates_smoke` 의 `ammo_box` 아이콘 경로 RED 는 R2 기준선에도
  있던 선재 결함으로 확인했다. 호스트 분해에 따른 getter 계약 갱신(`get("fx_host")` → `get_fx_host()`)도 수용했다.
- **B2 승인**: 14종 중 10 GREEN. 잔여 4종은 성격이 "구식 기대값" 에서 "생산 미구현" 으로 바뀐 것이므로
  이 배치가 아니라 별도 판단 대상이다. `ingame_gold_reward_parity_smoke` 가 예상과 달리 GREEN 이라는 정정과
  `transcendent_crown_port_smoke` 가 함정 목록 밖 추가 RED 라는 발견도 수용했다.
- **반송 판정 자체가 옳다.** 아래 두 근거를 관제탑이 독립 재현했다.

## B3 재작업 — 결과화면 씬 필드 선언

### 확정된 사실

- `_treasure_hunt_runtime` **삭제 불가**. HEAD 의 `godot/scripts/ui/stage_clear_result_runtime_overlay_scene_handler.gd`
  가 39·53·62·77행에서 `_get_scene_object(scene, &"_treasure_hunt_runtime")` 로 읽는다. 보존이 정답이다.
- `_result_box_sheet_mythic` 은 선언 외 소비자가 없어 삭제 가능하다.
- 후보 5파일만으로는 6/6 RED 였다. 미착지 API 가 더 있다.

### 확장해야 할 착지 묶음 (관제탑 실측)

| 파일 | HEAD | 워크트리 | 근거 |
|---|---:|---:|---|
| `godot/scripts/ui/stage_clear_result_actor_draw_helper.gd` | 480줄 | 585줄 | Stage 8 참조 HEAD 0 → 워크트리 17 |
| `godot/scripts/ui/stage_clear_result_actor_presenter.gd` | 418줄 | 455줄 | draw-context / apply-result 시그니처 확장 |

### 요구

1. 기존 후보 5파일 + 위 2파일로 묶음을 확장해 다시 적용하고 6종을 재실행하라.
2. `_treasure_hunt_runtime` 선언은 **반드시 남긴다.** 후보 diff 가 지우려 했다면 그 헝크만 제외하고 적용하라.
   제외한 헝크를 diff 로 보고하라.
3. 확장 후에도 GREEN 이 아니면 **거기서 멈추고** 다음 미착지 API 를 같은 형식의 표로 보고하라.
   한 번 더 확장할지는 관제탑이 판단한다. 임의로 계속 늘리지 말 것.
4. 확장된 묶음이 건드리는 오너의 형제 스모크를 함께 돌려 회귀 0 을 확인하라.
   특히 `stage_clear_result_runtime_overlay_scene_handler` 계열은 필수다.

## B4 재작업 — 액티브 아이템 오너 시그니처

### 확정된 사실

- 후보 13파일 적용 후 2/5 만 GREEN(`active_item_aipill_actions`, `active_item_aipill_runtime`).
- 누락 2건을 관제탑이 재현했다.

| 누락 | 파일 | 상태 |
|---|---|---|
| 강신 볼속도 보너스 전달 헝크 | `godot/scripts/ball/paddle_bounce_post_hit_handler.gd` | 더티, `gangsin_ball_speed_bonus_pct` 3줄이 워크트리에만 |
| `compute_neolttwigi_layout()` | `godot/scripts/items/active_item_trampoline_renderer.gd` | 더티, HEAD 0건 / 워크트리 2건 |

- `gyeongsinhwan` 은 **HEAD 에도 워크트리에도 없다**(`_draw_gyeongsinhwan_feather_particle` 양쪽 0건).
  착지로 해결되지 않는다. 이 배치에서 **제외**하고, 아래 별도 항목으로만 다룬다.

### 요구

1. 후보 13파일 + 위 2파일로 묶음을 확장해 다시 적용하고 대상 5종 중 `gyeongsinhwan` 을 뺀 4종을 재실행하라.
2. 변경경로 워닝 스캔이 이전에 trampoline 의 없는 API 로 RED 였다. 확장 후 그 스캔이 GREEN 인지 반드시 확인하라.
3. `paddle_bounce_post_hit_handler.gd` 는 볼 물리 경로다. **형제 회귀를 넓게 잡아라.**
   `paddle_bounce_*`, `ball_*` 접두 스모크를 전부 돌리고 회귀 0 을 표로 증명하라.
   볼 속도는 `px/frame` 단위 계약이 있으니 수치 단언이 걸린 스모크를 특히 주의하라.
4. `active_item_gyeongsinhwan_renderer_smoke` 는 **조사만** 한다.
   `_chukjibu_renderer.draw` 위임과 `_draw_gyeongsinhwan_feather_particle` 이 어느 커밋에서 요구되기 시작했는지
   (`git log -S`) 추적해, 씰이 먼저 착지한 것인지 생산이 유실된 것인지 판정하고 보고하라. 구현하지 말 것.

## 공통 요구

- 클러스터별로 적용 전/후 표를 내고, GREEN 이 되지 않은 잔여는 관측된 첫 오류를 그대로 인용하라.
- **커밋하지 말 것.** 격리 브랜치에 클러스터당 1커밋으로 분리해 두고 파일 목록을 보고한다.
- 표준 게이트: 변경 파일 워닝 스캔(`-Paths`), `run_headless_load_check.ps1`, `git diff --check`.
- 확장한 파일이 본 트리 작업본과 바이트 동일한지 확인해 보고하라. 다르면 어디가 다른지 적어라
  (관제탑은 작업본과 동일할 때만 워크트리를 건드리지 않고 착지한다).

## 수용 기준

- B3: 6종 전/후 표. `_treasure_hunt_runtime` 보존 증명. 제외 헝크 diff. 잔여가 있으면 다음 미착지 API 표.
- B4: 4종 전/후 표. 워닝 스캔 GREEN. `paddle_bounce_*`·`ball_*` 형제 회귀 0 표. gyeongsinhwan 조사 보고.
- 두 클러스터 모두 형제 회귀 0.

## 보고 형식

클러스터별 확장 묶음 / 전후 표 / 형제 회귀 표 / 잔여와 첫 오류 / 바이트 동일성 / 격리 후보 tip.
