# HEAD 전체 검사 (03:00 야간 검사 대체)

2026-09-28 사용자 결정("야간 주간 구분 없애기")으로 도입했다. 커밋된 HEAD 의 `*_smoke.gd` 전체를
시각이 아니라 조건으로 돌린다. CI·pre-push 의 집중 목록(약 680개)이 다루지 않는 나머지 약 1,320개는
이 검사가 아니면 아무도 돌리지 않는다.

## 왜 바꿨나

옛 야간 러너(`godot/tools/run_nightly_smoke.ps1 -Source snapshot`)는 9/8~9/28 21번 연속으로 테스트 단계에
닿지 못했다. 실패는 테스트가 아니라 준비 단계였다.

- 매번 HEAD 를 새로 체크아웃했다(24,512개, exFAT USB 디스크에서 57분).
- 임포트 캐시를 파일마다 SHA256 으로 양쪽 비교했다(분당 약 30개, 약 12,000개면 7시간).
- 그 과정을 지키는 저장 공간 자체 검사(22분)가 매번 돌았다.
- 새벽도 조용하지 않다. 9/28 야간이 돌던 03:00~05:17 사이에만 커밋 8개(그중 그림 자산 5개)가 들어왔다.

## 어떻게 도나

`godot/tools/run_head_full_check.ps1` 한 파일이 판단과 실행을 모두 한다.

1. 전용 HEAD 사본 `D:/LingpiaHeadCheck/head` (git 연결 워크트리) 를 현재 HEAD 로 옮긴다. 바뀐 파일만 다시 쓴다.
2. 사본에 없는 임포트 산출물을 본 트리 캐시에서 복사한다. `.import` 파일이 본 트리와 같을 때만(줄바꿈 무시) 복사하고,
   해시는 뜨지 않는다. 본 트리 WIP 로 설정이 다른 자산은 복사하지 않는다.
3. 사본에서 `--headless --import` 를 돌린다. Godot 가 원본·산출물 md5 를 확인해 낡거나 빠진 자산만 다시 가져온다.
   사본은 자기 `.godot` 를 쓰므로 본 트리 에디터와 부딪히지 않는다.
4. 사본의 커밋된 도구로 헤드리스 로드 검사를 돌린다.
5. 진입 로딩 예산을 잰다(`run_entry_loading_budget.ps1`, 헤드리스 3회, 5~15분). 보고 전용이라 RED 여도
   스모크 판정은 바뀌지 않는다. 기준과 판정은 [진입 로딩 예산](entry_loading_budget.md)이 정한다.
6. 전체 스모크를 돌린다.
7. 커밋된 기호 무결성(`-Full`)을 돌린다. 실패해도 스모크 판정을 가리지 않는다.

`APPDATA` 는 실행마다 새 폴더(`D:/LingpiaHeadCheck/appdata`)로 격리한다. HEAD 의 스모크 실행기는 사용자 데이터를
격리하지 않으므로, 이게 없으면 스모크 2,000개가 플레이어 저장·에디터 설정 폴더에 쓴다.
옛 야간의 export 단계와 P1 성능 측정은 포함하지 않는다(별도 레인). 성능 쪽은 5번의 진입 로딩 예산만 잰다.

## 언제 도나

예약 작업 `LingpiaHeadCheck` 가 30분마다 `-IfNeeded` 로 부른다. 러너는 다음일 때만 시작한다.

- 마지막 판정 이후 HEAD 가 바뀌었다.
- 측정 전용 레인 깃발(`D:/tmp/stutter_audit_0902/LANE_BUSY.flag`, 4시간 이내)이 없다.
- 게임을 플레이 중이 아니다. 단 마지막 판정이 24시간보다 오래됐으면 플레이 중에도 BelowNormal 로 돈다.
- 판정 없이 끝난 시도(사본 갱신 실패·중단 등)는 같은 HEAD 로 2시간 뒤 다시 시도한다.

한 번에 약 3시간이고, 파일 잠금으로 동시에 하나만 돈다. 예약 작업은 `conhost --headless` 로 띄워 창이 뜨지 않는다.
옛 03:00 작업 `LingpiaNightlySmoke` 은 꺼 두었다(`Enable-ScheduledTask -TaskName LingpiaNightlySmoke` 로 되살릴 수 있다).

