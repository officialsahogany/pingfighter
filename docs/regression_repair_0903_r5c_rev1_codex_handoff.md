# 지시문 회귀수리 0903 배치 R5-C 수정1 — 부분 착지 후속: 기본-ON 커버리지 보상 4파일

- 발행: 관제탑 2026-09-03. 기준 HEAD = R5-C 부분 착지 커밋 이후 최신 HEAD. HEAD 락스텝 351/351.
- 격리 워크트리: `D:\codex_tmp\bosspong_r5c_rev1_<HEAD7>` (브랜치 `codex/r5c-rev1-20260903`).
- 금지: 본 트리 편집·통합·**커밋**·푸시. 사용자 실창·에디터 종료 금지.

## 이미 착지한 것

후보 `ebabddfb3` 중 **33파일을 관제탑이 착지했다.** 공용 픽스처
`godot/tests/support/tower_ascent_vertical_slice_fixture.gd` 와 아이템 포트 스모크 다수가 포함된다.
전략 (b) 선택은 **정당하다.** 관제탑이 근거를 재현했다: `active_item_field_spawn_pool.gd:332-333` 이
슬라이스가 켜져 있으면 해금 필터에 닿기 전에 패시브/신화 레인을 통째로 `continue` 한다.
해금 저장소를 넣어도 (a) 는 성립하지 않는다. 원 지시문이 (a) 를 권한 것은 관제탑의 오독이었다.

검토가 확인한 강점도 기록한다. 단언 삭제·약화·조건 은닉 **0건**, 항진명제 0건, 스코프 크립 0건,
보상 블록이 생산 상수가 아니라 리터럴 아이템 이름을 쓴다. 이 성질을 유지하라.

`sage_ring_port_smoke.gd` 와 `transcendent_crown_port_smoke.gd` 는 R5-B(`147e369f8`)와 겹쳐서
관제탑이 **HEAD 블롭 위에 픽스처 3줄만 손으로 얹어** 착지했다. 후보 블롭은 쓰지 않았다.

## 이 라운드에서 할 일

### C-a. 보류된 4파일 — 기본-ON 레그를 함께 넣어라

아래 4종은 **주제 자체가 탑 플로우**라 픽스처로 레거시 레그에 고정하면 생산 기본 경로가 시험되지 않는다.
그래서 착지에서 뺐다. 픽스처를 쓰되 **기본-ON 레그를 명시적으로 추가**해서 다시 제출하라.

| 파일 | 반드시 남겨야 할 기본-ON 주제 |
|---|---|
| `godot/tests/runtime_perk_starpoint_absorption_smoke.gd` | `_should_collect_tower_muhon` (`runtime_perk_starpoint_collection_flow.gd:69,118`) |
| `godot/tests/match_flow_driver_smoke.gd` | `battle_scene_match_flow_driver.gd` 의 수직 슬라이스 분기 5곳 (166·212·412·499·547) |
| `godot/tests/victory_loot_phase_state_smoke.gd` | `victory_loot_phase_state.gd:164,600` |
| `godot/tests/plaza_shop_stock_smoke.gd` | **전략 (a) 로 전환**하라. `plaza_shop_stock.gd` 는 레지스트리를 이미 받고 슬라이스 일괄 스킵이 없다. `build_inventory(catalog, 12, 17017, TowerSliceFixture.build_unlock_all_registry())` |

각 파일은 "레거시 레그 + 기본-ON 레그" 두 갈래를 모두 갖는 것이 목표다. 한쪽만 남기지 말 것.

### C-b. 빠진 봉인 1줄 — 희귀도 게이트

보상 블록에 `TEMP_FIELD_ACTIVE_RARITIES` 를 고정하는 씰이 없다. 현재 두 번째 기본-ON 게이트가
무봉인이다. `item_field_spawn_pool_smoke.gd` 에 다음을 추가하라.

```
_expect(not unlocked_names.has("elixir_of_mastery"), ...)
```

`elixir_of_mastery` 는 `FIELD_SPAWN_ORDER` 액티브 중 유일하게 common 이 아닌 희귀도를 명시한 항목이다.

### C-c. 정리 3건

1. `R5C_DISABLE_TOWER_SLICE_FIXTURE` 환경 레버가 미문서화 전역 스위치다. RED 로 실패하므로 정당한
   반증 스위치이지만, 36개 스모크에 걸리는 레버이므로 **픽스처 파일 헤더 주석**으로 용도를 명시하라.
2. 약 12개 파일이 `end_feature_flag_scope()` 를 성공 분기 안에만 둔다. 실패 경로에서도 플래그가
   복원되도록 밖으로 빼라. 스모크가 프로세스마다 새로 뜨더라도 계약은 대칭이어야 한다.
3. 새 픽스처의 `.gd.uid` 를 함께 제출하라. 관제탑 착지분에 아직 없다.

### C-d. 판정 함정 1건 (실행 결과를 읽을 때)

`item_field_spawn_pool_smoke.gd:475-479` 의 `_expect` 가 `return` 없이 `quit(1)` 을 부르고,
325행의 `quit(0)` 이 그것을 덮어쓴다. **종료 코드만 보고 GREEN 으로 판정하지 말 것.**
`godot_output_classifier.ps1:11` 의 SCRIPT ERROR 스캔으로 판정하라. 이 결함 자체도 고쳐 두면 좋다.

## 별건 (이 배치에서 고치지 말 것)

R5-B 가 `transcendent_crown_port_smoke.gd` 에서 보물찾기 신화 보상 풀 단언을 제거했는데,
`treasure_hunt_runtime.gd:360` 의 `_get_mythic_reward_pool` 은 아직 존재한다. R5-B 소관이다.
R5-C 의 낡은 블롭으로 되살리지 말고, 발견 사실만 보고하라.

## 수용 기준

- C-a 4파일이 레거시·기본-ON 두 레그를 모두 갖고 GREEN. 각 파일에 기본-ON 레그가 실제로 그 분기를
  통과함을 반증 레그(분기 조건 임시 반전 → RED)로 증명하라.
- C-b 1줄 추가 후, 그 단언이 실제로 무언가를 잡는지 반증하라.
- C-c 3건 완료.
- 단언 삭제·약화·조건 은닉 0건 유지. 생산 diff 0.
- 표준 게이트: 변경 파일 워닝 스캔, 헤드리스 로드, `git diff --check`, 락스텝 351 불변.
- **커밋하지 말 것.** 격리 브랜치에 두고 파일 목록을 보고한다.

## 보고 형식

C-a 파일별 두 레그 전후 표와 반증 / C-b 반증 / C-c 완료 증거 / C-d 판정 방식 / 별건 보고 / 격리 후보 tip.
