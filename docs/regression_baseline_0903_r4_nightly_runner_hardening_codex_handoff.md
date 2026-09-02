# 지시문 회귀기준선 0903 배치 R4 — 야간 러너 강화 (테스트별 timeout·INCOMPLETE 기록·지문·스냅샷 모드)

- 발행: 관제탑 2026-09-03. 기준 HEAD `24d5633ff` 이후 최신 HEAD. HEAD 락스텝 350/350.
- 격리 워크트리: `D:\codex_tmp\bosspong_baseline_r4_<HEAD7>`
  (브랜치 `codex/baseline-r4-nightly-runner-hardening-20260903`).
- 금지: 본 트리 편집·통합·푸시. **예약 작업 `LingpiaNightlySmoke` 변경·재등록 금지**(명령만 보고).
  사용자 실창·에디터 종료 금지.

## 배경 (관제탑 실측)

- `godot/tools/run_smoke_tests.ps1`·`run_nightly_smoke.ps1` 모두 테스트별 timeout 없음.
  예약 작업 ExecutionTimeLimit 은 PT3H. 정체된 테스트 하나가 3시간을 먹으면 LAST_RESULT.txt 는 갱신되지 않는다.
- 8/23·9/1·9/2·9/3 네 번이 INCOMPLETE(9/1·9/2 는 exit `-1073741205` 크래시). LAST_RESULT.txt 는 8/31 값에 고정.
  8/1~8/11 열 번은 150~420초에 스위트 진입 전 실패(실패 0건)라 완료 FAIL 과 구분되지 않는다.
- 로그 헤더에 HEAD 해시·브랜치·더티 지문이 없어 어느 트리 상태의 결과인지 알 수 없다.
- 러너는 라이브 더티 트리를 읽는다(추적 변경 1,047 + 미추적 3,728). 같은 실행 안에서도 상태가 바뀔 수 있다.

## 요구

1. **테스트별 timeout** (`run_smoke_tests.ps1`): `-PerTestTimeoutSec`(기본 300). 초과 시 Godot 프로세스 트리를
   종료하고 `"<path> timed out after Ns"` 로 FAIL 분류. 기존 출력 계약(`==> res://…` 헤더, `FAILED:` 줄,
   `Smoke summary: PASS= FAIL= TOTAL=`, ok 마커·직렬 오류·leak 게이트 판정)은 그대로.
   `tools/verify_smoke_runner_classifier.ps1` 에 타임아웃 fixture 레그를 추가한다
   (`tests/fixtures/` 하위 무한 대기 스크립트, 5초 timeout 으로 RED 를 확인하는 반증 레그 포함).
2. **INCOMPLETE/ABORTED 기록** (`run_nightly_smoke.ps1`): 시작 직후 LAST_RESULT.txt 에 `RESULT=INCOMPLETE` 를
   먼저 쓰고 `finally` 에서 최종값으로 교체. 크래시·킬로 `finally` 가 못 돌면 다음 실행이 이전 INCOMPLETE 를
   `RESULT=ABORTED` 로 승격해 별도 파일(`LAST_ABORTED.txt`)에 남긴다. PASS 일 때만 `LAST_SUCCESS.txt` 기록.
   스위트 진입 전 실패(로드 체크 실패)는 `RESULT=FAIL STAGE=load` 로 단계를 적는다.
   `nightly_smoke_result_policy.ps1`·`verify_nightly_smoke_status.ps1` 를 락스텝 갱신(pre-push 회귀 도구).
3. **지문 헤더**: HEAD 해시·브랜치·`git diff --stat | tail -1`·`git status --porcelain -uall` 계수(추적/미추적)·
   정렬 목록의 SHA-256·시작 시각. 이 트리에서 status 는 분 단위이므로 타임아웃 600초, 실패 시
   `fingerprint=unavailable` 폴백. 헤더 생성이 러너 본체를 막지 않게 한다.
4. **스냅샷 모드**: `-Source live|snapshot`(기본 `snapshot`). snapshot 은 실행 시점 HEAD 를
   `%LOCALAPPDATA%\LingpiaNightlySmoke\snapshot` 에 `git worktree add --detach` 로 고정하고(이전 스냅샷은
   `git worktree remove --force` 후 재생성), 그 경로에서 로드 체크·스모크를 돌린다. `.godot` 캐시는 스냅샷
   경로에 유지하고 재임포트 비용을 헤더에 기록한다. 미추적 자산 공백으로 인한 RED 는 CI 관점 신호로
   수용하되 헤더 `source=snapshot` 로 표기. `live` 는 현행 동작.
5. `install_nightly_smoke_task.ps1`: `-Source` 를 전달하고 ExecutionTimeLimit 을 명시(기본 PT3H 유지).
   재등록 명령 1줄을 보고에 적는다(실행은 관제탑/사용자).
6. 소규모 실행 검증용으로 `run_nightly_smoke.ps1` 에 `-SmokeSubset <res:// 목록>` 을 추가한다(기본 전체).

## 수용 기준

- `verify_smoke_runner_classifier.ps1`·`verify_nightly_smoke_status.ps1` GREEN, 타임아웃 반증 레그 RED→GREEN.
- 격리 트리에서 `run_nightly_smoke.ps1 -Source snapshot -LogDir <임시> -SmokeSubset <3개>` 실행:
  헤더 지문, INCOMPLETE→최종 교체, LAST_SUCCESS 기록, 스냅샷 워크트리 생성·교체 확인.
  같은 명령의 `-Source live` 도 1회.
- 경고 스캔(`-Paths` 터치 파일), `run_headless_load_check.ps1`, `git diff --check` 0, 락스텝 동수.
- 본 트리 `.godot`·예약 작업 무접촉.

## 보고 형식

변경 파일·파라미터 표, 소규모 실행 로그 헤더 발췌 2종(snapshot/live), 재등록 명령 1줄, 격리 후보 tip.