## 결과

전부 `%LOCALAPPDATA%\LingpiaNightlySmoke\` 에 쓴다(옛 야간과 같은 위치).

| 파일 | 내용 |
|---|---|
| `LAST_RESULT.txt` | 최신 한 줄. 옛 야간 형식 뒤에 `\| CHECK=head-full SMOKE_PASS= SMOKE_FAIL= SMOKE_TOTAL= NEW_RED= RECOVERED= LOAD= INVENTORY= SYMBOL= IMPORT= SEEDED= ENTRY_LOADING=` |
| `HEAD_CHECK_HISTORY.txt` | 끝난 검사마다 한 줄 |
| `ENTRY_LOADING_HISTORY.jsonl` | HEAD 마다 진입 로딩 측정 한 줄(지표 중앙값, 회차, 상위 원인 단계) |
| `entry_loading_runs\<시각>\` | 진입 로딩 회차별 원본(`leg<n>\loading.json`·`godot.log`·`leg.json`, `summary.json`). 러너가 최근 8개만 남긴다 |
| `head_check_<시각>.log` | 전체 로그(진행 중에도 계속 쓰인다) |
| `head_check_<시각>.red.txt` | `RED` 목록과 직전 판정 대비 `NEW`·`RECOVERED` |
| `HEAD_CHECK_LAST_FAILED.txt` | 다음 비교의 기준이 되는 직전 판정 RED 목록 |
| `head_check_trigger.log` | 30분마다의 판단(run/skip 과 이유) |
| `head_check_state.json` | 마지막 판정·시도 기록 |

`RESULT` 는 PASS / FAIL / BLOCKED(측정 레인에 막힘, 판정 아님) / INCOMPLETE(진행 중이거나 중간에 끊김).
`STAGE` 는 스모크가 실패하면 `smoke`, 아니면 처음 실패한 단계(`load`, `import`, `inventory`, `symbol-integrity`, `mirror`, `cache-seed`).
`ENTRY_LOADING` 은 GREEN / WARN / RED / UNBUDGETED(상한 미승인) / INCOMPLETE / SKIP(사본에 측정기가 없는 옛 HEAD) 이고,
`RESULT` 에는 들어가지 않는다.

## 운영

```powershell
# 설치(옛 03:00 작업도 끈다) / 제거
powershell -ExecutionPolicy Bypass -File godot\tools\install_head_full_check_task.ps1
powershell -ExecutionPolicy Bypass -File godot\tools\install_head_full_check_task.ps1 -Uninstall
# 지금 바로(조건 판단 포함)
Start-ScheduledTask -TaskName LingpiaHeadCheck
# 판단만 보기 / 캐시 복사 계획만 보기
powershell -ExecutionPolicy Bypass -File godot\tools\run_head_full_check.ps1 -IfNeeded -DryRun
powershell -ExecutionPolicy Bypass -File godot\tools\run_head_full_check.ps1 -DryRun
# 러너 봉인(git·Godot 없이 판단표·잠금·RED 비교·캐시 계획)
powershell -ExecutionPolicy Bypass -File godot\tools\tests\verify_head_full_check.ps1
```

## 안전 규칙

- 본 트리는 건드리지 않는다. 인덱스·HEAD·파일·캐시에 쓰지 않고 본 트리 캐시는 읽기만 한다.
- 사본은 러너만 쓴다. `D:/LingpiaHeadCheck/OWNER.txt` 가 이 저장소를 가리키고, git 이 이 저장소의 워크트리로
  등록해 두었고, 본 트리 밖일 때만 사본에서 `checkout --force` 를 한다. 사본에서 작업하거나 커밋하지 않는다.
- 사본에서 Godot 는 한 번에 하나만 돈다(같은 `.godot` 를 두 프로세스가 쓰면 캐시가 깨진다).
- 사본을 새로 만들어야 하면 폴더와 `OWNER.txt` 를 치우고 러너를 돌리면 된다. 러너가 `git worktree add` 로 만들고
  표식을 다시 쓴다(첫 체크아웃은 약 1시간).
- 9/28 도입 때는 옛 야간이 만든 스냅샷을 `git worktree move` 로 옮겨 사본으로 썼다(git 관리 이름은 `snapshot_20260928_030001`).
