# S6 런 종료 저장 폐기 구현 보고

**판정: S6 구현 후보, 착지 보류(기준 HEAD 선재 RED).** 임시 메뉴 의존성을
보충한 검증과 후보 자체의 표준 게이트를 구분한다. 헤드리스 로드는 기준 HEAD의
누락 리소스로 wrapper exit 1이다. 아래의 양성·역레그·Vulkan 증거를 후보 전체의
무조건 GREEN으로 해석하면 안 된다.

## 후보와 범위

- 브랜치: `codex/autosave-s6-run-end-discard-20260911`
- 격리 트리: `E:/codex_tmp/bosspong_autosave_s6_9c44dfecf`
- 분기 기준: 요청 시점 본 트리 HEAD `9c44dfecfe0371b95c9c9b77a077e996e1509f03`.
  S5 브랜치를 기준으로 삼거나 가져오지 않았다.
- 본 트리 편집·통합·푸시 없음. 후보 커밋은 별도 검토 대상이다.

## 생산 배선과 폐기 시점

`tower_ascent_flow_runtime.handle_input`의 `PHASE_RUN_SETTLEMENT` 확인 입력이
`tower_ascent_flow_ending_progress._confirm_run_settlement`로 들어온다.
이 지점에서 `tower_ascent_run_end_discard`가 현재 런 ID로 기존
`TowerRunSaveCoordinator.request_delete`를 호출한다. 특정 요청의 receipt가
durable이 된 뒤에만 `_settlement_state.confirm()`과 `_finish_vertical_slice()`를
실행한다. 중복 확인은 추가 요청이나 콜백을 만들지 않는다.

`_finish_vertical_slice`는 인자가 있으면 전투 진입이며, 인자가 없는 퇴화된
지도 도착도 처리한다. 따라서 그 함수에는 폐기를 넣지 않았다. 패배, 최초
표준 클리어의 teaser 확인, 재클리어의 descend 선택, 진엔딩은 모두 기존 공통
정산 확인을 거친다. 정산 진입 자동저장과 `RUN_SETTLEMENT` 안정 경계는 유지했다.

## 진행 중 쓰기와 복구본

S4의 기존 직렬 삭제 요청과 S1의 세대 barrier를 재사용한다. 디스크 저장소나
codec은 변경하지 않았다.

1. 삭제 요청이 coalescing 대기 스냅샷을 대체하고 그 receipt를 superseded로 만든다.
2. 삭제가 대기·실패 상태인 동안 새 스냅샷 입장을 거절한다.
3. 이미 실행 중인 워커는 직렬로 먼저 끝나고, 다음 워커가 최신 세대보다 높은
   tombstone을 원자적으로 확정한다. 삭제 완료 후 실행될 기존 워커는 없다.
4. S1 reader가 주 파일과 `.last_good` 모두를 tombstone 세대로 무효화한다.
   뒤늦은 같은 런 저장은 `run_deleted`로 거절한다. tombstone의 회전본도 기존
   S1 reader가 읽으며 임시 파일은 저장 후보가 아니다.

이는 파일을 전부 물리적으로 지우는 구현이 아니라 S1의 영속적인 논리 폐기다.
이전 데이터 파일이 남아 있어도 새 프로세스의 생산 reader가 해당 런을 반환하지
않는다. 다른 프로세스가 같은 슬롯에 동시에 쓰는 동작은 기존 S1 계약 밖이다.

## 기록 보존과 실패 정책

최고 층과 클리어 기록은 기존 정산 진입 경로에서 확정한다. 기록 시점과 멱등성
계약은 변경하지 않았다. 씰은 확인 전 디스크에서 재생성한 기록 소유자의 영구
필드와 정산에 표시된 기록을 비교한다. `load`/`save` 진단 문자열만 비교에서
제외한다. 삭제 전후 및 새 reader 프로세스에서 기록 파일과 생산 경로의 해금·
도감·언어 설정 파일 해시를 비교한다. 후자 세 파일은 격리 userdir의 sentinel이다.

