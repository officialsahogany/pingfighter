# 배치 N1 검증 기록

- 기준: `b13911a97fb20f962f0ef096c914c9474fbeb0ef`.
- 후보 브랜치: `codex/batch-n1-0906`.
- 구현 검증 커밋: `644a76dd80898a79a669c15df2fe54116a3d16c0` (이후 보고서만 갱신).
- 후보 트리: `D:\main\bosspong-n1-0906`, 파일 길이 합계 2.478 GiB (캐시 복사 없음, skip-smudge, worktree lock 없음).
- 착지/푸시/스케줄 태스크 재등록은 수행하지 않음.

## 변경

1. `godot/tools/run_nightly_smoke.ps1`: 로그와 같은 `$stamp`를 백킹 이름
   `snapshot_<stamp>`에 사용. 등록된 지정 저장 루트의 직계 `snapshot*` 백킹을
   모두 제거 시도하며, 실패는 `WARN snapshot-stale: <path> exit=<code>`로 기록.
   캐시 백킹 제외, prune best-effort, `snapshot_*` 잔존이 3개 초과하면 오래된
   초과분 강제 삭제를 시도하고 성공/실패를 WARN으로 기록. 재귀 삭제는 절대경로와
   부모 경계를 검사하고 junction을 따라가지 않는다. `snapshot*` 이름의 소스
   저장소 자체는 정리 대상에서 제외하고, 소스와 겹치는 논리 경로/캐시 백킹 및
   서로 동일한 백킹 경로는 이관/삭제 전에 거부한다.
2. `godot/tools/tests/verify_nightly_snapshot_unique_backing.ps1`: 임시 리포/루트에서
   실제 Git과 실제 열린 파일 핸들로 A/B를 실행하고, 캐시 내용 보존·다중 백킹 정리·
   잔존 폴더 삭제 성공/실패·레거시 보호/이관·미등록 버전 백킹을 검증.
3. 이 검증 기록. `.gd`, CI/pre-push 목록은 변경하지 않음.

## 기본 경로 계약

| 값 | 기존 | 후보 기본값 |
|---|---|---|
| 논리 부모 | `%LOCALAPPDATA%\LingpiaNightlySmoke` | 동일, `-SnapshotRoot` 미지정 시 |
| 논리 정션 | 위 부모의 `snapshot` | 동일 (`Assert-NightlySnapshotPath` 무변경) |
| 저장 부모 | 저장소 드라이브의 `LingpiaNightlySmoke` | 동일, `-SnapshotStorageRoot` 미지정 시 |
| 캐시 백킹 | 저장 부모의 `snapshot.godot-cache` | 동일 |
| 실행 백킹 | 저장 부모의 `snapshot` | `snapshot_` + 로그 이름에 사용한 `$stamp` |

기존 `.godot` 이관 본문은 유지했다. 두 새 파라미터를 지정하지 않는 예약 작업의
호출 형식은 그대로이므로 예약 작업 재등록은 불필요하다. 새 파라미터는 기존
파라미터 뒤에 추가하여 기존 위치 인자 순서도 유지했다.

## A/B 증거

최종 씰 실행 콘솔: `C:\Users\woduq\AppData\Local\Temp\n1-source-boundary-green.log`.
루트: `C:\Users\woduq\AppData\Local\Temp\nightly-n1-seal-a1eae29ec8074970b1d5bdd733ebba08`.
보유 프로세스는 테스트 `powershell`, PID **37504**. 각 리포의
`.git/worktrees/<기존 백킹>/gitdir`를 `FileShare.ReadWrite` (Delete 공유 없음)로
열고 자식 나이틀리 프로세스 종료까지 유지했다. 핸들은 `finally`에서 닫았다.

```text
A: WARN snapshot-stale: .../A/storage/snapshot_20000101_000000 exit=255
A: storage_backing=...\A\storage\snapshot_20260906_235201 reimport_cache=retained
A: RESULT=FAIL STAGE=snapshot-cache EXIT=1
B: WARN snapshot-stale: .../B/storage/snapshot exit=255
B: RESULT=FAIL STAGE=snapshot EXIT=1
cleanup and legacy migration: ok
source repository boundary: ok
nightly snapshot unique backing: ok (A GREEN / B RED reproduced)
```

