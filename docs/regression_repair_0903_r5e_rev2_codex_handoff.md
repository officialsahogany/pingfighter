# 지시문 회귀수리 0903 배치 R5-E 수정2 — 항진명제 일괄 제거 (기계적 규칙 적용)

- 발행: 관제탑 2026-09-03. 기준 HEAD `7501a5e7e` 이후 최신 HEAD. HEAD 락스텝 352/352.
- 격리 워크트리: `D:\codex_tmp\bosspong_r5e_rev2_<HEAD7>` (브랜치 `codex/r5e-rev2-20260903`).
- 금지: 본 트리 편집·통합·**커밋**·푸시. 사용자 실창·에디터 종료 금지.
- 수정1 후보(`D:\codex_tmp\bosspong_r5e_rev1_af8209a`, 미커밋)는 착지하지 않았다. 그 위에서 이어가도 된다.

## 수정1 성과 — 되돌리지 말 것

차단급 6건 중 **생산 판정이 필요했던 3건은 전부 옳았다.** 적대적 재검토가 독립 확인했다.
이 세 건을 다시 조사하거나 테스트를 완화하지 말 것. 관제탑이 별도로 처리한다.

| 항목 | 판정 | 근거 |
|---|---|---|
| E-a 표시 클램프 | **진짜 생산 결함** | 게임플레이 클램프는 살아 있음(`smasher_dash_state.gd:337`). 표시 경로는 `runtime_perk_overflow_descriptions.gd` `LINEAR_PATTERNS["perk_boost_charge"]` 에 `value_max` 가 없어 미클램프 |
| E-b 증폭 집합 불일치 | **진짜 생산 결함(선재)** | `PERK_POLISH_AMPLIFIABLE_BONUS_IDS` 15개에 `combo_amplifier_chip` 이 있으나(`d86e4c226b`, 8/28) `append_polish_delta` 경로가 그것을 렌더하지 못함 |
| E-e 분리 위치 소실 | **진짜 생산 결함** | `ball_motion_stepper.gd` 의 패들 분기가 `paddle_result["ball_pos"] = ball_pos` 로 **무조건 덮어쓴다**. 형제 분기(holy_barrier 등)는 전부 `.get("ball_pos", ball_pos)` 를 쓴다 |

E-c·E-d·E-f 수정과 무지개/현문/부활/합일 시그니처/워프 155px 복구도 수용한다.
`warp_gate` 의 155px 좌표는 근거 커밋 `c2cc477a62` 가 확인됐고 독립 리터럴로 고정한 것이 옳다.

## 착지 보류 사유 — 같은 병이 다른 파일로 옮겨갔다

수정1은 지목된 6곳을 고쳤지만, **같은 항진명제 패턴이 지목되지 않은 파일에서 새로 생겼거나 남았다.**
중대 6건이다. 공통 형태는 하나다.

> 기대값을 만드는 식이 시험 대상 생산 함수의 본문과 **문자 그대로 같다.**
> 두 식이 같은 두 출처(같은 상수 + 같은 lane)를 읽으므로 재조정이 일어나도 양쪽이 함께 움직여 절대 실패하지 않는다.

| 파일 | 무엇이 풀렸나 | 올바른 값 |
|---|---|---|
| `cleanse_port_smoke.gd:218-220` | 면역 지속 = `IMMUNITY_DURATION_FRAMES * (1 + get_value(...))` 가 `smasher_cleanse_state.gd:368-369` 와 동일 | 300.0 × 1.725 = **517.5** |
| `warp_gate_port_smoke.gd:156-158` | 총 지속 = `BASE_DURATION_MSEC * (1 + get_value(...))` 가 `smasher_warp_gate_state.gd:437` 과 동일. 341·357행의 잔여·비율 레그로 전파 | round(20000 × 1.725) = **34500** |
| `dash_acceleration_perk_port_smoke.gd` | 포팅 파리티 리터럴 8개를 생산 게터가 읽는 같은 lane 읽기로 교체 | 8개 모두 3성 곡선에서 **현행 값이 이미 맞다** |
| `perk_fusion_penalty_lane_builder_smoke.gd` | lane 스냅샷 리터럴 3개를 lane 빌더가 하는 그 호출로 교체 | 3개 모두 3성 끝값에서 **이미 맞다** |
| `perk_conversion_redesign_group_smoke.gd` | 통찰 보너스 확률 리터럴 제거 | `[40.0, 70.0, 100.0]` 이 **현행 production 값과 동일** |
| `smasher_overdrive_runtime_smoke.gd` | E-d 패턴을 wheel 에만 적용하고 overdrive 형제는 자기비교로 방치 | wheel 과 같은 표 대조로 |