실패하면 정산을 활성 상태로 유지하고 재시도 문구를 표시한다. 다음 확인은
같은 receipt를 사용한다. 쓰기 실패는 coordinator.retry로 재요청하고, 시간
초과 뒤 워커가 성공했다면 다음 확인에서 그 성공 receipt를 소비한다. 대기 예산은
기존 `DRAIN_TIMEOUT_MSEC`의 4000ms이며 메인 스레드를 막지 않는다. 시간 초과는
워커 성공으로 간주하지 않는다. 완료 후 새 런을 종료하지 않도록 Flow reset에서
대기 객체를 교체하고, await 복귀 시 객체와 런 ID를 재검사한다.

재개 전용 추가 표식이나 자동 삭제 재시도는 도입하지 않았다. 생산 재개 reader가
기존 tombstone을 매번 확인하는 방어를 사용한다. durable 폐기에 도달하기 전에
프로세스가 종료되면 정산으로 재개하며, 사용자가 다시 확인할 수 있다. tombstone
읽기 자체가 실패하면 기존 S1/S4의 fail-closed 처리를 따른다. 영구적으로 I/O가
실패해도 확인 대기는 제한 시간 뒤 풀린다.

현재 SceneTree의 현재 장면인 battle owner만 저장을 폐기한다. 기존 단독 모델
스모크의 RefCounted owner나 장면에 붙지 않은 Flow는 사용자 슬롯에 접근하지
않는다. 살아 있는 다른 장면의 owner는 거절한다.

## 검증

실행별 실제 wrapper/child exit, 단언 수, 실패 배열, PID와 로그 해시는
[증거 manifest](qa_evidence/autosave_s6_20260911/results.json),
[양성·역레그 전체 표](qa_evidence/autosave_s6_20260911/seal_table.md)에 있다.
의도한 RED는 파싱 실패가 아니라 해당 계약의 단언 실패로 확인했다.

| 게이트 | 실제 결과 |
|---|---|
| S6 양성 불씨 off/on 각각 | writer **200**, reader **52**, supervisor **9** 단언; 모두 `failures=[]`, 모든 프로세스 및 wrapper exit **0** |
| 역레그 8종 × off/on | 16회 모두 wrapper exit **1**; 실패 배열과 새 reader 결과는 전체 씰 표 참조 |
| S4 재개(보완 후) off/on | writer 15, reader 192/193, supervisor 9 단언; `failures=[]`, wrapper exit **0** |
| 접촉 warning | 9/9 검사, GDScript warning 없음, exit **0** |
| 기존 회귀 묶음 최초 실행 | `PASS=6 FAIL=2 TOTAL=8`, wrapper exit **1**. S1/S2/S3 및 엔딩 3종 통과. S4는 위 개별 재검증으로 해결, 남은 정산 통화 행 4건은 선재 불일치 |
| 헤드리스 로드 | 기준 메뉴 리소스 누락으로 wrapper exit **1** (엔진 exit 0이어도 오류로 실패) |
| 하네스 | 선재 storage lifecycle 2건, exit **1** |
| 실제 Vulkan | 20 단언, `failures=[]`, child/supervisor/wrapper exit **0**, 아래 보충 환경에 한정 |

S6 최종 reader 로그에는 비결정적으로 `ObjectDB instances leaked at exit` 경고가
남는다. 표준 wrapper는 이를 오류로 분류하지 않아 exit 0이며, 무누수 검증을
통과했다고 주장하지 않는다. GDScript 파싱·런타임 오류나 리소스 오류는 최종
보충 환경의 S6 양성/역레그 로그에 없다.

- 새 씰: 독립 writer/reader 프로세스, 패배·표준 클리어·진엔딩·descend,
  확인 전 복원, 실행 워커+coalescing 슬롯, stale write, 기록 순서, 영구 파일,
  메뉴, S4 새 여정, 실패·시간 초과 재시도, reset 중 늦은 완료.
