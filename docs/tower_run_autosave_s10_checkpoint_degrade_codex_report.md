# S10 전투 체크포인트 건너뛰기 / 종료 drain 보고

작성: 2026-09-13. 상태: 격리 후보, 본 트리 통합·푸시 없음.

## 1. 기준과 보존

- 브랜치: `codex/autosave-s10-checkpoint-degrade-20260913`.
- 최초 분기 기준: `1311a018ee3ef530c16555abded6d3d9710966ba`.
  검수 §9의 검증 기준은 요청 처리 시작 HEAD `962f658b7d0b732df5a1c28e884bcec1f499297a`,
  최종 리베이스 기준은 문서 전용 커밋이 추가된 `d6a0edac686bcc2f4eb27366a5f73992b8bfba69`다.
  런타임 소스가 동일한 두 기준의 관계와 실행 증거는 §10에 기록한다.
- 작업 트리: `D:/codex_tmp/bosspong_autosave_s10_20260913`.
- 최종 tip은 이 보고서를 포함한 로컬 커밋이다. 정확한 SHA는 최종 인계와
  `D:/codex_tmp/s10_evidence_20260913/final_git_rev2.txt`에 기록한다.
  최초 제출 `c40e5b578`의 영수증은 기존 `final_git.txt`에 보존한다.
- 사용자 저장·로그는 읽기 전용으로 취급했다. 새 프로세스는 autoload 이전부터
  독립 `config/custom_user_dir_name`을 가진 C 드라이브 private project로 실행했다.
  픽스처의 경로 guard와 서로 다른 PID를 단언한다. 실제 사용자 슬롯에 fixture를
  설치하거나 이름을 바꾸지 않았다. 본 트리 소스와 `.godot`에는 쓰지 않았다.
- 캐시는 `PlannedCacheGiB=20`, reserve 80 GiB로 선언했다. 소스 및 import hash가
  같은 donor 파일만 격리 캐시에 복사했다. 열린 사용자 editor에서 headless import를
  실행하지 않았다. 캐시·로그·캡처는 커밋하지 않는다.

## 2. 구현과 실제 생산 경로

`BattleSceneScoreEvents`의 실제 득점 → Tower flow의 `accepted_score` →
`TowerCombatCheckpointGate` → scoreboard `filter_result` 경로에서 처리한다.
점수·서브의 소유자를 바꾸지 않는다.

게이트는 현재 owner manifest를 읽고 **이미 존재하는 cached owner**를 확인한다.
필수 소유자 누락, 사용할 수 없는 schema, 미해결/서로 다른 stage의 encounter,
불완전 graph/base/handoff, 워커의 검증 거부를 만나면 해당 battle의 capture를
중단한다. `_checkpoint_skipped`는 다음 `begin_entry`까지 유지되고, 다음 점수도
재시도하지 않는다. 결과는 정상 scoreboard 종료 시 즉시 한 번 통과한다.
10초 저장 대기나 실패 modal을 새로 만들지 않는다. 정상 scoreboard 연출 시간은
기존대로 유지한다.

로그는 실제 battle당 한 번이다.

```text
TOWER_COMBAT_CHECKPOINT_SKIPPED reason=... stage=... variant=...
```

누락된 소유자를 새로 생성해 저장 성공을 가장하지 않는다. 건너뛴 전투는 새
체크포인트를 디스크에 쓰지 않으므로, **그 전투 이전의 durable stable boundary로
강제종료 후 재개한다.** 씰은 이전 경계 파일의 SHA256을 보관하고, 득점 3회 후
실제 writer 프로세스를 강제종료한 다음 다른 PID에서 S1 load → ResumeEntry 설치 →
flow prepare/activate까지 검증한다. 이 씰은 해당 전투가 처음부터 capture 불가인
경우를 고정한다. 이미 저장에 성공한 같은 전투의 과거 checkpoint를 나중에
소급 삭제하는 새로운 디스크 계약은 추가하지 않았다.

쓰기 가능한 snapshot의 `temporary_write` 등 IO 실패는 종전의 `retrying` 및
10초 상한/실패 modal/저장 없이 계속/동일 요청 재시도를 유지한다. boundary drift,
삭제 장벽 등 S5의 취소 안전장치도 유지한다.

## 3. 결정적 거부와 종료

`TowerRunSaveCoordinator._accept_completion`은 S1에서 디스크 진입 전에 반환하는
`validate_*` 이유를 `rejected`로 종결한다. receipt는 `terminal=true`,
`durable=false`이며 pending retry에 넣지 않는다. Store, codec, validator의
형식이나 검증 조건은 바꾸지 않았다.

`begin_shutdown`은 살아 있는 owner에서 기존 S5 graceful capture 기회를 한 번
준 뒤 남은 불완전 cursor를 취소한다. **검수 §3 수정:** 종료 시작 시 대기 중인
정상 요청 한 건의 ID를 보존한다. 정상은 아직 시도하지 않은 `queued` 또는
파일 열기/읽기/쓰기/권한/생성 등 IO 오류로 실패한 `retrying` 요청이다.
현재 worker가 끝나면 보존한 요청을 **같은 종료 예산 안에서 한 번 더** 시작한다.
종결된 `rejected` receipt는 그대로 보존하면서 잘못 남은 대기열에서 제거한다.

`_shutdown_pending_id`는 worker 시작 전에 소모하므로 종료 중 실패가 다시
실행 기회를 만들지 못한다. 기존 S2의 scene-exit 실패 후 명시적 재시도를 위해
dirty payload 자체는 남을 수 있지만 `_pending_ready=false`이며 종료 drain의
재시도 대상이 아니다. IO 분류 정보는 coordinator의 메모리 대기 항목에만
보관한다. S1 디스크 계약은 변경하지 않는다.

`advance_shutdown`과 closing `poll()`은 진행 중인 worker 및 보존된 정상 요청을
직렬로 처리한다. 둘 다 없으면 즉시 끝난다. 예산 초과에는 기존 cooperative
cancel과 timeout 진단을 유지하고, 시작하지 못한 정상 요청을 durable로 표시하지 않는다.
OS의 진행 중인 시스템 호출을 강제 중단하거나 thread join의 절대 상한을 새로
보장한 것은 아니다.

## 4. 종료 실창 계측

