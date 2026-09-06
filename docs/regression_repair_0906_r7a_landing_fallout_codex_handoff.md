# 지시문 R7-A — 관제탑 착지 후유증 4건 수리 (심볼 게이트 배선 복원 + A3b 씰 3종 + 오너 함수 1)

- 발행: 관제탑 2026-09-06. 기준 HEAD 는 발행 시점 최신(`836a807da` 이후). 락스텝은 **커밋본 기준 불변**.
- 금지: 본 트리 편집·통합·**푸시**. **격리 브랜치에 커밋하라.** 트리 위생 규칙(skip-smudge·캐시 복사 금지·lock 금지) 유지.
- 배타 측정 레인 플래그(`D:\tmp\stutter_audit_0902\LANE_BUSY.flag`)가 있으면 Godot 를 띄우는 게이트를 미루고 기다려라.

## 배경 — 9/6 클린 HEAD 전체 스모크(1,675건)에서 드러난 관제탑 착지 실수

증거: `docs/regression_run_0906_evidence/`. 아래 4건은 **HEAD 에서 RED 이고 원인이 착지 절차**다. 진성 회귀(R7-B)와 분리한다.

| # | 씰 | HEAD 증상 | 원인 |
|---|---|---|---|
| 1 | `committed_symbol_integrity_gate_smoke` | "pre-push must run the gate regression / production gate" | R5-F 수정1 `7501a5e7e` 가 넣은 `run_pre_push_checks.ps1`(+19)·`.github/workflows/godot-ci.yml`(+15) 게이트 배선을 **배치 E 착지 `8d25e5fe4`(9/4) 가 되돌렸다**(-33/+19). 두 파일 모두 HEAD 참조 0. 게이트는 지금 나이틀리에서만 돈다 |
| 2 | `stage2_boss_idle_sprite_smoke` | `Nonexistent function 'get_debug_pose_scale'` | A3b 착지 `a213a1b3d` 의 180줄 재작성 씰이 부르는 함수가 **HEAD 어디에도 없다**. 정의는 본 트리 WIP `stage2_boss_actor_renderer.gd:525`(A3c-battle 영역)뿐. 후보 트리에도 없었다 |
| 3 | `stage2_speed_defense_smoke` | "attack sheet should animate over 16 hit frames" | A3b 가 STAGE2 시트를 v10 4x2(8f) 로 바꿨는데 이 씰의 16프레임 기대가 남았다 |
| 4 | `battle_resources_boss_victory_result_specs_smoke` | 64f 승리 시트 경로 기대 | 같은 A3b 낡은 씰. 본 트리에 수정본이 더티로 있다(`git diff -- godot/tests/battle_resources_boss_victory_result_specs_smoke.gd` 참고, 그대로 채택 가능) |

## 요구

1. **게이트 배선 복원(#1).** `git show 7501a5e7e -- godot/tools/run_pre_push_checks.ps1 .github/workflows/godot-ci.yml` 의 헝크를 현재 HEAD 위에
   다시 얹어라(E 가 같은 자리를 고쳤으니 3-way 로, 되돌리지 말고 **둘 다 살려라**). 복원 후 `committed_symbol_integrity_gate_smoke` GREEN.
   pre-push 와 CI 는 락스텝 — 한쪽만 고치지 마라. `tools/verify_agent_harness.ps1` 통과.
2. **#2 오너 함수.** `get_debug_pose_scale(role, draw_size…)` 를 HEAD `stage2_boss_actor_renderer.gd` 에 **그 함수만** 넣어라(본 트리 WIP 의
   +179/-161 전체가 아니라 씰이 요구하는 최소 정의). WIP 정의가 다른 WIP 필드에 의존하면 의존 최소 집합을 보고하고 멈춰라(A3c-battle 로 넘긴다).
   대안으로 씰 쪽을 HEAD 렌더러 계약에 맞춰 줄이는 것도 허용 — 어느 쪽이든 **씰이 검증하는 것(포즈별 배율 동일성)이 살아야** 한다.
3. **#3·#4 씰 갱신.** v10 4x2 8f 계약(`victory_loot_phase_state.gd` 의 `BOSS_STAGE2_*` 상수, `battle_boss_sprite_paths.gd` STAGE2 경로)에 맞춰
   기대값을 바꿔라. 리터럴 기대 유지(소스 상수를 그대로 읽어 자기참조 씰로 만들지 말 것).
4. 각 씰 전/후 실행 로그(RED→GREEN), 변경 파일 워닝 스캔, `git diff --check`, 헤드리스 로드. 4개 씰 외 **신규 RED 0** 을 관련 오너 스모크
   (`stage2_*`, `defeat_continue_*`, `battle_resources_*`, `committed_symbol_*`) 로 보여라.
5. **격리 브랜치에 커밋하고 tip 을 보고하라.** 트리 크기(GB)도.

## 수용 기준

- 4개 씰 GREEN, 관련 오너 스모크 신규 RED 0, pre-push·CI 게이트 참조 복원(락스텝), 하네스 검증기 통과.

## 보고 형식

파일별 diff 요약 / 씰 4종 전후 로그 / 관련 오너 스모크 목록·결과 / 트리 크기 / 후보 tip.