## 요구 — 기계적 규칙으로 일괄 처리하라

1. **규칙**: 기대값은 시험 대상이 읽는 것과 **다른 출처**여야 한다. 다음 순서로 고른다.
   - (1순위) **리터럴**. 현행 production 값이 맞다면 그 값을 테스트에 적어라. 위 표의 값들은 관제탑이
     이미 계산해 뒀다(517.5 · 34500 · 8개 파리티 · lane 3개 · `[40, 70, 100]`).
   - (2순위) **다른 모듈의 표**. 예를 들어 런타임 게터를 시험할 때 설정 표(`SKILL_COSTS`,
     `COOLDOWN_SECONDS`)를 기대값으로 쓰는 것은 정당한 2출처 교차검증이다(E-d 가 그 예다).
   - (3순위) 파생이 불가피하면 **왜 여전히 실패 가능한지** 한 줄로 적어라. 적을 수 없으면 항진명제다.
2. **자가검사를 전 파일로 확장하라.** 수정1의 자가검사 표는 10개 파일만 덮었다. 33개 전부에 대해
   "기대값 출처 / 시험 대상 출처 / 같은 모듈인가"를 표로 내라. 같은 모듈이면 3순위 설명이 필요하다.
3. **반증 레그를 기대값마다 붙여라.** 리터럴로 바꾼 자리마다 생산 상수를 임시로 어긋나게 했을 때 RED 가
   되는지 확인하고 원복하라. 이번에는 **중대 6건 전부**에 대해 해야 한다.
4. 부수 정정 4건도 처리하라: `perk_fusion_value_hooks_smoke.gd` 의 사전 리터럴 들여쓰기 회귀와 낡은 단언 문구,
   `runtime_perk_display_projection_state_refactor_smoke.gd` 의 매 호출 `RuntimePerkCatalog` 신규 할당,
   `runtime_perk_fusion_integration_smoke.gd` 의 `RegistryStub` 멤버 초기화자가 뒤에 선언된 내부 클래스를
   전방 참조하는 문제(파스로 확인하라).
5. **측정 모집단을 후보 전체로 하라.** 수정1 보고는 "10종 중 8 GREEN" 이었으나 관제탑이 33종 전부를 돌리니
   PASS=20 FAIL=13 이었다. 앞으로 "N종 GREEN" 은 **변경한 파일 전부**를 돌린 수치여야 한다.

## 관제탑이 별도로 처리하는 것 (건드리지 말 것)

- E-e 의 생산 수정(`ball_motion_stepper.gd` 한 줄)은 관제탑이 검증해 별도 착지한다.
  **너의 트리에서 그 파일을 고치지 마라.** 착지되면 `dash_acceleration_perk_port_smoke` 의 해당 레그는
  저절로 GREEN 이 된다. 기준 HEAD 를 최신으로 잡고 그 상태에서 측정하라.
- E-a·E-b 의 생산 수정은 R6 로 분리한다. 지금은 테스트가 결함을 정확히 노출하는 상태를 유지하라.

## 수용 기준

- 중대 6건 해소, 각각 반증 레그 RED→GREEN.
- 33개 전 파일 자가검사 표(기대값 출처 / 시험 대상 / 같은 모듈 여부).
- **33종 전수 실행** 결과표. 남는 RED 는 E-a·E-b 유래 3레그와 그 외를 구분해 명시.
- 생산 diff 0. 표준 게이트: 변경 파일 워닝 스캔, 헤드리스 로드, `git diff --check`.
- **커밋하지 말 것.** 격리 브랜치에 두고 파일 목록을 보고한다.

## 보고 형식

중대 6건 항목별 수정·반증 / 전 파일 자가검사 표 / 33종 전수 결과 / 부수 4건 / 격리 후보 tip.
