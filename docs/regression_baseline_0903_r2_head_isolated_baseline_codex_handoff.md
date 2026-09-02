# 지시문 회귀기준선 0903 배치 R2 — HEAD 격리 기준선 측정 (CI 관점, 코드 변경 0)

- 발행: 관제탑 2026-09-03. 기준 HEAD `24d5633ff` 이후 최신 HEAD. HEAD 락스텝 350/350.
- 격리 워크트리: `D:\codex_tmp\bosspong_baseline_r2_<HEAD7>` (`git worktree add --detach`,
  보고용 브랜치 `codex/baseline-r2-head-measurement-20260903`).
- 금지: 격리 트리에서도 **수리 금지**(측정 배치). 본 트리 편집·통합·푸시·`.godot` 쓰기 금지.
  사용자 실창·에디터 종료 금지.

## 목표

HEAD 를 CI 가 보는 그대로(추적 파일만, 미추적 없음) 격리 실행해 다음 3집합을 확정한다.

- **HEAD-RED**: 격리 HEAD 에서 실패.
- **더티 전용 RED**: 야간 0903(본 트리)에서만 실패, HEAD 에서는 통과.
- **더티가 가린 HEAD-RED**: HEAD 에서 실패하지만 야간에서는 통과/실행 안 됨(예: `stage3_map_port_smoke`).

## 전제 사실 (관제탑 실측)

- 야간 0903 은 본 트리(더티)를 읽었다. 04:13 시점 1,440/1,800 진행, FAILED 212, HEAD CI 목록(350) 겹침 32.
  겹침 중 최소 13건은 더티 생산 의존 preload 또는 더티 테스트, perk_fusion 계열 8건은 더티
  `perk_fusion_byproduct_catalog.gd`·`perk_fusion_result_builder.gd` 경유 가능. 따라서 HEAD 수치는 이 배치 전에는 미지.
- HEAD 스모크 수는 1,623 (워크트리 1,800 중 177 미추적). HEAD 스크립트 1,983 / 테스트 1,690.
- R1 이 착지하기 전이면 전체 워닝 스캔은 `tests/stage3_map_port_smoke.gd` 파스 RED 다. 기록만 하고 진행한다.
- 이전 사례: `cda444a33` 시절 씰 상수가 더티 파일에만 있어 fresh checkout 이 CI 237 전체를 죽였다
  (`docs/untracked_reference_gap_audit.md`). 격리 트리 RED 는 "커밋본 의심"이 기본 해석이다.

## 절차

1. 워크트리 생성 후 **LFS 스머지 확인**: `scoreboard_overlay_victory_renderer.gd:8,11` 의 preload 대상 PNG 와
   대표 자산 3개의 헤더 4바이트가 `89 50 4E 47` 인지. 포인터 텍스트(`version https://git-lfs`)면 측정 무효로
   보고하고 중단.
2. `.godot` 준비는 기존 Codex 격리 관행(격리 경로에서 headless import, 또는 본 트리 `.godot` 복사)을 따르고
   어느 방법을 썼는지·소요 시간을 기록한다. 본 트리 `.godot` 는 읽기만.
3. `godot/tools/run_pre_push_checks.ps1 -Mode full` 1회 = 헤드리스 로드 + 전체 워닝 스캔 + 포커스드 350.
   단계별 PASS/FAIL 을 기록한다. 스캔 RED 로 스모크 단계가 실행되지 않으면
   `run_smoke_tests.ps1 -Tests <350 개 res:// 전체 경로>` 로 350 개별 결과를 따로 확보한다.
4. `run_smoke_tests.ps1`(`-Tests` 없이) 전체 1,623 실행. 테스트별 PASS/FAIL + 첫 오류 라인 + 소요 시간을
   CSV 로 남긴다. 로그 경로는 PID/타임스탬프 고유, BelowNormal 은 래퍼가 보장한다.
   1,623 전수 완료 전에 중단되면 INCOMPLETE 와 마지막 테스트를 명시한다.
5. 야간 0903 로그 `%LOCALAPPDATA%\LingpiaNightlySmoke\nightly_smoke_20260903_030001.log`(UTF-16LE)의
   `FAILED: res://tests/...` 집합과 교차해 3집합을 만든다. 야간이 아직 완료 전이면 04:13 시점 집합(212건)과
   완료 후 집합 둘 다 적는다.
6. HEAD-RED 를 첫 오류 라인 기준으로 버킷 분류: 파스/컴파일, 자산 부재(미추적 공백 / LFS / 삭제된 생산 파일),
   씰 문구 드리프트, 동작 회귀, 타임아웃/크래시(exit `-1073741205`). 버킷별 건수와 대표 1건의 파일:행.

## 산출물

격리 브랜치에 `docs/regression_baseline_0903_head_measurement_report.md`:
HEAD 해시·워크트리 준비 방식·LFS 확인·단계별 결과·350 결과·1,623 결과·3집합·버킷표·CSV 경로.

## 수용 기준

- 3집합 계수 검증: `|HEAD-RED| + |더티 전용| + |가린 HEAD-RED|` 가 `|야간 실패 ∪ HEAD 실패|` 와 일치.
- 1,623 전수 실행 완료(또는 INCOMPLETE 명시). 코드 diff 0(보고서 파일만).
- 본 트리 무접촉.

## 병행

R1·R3·R4 와 동시 가능. R1 착지 후 재측정은 관제탑이 스캔 단계만 다시 돌린다.