- `S6_ENTRY_WORKER`는 각 결과의 실제 정산 진입 자동저장이 실행 중일 때 확인한다.
  보조 스냅샷만으로 이를 대체하지 않는다. reader는 새 프로세스에서 그 슬롯도
  없는지 검사한다. 회전본·stale write 씰은 별도로 보존한다.
- 역레그: `S6_REVERSE=no_delete|defeat_only|early|barrier|permanent|order|menu|new_journey`.
  생산 인스턴스에는 환경 스위치를 넣지 않았으며 격리 fixture만 이를 해석한다.
- 가시 검증: `run_tower_ascent_run_end_discard_visual_qa.ps1`의 실제 Vulkan 창.
  정산과 실패 안내는 생산 renderer, 메인 메뉴는 생산 PackedScene을 사용한다.
  RTX 5070 / Vulkan 1.4.325 / Forward Mobile / 2020×1246, 단언 20개,
  `failures=[]`, child/supervisor/wrapper 모두 exit 0.
  [폐기 후 메뉴](qa_evidence/autosave_s6_20260911/post_discard_main_menu.png),
  [확인 전 정산](qa_evidence/autosave_s6_20260911/settlement_unconfirmed.png),
  [실패 안내](qa_evidence/autosave_s6_20260911/settlement_delete_failed.png)를 직접
  열어 확인했다. 메뉴에는 이어하기가 없고 기존 시작 문구가 보인다. 문구는
  “문을 두드려 귀문을 연다”이며 새 여정용 별도 폐기 버튼은 숨겨진다.
- CI/pre-push: 동일 순서 460개 목록에 S6 1개 추가. nightly 전체 실행의 증거는 아니다.
  불변 스테이징 트리 검사도 exit 0: `tests=460 missing=6 allowed=6 new=0 stale=0
  errors=0`. 기존 allowlist 6건을 유지하며 새 누락은 없다.
- 의존 검사: 접촉 GDScript 9개 직접 참조 62개, 누락 0. 이는 접촉 경로의 직접
  참조 검사이며 메뉴 전체의 전이 의존성이 완전하다는 주장이 아니다.
- S4 기존 정산 재개 fixture는 현재 장면/슬롯을 연결하고 삭제 완료를 기다리도록
  갱신했다. 기존의 즉시 콜백 기대를 그대로 두면 S6의 영속성 계약과 충돌한다.

검증 준비 중 다른 측정 레인이 점유되어 해시 검증 캐시 복사가 중단된 시도가
있다. 해당 시도는 환경 차단이며 기능 RED가 아니다. 재개 뒤 원본과 `.import`가
일치하는 파생 캐시만 격리 트리에 복사했다. 12 GiB 사전 예산·80 GiB 잔여 공간
규칙을 유지했고 캐시는 커밋하지 않는다. 동시 wrapper가 빈 `codex_logs`를 지우는
경합은 작업 전용 ignored sentinel로 피했다. wrapper/레인 가드를 우회하지 않았다.

### 선재 RED와 보충 환경의 한계

- 기준 `9c44dfecf`의 `main_menu_reveal_effect.gd`가 preload하는
  `res://assets/ui/main_menu/main_menu_ink_cloud_mask.tres`는 해당 커밋에 없다
  (`git cat-file -e` exit 128). 본 트리에서는 미추적 파일이다. 원본 상태의
  헤드리스 로드는 wrapper exit 1이다. 양성·역레그·메뉴 캡처 때만 **기준 커밋의
  artwork manifest와 baker가 지정하는 321-byte 메타데이터**를 임시 생성했다.
  [임시 보충 내용](qa_evidence/autosave_s6_20260911/temporary_menu_dependency.tres.txt)은
  재현용 증거이며 생산 경로 파일은 커밋 전에 제거했다. 본 트리 WIP와 마스크 PNG는
  가져오지 않았다. 이 캡처는 보충 환경에서 S6의 메뉴 결과를 증명하며, 누락된
  메뉴 도입 효과의 완전성이나 그대로 checkout한 후보의 부팅 성공을 증명하지 않는다.