`ApplicationQuitCoordinator`가 `APPLICATION_QUIT_TIMING` JSON에 PID,
epoch wall microseconds, monotonic elapsed/span을 출력한다. 기존 실행 순서는
보존했다: audio stop → save begin → scene teardown → clear caches → audio quiet
window → save drain → 두 프레임 → `tree.quit`.

`run_tower_checkpoint_shutdown_qa.ps1`은 직접 Godot engine exe를 실행해
`Process.ExitTime`을 읽는다. console shim 종료를 엔진 종료로 계산하지 않는다.
실제 `main.tscn`, smasher Stage 2, 2020×1246 Vulkan framebuffer를 캡처하고
실제 워커의 rejected receipt를 만든 뒤 정상 종료한다. 아래 시간은 이 독립
재현에서 측정한 값이며, 원본 세션의 15초를 소급 측정한 값이 아니다.
최종 도구는 렌더 방식을 덮어쓰지 않고 프로젝트의 Forward+를 쓴다. production
readiness의 착지/공 생성 연출 종료까지 기다린다. 실제 캡처에서 보스·플레이어,
score HUD, pillar HUD와 플레이어 서브 표시를 확인했다.

최종 표본은 `vulkan_off_7`(PID 36872), `vulkan_on_2`(PID 34768)이다.
Godot 4.6.2 / Vulkan 1.4.325 / Forward+ / RTX 5070이며 scene nodes 409,
resources 2624, `S10_QUIT_CHECKS assertions=7 failures=[]`와 실제 engine 및
wrapper exit 0 / 0을 확인했다. 아래 wall은 2026-09-13 UTC, 시간 단위는 ms다.

| 단계 | OFF 종료 wall | OFF span | ON 종료 wall | ON span |
|---|---|---:|---|---:|
| request_quit | 00:04:24.513 | 0 | 00:05:39.823 | 0 |
| audio stop | 00:04:24.514 | 1.130 | 00:05:39.824 | 0.858 |
| save begin | 00:04:24.518 | 0.086 | 00:05:39.829 | 0.078 |
| scene teardown | 00:04:24.617 | 98.080 | 00:05:39.980 | 151.965 |
| clear caches | 00:04:24.617 | 0.057 | 00:05:39.980 | 0.068 |
| audio drain | 00:04:24.921 | 304.742 | 00:05:40.287 | 306.894 |
| save drain | 00:04:24.922 | **0.072** | 00:05:40.288 | **0.085** |
| tree.quit（request 이후 elapsed） | 00:04:24.950 | 436.730 | 00:05:40.315 | 491.590 |
| process exit（tree.quit 이후） | 00:04:25.572015 | **622.015** | 00:05:41.029572 | **714.572** |
| request → process exit（wall 차이） | — | 1,059.015 | — | 1,206.572 |

Godot wall clock은 이 시스템에서 ms 단위로 양자화되며, 단계 span은 monotonic
µs다. 따라서 span 합과 외부 wall 차이의 sub-ms 차이를 추가 정지로 해석하지
않는다. 저장 대기 4초가 남는 현상은 이 표본에서 없었다. 관측된 비저장 구간은
씬 해제 약 98–152 ms, 기존 audio quiet 약 305–307 ms, 외부 엔진 종료 약
622–715 ms다. 마지막 구간을 application save 코드가 고쳤다고 주장하지 않는다.

각 원본 `.log`, `.log.timing.json`, `.png`와 실행 직전 `_processes.json`을
증거 루트에 보존했다. 최종 두 실창은 순서대로 실행했다.

초기 `vulkan_off_1/2/3/4`는 누락 import 때문에 serious error가 각각
1,394 / 81 / 3 / 3개 난 환경 RED로 보존했고 acceptance에서 제외했다.
필요한 cache를 hash 검증 후 materialize했다. 본 트리의 변경된 이미지에 대한
cache를 강제로 재사용하지 않고, 다른 격리 트리의 동일 소스·import 설정·artifact
28개도 검증해 복사했다(`matched_other_donors.json`).
`vulkan_on_1`, `vulkan_off_6`의 추가 missing import 3개씩도 환경 RED로 남겼다.
`vulkan_off_5`는 wrapper 0이지만 캡처가 진입 연출 중이었고, 초기 도구가 Mobile
렌더를 강제했으므로 최종 전투 화면/Forward+ 계측의 acceptance로 사용하지 않는다.
검증은 사용자 game/editor를 닫지 않고 `-AllowDuringPlay`, BelowNormal,
PID/timestamp별 로그로 실행했다. 동시 사용자/타 세션 프로세스가 있어
**CONTENTION=UNVERIFIED**이며 CPU/GPU 성능 인과 판정이나 실플레이 15초 해소를
선언하지 않는다. `tree.quit` 이후는 엔진/드라이버/OS 종료 구간으로 분리한다.
그 세부 구성 요소를 이 계측만으로 서로 귀속하지 않는다.

원본 `godot2026-09-13T07.50.32.log`의 validate 거부 반복 및 마지막
`TOWER_SAVE_DRAIN_TIMEOUT ... active=0 pending=1`은 읽기 전용으로 확인했다.
과거 나머지 약 11초의 시간표는 원본 로그에 없으므로 **귀속 미검증**이다.
지시문의 `10.50.46` 로그는 현재 로그 폴더에 없어 그 remove_child 오류의
원문을 확인했다고 주장하지 않는다. 씬 teardown 수리는 S10 범위 밖이다.
최종 실창 로그에는 `ObjectDB instances leaked at exit` 및
`WritheEmberMaterial: unknown preset 'smasher_void_phantom_writhe'` warning이 남았다.
이는 GDScript warning scan의 경고와 다르며, serious-error classifier는 0으로
판정한다. 이번에 생긴 회귀인지 동일 base의 누수인지 대조하지 않았으므로
**누수의 기원은 미검증**이다. `remove_child` 오류는 이 표본에서 나오지 않았다.
누수 수리 및 오랜 실플레이 후 teardown 재현은 별도 owner 후속이다.

## 5. 산적 encounter 판정과 Stage 2 소유자

현재 catalog의 `ENCOUNTERS.sanjeok`는 **stage 1, variant podo, boss_ember 3**이다.
실제 `Checkpoint.resolve_encounter`는 scripted event의 `in_combat` visit에서
이 catalog 항목과 `source_node_id`, `node_resolution_id`를 반환한다.
따라서 로그의 `loading:smasher:7:dalji`를 산적으로 단정한 지시문 가설은
이 기준 HEAD에서 성립하지 않는다.

