# 지시문 회귀기준선 0903 배치 R3 — 리팩터 상태 브리프·경계 문서·소유권 ledger 갱신

- 발행: 관제탑 2026-09-03. 기준 HEAD `24d5633ff` 이후 최신 HEAD. HEAD 락스텝 350/350.
- 격리 워크트리: `D:\codex_tmp\bosspong_baseline_r3_<HEAD7>`
  (브랜치 `codex/baseline-r3-status-brief-ledger-20260903`).
- 금지: 본 트리 편집·통합·푸시. 사용자 실창·에디터 종료 금지.

## 배경 (관제탑 실측)

- `tests/refactor_status_brief_smoke.gd`(CI 미등재, 야간 전용)가 RED:
  - `docs/refactor_status_brief.md` Snapshot Delta 표가 2026-08-09 수치(1,816 / 1,604 / 1,537).
  - `docs/current_development_boundary.md:18` "The current worktree has 1816 GDScript modules".
  - `docs/godot_module_ownership_ledger.md` 에 `godot/scripts/lingpet/` 3파일 미등재(전부 tracked):
    `guardian_codex_discovery_recorder.gd`, `guardian_codex_store.gd`, `lingpet_guardian_star_presentation.gd`.
- 스모크는 워크트리 실측 카운트와 표를 대조한다. **HEAD 카운트**(관제탑 실측): scripts 1,983 / tests 1,690 /
  smokes 1,623. 본 트리 카운트(1,999 / 1,926 / 1,800)는 미추적 포함이라 쓰지 말 것.

## 요구

1. 격리 HEAD 트리에서 직접 재계수(`godot/scripts/**/*.gd`, `godot/tests/**/*.gd`, `godot/tests/*_smoke.gd`)해
   brief 표를 갱신한다. 열 이름 "Current (2026-09-03)", Delta 재계산. 관제탑 수치와 다르면 차이를 보고.
2. `docs/current_development_boundary.md` 의 모듈 수 문장을 같은 수치로 갱신한다(스모크가 문장을 봉인).
3. ledger 에 3파일을 등재한다. 기존 lingpet 항목 형식(경로 + 소유 범위 2~5줄 + 경계/호환 키) 그대로.
   소유 범위는 각 파일의 공개 함수·상태 키·저장 키에서 뽑는다. 추측으로 적지 말 것.
4. brief "Key movement" 절에 8/9 이후 HEAD 에 착지한 대형 이동을 3줄 이내로 추가한다.
   미커밋 작업(예: `commando_supply_drop_state.gd` 2,244→656, `defeat_chance_gems_continue_screen.gd` 1,483→516)은
   HEAD 가 아니므로 적지 않는다.
5. brief 에 한 줄 주석: 본 트리 야간에서는 미추적 테스트(현재 658)로 인해 이 스모크가 RED 로 남으며,
   격리 HEAD 트리와 CI 에서만 GREEN 이 기대값이다.

## 수용 기준

- `run_smoke_tests.ps1 -Tests res://tests/refactor_status_brief_smoke.gd` ok 마커.
- 문서 링크/문장을 봉인하는 형제 스모크(boundary·architecture 관련) GREEN. `git diff --check` 0.
- `tools/verify_agent_harness.ps1` 대상 파일을 건드리지 않았음을 확인해 명시(건드렸다면 실행 결과 첨부).

## 보고 형식

재계수 표, ledger 추가 항목 원문, 스모크 결과, 격리 후보 tip. 착지 직전 카운트가 달라지면 관제탑이 표를 재계수한다.