씰 래퍼 종료 코드는 **0**. A의 자식 종료 1은 다음 생산 단계인 `snapshot-cache`의
의도적 경계 예외 `N1_SEAL_REACHED_SNAPSHOT_CACHE`다. Godot은 A/B에서 실행하지 않는다.
B는 백킹 이름 식 **한 곳만** 고정 이름으로 되돌린 임시 복사본이며,
`git worktree add failed`로 `snapshot` 단계에서 실패해야 씰이 통과한다.
캐시 sentinel의 실제 내용도 새 백킹에서 확인한다.

추가 정리 씰은 등록 백킹 2개(`snapshot_registered1`, `snapshot-registered2`) 모두
제거, 미등록 잔존 5개 중 가장 오래된 첫 폴더 제거, 두 번째 잠긴 폴더의 삭제 실패
WARN과 계속 진행, 최신 3개 보존을 확인했다. 미등록 정확한 `snapshot` 폴더는
검사 예외와 원본 보존을 확인했고, 레거시 논리 경로의 캐시는 `migrated`로 이관됐다.

경로 파라미터 경계도 실제 임시 저장소로 반증했다. 저장 부모 아래 소스 저장소를
`snapshot_source`로 만들고 잔존 백킹 4개보다 오래된 시각을 주면, 보호 전에는
소스 자체가 누적 정리에 포함되어 `SEAL FAIL: Cleanup deleted its source repository`
(종료 1)가 재현됐다. 로그는
`C:\Users\woduq\AppData\Local\Temp\n1-source-boundary-red.log`다.
최종 후보는 소스를 등록 백킹/잔존 목록에서 제외해 새 스냅샷 생성을 완료하며,
소스와 겹친 캐시 백킹 및 소스 내부 논리 경로는 이관 전에 거부한다. 보강 후
전체 PowerShell 씰 종료 0과 `source repository boundary: ok`를 확인했다.

재실행 (junction을 지원하는 NTFS 임시 루트 필요):

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File godot/tools/tests/verify_nightly_snapshot_unique_backing.ps1
```

## 실제 실행 및 표준 게이트

N1 정방향/반증과 하네스는 통과했으나, 실제 실행은 에셋/임포트가 없는
격리 환경의 `STAGE=load`에서 실패했다. **요구 5의 `STAGE=complete` 미충족으로
전체 수용은 미완료**다. 실제 실행은 Git 메타데이터까지 별도인 shared clone
`C:\Users\woduq\AppData\Local\Temp\n1-0906-real\source`에서 수행한다.
이 clone은 원본 Git 객체만 읽고 자기 worktree 등록/정리 메타데이터를 쓴다.
소스는 no-checkout으로 만든 진입용 clone이며, 생산 스크립트와 의존 PowerShell
파일만 준비했다. 최종 재시도는 구현 커밋 `644a76dd8` 전체를 skip-smudge로 전개했다.
캐시 복사를 막기 위해 엔진 임포트 캐시는 준비하지 않았고, 고정 캐시 백킹에는
내용 보존 확인용 sentinel만 만들었다. `retained`가 실제 엔진 임포트의 재사용까지
증명하는 것으로 해석하지 않는다.

- 첫 실제 실행은 긴 임시 백킹 경로에서 `Filename too long`으로 worktree add가
  종료 128을 반환했다. 환경 오류 로그는 위 별도 루트의 `logs` 및
  `D:\tmp\n1-0906-dev\real-console.log`에 보존했다. 짧은 루트로 재시도한다.
- 재시도 로그: `C:\Users\woduq\AppData\Local\Temp\n1-0906-real\logs-short`.
- 콘솔: `D:\tmp\n1-0906-dev\real-short-console.log`.
- `-SnapshotRoot C:\n1l`, `-SnapshotStorageRoot C:\n1b`.
  독립 clone에만 `core.longpaths=true`도 설정했다.
- `-SmokeSubset res://tests/boss_slow_tiers_smoke.gd` (1개).
- PowerShell 구문: 변경한 두 `.ps1` 오류 0.
- `git diff --check`: 종료 0.
- 하네스: 첫 시도의 `measurement lane is busy`는 **대기**로 분류했다.
  플래그 `D:\tmp\stutter_audit_0902\LANE_BUSY.flag`가 없어진 것을 확인하고
  9/7 00:49 재시도, 종료 **0**, `agent harness verification: ok`.
  로그: `D:\tmp\n1-0906-dev\harness-retry-1.log`.
- `.gd` 무접촉으로 warning scan 생략. 비주얼/런타임 렌더 변경 없음.

짧은 경로 재시도의 생산 스냅샷 경로는 통과했다:

