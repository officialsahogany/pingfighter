# 지시문 회귀수리 0903 배치 R5-B — [P0] 반쪽-랜딩 2군 착지 검증 (4클러스터, HEAD-RED 38건)

- 발행: 관제탑 2026-09-03. 기준 HEAD `804be130d` 이후 최신 HEAD. HEAD 락스텝 351/351 (배치 L `5ed625132` 가 `stutter_l_live_gate_smoke.gd` 를 추가해 R5 발행 시 표기한 350 은 스테일이다).
- 격리 워크트리: `D:\codex_tmp\bosspong_r5b_<HEAD7>` (브랜치 `codex/r5b-half-landed-group2-20260903`).
- 금지: 본 트리 편집·통합·**커밋**·푸시. 사용자 실창·에디터 종료 금지.
- R5-A 와 **병행 가능**. 파일 교집합 없음.

## 배경

R5-A 와 같은 반쪽-랜딩 계열이되, 적대적 검증이 "확정" 도장을 찍지 않은(근거는 high confidence 지만
검증자가 다른 클러스터를 우선 본) 4건이다. 따라서 **너의 첫 임무는 진단 재현**이고, 그다음이 착지 검증이다.

## 클러스터

### B-1. 코만도 물자투하 호스트 미착지 (13건)

`715535055` 가 오너 13종 + 씰 13종(52파일, 4,936줄)을 회수했는데, 이들을 묶는 호스트
`godot/scripts/characters/commando_supply_drop_state.gd` 만 미커밋이다. HEAD 2,244줄 / 디스크 656줄.

- 재현: `git show HEAD:.../commando_supply_drop_state.gd | grep 'preload("res://scripts/characters/commando_supply_drop'`
  → 2건(fx_host, payload_resolver). 워크트리 파일은 16건.
- 착지 후보: 호스트 1파일. 13개 씰 전부 더티 트리에서 통과(N-PASS)하며 호스트가 유일한 공유 더티 의존이다.
- **확인 요구**: 호스트 1파일만으로 13종이 전부 GREEN 인지, 아니면 추가 파일이 필요한지 실행으로 판정하라.

### B-2. 테스트 반쪽 미착지 — 소스계약·페이크 시그니처 씰 14건

생산 변경은 HEAD 에 있고 대응 테스트 기대값만 워크트리에 남았다. 대상은 가이드 오버레이 입력 라우터 추출,
키캡 오브 라벨 개편, 일시정지 옵션 렌더러 분리, 슬롯비용 결합 `dash_amplification` 제외,
스테이지7/8 액터 렌더러, `character_info.prewarm_assets` 6번째 인자(`lingpet_prewarm_pet_ids`),
골드 팝업 피드백 제거, 활주/활주구슬/무공 표기 리브랜드다.

- 착지 후보: `godot/tests/` 14종(아래 보고 목록 참조). **생산 편집 불필요**.
- **★함정 2건**: `debug_menu_direct_switch_smoke.gd` 와 `ingame_gold_reward_parity_smoke.gd` 는 N-FAIL 이다.
  워크토리 버전이 새 레그(F9 볼속도 전환, 골드 환산)를 추가하는데 그 레그 자체가 아직 GREEN 이 아니다.
  착지 후 재실행해 잔여를 보고하고, GREEN 을 가정하지 말 것.
- **★검증자 지적**: `sage_ring_port_smoke.gd` 는 141행에 R5-C 소관(탑 등정 필드스폰) 단언을 따로 갖고 있어
  이 착지만으로는 GREEN 이 되지 않는다. `transcendent_crown_port_smoke.gd`(148행)도 같다.
  `dash_token_slot_cost_smoke.gd` 는 워크트리 단언이 이미 HEAD 생산과 일치하는데도 더티 트리에서 실패했다.
  원인 미상이므로 **눈감고 착지하지 말고 재측정**하라.

### B-3. `stage_clear_result_scene.gd` 필드 선언 미착지 (6건)