실행 증거는 `S10_SANJEOK resolve={...} policy=event_boundary_restart
mismatch_reason=combat_encounter`다. `Checkpoint.validate`의 해당 거부 조건은
`checkpoint.encounter.stage != checkpoint.owners.stage`이다. 실제 owner schema를
그대로 둔 유효 checkpoint의 encounter stage만 바꿔 정확한 이유를 검증했다.
원본에서 거부된 미저장 snapshot 자체가 없으므로 당시 어떤 값을 서로 달리
캡처했는지까지 로그만으로 복원할 수는 없다.

산적 scripted-event COMBAT은 기존 S4의 전투 시작/승리·카드 완료 프로토콜
소유다. S5 numeric COMBAT 공유만으로 checkpoint 대상으로 승격하지 않는다.
S10에서는 `event_combat_checkpoint_out_of_scope`를 한 번 남기고 즉시 통과한다.
S4 이벤트 경계 재개와 S3 fanout 회귀 검증으로 기존 동작을 유지했다.

Stage 2의 원인은 **실제 rage owner와 registry key가 서로 다른 생성 경로**인
점이다. `stage2_pillar_background.gd`는 내부 `boss_rage_state`를 직접 생성한다.
`gameplay_stage_module_catalog.gd`의 `stage2_boss_rage_state`는 별도 lazy 등록이며
일반 Stage 2 생성만으로 그 cached key가 생기지 않는다. Tower checkpoint 준비는
`battle_scene_match_event_driver.gd`의 Tower transition 조건에서 별도로 수행된다.
누락된 key에 더미 인스턴스를 생성하면 실제 전투 rage와 다를 수 있다. 소유자 통보
대상은 Stage 2 background/rage 초기화 및 해당 registry/entry 연결 담당이다.
S10은 이 생성·연결을 수리하지 않았다.

## 6. 씰과 실제 종료 코드

전체 원본 증거: `D:/codex_tmp/s10_evidence_20260913`.
`s10_seals.json`, `matrix_0.json`, `matrix_1.json` 및 각 `.log`를 보존했다.
아래 W/R/S는 각각 write child / fresh read child / supervisor 단언 수다.
단언 실패는 엔진 오류와 구분한다. 강제종료 child는 `OS.kill=OK` 이후 Godot
exit accessor가 `-1`을 반환하며, 이를 정상 종료 코드라고 부르지 않는다.
정상 reader와 표준 wrapper의 실제 exit를 따로 검사한다.

| 씰 | OFF / ON 양성 | OFF / ON 역레그 실제 증거 |
|---|---|---|
| missing owner 즉시 서브 | 3회 실제 득점, 대기·modal 없음, disk bytes 불변 | `block`: W48/실패6, `wait_state=failed budget_usec=10000000`, wrapper 1 / 1 |
| 강제종료 후 이전 경계 | W48/R10/S13, 모두 `failures=[]`, reader exit 0 | `resume`: W49 통과, R11/실패3, S13/실패2, reader와 wrapper 1 / 1 |
| 전투당 로그 1회 | 구간 내 실제 SKIPPED 로그 정확히 1회 | `log`: W48 통과지만 S8/실패1, 실제 로그 3회, wrapper 1 / 1 |
| rejected terminal | `state=rejected launches=1`, 명시 retry 호출 3회 후에도 추가 worker 0 | `retry`: W48/실패5, `state=retrying launches=4`, wrapper 1 / 1 |
| 불완전/종결 drain 즉시 | 최종 양성에서 종결 5/5 µs, 불완전 11/11 µs | `drain`: 실제 4,019,846 / 4,019,426 µs, cancelled=false, W48/실패1, wrapper 1 / 1 |
| 실제 디스크 쓰기는 대기 | S1 during_write에서 절반 temporary 파일/primary 없음 단언 후 latch 해제, 정확한 완성본 reopen | `write`: active worker 무시, W48/실패1, wrapper 1 / 1 |
| IO 실패 modal 보존 | 실제 `temporary_write error=13`, failed modal 및 serve lock, 같은 요청 repair 후 durable | `modal`: W48/실패1, wrapper 1 / 1 |
| 기존 S5 | OFF W175/R170/wait180/S16, ON W180/R170/wait180/S16, 모두 실패 배열 비어 있음 | missing-owner 역레그 wait180/실패2, S16/실패2, wrapper 1 / 1 |

최신 양성의 실제 줄은 `regressions_off_2.log`, `regressions_on_2.log`의
`S10_CHECKS mode=write assertions=48 failures=[]`,
`mode=read assertions=10 failures=[]`,
`S10_SUPERVISOR assertions=13 failures=[]`이다. resume 역레그는
`s10_activation_reverse_off/on.log`이며 3개 실제 실패는
`abrupt skipped battle resumes the prior stable boundary`,
`abrupt shutdown preserves exact pre-battle disk bytes`,
`skipped battle never claims a score-checkpoint restore`다.
나머지 역레그는 `s10_matrix_{0,1}_{block,log,retry,drain,write,modal}.log`에
원본 배열이 있다. 모든 역레그의 engine-error 개수는 0이다.

표준 wrapper의 최종 통과 영수증:

| 실행 | 실제 exit / terminal | 범위 |
|---|---|---|
| `regressions_off_2` | 0, `PASS=4 FAIL=0 TOTAL=4` | S10, S1, S3, S4 |
| `regressions_on_2` | 0, `PASS=5 FAIL=0 TOTAL=5` | S10, S1, S3, S4, S6 |
| `regression_receipts_off` | 0, `PASS=4 FAIL=0 TOTAL=4` | S2, S6, S7, application quit |
| `regression_receipts_on` | 0, `PASS=4 FAIL=0 TOTAL=4` | S5, S2, S7, application quit |
| `focused_off_1` | 0, `PASS=2 FAIL=0 TOTAL=2` | 기존 S5 OFF 통과 재사용; 당시 S10은 최신 activation 씰로 대체 |
| `headless_2` | 0, `Godot headless load check passed.` | 실제 graceful shutdown marker, serious errors/leaks 없음 |
| `warning_all` | 0, `checked 8/8`, no GDScript warnings | 접촉 `.gd` 8개, 전부 `res://` Paths |
| `warning_final` | 0, `checked 1/1`, no GDScript warnings | 최종 변경한 S10 fixture 재검사 |
| `warning_qa_final` | 0, `checked 1/1`, no GDScript warnings | 최종 QA readiness 조건 재검사 |
| `harness` | 0, `agent harness verification: ok` | 격리 트리에 ignored mirror 생성 후 10 tests OK |
| `inventory_candidate` | 0, `Focused smoke inventory: ok` | immutable tree 7067c3a7b2381b1c814c90ded4511050521c93c2, 505 tests, errors 0 |