- 기존 `tower_ascent_run_settlement_smoke`는 en/es/pt-BR/ru 통화 행을 옛 Muhon
  표기로 기대하지만 기준 catalog는 Martial Souls/Almas/Боевой дух를 사용한다.
  실패 4건, exit 1. S6 전후 해당 행과 기존 테스트가 같음을
  [기준 비교](qa_evidence/autosave_s6_20260911/baseline_verification.json)로 확인했다.
  이 범위 밖 번역 계약은 바꾸지 않았다.

기준 HEAD의 별도 하네스 RED: `tools/remove_completed_agent_worktree.ps1` 미등록과
storage lifecycle owner route 누락 2건. S6는 해당 경로나 하네스 규칙을 변경하지
않았다. 본 트리의 미커밋 Ponk 변경은 격리 후보에 가져오지 않았다. 이번 후보에서
Ponk 단언 실패를 직접 실행해 재현했다고 주장하지 않는다.

## 신규 씰의 생산 전제

| 항목 | 유도 또는 명시한 값 |
|---|---|
| 정산 결과 집합 | `Settlement.VALID_RESULT_KINDS`와 `RESULT_*` 상수 |
| 표준 클리어 층 | `TowerAuditionBuildConfig.get_clear_floor()` |
| 진엔딩 경로 | 생산 continue 선택, graph phase index **1**, **11층** gauntlet, `begin_floor_twelve_true_ending` |
| gauntlet 횟수 | 생산 `ENCOUNTER_COUNT` |
| 패배 입력 | 기존 scoreboard fixture와 `resolve_defeat`; owner current_stage **4**, chance_gems **0** |
| 그래프 | seed **771122**, 전체 생산 생성기 사용. gatekeeper는 실제 생성 노드에서 검색 |
| 전투 포트 | 기존 S3 `Ports.RouteServe` fixture로 route-serve 입력을 공급; 전투 물리 전체 검증은 아님 |
| 확인 입력 | 실제 `handle_input`, `KEY_SPACE` pressed |
| 저장 소유 | autoload 이름 `TowerRunSaveCoordinator`, 실제 current_scene인 Node owner |
| 생산 waiter 예산 | coordinator `DRAIN_TIMEOUT_MSEC` **4000ms** |
| 지연·실패 seam | fixture worker **180ms**, timeout fixture **20ms**, wait deadline **12000ms** |
| 프로세스 분리 | writer/reader 각각 새 PID, 생성 전 custom userdir, 부모 wrapper APPDATA/LOCALAPPDATA도 격리 |
| 영구 파일 | Records는 작업별 별도 경로, Unlocks/Codex/Language는 생산 `SAVE_PATH`/`SETTINGS_PATH` 상수 |
| 복구 파일 | S1의 `BACKUP_SUFFIX`, `.tombstone` 세대 정책; 파일 없음은 생산 Store.load의 found=false |
| 메뉴 | 생산 `main_menu.tscn`, 기존 no-save 시작 동선. `main_menu.continue`와 비교하며 문구 하드코딩 없음 |
| 가시 크기 | **2020×1246**, settlement canvas **760×750**, Vulkan mobile |
| 검증 전용 렌더 | 정산 renderer 직접 호출, 메뉴는 실제 장면. 실전 전투 전체 진입 캡처로 주장하지 않음 |

## 접촉 경로와 범위 밖

생산 코드는 정산 flow, 폐기 waiter, 정산 localization 세 경로다. 전체 접촉 경로는
[경로 목록](qa_evidence/autosave_s6_20260911/touched_paths.txt)과 후보 커밋의
`git show --name-only`로 확인한다. 나머지는 신규 씰·fixture·Vulkan wrapper,
기존 S4 fixture의 대기 갱신, CI 등록·소유권 문서·보고서·증거다.

전투 득점 체크포인트(S5), 전시 플래그/F10, W1 승리·보상 저널, W2 ROUTE_AIM,
stable_boundary 목록, 영구 기록 시점/멱등성, main shell, 프로시저 VFX,
본 트리 Ponk와 하네스 선재 오류는 수정하지 않았다.