`_stage8_boss_defeat_sheet` 계열 4개와 `_auto_open_active`/`_auto_open_timer` 를 선언하는 유일한 파일이
미커밋인데, 커밋된 소비자 2종이 이미 그 필드를 읽고 쓴다.

- 증거: `git grep -n "_stage8_boss_defeat_sheet" HEAD -- godot/scripts godot/tests` → 0건.
  그런데 HEAD 의 `stage_clear_result_asset_loader.gd` `TEXTURE_KEYS` 는 `stage8_boss_defeat_sheet` 를 포함해
  씬 `_ready()` 마다 오류를 밀어 넣는다. `stage_clear_result_box_scene_handler.gd`(클린)는
  `_auto_open_active` 를 읽고 써서 순차 상자 개봉이 **조용한 no-op** 이다.
- 착지 후보: `stage_clear_result_scene.gd` + 그 필드를 읽는 더티 형제 4종
  (`config_reset_state_handler`, `actor_click_handler`, `actor_draw_scene_handler`,
  `fallback_actor_scene_context_builder`).
- **확인 요구**: 씬 diff 가 `_result_box_sheet_mythic` 과 `_treasure_hunt_runtime` 을 **삭제**한다.
  커밋된 소비자 중 그 둘에 쓰는 코드가 남아 있지 않은지 전수 grep 으로 확인한 뒤 드롭 여부를 판정하라.

### B-4. `active_item_effect_controller.gd` 가 오너보다 먼저 커밋됨 (5건)

컨트롤러는 클린·HEAD 인데 그 위임 대상이 전부 워크트리에만 있다. 327행 `reset_gangsin_cancel_down_hold()`,
411행 `build_spawn_trampoline(owner, mythic_item_runtime)`(2인자, HEAD 오너는 1인자),
733행 `apply_aipill_ball_hit_speed_boost(...)`(4인자, HEAD 오너는 3인자),
`get_vitamin_pill_particles()`(HEAD 오너에 부재).

- 착지 후보: `godot/scripts/items/` 오너 10종 + `godot/tests/` 3종.
- **★경계**: `active_item_gyeongsinhwan_renderer_smoke.gd` 는 N-FAIL 이고 이 클러스터로 GREEN 이 되지 않는다.
  `_chukjibu_renderer.draw` 와 `_draw_gyeongsinhwan_feather_particle` 은 HEAD 에도 워크트리에도 없다.
  별건으로 분리해 보고하라(R6 후보).

## 요구

1. 클러스터마다 먼저 **진단 재현**을 보고한다. 위에 인용한 grep/`git show` 를 직접 돌려 같은 결과가 나오는지,
   다르면 무엇이 다른지 적어라. 재현되지 않는 클러스터는 착지 검증하지 말고 반송 사유로 보고한다.
2. 격리 트리에서 클러스터별로 워크트리 버전을 HEAD 위에 적용하고, 전/후 스모크 표를 낸다.
3. 각 클러스터가 건드린 오너의 형제 스모크를 함께 돌려 회귀 0 을 확인한다.
4. 표준 게이트: 변경 파일 워닝 스캔(`-Paths`), 헤드리스 로드, `git diff --check`.
5. **본 트리 커밋 금지.** 격리 브랜치에 클러스터당 1커밋으로 분리해 두고 관제탑에 파일 목록을 넘긴다.

## 수용 기준

- 클러스터 4개 각각 진단 재현 결과 + 전/후 표.
- B-1 은 "호스트 1파일로 13종 전부 GREEN" 이 참인지 거짓인지 실행으로 판정.
- B-2 의 함정 4건(`debug_menu_direct_switch`, `ingame_gold_reward_parity`, `sage_ring_port`,
  `dash_token_slot_cost`)은 개별 잔여 상태를 명시.
- B-3 의 삭제 2필드 소비자 전수 grep 결과 첨부.
- B-4 는 `gyeongsinhwan` 을 분리 보고.

## 보고 형식

클러스터별 재현·적용·전후표·잔여. 말미에 관제탑 착지용 파일 목록을 클러스터별 코드블록으로 동봉.
