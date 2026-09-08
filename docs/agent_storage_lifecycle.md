# 작업 공간과 캐시 수명

신규 격리 작업은 기존 사용 가능한 작업 폴더 재사용을 먼저 검토한다. 메인 `.godot` 전체를 복사하거나 서로 쓰는 캐시 디렉터리를 공유하지 않는다. 필요한 에셋 및 source/.import 해시가 일치하는 캐시만 준비한다.

## 생성과 종료

- 신규 생성 전 `tools/agent_worktree_lifecycle.ps1 -Action PreviewCreate -WorktreePath <절대경로> -Owner <세션> -PlannedCacheGiB <예상캐시>`로 예산을 확인한다. 실제 생성은 동일 인수에 `-Action Create -Branch <새브랜치>`를 사용한다. 등록된 경로는 재사용하며 reset/checkout을 수행하지 않는다. 예상 캐시는 생략할 수 없다. `-PlannedCacheGiB`, `-PlannedCacheImportedRoot <준비할 imported 경로>`, `-NoPlannedCache` 중 하나를 명시해야 하며 미선언은 RED다. 임포트 캐시가 후보 트리 용량의 대부분을 차지하므로(실측 48.04GiB 트리에서 `.godot` 37.15GiB, 77%) 조용한 기본값 0은 금지한다.
- 기본 잔여 예산은 80GiB다. 선택한 커밋의 Git LFS 원본 크기와 현재 소스 파일 크기 중 큰 값, 128KiB 할당 단위, 예상 캐시, 20% 여유를 사용해 보수적으로 계산한다. LFS 파일이 현재 폴더에 없어도 커밋의 pointer에서 크기를 읽으며, 검사에는 Python 3.12가 필요하다. 이 검사는 신규 대형 복사를 제한하며 일반 편집/기존 프로젝트 검증을 일괄 차단하지 않는다.
- 현재 owner는 `-Action Record -State active|review_pending|landed|archived`로 상태를 기록한다. landed/archived에는 `-Evidence`로 반영·보관 근거를 남긴다. 기록은 `D:/codex_tmp/agent_storage_registry`에 두고 브랜치/HEAD/용도/예상 캐시/드라이브 잔여량을 보존한다. 다른 owner 기록을 덮어쓰지 않는다.
- 완료 시 브랜치 보존과 폴더 재사용/제거 처분을 따로 기록한다. `clean`, 오래된 날짜, lock 여부, main ancestry 하나만으로 완료를 판정하지 않는다. 미커밋·미추적 변경, LFS 실물화 표시, 미착지 후보, 진행 중 프로세스·세션을 확인한 후 종료된 worktree만 제거한다.
- legacy-python, web-demo 등 장기 목적의 checkout은 명시적 처분 없이 회수하지 않는다. 브랜치 삭제/강제 초기화/stash는 용량 정리 수단이 아니다.
- 완료된 폴더는 `tools/remove_completed_agent_worktree.ps1`의 preview로 확인한다. 명시한 HEAD, 보유 ref, 깨끗한 상태, main에 동일 패치가 모두 존재함, 최근 60분 활동 없음, 물리 경로가 모두 확인되어야 한다. `-Apply`는 승인된 대상에만 사용하며 ignored 증거를 새 ArchiveRoot에 해시 검증해 보관하고 Git의 일반 remove로 회수한다. 실패 시 강제 삭제하지 않는다. receipt.json에 branch 보존과 실제 제거 결과가 남는다.

## 캐시 회수

1. `py -3 tools/audit_godot_cache.py --project <godot경로> --manifest <외부JSON> [--donor <다른imported경로>]`로 preview manifest를 만든다. 현재 `.import`와 직접 리소스 참조, 관련 md5, source/HEAD를 검사한다.
2. `tools/clear_verified_godot_cache.ps1 -ProjectPath <godot경로> -Manifest <JSON>`은 미리보기만 한다. 사용자에게 승인된 범위와 일치하는 목록에만 `-Apply`를 사용한다.
3. 실행 직전 참조와 HEAD, 후보 해시, 복구 근거 해시, 경로, 최근 수정, 엔진 사용 여부를 확인한다. 소스 활동이나 watcher 오류가 나면 남은 삭제를 중단한다. 정확한 캐시 파일만 제거하고 원본/.import/.uid는 보존한다.
4. JSON 결과의 제거 파일/바이트와 실제 드라이브 잔여량을 대조한다. 관련 load/실행 확인을 마쳐야 회수를 완료로 보고한다. 복구용 추가 전체 복사나 같은 드라이브 내 이동은 회수량으로 계산하지 않는다.

## 야간 검증

`run_nightly_smoke.ps1`은 실제 `snapshot/godot/.godot`를 보존한다. source/.import가 맞고 캐시 내용도 같으면 복사하지 않는다. 바뀐 캐시는 임시 파일 검증 후 교체하고 실패하면 이전 파일을 복구한다. copied/skipped/invalidated 바이트와 전후 드라이브/pagefile 상태를 로그에 남긴다.

이미 준비된 고정 프로젝트 캐시를 읽으려면 `-CacheSourceProjectPath <godot경로>`를 지정할 수 있다. 기본은 현재 소스 checkout이며, 외부 donor도 동일한 source/.import/캐시 해시 검사를 거친다. donor는 읽기만 하고 nightly의 정리 경로와 겹치면 복사 전에 거부한다. 검증용 source checkout에 전체 캐시를 중간 복사할 필요가 없다.

검사기 실행용 source checkout이 sparse 상태여도 nightly snapshot은 `core.sparseCheckout=false`로 선택한 HEAD 전체를 실물화한다. source checkout의 sparse 설정 때문에 전체 smoke 범위나 에셋이 축소되지 않는다.

캐시가 없는 신규 snapshot은 소스 checkout과 전체 현재 import 캐시를 합산해 예산을 검사한다. 기존 캐시를 재사용하면 먼저 보존하고 이전 snapshot을 정리한 뒤, 새 checkout을 만들기 직전에 실제 잔여량을 다시 검사한다. 캐시 예산에는 크기 증가분과 가장 큰 교체용 임시 파일 하나를 포함하므로, 같은 크기의 손상 파일 교체도 감당한다. 이전 snapshot 제거에 실패하면 그만큼 공간이 회수되지 않은 상태에서 검사하고, 부족할 때는 새 checkout을 만들지 않고 보존한 캐시를 남긴다. `-SnapshotReserveGiB`의 기본은 80이며 작은 임시 테스트만 명시적으로 0을 사용한다.

## 검증

- `godot/tools/verify_nightly_smoke_status.ps1`: 최초 복사, 같은 입력 2회차 0바이트, 같은 크기 손상, 누락, source 변경, 경로 이탈, 교체 실패 복구.
- `godot/tools/tests/verify_nightly_snapshot_unique_backing.ps1`: 실제 프로젝트 캐시 유지, 이름 재사용 RED, 잘못된 캐시 경로 RED, 기존 캐시 충돌/checkout 실패 시 보존.
- `tools/verify_storage_cleanup.ps1`: preview 무변경, 경로 이탈/새 참조/변경된 복구본 RED, 정확한 파일 제거.
- `tools/verify_agent_storage_budget.ps1`: 잔여 예산 경계와 부족·음수 입력 RED.

C:의 pagefile 변동은 D:의 복사본 누적과 따로 기록한다. pagefile 비활성화나 Codex sessions 통삭제는 정리 절차에 포함하지 않는다. C: 여유 30GiB 미만은 메모리·임시파일 원인을 확인할 신호다.