S1 `checks=442 failure_array=[]`, S2 `assertions=255 failures=[]`, S3
OFF/ON 1665/1678, S4 W15/R193/S9, S6 W206/R52/S9, S7 84의 실제 비공허
단언을 확인했다. S5 wait의 새 negative는 `s5_missing_reverse_off/on.log`에서
`unavailable checkpoint is retired without a durable receipt`와
`missing owner immediately opens serve without a failure surface`를 검출했다.
CI와 pre-push는 같은 위치에 신규 smoke를 추가했다. 기존 5개 missing smoke는
기준 tree와 동일한 명시 allowlist이며 new/stale/errors 모두 0이다.
full nightly를 실행한 것으로 확대 해석하지 않는다. `git diff --check` 및
staged diff check는 커밋 직전에도 검사한다.

## 7. 신규 씰이 고정하는 생산 전제

1. 득점 호출의 owner는 실제 current_scene이고 Tower flow의 COMBAT 경계다.
   정상 scoreboard 결과 0은 계속 기다리고, 비zero 결과는 한 번만 소비한다.
2. checkpoint capability는 현재 manifest와 cached owner를 사용한다. 어느
   stage에 어떤 owner가 항상 있다고 테스트에 박지 않는다. 제거 대상은
   현재 준비된 schema에서 선택하고, 제거 직전에 실제 존재를 단언한다.
3. 건너뛰기 latch의 수명은 `begin_entry`부터 다음 battle entry까지다.
   첫 capture부터 불가인 전투에는 새 durable checkpoint가 없으며 이전 경계가
   존재한다. 이전 성공 checkpoint의 소급 폐기까지 검증한 씰은 아니다.
4. stable boundary는 S1을 통해 먼저 디스크에 저장한다. 메모리 사본만으로
   재개 성공을 판정하지 않는다. kill 이후의 새 process/PID와 정확한 파일 hash,
   production resume activation을 모두 확인한다.
5. S1 `validate_*`는 disk admission 이전 결정적 검증이다. prefix가 향후 다른
   단계에 쓰이면 이 분류를 재검사해야 한다. IO failure와 delete/cancel은
   무조건 rejected로 바꾸지 않는다.
6. worker slot은 한 개다. 검수 §3 수정에 따라 종료 시작 시 정상 대기 요청의
   ID 한 개를 보존한다. 기존 worker 뒤에서 같은 예산으로 딱 한 번 시도하며,
   종료 중 실패는 새 시도 권리를 만들지 않는다. rejected/불완전 capture는 제외한다.
7. IO 씰의 error 13은 권한/쓰기 불가 주입이다. 실제 사용자 디스크를 가득
   채우지 않는다. 부분 파일 씰은 실제 S1 write midpoint에서 mutex/latch로
   정지하므로 단순 sleep writer로 대체하지 않는다.
8. 즉시성 단언의 100 ms는 누락 owner의 저장 대기 검출용 여유다. 프레임 예산
   또는 제어된 실플레이 성능 승인을 뜻하지 않는다. 4초 역레그는 wall clock을
   실제로 기다리며, 10초 serve 역레그는 S5의 test clock으로 deadline을 넘긴다.
9. 산적 identity는 authored catalog와 resolver를 사용한다. 일반 map 전투
   fixture의 stage 선택은 테스트 제어 조건이고 모든 stage의 존재 보증이 아니다.
10. fixture user directory, 기록·manifest·save slot은 모두 private다. 원본 사용자
    슬롯을 만질 권한은 테스트에 주지 않는다. original log는 수정하지 않는다.
11. 실창 계측은 실제 production scene과 Vulkan이다. epoch clock과 외부
    Process.ExitTime으로 tail을 계산하므로 시스템 clock 변경이 있으면 tail
    표본은 폐기해야 한다. 정상 종료 표본은 당시 동시 process 목록과 함께 해석한다.
12. S5에서 S10이 명시적으로 대체한 missing owner / unavailable durable base
    대기 정책만 변경했다. 나머지 실패 UI, 입력 격리, modal 수명, score 순서,
    restore, cancel, RNG 및 tombstone 씰을 완화하지 않는다.

## 8. 선재 RED, 범위 밖, 접촉 경로

초기 missing-import 실행은 assertion 통과와 별개로 wrapper RED였다. 원본을
지우지 않고 hash 일치 cache 준비 뒤 해당 실패 검사만 다시 실행했다.
새 resume activation 검사의 첫 시도는 fixture가 modal lease보다 owner를 먼저
free하는 cleanup 오류를 발견했다. 활성화 검증 뒤 owner가 살아 있을 때 flow를
reset하도록 **새 픽스처에서** 고쳤고, 원본 실패 로그도 남겼다.

본 트리의 미커밋 Ponk 작업은 후보에 가져오지 않았다. 본 트리 full scan/nightly와
사용자 슬롯을 사용하는 형제 실행을 통과했다고 주장하지 않는다. 형제 스모크는
autoload 이전부터 private user config로 격리해 실행한 결과만 기록한다.

하지 않은 것: Stage 2 rage 항상 생성/실제 owner 재결합, 산적 전투 로직 변경,
S9 공 물리, stable_boundary 목록, S1 store·codec 디스크 계약, 사용자 save 수정,
원본 로그 삭제, 본 트리 통합·푸시, 원본 15초 정지 해소 선언.

최초 제출 `c40e5b578`의 접촉 경로 전체(14개; 재제출 증분은 아래 §9):

- `.github/workflows/godot-ci.yml`
- `docs/godot_module_ownership_ledger.md`
- `docs/godot_port_architecture.md`
- `docs/tower_run_autosave_s10_checkpoint_degrade_codex_report.md`

