# 지시문 회귀기준선 0903 배치 R1 — CI 워닝 스캔 단계 HEAD GREEN 복구 (stage3_map_port_smoke 상수 오너 재지정)

- 발행: 관제탑 2026-09-03. 기준 HEAD `24d5633ff` 이후 최신 HEAD. HEAD 락스텝 350/350
  (워크트리 358 은 WIP 목록, 기준 아님).
- 격리 워크트리: `D:\codex_tmp\bosspong_baseline_r1_<HEAD7>`
  (브랜치 `codex/baseline-r1-head-scan-repair-20260903`).
- 금지: 본 트리 편집·통합·푸시. 본 트리 `.godot` 쓰기 금지. 사용자 실창·에디터 종료 금지.

## 배경 (관제탑 실측)

- `44a6a328d`(8/22)가 `godot/scripts/stages/stage3/stage3_boss_skill_state.gd` 에서 1,514줄을 제거해
  상수들이 포커스드 오너로 흩어졌다. `godot/tests/stage3_map_port_smoke.gd` 는 5월·7월부터
  `Stage3BossSkillState.KUROMI_EAT_RELEASE_FRAMES`(466행)·`KUROMI_SPIT_SOUND_LEAD_FRAMES`(461·466행)·
  `TAIL_POINT_COUNT`(500행)·`TAIL_HIT_PRISM_MIN_COUNT`(505행)를 참조한다. 테스트 파일은 HEAD 와 동일(648행).
- `godot/tools/gd_warning_scan.gd` 는 `res://scripts`·`res://tests`·`res://tools` 를 모두 수집하고
  CI(`.github/workflows/godot-ci.yml` "Warning scan" 단계)는 `-Paths` 없이 전체 스캔을 돌린다.
  따라서 **HEAD 의 CI 는 스캔 단계에서 RED 이고 스모크 단계에 도달하지 못한다.** LFS 누락과 무관.
- 야간 러너는 워닝 스캔을 돌리지 않고, 8/31 야간은 당시 트리의 725행 이상 더티 버전을 실행했다.
  즉 야간 로그가 이 HEAD 결함을 12일간 가렸다.
- 관제탑 포커스 스캔(`run_warning_scan.ps1 -Paths tests/stage3_map_port_smoke.gd`) 재현: Parse Error 4건.

## 상수 오너 재지정표 (HEAD 기준)

| 옛 참조 (`Stage3BossSkillState.`) | 현재 오너 | 값 | 위치 |
|---|---|---|---|
| `KUROMI_EAT_RELEASE_FRAMES` | `Stage3KuromiEatingState.RELEASE_FRAMES` | 190.0 | `stage3_kuromi_eating_state.gd:15` |
| `KUROMI_SPIT_SOUND_LEAD_FRAMES` | `Stage3KuromiEatingState.SPIT_SOUND_LEAD_FRAMES` | 18.0 | `stage3_kuromi_eating_state.gd:16` |
| `TAIL_POINT_COUNT` | `Stage3TailWhipGeometry.TAIL_POINT_COUNT` (또는 `Stage3TailWhipState.POINT_COUNT`) | 24 | `stage3_tail_whip_geometry.gd:10` / `stage3_tail_whip_state.gd:21` |
| `TAIL_HIT_PRISM_MIN_COUNT` | `Stage3PrismBurstState.STRONG_MIN_COUNT` | 18 | `stage3_prism_burst_state.gd:8` |

값 동일성은 `git show 44a6a328d -- godot/scripts/stages/stage3/stage3_boss_skill_state.gd` 의 삭제 헝크
(`-const KUROMI_EAT_RELEASE_FRAMES := 190.0` 등)와 대조해 확인하고 보고에 적는다.

## 요구

1. 테스트의 4개 참조를 위 표의 오너로 재지정한다. 테스트 상단 preload 상수를 추가할 때 이름은
   `Stage3KuromiEatingState`·`Stage3TailWhipGeometry`(또는 `Stage3TailWhipState`)·`Stage3PrismBurstState` 로 맞춘다.
2. **호스트에 포워딩 상수 재추가 금지.** `tests/stage3_boss_skill_constant_ownership_smoke.gd` 가 호스트 상수를
   `STAGE_ID`·`BOSS_GAUGE_MAX`·`BOSS_GAUGE_GAIN_ON_HIT` 3개로 정확히 봉인한다. 이 스모크는 GREEN 유지.
3. 격리 트리에서 **전체 워닝 스캔(`run_warning_scan.ps1`, `-Paths` 없이)** 을 돌려 `res://tests` 하위의
   다른 파스 RED 를 전수 열거한다. 같은 유형(이관된 상수·함수 참조)은 같은 방식으로 수리하고, 유형이
   다르면(자산 부재·LFS 포인터·삭제된 생산 파일) 수리하지 말고 파일:행·원인 목록으로 보고한다.
4. `run_smoke_tests.ps1 -Tests res://tests/stage3_map_port_smoke.gd` 실행. 파스 통과 후 남는 실패는
   HEAD-RED 로 분류한다. 8/31 야간(더티 버전)에서는 스킬카드 아틀라스 치수 1건 + 툴팁 문구 4건이 있었다.
   - 툴팁/문구 씰 드리프트: 현행 생산 문자열이 수용된 것이면(카탈로그·로컬라이즈 커밋 이력으로 확인) 테스트를
     갱신하고, 생산 결함이면 보고만.
   - 자산 치수 실패: 먼저 `docs/untracked_reference_gap_audit.md` 의 미추적 공백 여부를 판정하고 보고.
5. `_verify_focused_owner_constants`(상수 오너십 스모크)에 위 4개 상수의 (오너, 이름, 값) 등재 여부를
   검토한다. 이미 있으면 "통과"로 명시, 없으면 추가한다(재발 방지 씰).

## 수용 기준

- 격리 트리 전체 워닝 스캔이 "emitted an error" 없이 종료(수리 불가 유형은 목록으로 분리 보고).
- `stage3_map_port_smoke` ok 마커, 또는 잔여 HEAD-RED 목록 + 원인 + 파일:행.
- 상수 오너십 스모크 GREEN, `run_headless_load_check.ps1` GREEN, `git diff --check` 0.
- CI/pre-push 목록 변경 없음(HEAD 350 유지). 본 트리 무접촉.

## 보고 형식

전/후 스캔 결과(오류 라인 발췌), 변경 diff 요약, 잔여 RED 분류표, 격리 후보 tip. 착지는 관제탑이 한다.
