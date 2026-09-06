# 지시문 N1 — 나이틀리 스냅샷 백킹 고유 이름 + 이전 백킹 제거 best-effort (삭제 대기 핸들 재발 차단)

- 발행: 관제탑 2026-09-06. 기준 HEAD 는 발행 시점 최신(`6eda3b726`). 락스텝은 **커밋본 기준 불변**.
- 금지: 본 트리 편집·통합·**푸시**. **격리 브랜치에 커밋하라.** 트리 위생 규칙(skip-smudge·캐시 복사 금지·lock 금지) 유지.
- **주의:** 15:11 부터 수동 나이틀리가 실행 중이다(백킹 `D:\LingpiaNightlySmoke\snapshot`, 메타데이터
  `.git/worktrees/snapshot`). 이 두 경로와 `%LOCALAPPDATA%\LingpiaNightlySmoke` 정션·로그를 **건드리지 마라.**
  검증 실행은 별도 루트로 한다(요구 5).

## 원인 (관제탑 확정 9/6)

| 사실 | 근거 |
|---|---|
| 9/5·9/6 03:00 나이틀리가 `STAGE=snapshot` 에서 실패 | `LAST_RESULT.txt`·로그. `git worktree remove --force` 가 `.git/worktrees/snapshot` 을 못 지워 throw (`run_nightly_smoke.ps1:385`) |
| 그 폴더는 STATUS_DELETE_PENDING | D: 는 exFAT(ACL 없음). VS Code 확장 호스트·OpenAI Codex 앱(`ChatGPT.exe`)이 핸들 보유. 읽기 전용 진단 `.tmp/diagnose_worktree_delete_pending_READONLY.ps1` |
| VS Code 재시작으로 유령 52개 해소 → 15:11 수동 실행은 snapshot 통과 | `verify_worktree_acl_USER.ps1` VERIFY=PASS, 자식 86→40 |
| **새 snapshot 생성 직후 같은 두 프로세스가 핸들을 다시 잡았다** | Code 34320, ChatGPT 40356 — 재발 확정. 내일 03:00 은 다시 막힐 가능성이 높다 |

스크립트는 이미 **논리 경로(정션) → 백킹** 구조다(`Reset-NightlySnapshot`, `:222-`). 문제는 백킹 이름이
고정 `"snapshot"`(`:551`)이라 메타데이터 `.git/worktrees/snapshot` 도 고정이고, 그 유령이 다음 실행의 `remove`
와 `add` 를 모두 막는다는 것뿐이다. 이름을 실행별로 바꾸면 유령은 **지나간 실행의 것**이 되어 새 실행을 막지 못한다.

## 요구

1. **백킹 고유화.** `run_nightly_smoke.ps1:551` `Join-Path $snapshotStorageRoot "snapshot"` →
   `"snapshot_" + $stamp` (`:437` 로그 파일명 `nightly_smoke_{0}.log` 에 쓰는 그 `$stamp`). 캐시 백킹
   `snapshot.godot-cache` 와 논리 정션 `<LOCALAPPDATA>\LingpiaNightlySmoke\snapshot` 은 **고정 유지**
   (`Assert-NightlySnapshotPath` 계약 불변).
2. **이전 백킹 정리 best-effort.** `Reset-NightlySnapshot` 에서
   - (a) 정션 대상(이전 백킹)의 `.godot` 를 캐시 백킹으로 이관하는 기존 로직은 그대로 (`:317-` 계열).
   - (b) `git worktree list --porcelain` 에서 `$snapshotStorageRoot\snapshot*` 아래 등록된 **모든** 경로에
     `worktree remove --force` 를 시도한다. 실패해도 **throw 하지 말고** `WARN snapshot-stale: <path> exit=<code>`
     를 로그에 남기고 계속한다. 마지막에 `git worktree prune` 을 best-effort 로 건다.
   - (c) `"Unregistered nightly snapshot storage requires manual inspection"` throw 는 **정확히 옛 이름
     `snapshot`** 인 미등록 폴더에만 남긴다. `snapshot_*` 잔존은 WARN + 계속.
   - (d) 누적 방지: 정리에 실패해 남은 `snapshot_*` 백킹이 3개를 넘으면 오래된 것부터 폴더 강제 삭제를 시도하고
     결과를 WARN 으로 남긴다(실패해도 계속).
3. **검증용 파라미터.** `-SnapshotRoot`·`-SnapshotStorageRoot`(기본값=현재 하드코딩 값)를 추가해 씰과 검증 실행이
   실제 루트를 건드리지 않게 한다. 기본값 경로에서 기존 동작이 바뀌지 않음을 diff 로 보여라.
4. **씰(PowerShell, `godot/tools/tests/` 신설 가능).** 임시 리포(`git init` + 커밋 1개)와 임시 루트를 쓴다.
   - A(정방향): 이전 실행의 `.git/worktrees/<백킹이름>` 안 파일 핸들을 테스트가 열어 둔 채 새 실행을 돌린다 →
     `STAGE=snapshot` 을 지나 다음 단계(`snapshot-cache` 이상)에 도달하면 GREEN. 로그에 `WARN snapshot-stale` 1건.
   - B(반증): 같은 핸들 상황에서 백킹 이름을 고정으로 되돌린 경로(토글 또는 임시 패치)로 돌리면 `STAGE=snapshot`
     실패가 **재현**돼야 한다. 재현 안 되면 씰 A 는 공허 GREEN 이다(GRT-040).
   - 실제 스모크는 `-SmokeSubset` 로 1개만 돌려 시간을 막는다.
5. **실제 1회 실행.** 별도 루트(요구 3)로 `-SmokeSubset` 1개 실행 → `Snapshot: path=… storage_backing=…snapshot_<스탬프>
   reimport_cache=…` 줄과 `STAGE=complete` 도달 로그. 캐시 재사용(`retained`/`migrated`)이 유지되는지 그 줄로 보여라.
6. 표준 게이트: 구문 검사(`powershell -NoProfile -Command "[scriptblock]::Create((Get-Content -Raw <파일>))"` 또는
   `PSParser::Tokenize` 오류 0), `git diff --check`, 그리고 `tools/verify_agent_harness.ps1`(이 스크립트는 하네스
   CI 목록에 있다. 검증기는 `nightly_smoke_result_policy` 도트소싱과 `Get-NightlyCombinedExitCode` 호출 잔존만 본다). `.gd` 무접촉이면 워닝 스캔 생략 가능.

## 수용 기준

- 이전 백킹 메타데이터가 삭제 대기여도 새 실행이 `STAGE=snapshot` 을 통과한다(씰 A GREEN, 씰 B RED 재현).
- 캐시 백킹 이관 경로가 살아 있다(요구 5 로그).
- 기본값 경로 동작 불변(요구 3 diff), 15:11 나이틀리·그 경로 무접촉.
- 스케줄 태스크(`LingpiaNightlySmoke`, 03:00) 재등록은 **불필요**해야 한다. 필요하면 이유를 보고하고 실행하지 마라.

## 보고 형식

diff 목록 / 씰 A·B 로그(핸들 보유 프로세스와 `WARN snapshot-stale` 줄 포함) / 실제 1회 실행 로그(Snapshot 줄·STAGE 전이)
/ 실행 후 `git worktree list` 와 `D:\LingpiaNightlySmoke\` 목록 / 트리 크기(GB) / 후보 tip.