- `godot/scripts/core/application_quit_coordinator.gd`
- `godot/scripts/tower_ascent/tower_ascent_run_save_coordinator.gd`
- `godot/scripts/tower_ascent/tower_ascent_run_save_receipt.gd`
- `godot/scripts/tower_ascent/tower_combat_checkpoint_gate.gd`
- `godot/tests/support/tower_combat_wait_fixture.gd`
- `godot/tests/support/tower_combat_degrade_fixture.gd`
- `godot/tests/tower_combat_checkpoint_degrade_smoke.gd`
- `godot/tools/run_pre_push_checks.ps1`
- `godot/tools/run_tower_checkpoint_shutdown_qa.ps1`
- `godot/tools/tower_checkpoint_shutdown_qa.gd`

## 9. 검수 §3 재제출 — 정상 종료 대기 요청 보존

`tower_run_autosave_s10_review_verdict.md` §3의 변경만 수행했다. 동일 격리
브랜치에서 `c40e5b57876350d4f48dc2d7b03a872b44f2859f`를 직접 부모로 하는
후속 커밋이다. 건너뛰기·산적 판정·Stage 2 소유자·종료 계측 코드는 재작업하지
않았다. 관제탑이 확인한 이전 PASS와 계측의 한계는 위에 역사적 증거로 유지한다.

생산 변경은 `TowerRunSaveCoordinator`의 종료 시 정상 대기 요청 admission이다.
`begin_shutdown`에서 현재 정상 대기 요청의 ID를 하나 보존하고, 기존 worker
완료 뒤 `advance_shutdown` 또는 closing `poll`에서 원래 deadline 안에 시작한다.
IO 실패 이력은 메모리 대기열의 `write_error`로 구별한다. 검증 거부 receipt는
terminal 상태를 유지하며 대기열에서 제외한다. `_shutdown_pending_id`를 launch
전에 소모하므로 drain 중 실패하거나 thread 시작이 실패해도 자동 재실행하지
않는다. S2의 실패 후 명시 재시도를 위한 dirty payload는 비활성 상태로 유지한다.

새 씰은 현재 S10 private-process supervisor에 연결한
`tower_shutdown_queue_fixture.gd`다. 실제 S1 `_checkpoint("during_write")`에서
N writer를 latch로 잡고, 정상 경계의 `run_state.gold`를 17 증가시킨 N+1을
실제 `request_snapshot`으로 대기시킨다. 종료 완료 뒤 별도 S1 Store로 reopen해
generation 2 및 **N+1 snapshot 전체 일치**를 확인한다.

`rejected`는 정상 생산 경로상 이미 대기열에서 빠진다. 방어 씰은 실제 S1
검증으로 얻은 rejected receipt와 입력을 N writer 뒤에 다시 배치한다는 점을
명시한다. 종결 입력을 허용하는 역레그는 그 잘못된 worker에 cooperative delay를
주어 200 ms drain 예산 소모를 검출한다. 추가 worker가 없고 N만 디스크에 남아야
양성이다. 불완전 capture 제외는 기존 S10 씰을 그대로 실행한다.

추가 고정 조건은 IO 실패 요청의 마지막 성공/재실패 각 1회, 0 ms 예산에서
N+1 시작 금지다. 총 새 단언 33개이며, N writer의 완료를 기다리는 시간도
종결 대기열 표본의 elapsed에 포함한다. 이를 순수 callback 시간으로 부르지 않는다.

| 씰 | OFF / ON 양성 | 역레그 실제 결과 (OFF / ON) |
|---|---|---|
| 정상 N+1 보존 | `generation=2 launches=2 durable_next=true`, 160,076 / 148,514 µs | `queue_drop`: `generation=1 launches=1 durable_next=false`, 새 단언 33 중 실패 5, wrapper 1 / 1 |
| 종결 대기열 제외 | `generation=1 extra_launches=0 timed_out=false`, 34,886 / 32,251 µs | `queue_rejected`: `extra_launches=1 timed_out=true`, 199,827 / 200,003 µs, 새 단언 33 중 실패 2, wrapper 1 / 1 |
| 과거 IO 실패 최종 시도 | repair 시 launches=2, durable=true, dirty=false | 위 queue_drop이 마지막 시도 손실도 검출 |
| 최종 IO 시도 재실패 | launches=2, durable=false, dirty=true; 반복 poll에도 추가 실행 0 | 같은 queue_drop에 포함 |
| 예산 만료 | 0 ms에서 launches=1, durable_next=false, timed_out=true | N+1 admission 미실행 확인 |

`rev1_final_off/on.log`: `S10_SHUTDOWN_QUEUE_CHECKS assertions=33 failures=[]`,
전체 S10 write 81 / read 10 / supervisor 13, 모두 `failures=[]`.
실제 wrapper는 양쪽 **exit 0, `PASS=1 FAIL=0 TOTAL=1`**이다.
`rev1_focused_off/on.log`의 S10+S2 묶음도 양쪽 **exit 0,
`PASS=2 FAIL=0 TOTAL=2`**, S2 `assertions=255 failures=[]`로 통과했다.
역레그 원본은 `rev1_drop_off/on.log`, `rev1_rejected_off.log`,
`rev1_rejected_on_2.log`다. 각 wrapper **exit 1**, write 81 / supervisor 7의
비어 있지 않은 실패 배열을 확인했고 engine-error는 0이다.

`rev1_headless.log`: 실제 exit 0 / `Godot headless load check passed.`.
`rev1_warning.log`: 접촉 3개 `res://` Paths checked 3/3, exit 0, 경고 없음.
`rev1_warning_final.log`: 최종 IO 오류 분류 확장 후 coordinator checked 1/1,
exit 0, 경고 없음. 이전 S5·S1·S3·S4·S6·S7 및 수용된 무관 역레그는 관제탑의
재사용 허용에 따라 최초 제출 PASS를 인용하고 다시 넓혀 실행하지 않았다.
CI/pre-push 목록과 종료 계측 도구는 바꾸지 않았다.

변경하지 않은 `run_tower_checkpoint_shutdown_qa.ps1`로 실제 Stage 2 전투 화면에서
종료를 재실행했다. OFF/ON 모두 **wrapper/engine exit 0**, 단언 7개 `failures=[]`,
`S10 windowed shutdown QA passed. exit=0`, serious_errors 0이다. Godot 4.6.2
Forward+ Vulkan / RTX 5070, 2020×1246 캡처에서 보스·플레이어·기둥 HUD와 서브 상태를
직접 확인했다. private user 경로와 BelowNormal 우선순위를 사용했다.