```text
Snapshot: path=C:\n1l\snapshot head=b13911a97fb20f962f0ef096c914c9474fbeb0ef storage_backing=C:\n1b\snapshot_20260906_211753 reimport_cache=retained cache_path=C:\n1b\snapshot_20260906_211753\.godot prepare_elapsed=346s
Snapshot cache: scanned=2370 compatible=0 copied=0 invalidated=0 reimport_seed_elapsed=9s
STAGE=symbol-integrity
```

실제 생성된 스냅샷의 cache sentinel 내용 보존을 확인했다. 이어진 커밋 심볼 검사도
`measurement lane is busy`로 차단됐다 (`STAGE=symbol-integrity`, 원시 종료 1,
elapsed=593s). 사용자 공통 지시에 따라 이는 **대기**로 분류하며 플래그 해제 뒤
같은 별도 루트와 스모크 1개로 다시 실행했다.

### 측정 플래그 해제 후 최종 실제 실행 (9/7 00:49)

콘솔: `D:\tmp\n1-0906-dev\real-retry-1.log`.
생산 로그:
`C:\Users\woduq\AppData\Local\Temp\n1-0906-real\logs-short\nightly_smoke_20260907_004907.log`.

```text
Snapshot: path=C:\n1l\snapshot head=644a76dd80898a79a669c15df2fe54116a3d16c0 storage_backing=C:\n1b\snapshot_20260907_004907 reimport_cache=retained cache_path=C:\n1b\snapshot_20260907_004907\.godot prepare_elapsed=163s
Snapshot cache: scanned=2370 compatible=0 copied=0 invalidated=0 reimport_seed_elapsed=12s
Committed symbol integrity summary: diagnostics=17 parse=6 sidecar=11 affected_files=6 allowed=17 drift=0 new=0 bulk_warnings=0
Committed symbol integrity gate passed.
[ApplicationQuitCoordinator] graceful headless shutdown complete
--- headless load check: FAIL (Godot headless load check emitted an error despite exit code 0) ---
RESULT=FAIL STAGE=load EXIT=1 ELAPSED=602s
```

단계는 `snapshot → snapshot-cache → symbol-integrity(PASS) → load(FAIL)`.
래퍼 실제 종료 **1**. 스모크 1개를 지정했지만 선행 로드 실패로 실행되지 않았고,
`STAGE=complete`도 도달하지 않았다. 이번 결과는 측정 대기가 아닌 환경 RED다.

최초 오류의 `loading_cameo_dalji_hoop_roll_16f_autosprite_v1.png`를 읽어
실제 내용이 LFS 포인터임을 확인했다. 로드 로그의 `ERR_FILE_CORRUPT`와 일치한다.
`NanumSquareB.ttf` 원본은 733,500바이트지만 해당 `.godot/imported/*.fontdata`는
없어 preload 오류가 발생했다. 여러 후속 리소스 오류도 기록됐다. 기존 캐시/에셋을
복사하거나 실행 게이트를 우회해 GREEN으로 바꾸지 않았다.

보존용 `n1-retention-sentinel.txt`는 새 백킹에서도 내용이 유지됐다. 따라서
캐시 이관 분기 자체의 보존은 입증했지만, 실제 엔진 임포트 재사용과 전체 nightly
완료는 입증하지 못했다. 남은 요구는 에셋 및 임포트가 준비된 별도 검증 환경에서
같은 생산 명령을 재실행하여 `STAGE=complete`를 확보하는 것이다.

실행 후 독립 clone의 worktree 목록:

```text
C:/Users/woduq/AppData/Local/Temp/n1-0906-real/source  644a76dd8 [n1-candidate]
C:/n1b/snapshot_20260907_004907                        644a76dd8 (detached HEAD)
```

## 보호 경로 및 트리 목록

기존 `D:\LingpiaNightlySmoke` 목록을 읽기 전용으로 확인했다:

```text
snapshot.godot-cache             2026-09-03 05:50:55
snapshot_manual_20260906_160844   2026-09-06 16:08:55
```

인계 문서가 보호한 기존 나이틀리 백킹·메타데이터·LOCALAPPDATA 정션/로그에는
검증을 실행하지 않았다. 본 트리 파일을 수정하거나 그 저장소에서 나이틀리 prune을
실행하지 않았다. 후보 생성은 허가된 별도 worktree 등록이다.
원본 저장소의 읽기 전용 worktree 목록은
`D:\tmp\n1-0906-dev\worktrees-after.txt`, 기본 저장 폴더 목록은
`D:\tmp\n1-0906-dev\default-storage-after.txt`에 기록했다.
