# S2 비동기 저장 후보 보고서

작성: 2026-09-09. 지시문 `tower_run_autosave_s2_async_write_codex_directive.md` §8 순서.
기준: `15871c00d3c93fe34343bb3b0eeeb8b0c8feb6ff` (`8390be511`의 후손, 격리 생성 직전 최신 본 트리 HEAD).
작업 트리: `D:/codex_tmp/bosspong_autosave_s2_15871c00d`.

**현재 상태: S2 검증 게이트 충족·종료. 구현 후보 `70fcad458`에서 S2 OFF/ON, 회귀 OFF/ON 각각 6/6, 종료·warning·load를 통과했다. 격리 후보는 검수용으로 보존한다.**
본 트리 파일·인덱스 편집, 통합, 푸시는 하지 않았다.

## 1. 스레드 선택과 이유

`Thread.PRIORITY_LOW`를 택했다. 저장 경로당 워커 1개를 직접 소유하면 공용 풀의
대기 작업과 독립적으로 진행 여부와 회수 시점을 확인할 수 있다. 완료된 Thread는
`wait_to_finish()`로 회수한 뒤에만 다음 작업을 시작한다. 다음 대기 요청은
Dictionary 슬롯 하나이며, 메인 스레드의 같은 작업 중 연속 요청은 마지막 것으로 교체된다.
큐가 아니다. 이미 실행 중인 한 건은 완료시키고, 그 사이 대기 요청 역시 마지막 한 건만 남긴다.