| 구간 (ms) | 불씨 OFF | 불씨 ON |
|---|---:|---:|
| audio stop | 1.010 | 1.199 |
| save begin | 0.098 | 0.084 |
| scene teardown | 580.789 | 153.570 |
| clear caches | 0.064 | 0.058 |
| audio drain | 306.867 | 308.117 |
| **save drain** | **0.095** | **0.072** |
| request → tree.quit (monotonic) | 920.998 | 495.099 |
| tree.quit → process exit (wall) | 554.091 | 565.627 |
| **request → process exit (wall)** | **1,476.091** | **1,060.627** |

원본은 증거 디렉터리의 `rev1_vulkan_off_wrapper.log` / `rev1_vulkan_on_wrapper.log`,
`rev1_vulkan_off/` / `rev1_vulkan_on/` 아래 PID별 log·PNG·timing JSON이다.
OFF PID 45472, ON PID 41648이며 동시 process 목록도 각각
`rev1_vulkan_off_processes.json` / `rev1_vulkan_on_processes.json`에 보존했다.
다른 편집기·플레이 세션이 있어 **CONTENTION=UNVERIFIED**다. 이 짧은 세션은 원본의
약 11초를 귀속하는 증거가 아니며, 기존 Writhe preset 경고와 ObjectDB leak 경고의
수용된 한계도 유지한다. 정상 대기열 자체의 N+1 보존은 위 S1 디스크 씰로 입증했다.

본 트리와 사용자 저장·로그는 편집하지 않았다. 임시 경로 오류였던
`rev1_rejected_on.log`는 **단언 실행 전 환경 RED**로 보존하고 역레그 증거에서
제외했다. 검증 wrapper의 private `.godot/codex_logs` 경로가 사라진 원인은
확인하지 않았고, task-local 로그 디렉터리를 다시 만든 후 새 이름으로 실행했다.
원본 실패 로그를 지우거나 본 트리 환경을 바꾸지 않았다.

이번 커밋 증분 6경로:

- `godot/scripts/tower_ascent/tower_ascent_run_save_coordinator.gd`
- `godot/tests/support/tower_combat_degrade_fixture.gd`
- `godot/tests/support/tower_shutdown_queue_fixture.gd`
- `docs/godot_port_architecture.md`
- `docs/godot_module_ownership_ledger.md`
- `docs/tower_run_autosave_s10_checkpoint_degrade_codex_report.md`

## 10. 검수 §9 재제출 — 현재 HEAD 리베이스, v12와 F5

위 §1–9의 수치는 각 이전 제출 시점의 증거다. 이번 재제출은 같은 브랜치의
`6b097b0e006e59a7d8824a2d76c35048c7874f44`를, 요청 처리 시작 시 본 트리 HEAD
`962f658b7d0b732df5a1c28e884bcec1f499297a` 위에서 전량 검증했다. 최종 확인 중
본 트리에 문서 전용 커밋 하나가 추가되어 `d6a0edac686bcc2f4eb27366a5f73992b8bfba69`
위로 다시 리베이스했다. 기존 두 커밋은 최종적으로 각각
`ef1c497b4` / `04f9d7530`로 재작성됐으며, 리베이스 전 두 커밋은 외부
`rev2_pre_rebase.bundle` 및 `rev2_pre_rebase.json`에 보존했다.

추가된 본 트리 변경은 `docs/feedback25_a_rev1_icon_measure_prewarm_cost_codex_handoff.md`
한 파일뿐이다. 최종 리베이스에 충돌은 없었고 검증한 GDScript 11개 모두
`rev2_validation_summary.json`의 SHA256과 동일함을 확인했다. 따라서 runtime 씰과
Vulkan 결과는 그대로 유효하며, 최종 Git tree의 inventory/diff 검사만 다시 실행했다.

### 충돌과 소유권

실제 충돌은 `tower_combat_checkpoint_gate.gd`의 세 구역뿐이었다. 다른 자동 병합
경로는 diff로 확인했다. F5의 `_debug_combat_override`와 S10의
`_checkpoint_skipped`를 별도 상태로 유지한다. `accepted_score`는 F5부터 확인해
**false로 저장 admission을 거부**하고, S10 건너뛰기는 그 뒤에서 **true인
pass-through gate**로 처리한다. 두 플래그가 겹쳐도 F5가 우선한다.

`_retire_boundary()`는 자연 경계를 정리하면서 skip latch도 해제한다. F5는 이
함수로 미승인 capture·게이트 대기·낡은 receipt 연결을 정리하지만, 이미 승인된
쓰기는 coordinator에서 끝까지 진행한다. `_skip_checkpoint()`는 기존처럼
`_cancel_capture()`를 호출하고 skip latch를 유지해 전투당 로그 1회를 보존한다.
자연 `begin_entry`는 두 정책을 해제한다. `_restoring` 보호 및 v12 guest의
`finish_restore` 복원 순서는 기준 HEAD 그대로이며 덮어쓰지 않았다.

### 재검증에 맞춘 픽스처

- S1의 과거 "12 거부" 전제를 **8–12 수용, 7/13 거부**로 갱신했다. 실제
  codec·store·RunState 버전 정책은 변경하지 않았다. S10은 실제 생성한 경계와
  강제종료 후 별도 프로세스로 다시 연 경계가 v12이며 `guest_guardian`을 포함함을
  명시적으로 단언한다. guest 저장 씰로 pending/active/legacy/invalid 상태도 검증한다.
- 기존 F5 pending 씰의 capture-only coordinator와 picker reset stub은 유지한다.
  capability 조회에만 현재 생산 registry를 준비하여, S10 manifest 확인을 우회하지
  않고 실제 피커 Enter → 전환 → 미승인 경계 폐기를 검사한다.
- S5의 기존 F5 검사(내구 완료 후, 미승인 capture 중, 승인 worker 대기 중,
  자연 전투 복귀)를 전부 유지했다. 추가 7개 단언은 S10 skip → F5 전환,
  소유자 회복 후에도 저장 거부, 실 저장 요청 수 불변, 자연 진입의 두 플래그 해제를
  고정한다. `debug_skip_order`는 테스트 subclass가 skip을 먼저 판단하도록 뒤집어
  플래그 중첩 단언의 RED를 요구한다. 중첩은 방어 조건을 위한 명시적 주입이다.

### 실제 실행 증거

모든 새 로그는 외부 증거 디렉터리의 `rev2_*` 이름이다. `rev2_runner.py`는 실행마다
서로 다른 private project/user 경로를 만들고 소스와 import를 읽기 전용으로 연결한다.
원래 저장·로그 및 이전 실행 증거를 덮어쓰지 않는다. repository 래퍼의 명시적
`-AllowDuringPlay`, 측정 레인 가드, BelowNormal 검증, PID별 로그를 유지했다.

양성으로 실행한 서로 다른 18종 중 **16종은 OFF/ON 모두 GREEN**, 추가 회귀 2종은
기준 HEAD와 동일한 RED다. S10 9종·F5 3종·guest 5종의 역레그는 OFF/ON 총
**34회 모두 의도한 wrapper exit 1**을 확인했다. full nightly를 실행한 것은 아니다.

guest 역레그 원본은 `rev2_guest_negative_off/on_*.log`다. `save_status` 1개,
`detached_victory_hook` 4개, `cleanup` 3개, `no_pending` 1개, `egg` 1개의
오류 단언을 각각 검출했고 SCRIPT ERROR는 0이다. v12의 invalid guest 거부,
승리 훅 연결, 생명주기 정리와 영구 수호령 획득 분리를 유지한다.

추가 F5/정책 역레그 `rev2_f5_off/on_{missing_owner,debug_override,debug_skip_order}.log`는
각각 **wrapper exit 1**, wait 단언 208개와 supervisor terminal을 확인했다.
실패는 각각 2개 / 11개 / 1개이며 OFF/ON 동일하다. `debug_skip_order`는
`F5 exclusion precedes the S10 pass-through admission when flags overlap`만
실패해 충돌 처리 순서를 직접 반증한다. SCRIPT ERROR는 모두 0이다.

`rev2_warning.log`: 실제 **exit 0, checked 11/11**, GDScript 경고 없음.
`rev2_headless.log`: 실제 **exit 0**, `Godot headless load check passed.` 및
graceful headless shutdown terminal을 확인했다.

회귀 묶음 `rev2_regressions_off/on.log`의 실제 결과는 각각 **exit 1,
PASS=11 FAIL=3 TOTAL=14**다. S0 snapshot recovery, S2, S3, S4, S6, S7,
capture budget, guest save/lifecycle, F5 runtime reset/floor grouping 11종은 통과했다.
S2 255, S3 1665/1678, S4 write 15/read 192/supervisor 9, S6 write 206/read 52,
S7 84, capture budget 18, guest save 68, guest lifecycle 74 단언을 확인했다.
guest lifecycle은 실제 `finish_restore`의 소유자 복원 후 guest 복원 순서와 두
cooldown의 보존도 검사한다. 나머지 3종의 환경/기준 실패는 아래에 분리했다.

S10 지시문의 일곱 역레그와 §3의 두 역레그를 **모두 OFF/ON 재실행**했다.
아래 각 실행은 실제 wrapper **exit 1**, `PASS=0 FAIL=1 TOTAL=1`, SCRIPT ERROR 0,
비어 있지 않은 실패 배열과 supervisor terminal을 확인했다.

| 역레그 | 검출된 실패 (OFF/ON 동일) |
|---|---|
| `block` | 즉시 서브 / 가짜 checkpoint 금지 6개 |
| `log` | 실제 전투당 skip 로그 1회 위반 1개 (supervisor) |
| `retry` | rejected 종결 / 재시도 금지 / 실행 횟수 5개 |
| `drain` | 불완전 capture만으로 4초를 기다림 1개 |
| `write` | 실제 디스크 worker를 기다리지 않음 1개 |
| `modal` | IO 실패창과 서브 잠금 누락 1개 |
| `resume` | 새 프로세스에서 이전 경계·원본 bytes·score restore 금지 3개 |
| `queue_drop` | N+1 내구화 및 IO 마지막 시도 누락 5개 |
| `queue_rejected` | 종결 요청 추가 worker / 200 ms 예산 소모 2개 |

원본: `rev2_s10_off/on_block.log`, `rev2_s10_off/on_log.log`, 나머지는
`rev2_s10_off/on_2_{retry,drain,write,modal,resume,queue_drop,queue_rejected}.log`.
`resume`는 write 83 / read 12 / supervisor 13, 다른 역레그는 write 82와
supervisor 7–8 단언이다. 내부 단언 성공만으로 wrapper 실패를 덮지 않았다.

`rev2_initial_off_2.log` / `rev2_initial_on_2.log`는 각각 **wrapper exit 0,
PASS=4 FAIL=0 TOTAL=4**다. S1 `checks=447 failure_array=[]`, 실제 피커
`F5_PENDING_CHECKS assertions=15 failures=[]`, S5 write 164/163 · read 170 ·
wait 208 · supervisor 16, S10 write 82 · read 11 · supervisor 13을 확인했다.
실패 배열은 모두 비어 있고 S10의 종료 대기열 단언 33개 및 F5 합류 단언 7개도 포함된다.

| v12/S10 양성 관측 | OFF | ON |
|---|---:|---:|
| 정상 N+1 | generation 2, launches 2, 167,185 µs | generation 2, launches 2, 156,468 µs |
| 종결 backlog | generation 1, 추가 worker 0, 25,624 µs | generation 1, 추가 worker 0, 24,418 µs |
| rejected만 있는 종료 | 10 µs | 10 µs |
| 불완전 capture만 있는 종료 | 12 µs | 10 µs |

위 정상/종결 backlog 시간은 실제 진행 중이던 S1 writer의 나머지 쓰기를 포함한다.
양쪽 모두 정상 N+1의 전체 스냅샷 일치, IO 최종 시도 1회, 0 ms 예산의 추가
admission 금지도 통과했다. 통제된 성능 인과 측정으로 해석하지 않는다.

실창 종료는 `rev2_vulkan_off.log` / `rev2_vulkan_on.log`에서 **wrapper/engine
exit 0, S10_QUIT_CHECKS assertions=7 failures=[]**, serious_errors 0을 확인했다.
각 디렉터리의 2020×1246 PNG를 직접 확인했다. Godot 4.6.2 Forward+ Vulkan /
RTX 5070의 실제 Stage 2 전투·기둥 HUD·서브 화면이다. 계측 코드는 변경하지 않았다.