`TowerRunSaveCoordinator`가 요청·dirty·대기 슬롯·씬 수명을 소유한다. 메인에서
Object/Callable/Signal/RID 및 객체형 컨테이너를 거부하고, session은 S1의 열 필드로
한정하며, snapshot을 깊게 복제한다. 워커 callable은 Node가 아닌 독립 RefCounted
job이다. 워커는 Flow·owner·registry·selection singleton을 받거나 호출하지 않는다.
워커 전용 WriterState가 S1 store를 생성·재사용하므로 기존 generation watermark와
복구 계약도 유지한다. 인코딩, 의미 검증, 파일 쓰기·검증·rename은 워커에서 수행한다.
활성 SceneTree 접근을 피하고 공유 취소 플래그를 Mutex로 보호한 것은
[Godot의 스레드 안전성 계약](https://docs.godotengine.org/en/4.6/tutorials/performance/thread_safe_apis.html)에 따른다.

요청 응답은 `accepted=true, durable=false`이다. 완료를 회수하기 전에는 dirty이며,
S1 rename 성공 결과를 확인한 뒤에만 generation을 공개한다. 실패는 단계와 error를
기록하고 마지막 요청을 dirty로 보존한다. `retry()` 또는 종료 배수에서 재시도한다.

종료는 기존 `ApplicationQuitCoordinator`의 시작 단계에서 접수를 닫고, 씬을
해제한 뒤 오디오의 기존 300ms 대기에 저장 완료 확인을 추가했다. 저장할 것이
없으면 추가 타이머가 없다. 일반 씬 해제는 `tree_exiting`에서 배수한 뒤 다음 씬의
접수를 다시 연다. 씬 참조는 WeakRef이며 작업에는 넘어가지 않는다.

**배수 상한의 정확한 의미:** 생산 기본값은 4000ms이다. 초과하면 재시도를 중단하고
`TOWER_SAVE_DRAIN_TIMEOUT`을 기록하며 S1 I/O checkpoint에서 협력 취소한다.
Thread 회수는 생략하지 않는다. 이미 실행 중인 OS 파일 시스템 호출은 Godot에서
강제 중단할 수 없으므로 회수의 `cleanup_msec`가 상한 밖으로 이어질 수 있다.
따라서 4초는 협력 배수 예산이며, 고착된 커널 I/O에서도 프로세스가 반드시 4초에
종료한다는 하드 데드라인은 아니다. 테스트는 취소 가능한 느린 작업과 실제 S1
쓰기·rename을 검증한다. OS 고착·정전의 최대 시간 보장은 미검증이다.

## 2. 트리거 지점과 최외곽 commit

R1의 **스크립트 이벤트 선택 Flow wrapper**를 하나만 선택했다.
`tower_ascent_flow_node_progress.gd::_execute_scripted_event_action()`에서
event owner 실행, actions 재구축, balances 갱신, currency FX, 결과 대화,
status text 처리를 모두 마친 뒤 `_request_scripted_event_autosave()`를 호출한다.
상위 `execute_node_action()`은 이 wrapper의 결과를 곧바로 반환하므로 후속 경제 처리를 놓치지 않는다.

선택 이유는 `accepted=true, applied=false, reason=phase_advanced`를 같은 실제 경로에서
검증할 수 있기 때문이다. event owner의 전후 export를 비교하여 accepted이면서 실제
상태가 변한 경우만 요청한다. 중간 answer/phase, 마지막 선택 이력, 결과 presentation을
포함한 최종 snapshot 전체를 다시 읽은 디스크와 바이트 단위로 비교했다.
거절·중복 요청은 저장하지 않는다. `export_persistable_snapshot()`이 비어도 저장하지 않는다.

호출 소유자는 현재 씬인 battle shell이며, production match-flow driver가 이를
`begin_vertical_slice()`에 넘겨 `_active_owner`로 보관한다. 테스트 전용 null owner나
현재 씬이 아닌 owner는 live user slot을 건드릴 수 없다.

**범위 한계:** 현재 production scripted catalog는 비어 있다. 씰은 기존
`tower_scripted_event_test_fixture.gd`의 descriptor를 주입하고 실제 Flow dispatcher,
event owner, save adapter, autoload와 S1 disk owner를 실행했다. 테스트 전용 이벤트를
실제 게임에 등록하지 않았다. 따라서 이 후보를 일반 플레이의 자동저장 완성으로
기록하면 안 된다. R1 보고서는 기준 Git 트리에 없으므로 본 트리의
`D:/main/bosspong/docs/tower_run_autosave_resume_codex_review_report.md`를 읽기 전용으로 대조했다.

## 3. 메인 스레드 소비 시간

Godot 4.6.2 console, 표준 headless smoke wrapper, 검증 프로세스 BelowNormal.
각 조건 5회. 최초 snapshot을 먼저 저장하여 기존 primary가 있는 상태에서
실제 `Flow.execute_node_action()` 호출 전체를 `Time.get_ticks_usec()`로 측정했다.
시간에는 선택·후처리·export·객체 참조 검사·깊은 복사·요청 접수가 모두 포함된다.
동일 snapshot을 동일 조건의 별도 S1 store에 동기 저장한 대조군도 함께 측정했다.

| 최신 코드, 조건 | payload bytes | 실제 선택 처리 ms 최소/중앙/최대 | S1 동기 저장 중앙 ms | 워커 중앙 ms |
|---|---:|---:|---:|---:|
| ON 초반 NODE_MODAL | 76,504 | 3.616 / 3.865 / 4.974 | 95.032 | 104.316 |
| ON 생산 Ember 연산 120쌍 추가 | 121,144 | 6.428 / 7.133 / 9.602 | 156.339 | 161.070 |
| OFF 초반 NODE_MODAL | 76,000 | 4.415 / 4.890 / 5.453 | 109.298 | 105.026 |
| OFF 생산 Ember 연산 120쌍 추가 | 120,640 | 6.709 / 8.739 / 9.155 | 185.873 | 182.978 |

증거: `D:/tmp/autosave_s2_20260909/Smoke_ember1__25540_20260909042213405.console.txt`의
`S2_MAIN_THREAD samples=5 existing_primary=true ... performance_accepted=false` 두 줄.
OFF 추가 증거는 같은 디렉터리의 `Smoke_ember0__36404_20260909050946182.console.txt`다.
이력 조건은 생산 `apply_ember_delta()`의 loss/pickup 240개를 추가한 진단 workload이며
실제 종반 사람 플레이를 계측했다는 뜻이 아니다.

S1 선행 실측 113ms를 메인에서 기다리던 구조는 제거됐다. 같은 수치가 이 환경에서
그대로 재현됐다는 주장은 하지 않는다. 동일 snapshot 대조군은 ON 95/156ms,
OFF 109/186ms였고
그 비용이 워커에서 관측됐다. **`performance_accepted=false`**: 공유 CPU, GPU·시각·72FPS
성능 승인 없음. 객체 참조 검사를 추가하기 전 2ms대 수치는 최종 수치로 사용하지 않는다.

## 4. 씰 양성·역레그

최신 ON과 추가 OFF 양성 모두: `S2_CHECKS assertions=214 failures=[]`,
`tower_ascent_run_save_async_smoke: ok`, `Smoke summary: PASS=1 FAIL=0 TOTAL=1`,
`S2_GATE gate=Smoke mode=1 reverse= wrapper_exit=0 priority=BelowNormal restored=Normal`.
OFF도 `S2_GATE gate=Smoke mode=0 reverse= wrapper_exit=0 priority=BelowNormal restored=Normal`이다.
ON·역레그 이후 runtime/test/manifest 변경이 없음을 이전 snapshot
`9f2e5a2c98f9e41bb59b69d9708165fa9222f6dd`와 구현 커밋 `70fcad458` 사이의
`git diff -- godot .github`가 비어 있는 것으로 확인했다.
아래 역레그는 각각 별도 프로세스, 실제 child exit=1, wrapper exit=1이며
`Smoke summary: PASS=0 FAIL=1 TOTAL=1`을 확인했다. parser 실패나 레인 차단이 아니다.

| 계약 | 양성 실제 줄/결과 | 역레그 실제 줄/실패 | 역레그 단언/실패 |
|---|---|---|---:|
| 코얼레싱 | `S2_SEAL coalescing PASS requests=3 expected_generation=1 pending_max=1` | `coalescing FAIL`; generation 3 및 중간 backup 검출 | 124 / 3 |
| durable 후 보고 | `S2_SEAL handoff_durable PASS` | `dirty immediately after acceptance`, `dirty throughout active worker` | 124 / 2 |
| 불변 핸드오프 | `caller_mutated=true completion_generation=1`; nested 값 11 보존 | `snapshot nested alias rejected` (원본 참조를 넘기면 999 저장) | 124 / 1 |
| 정상 종료 배수 | `S2_QUIT elapsed_msec=1041 active=0 disk_complete=true` | `S2_QUIT elapsed_msec=351 active=1 disk_complete=false` | 123 / 2 |
| 배수 상한 | `S2_TIMEOUT elapsed_msec=26 budget_msec=25 active=0 logged=true` | `S2_TIMEOUT elapsed_msec=28 budget_msec=25 active=0 logged=false` | 124 / 1 |
| 트리거 하나 | `S2_SEAL one_trigger PASS ... phase_advanced=true descriptor_source=test_only` | `one_trigger FAIL`; `real trigger produces disk file` 실패 | 121 / 3 |
| 빈 snapshot | `S2_SEAL empty_noop PASS phases=ROUTE_AIM,ordinary_COMBAT bytes_generation_mtime_unchanged=true` | `empty_noop FAIL`; 두 phase 모두 bytes/mtime 불변 단언 실패 | 124 / 2 |
| 워커 회수 | `scene_timeout_reap PASS`; real tree_exiting 및 종료 후 active=0 | `S2_TIMEOUT elapsed_msec=25 budget_msec=25 active=1 logged=true` | 124 / 1 |

역레그 로그 경로는 모두 `D:/tmp/autosave_s2_20260909/` 아래다.

| 환경 토글 `S2_REVERSE` | 원본 console 파일 |
|---|---|
| queue | `Smoke_ember0_queue_10044_20260909042305168.console.txt` |
| durable | `Smoke_ember0_durable_42280_20260909042313607.console.txt` |
| alias | `Smoke_ember0_alias_50472_20260909042321646.console.txt` |
| quit | `Smoke_ember0_quit_37452_20260909042329555.console.txt` |
| timeout | `Smoke_ember0_timeout_25656_20260909042337357.console.txt` |
| trigger | `Smoke_ember0_trigger_51012_20260909042345754.console.txt` |
| empty | `Smoke_ember0_empty_41164_20260909042354571.console.txt` |
| leak | `Smoke_ember0_leak_27656_20260909042404224.console.txt` |

추가 양성은 active 1 + pending 1 상한, 실패 dirty/retry generation 1,
main-side Node/Callable/RID 거부, 실제 scene exit 후 다음 요청 접수,
quit timeout 후 기존 quit pipeline의 finalization 도달을 단언한다.
역레그 토글과 지연·실패 주입은 tests/support에만 있으며 생산 코드에 환경 우회는 없다.
누수 역레그는 잔존을 검출한 뒤 테스트의 정리 단계에서 정상 회수한다.

## 5. 표준 게이트, 선재 RED, 신규 회귀

2026-09-09 14:09, 사용자 지시에 따라 검증에 앞서 신규 파일과 기존 수정사항
18개를 `70fcad458457127b62522a14443fa614a3535360`에 먼저 커밋했다.
그 뒤 레인 가드를 통과하여 OFF 및 남은 게이트를 실행했다. 소스 수정은 없었다.
최신 OFF/ON은 각각 214단언, S1은 OFF/ON 각각 442단언으로 failures=0이다.
2026-09-09 14:44~14:46, 캐시 보충 상태에서 사용자 지정 회귀 6종을 OFF/ON으로
전부 재실행했다. 각각 `Smoke summary: PASS=6 FAIL=0 TOTAL=6`, wrapper exit 0이다.
두 로그 모두 `SCRIPT ERROR:` 및 `ERROR:` 줄은 0개다. **요구한 검증 범위에서 신규 회귀 0,
S2 게이트를 닫는다.** 전체 nightly나 성능 승인으로 범위를 넓히지 않는다.

| 게이트 | 최종 상태 |
|---|---|
| S2 최신 ON, 양성 | PASS: 214단언, failures=[], child/wrapper exit 0 |
| S2 역레그 8종 | PASS: 각 표적 결함으로 child/wrapper exit 1, parser/레인 실패 아님 |
| S2 최신 OFF 재실행 | PASS: 214단언, failures=[], child/wrapper exit 0 |
| 회귀 6종 전체, OFF/ON | PASS: 두 모드 각각 PASS=6 FAIL=0 TOTAL=6, wrapper exit 0 |
| S1·scripted event·event combat·restore validator | 두 모드 각각 442 / 157 / 96 / 620단언, 정상 terminal 확인 |
| Ember·vertical slice | 두 모드 각각 정상 terminal 및 wrapper 통과. 캐시 누락 실패 해소 |
| 기존 application_quit_coordinator smoke | PASS: PASS=1 FAIL=0 TOTAL=1, wrapper exit 0 |
| 최종 접촉 warning 7개 | PASS: checked 7/7, no GDScript warnings, wrapper exit 0 |
| headless load | PASS: graceful shutdown marker 및 load passed, wrapper exit 0 |
| CI/pre-push lockstep 및 immutable candidate inventory | PASS: tests=452 missing=7 allowed=7 new=0 stale=0 errors=0 |
| git diff --check, 신규 파일 포함 candidate snapshot 검사 | PASS |

커밋 기준 immutable inventory도 재실행했다. 대상 `70fcad458`의 tree는
`d17bb3959077a140d42bbfe3d525d2c63799f688`이다. 이후 이 보고서 외 변경은 없다.
증거: `D:/tmp/autosave_s2_20260909/committed_inventory_70fcad458.txt`.

이번 실행의 원본 증거는 모두 `D:/tmp/autosave_s2_20260909/`에 있다.

| 파일 | 실제 terminal / exit |
|---|---|
| `Smoke_ember0__36404_20260909050946182.console.txt` | `S2_CHECKS assertions=214 failures=[]`; `tower_ascent_run_save_async_smoke: ok`; wrapper 0 |
| `Baseline_ember0__26896_20260909051003517.console.txt` | `Smoke summary: PASS=4 FAIL=2 TOTAL=6`; wrapper 1, 캐시 누락 두 항목 |
| `Baseline_ember1__37920_20260909051057041.console.txt` | `Smoke summary: PASS=4 FAIL=2 TOTAL=6`; wrapper 1, 같은 캐시 누락 |
| `Baseline_ember0__29088_20260909054433102.console.txt` | **최종 OFF**: `Smoke summary: PASS=6 FAIL=0 TOTAL=6`; `All Godot smoke tests passed.`; wrapper 0 |
| `Baseline_ember1__2752_20260909054533835.console.txt` | **최종 ON**: `Smoke summary: PASS=6 FAIL=0 TOTAL=6`; `All Godot smoke tests passed.`; wrapper 0 |
| `Quit_ember0__38536_20260909051146699.console.txt` | `application_quit_coordinator_smoke: ok`; `PASS=1 FAIL=0 TOTAL=1`; wrapper 0 |
| `Warning_ember0__46232_20260909051149288.console.txt` | `gd_warning_scan: checked 7/7`; `Godot warning scan passed with no GDScript warnings.`; wrapper 0 |
| `Load_ember0__42240_20260909051152801.console.txt` | `[ApplicationQuitCoordinator] graceful headless shutdown complete`; `Godot headless load check passed.`; wrapper 0 |
| `Affected_ember0__40324_20260909051320373.console.txt` | `Godot smoke tests blocked: the exclusive performance measurement lane is busy`; wrapper 1, child 미시작 |
| `Affected_ember1__10292_20260909051320649.console.txt` | 같은 시작 전 레인 차단, wrapper 1 |

최종 래퍼 실제 줄:

```text
S2_GATE gate=Baseline mode=0 reverse= wrapper_exit=0 priority=BelowNormal restored=Normal
S2_GATE gate=Baseline mode=1 reverse= wrapper_exit=0 priority=BelowNormal restored=Normal
S2_REGRESSION_MATRIX off_exit=0 on_exit=0
```

두 로그에서 여섯 terminal(`tower_ascent_run_save_store_smoke: ok`,
`tower_ascent_scripted_event_smoke: ok`, `tower_event_combat_lifecycle_smoke: ok`,
`ember_run_life_rules_smoke: ok`, `tower_ascent_vertical_slice_smoke: ok`,
`tower_ascent_restore_validator_smoke: ok`)을 모두 확인했다.
여기서 `-Gate Baseline`은 후보 코드의 회귀 6종 묶음 이름이다. 기준 커밋을 실행했다는
뜻이 아니다. 재실패가 없으므로 사용자 지정 `15871c00d` 대조 실행 조건은 발생하지 않았다.

기준 HEAD immutable inventory는 `tests=451 missing=7 allowed=7 new=0 stale=0 errors=0`이다.
일곱 누락은 `battle_fx_map_boundary`, `battle_fx_scope_contract`,
`mika_hanmiryang_fullmotion_runtime`, `mika_hanmiryang_max_idle_runtime`,
`serin_chest_click_runtime`, `serin_click_runtime`, `serin_max_idle_runtime` smoke다.
허용 목록에 있다는 뜻이며, 이 씰들이 통과했다는 뜻이 아니다. S2가 고치거나 숨기지 않았다.

환경: 앞선 13시 작업에서는 레인 때문에 대기했다. 이번 14:09 실행은 플래그가
없는 것을 확인하고 표준 가드를 거쳐 진행했다. 14:13:12에 다른 측정이 다시
레인을 점유하여 캐시 보충 뒤의 두 회귀 재실행은 시작 전에 차단됐다.
14:44 재진입에서는 플래그가 없고 캐시가 보충된 상태를 확인한 뒤 표준 래퍼로 실행했다.
플래그 삭제·토큰 복제·가드 우회는 없었다. 모든 실행은 표준 래퍼를 사용했다.
격리 imported cache는 원본 및 `.import` SHA-256이 일치하는 81개,
107,711,075 bytes만 사본으로 채웠고 class cache 3개도 script hash를 확인했다.
이번에 추가한 캐시는 `sage_ring_mugong_icon.png-b662832e10fcd1aa521a66fdb514d726.ctex`
한 개, 87,486 bytes다. 총 82개, 107,798,561 bytes로 계획한 256MiB 안이다.
원본 SHA-256은 `c13f84bdd5ee1587e95088487db69f30a699d7d004fd3829d58d71a3633d8ae3`,
`.import` SHA-256은 `6f61a3b4ca30242551e84909bed286fe858867000a01b864f1ab17b82630b42a`로
본 트리와 후보가 일치했다. `hydration_followup.txt`: copied_files=1,
copied_bytes=87486, classes=3, incompatible_imports=0.
재진입 시 이 캐시의 SHA-256은
`aaf30b72085fd02d4b27166467c8ccb3844ea749c702e1f2e3b10d40a70fc35c`로 동일했다.
**동일 코드·동일 격리 트리에서 이 캐시 한 개를 보충한 뒤 두 테스트가 OFF/ON 모두
통과했다. 최초 실패 원인을 격리 환경의 임포트 캐시 누락으로 확정한다.**
텍스처 `preload`의 컴파일 시 리소스 해결 실패가 Parse Error를 만들고,
의존 스크립트 Compile Error 및 생성 실패로 전파된 사례다.
본 트리 캐시 수정이나 headless import는 하지 않았다.

개발 중 신규 씰의 `current_phase` 오기와 단언 함수 삽입 위치 오류를 각각 수정했다.
첫 오류는 내부 `ok`/exit 0에도 wrapper가 runtime error를 감지해 RED로 처리했다.
이 두 개발 실패 로그는 최종 GREEN 증거에서 제외한다. 파일은 삭제하지 않았다.

최종 재실행 명령은 아래와 같다. 외부 wrapper는 후보 트리의 표준 도구만 호출하며
PID/시각별 로그, BelowNormal 검증, finally priority 복원을 보존한다.

```powershell
& D:/tmp/autosave_s2_20260909/run.ps1 -Gate Baseline -Mode 0
& D:/tmp/autosave_s2_20260909/run.ps1 -Gate Baseline -Mode 1
```

사용자의 종료 조건에 따라 이 결과로 게이트를 닫았다. 소스 변경이 없어 기존
S2 양성·역레그·warning·load·종료·inventory 증거는 유지하고 추가 실행은 하지 않았다.
본 트리 통합·푸시는 이 재진입에도 승인되지 않았다.

## 6. 브랜치 tip과 접촉 경로 전체

브랜치: `codex/autosave-s2-async-write-20260909`.
구현·검증 대상 tip: `70fcad458457127b62522a14443fa614a3535360`.
이 커밋에 아래 18경로를 모두 보존했다. 이후 검증 결과는 이 보고서만 수정하는
후속 docs 커밋으로 기록한다. 그 커밋이 최종 브랜치 tip이며 구현 소스는 `70fcad458`과 같다.
이번 재진입 HEAD는 검증 중 `d6887afaf4d58ca3434fc13b49cdca46025b821d`였다.
추가 변경은 이 보고서 하나이며 런타임·테스트·검사 목록은 `70fcad458`과 동일하다.
작업 트리는 review_pending/locked로 보존한다. 본 트리는 변경하지 않았다.

1. `godot/scripts/tower_ascent/tower_ascent_run_save_async_job.gd`
2. `godot/scripts/tower_ascent/tower_ascent_run_save_async_job.gd.uid`
3. `godot/scripts/tower_ascent/tower_ascent_run_save_coordinator.gd`
4. `godot/scripts/tower_ascent/tower_ascent_run_save_coordinator.gd.uid`
5. `godot/scripts/tower_ascent/tower_ascent_run_save_trigger.gd`
6. `godot/scripts/tower_ascent/tower_ascent_run_save_trigger.gd.uid`
7. `godot/scripts/tower_ascent/tower_ascent_flow_node_progress.gd`
8. `godot/scripts/core/application_quit_coordinator.gd`
9. `godot/project.godot`
10. `godot/tests/tower_ascent_run_save_async_smoke.gd`
11. `godot/tests/tower_ascent_run_save_async_smoke.gd.uid`
12. `godot/tests/support/tower_ascent_run_save_async_fixture.gd`
13. `godot/tests/support/tower_ascent_run_save_async_fixture.gd.uid`
14. `.github/workflows/godot-ci.yml`
15. `godot/tools/run_pre_push_checks.ps1`
16. `docs/godot_port_architecture.md`
17. `docs/godot_module_ownership_ledger.md`
18. `docs/tower_run_autosave_s2_async_write_codex_report.md`

## 7. 범위 밖으로 판단해 하지 않은 것

**저장 트리거는 정확히 하나**이며 scripted event Flow wrapper 끝에만 있다.
나머지 노드·승리·보상·전투 lifecycle 트리거, 재개 진입·메뉴·bootstrap,
승리/보상 저널, ROUTE_AIM 경계 승격, stable_boundary 목록, 퍽 캡처 S0b,
삭제 API 호출자, S1 검증 캐시는 추가·변경하지 않았다.
생산 이벤트 descriptor, 렌더·FPS 설정, 본 트리 통합·푸시도 하지 않았다.

## 8. 사용자 요구 문구와 보장 범위

**“정상 종료는 손실 0, 강제 종료·크래시는 마지막 커밋 하나까지”**

이는 지시문이 정한 정책 문구다. S2에서 증명한 것은 연결된 한 지점의 정상
파일 시스템 저장 및 배수이고, 저장 실패·timeout도 dirty와 로그로 드러낸다.
실패/timeout 상황까지 무조건 손실 0이라고 주장하지 않는다. 또한 아직 전체
트리거·재개가 없으므로 제품 전체 진행 보장이 아니다. 여러 논리적 행동이
디스크 완료 전 연속 발생하면 coalesced snapshot 하나에 여러 변경이 들어갈 수
있으므로, 이 문구를 임의의 강제 종료에서 잃는 게임 행동 수의 엄격한 상한으로
해석할 근거는 없다. 강제 종료·크래시·정전 실험은 이번 S2 씰에 포함하지 않았다.