| 종료 구간 (ms) | OFF, PID 14264 | ON, PID 47140 |
|---|---:|---:|
| audio stop | 0.790 | 0.804 |
| save begin | 0.092 | 0.097 |
| scene teardown | 122.048 | 101.661 |
| clear caches | 0.081 | 0.078 |
| audio drain | 309.333 | 307.835 |
| **save drain** | **0.062** | **0.088** |
| request → tree.quit (monotonic) | 465.589 | 442.420 |
| tree.quit → process exit (wall) | 512.454 | 542.723 |
| **request → process exit (wall)** | **976.454** | **984.723** |

원본은 `rev2_vulkan_off/tower_s10_quit_46748_20260913030959397` 및
`rev2_vulkan_on/tower_s10_quit_41384_20260913031113425`의 log/PNG/timing JSON이다.
`rev2_vulkan_off/on_processes.json`에 동시 Godot 프로세스를 보존했다.
**CONTENTION=UNVERIFIED**이며, 짧은 재현 세션의 수치를 원본 장시간 플레이의
15초 종료에 소급하지 않는다. 기존 Writhe preset / ObjectDB leak 계열 경고는
남아 있고 이번 변경으로 수리했다고 주장하지 않는다.

### 선재·환경 RED와 범위

회귀 묶음의 `lingpet_guest_companion_smoke`는 단언 47개와 engine exit 0 뒤
`monkeyring_companion_click_reaction_anim.png`의 import 부재로 wrapper RED였다.
격리 소스·donor 소스 SHA 및 `.import` 일치를 검사한 뒤 두 import 파일만 격리
캐시에 보충했다. 소스 SHA는
`b4c86dfaa1868e52063e7ad3ec0783b2183c9ea0b21d70ccee96f9f751922a30`,
준비 영수증은 `rev2_monkey_cache.json`이다. 원본 사용자 캐시에는 쓰지 않았다.
`rev2_guest_cache_off/on.log`로 해당 씰만 다시 실행해 양쪽 **wrapper exit 0,
PASS=1 FAIL=0 TOTAL=1**, 단언 47개와 terminal을 확인했다.

`debug_menu_direct_switch_smoke`와 `tower_ascent_vertical_slice_smoke`는
**기준 HEAD에서도 동일한 RED**다. `git archive 962f658b7...`로 scripts/scenes/
tests/tools/shaders/project 설정 53,482,673 bytes를 별도 private source에 복원해
`rev2_baseline_off/on.log`로 비교했다. 양쪽 **wrapper exit 1,
PASS=0 FAIL=2 TOTAL=2**, 후보와 정확히 같은 오류 7개다.

- debug 메뉴: F5에서 F9로 전환할 때 이전 피커 닫힘과 ball-speed 열림 2개.
  이 검사는 engine exit 0이어도 오류 때문에 wrapper가 실패한다.
- vertical slice: `title`/`title_closed` 경계에서 제목·route aim 재생 금지 및
  첫 전투 1회 진입 4개, run-state 경제 Dictionary 전체 일치 1개.
  wrapper/engine exit 1이다.

두 선재 실패의 생산 소유자·테스트는 수정하지 않았다. F5의 저장 격리·미승인
capture 폐기·승인 쓰기 내구화·자연 복귀는 별도 실제 게이트/피커 씰로 검증한다.
S4 ON child에서 ObjectDB leak 경고도 관측했으나 단언/래퍼는 통과했고, 이 경고의
소유권을 이번 리베이스에 귀속하지 않는다.

최초 리베이스 probe `rev2_probe.log`는 **exit 1, PASS=0 FAIL=2 TOTAL=2**였다.
S1은 실제 `schema=12 found=true`를 잘못 거부하던 단언 하나였고, F5 최소 픽스처는
필수 소유자 부재로 capture가 시작되지 않아 대기 전제 네 개가 실패했다. 위에서
픽스처만 수정했고 그 원본 실패를 보존했다.

`rev2_initial_off/on.log`는 다른 세션의 `LANE_BUSY.flag` 때문에 엔진 실행 전에
래퍼가 차단된 **환경 RED**다. 플래그·토큰을 바꾸지 않고 해제 뒤 새 이름으로
실행했다. 환경 차단을 의도한 역레그 실패로 세지 않는다.
`rev2_s10_off/on_retry.log` 및 `rev2_s10_off/on_drain.log`도 다시 점유된 레인에
차단되어 단언 실행이 없었다. 같은 exit 1이라도 역레그 증거에서 제외하고
`rev2_s10_off/on_2_*`로 재실행했다. 이후 runner도 레인 차단을 별도 분류하고
다음 실행 전 해제를 기다리도록 했다.

최종 tip과 검증한 Git tree, 인덱스/작업 트리 상태는 외부 `final_git_rev2.txt`에
기록한다. 기준 대비 전체 접촉은 17경로다. 본 트리 파일·인덱스 편집, 통합, 푸시,
사용자 실 저장·로그 쓰기는 수행하지 않았다. 같은 격리 브랜치를 `review_pending`으로
보존한다. CI/pre-push의 S10 등재는 리베이스에서 유지했고 기존 F5 합류 씰은 S5에서
실행된다. 최종 staged tree를 대상으로 inventory와 diff check를 실행한다.

- `.github/workflows/godot-ci.yml`
- `docs/godot_module_ownership_ledger.md`
- `docs/godot_port_architecture.md`
- `docs/tower_run_autosave_s10_checkpoint_degrade_codex_report.md`
- `godot/scripts/core/application_quit_coordinator.gd`
- `godot/scripts/tower_ascent/tower_ascent_run_save_coordinator.gd`
- `godot/scripts/tower_ascent/tower_ascent_run_save_receipt.gd`
- `godot/scripts/tower_ascent/tower_combat_checkpoint_gate.gd`
- `godot/tests/stage_debug_picker_pending_checkpoint_smoke.gd`
- `godot/tests/support/tower_combat_degrade_fixture.gd`
- `godot/tests/support/tower_combat_wait_fixture.gd`
- `godot/tests/support/tower_shutdown_queue_fixture.gd`
- `godot/tests/tower_ascent_run_save_store_smoke.gd`
- `godot/tests/tower_combat_checkpoint_degrade_smoke.gd`
- `godot/tools/run_pre_push_checks.ps1`
- `godot/tools/run_tower_checkpoint_shutdown_qa.ps1`
- `godot/tools/tower_checkpoint_shutdown_qa.gd`
