# S11 정산 진입 폐기 구현 보고

> 아래는 `8296e87bd`의 최초 제출 증거다. §3의 진입 대기 정책과 즉시-kill
> 판정은 [R1 보고](tower_run_autosave_s11_r1_implementation_report.md)로 대체한다.
> 나머지 검증은 관제탑 판정에 따라 재사용한다.

**판정: 구현 후보, 착지 보류. 비차단 폐기 확정 전 강제종료 창은 남는다.**
정산 진입 폐기, 정산 export/restore 제외, 옛 정산 저장의 메뉴 폐기를 구현했다.
그러나 `request_delete`를 발행한 직후 워커가 tombstone을 확정하기 전에 죽으면
직전 경계가 남는다. 이 엄격한 S11 양성 씰을 GREEN으로 보고하지 않는다.

## 작업 경계

- 재사용 트리: `E:/codex_tmp/bosspong_autosave_s6_9c44dfecf`.
- 브랜치: `codex/autosave-s11-settlement-no-resume-20260914`.
- 기준: 작업 시작 시 본 트리 HEAD `4315a16bbd91a60ab2d2b50858051e5bb1b1ff14`.
- 마무리 읽기 확인 때 본 트리 HEAD는 `fb049ab2b46fb6c29c9d021d1f89510e139233c0`로
  진행되어 있었다. 후보의 parent는 작업 시작 기준에 고정했으며 새 변경을 합치지 않았다.
- 기존 S6 브랜치는 보존했다. 새 Git worktree 생성, 본 트리 소스 편집,
  통합, 푸시를 하지 않았다. 후보 커밋은 이 브랜치에만 남긴다.
- 원시 증거: `E:/codex_tmp/autosave_s11_evidence_20260914`.
- 최종 tip은 이 보고서가 포함된 후보 커밋이며 SHA는 제출 메시지에 명시한다.
  전체 접촉 43경로는 [changed_paths.txt](qa_evidence/autosave_s11_20260914/changed_paths.txt),
  산출물 해시는 [manifest.json](qa_evidence/autosave_s11_20260914/manifest.json)에 있다.

## 생산 배선

`begin_run_settlement`는 기존 기록 확정, 모달 진입, `RUN_SETTLEMENT` 전환,
대시보드 준비를 수행한 뒤 `_begin_settlement_discard()`를 await 없이 호출한다.
이 코루틴은 기존 `_discard_settlement_save` → `tower_ascent_run_end_discard`
→ autoload `request_delete` 경로를 쓴다. 정산 진입 자동저장은 제거했다.

확인은 진행 중인 같은 receipt를 기다린다. 이미 durable이면 추가 삭제 요청을
만들지 않는다. 중복 확인도 정산의 기존 멱등 confirm을 거쳐 콜백을 한 번만
부른다. 실패·시간 초과는 정산을 유지하고 기존 재시도 문구를 표시하며, 다음
확인은 같은 receipt를 재시도한다. reset으로 waiter 또는 run ID가 바뀌면
이전 완료가 새 런을 종료하지 않는다.

진입/확인 코루틴은 완료까지 Flow의 강한 참조를 유지한다. registry/reset이
기다리는 Flow를 먼저 놓을 때 receipt/Discard/함수 상태가 유출되는 경로를
S3 정산 단독 실행에서 확인했다. 같은 단언 138개가 통과하더라도 수정 전에는
리소스 유출로 래퍼가 실패했으며, 수명 보정 후에는 래퍼도 0이다.

생산 `battle_scene_teardown_lifecycle.exit_tree`는 registry 참조를 놓고 씬을
해제하므로, Flow reset 없이도 대기 작업이 돌아올 수 있다. 이 경우 해제된
owner에 redraw하던 오류를 추가 검사로 재현했고, 진입/확인 코루틴 모두
owner 유효성을 확인하도록 보정했다. 기록이나 삭제 작업 자체는 취소하지 않는다.

`_finish_vertical_slice`에는 삭제를 넣지 않았다. 패배, 표준 클리어, 진엔딩,
재클리어 descend가 공통 정산 진입을 사용한다. 코디네이터의 직렬 워커,
coalescing 무효화, generation barrier, primary/last_good tombstone 및
늦은 동일 런 쓰기 거절 계약을 바꾸지 않았다.

## export·restore·옛 파일

Flow의 `stable_boundary` 및 restore phase 허용목록에서 `RUN_SETTLEMENT`만
제외했다. 정산의 `export_persistable_snapshot()`은 `{}`이고, 옛 정산을
`stable_boundary=true`로 넣어도 Flow restore가 거절한다. 다른 안정 경계와
S5 전투 체크포인트 형식은 유지한다.

**디스크 codec의 옛 정산 판독은 유지한다.** 이를 먼저 막으면 reader가
구버전 파일의 정확한 run ID를 알 수 없고 backup으로 후퇴할 수도 있다.
`inspect_slot`은 판독 결과가 정산이면 `found=false, reason=run_ended`와 폐기용
ID만 보관한다. snapshot/session은 노출하지 않으며 install도 거절한다.
실제 `main_menu_scene._setup_run_controls`가 해당 ID로 `request_delete`를
발행한다. 새 여정 문구를 표시하고 이어하기·기존 런 포기 버튼은 숨긴다.

## 명시적으로 뒤집은 기존 씰

| 씰 | 새 단언 |
|---|---|
| S6 확인 전 보존 | 확인하지 않아도 진입 폐기가 완료되면 primary/backup에서 런이 반환되지 않는다. 새 reader와 메뉴에 이어하기가 없다. |
| S6 진행 중 쓰기 | 진입 전 active worker와 coalescing snapshot을 만들고, 정산 진입이 pending을 superseded로 만들며 active 뒤에 직렬 삭제함을 확인한다. |
| S6 실패/시간 초과/reset | 실패를 확인 시점이 아닌 진입 시점에 주입한다. 확인은 join/retry하며 이전 완료는 새 런을 닫지 않는다. |
| S6 옛 `early` 역레그 | 조기 삭제를 오류로 보던 계약을 폐기했다. S11 `confirm_only`/`skip_only`가 반대 정책을 검출한다. |
| S4 네 경계 중 정산 | 옛 정산은 새 프로세스에서 has_save/install/restore 대상이 아니다. NODE_MODAL·MAP_TRANSITION·미해결 이벤트 COMBAT, 추가 초기 지도·gauntlet 경로는 유지한다. |
| S0a 허용 phase | 현재 기준 씰의 7개 생산 안정 경계 fixture를 정산 제외 6개로 줄이고, 옛 정산 복원을 명시적으로 거절한다. 지시문의 ‘8개’와 기준 HEAD의 실제 개수는 다르다. |
| S3 teaser 확인/true ending/descend | snapshot export 0, delete request 1, 이전 저장 없음. 정산 재열기와 중복 종료는 추가 저장·삭제 없이 멱등이다. |
| S3 불씨 ON 이벤트 패배 | `event_resolve_defeat`가 실제 정산에 들어가는 ON 경로도 snapshot 대신 폐기를 단언한다. OFF의 기존 이벤트 경계 저장은 유지한다. |
| S1 공용 저장 fixture | 세 살아 있는 경계와 구버전 정산 codec fixture를 구분한다. 큰 후기 payload 부하 검사는 옛 형식의 serialization 검사이며 재개 허용을 뜻하지 않는다. |
| 기존 Vulkan fixture | 별도 미준비 렌더러 대신 Flow가 준비한 생산 렌더러와 `update_selective`를 사용한다. |

## 검증 결과

정확한 단언 수·실패 배열·자식 PID/종료 코드·래퍼 terminal은
[terminal_evidence.md](qa_evidence/autosave_s11_20260914/terminal_evidence.md),
원시 로그는 [validation_logs.zip](qa_evidence/autosave_s11_20260914/validation_logs.zip)에
보존한다. 최종 실행은 BelowNormal이며 불씨 OFF/ON을 별도로 실행했다.

| 신규 계약 | OFF/ON 양성 | OFF/ON 역레그 |
|---|---|---|
| 진입 즉시 kill, 패배 무르기 방지, 승리 공통 정책 | **RED**. 네 종류 모두 reader 9단언 중 3실패. supervisor 42단언 중 8실패, 래퍼 1. | 표시 후 Vulkan 양성이 GREEN인 조건에서 `confirm_only`, `skip_only`, 승리의 `defeat_only`가 저장 잔존을 검출한다. 즉시-kill의 원래 RED를 역레그의 유효성 증거로 쓰지 않는다. |
| 비차단 표시 | contracts 25단언, `failures=[]`. 최종 호출 46,880µs/51,114µs <300ms, 지연 워커 400ms. | `blocking`: `entry returns before delayed delete (300ms ceiling)` 1실패, 래퍼 1. |
| 확인 대기 | 같은 contracts 양성에서 중복 확인은 durable 뒤 한 번 종료. | `no_wait`: `confirmation joins pending receipt before exit` 1실패, 래퍼 1. |
| 기록 순서 | 폐기 요청 직전 기록 저장 파일 확인. | `order`: `record committed before request_delete` 1실패, 래퍼 1. |
| 옛 정산 메뉴 | `S11_LEGACY_MENU continue=false deleted=true`. | `menu`: Continue/새 여정/실제 삭제 3실패, 래퍼 1. |
| 경계 축소 | 정산 persistable export `{}`, 옛 정산 restore 거절. | `boundary`: `settlement export is empty` 1실패, 래퍼 1. |

contracts 양성 child는 0이다. 즉시-kill writer의 디스크 handshake는 종류별
12/12/21/14 단언, 실패 없음, `durable_at_marker=false`를 기록했다.
각 writer는 실제 `OS.kill`했고 Godot가 반환한 종료 관측값은
`exit=-1 killed=true`다. 이것은 정상 종료 코드 0이 아니다. 새 reader는 실제
프로세스 종료 코드 1이며, 전체 smoke의 실패를 그대로 보존했다.

| 형제 씰 | 최종 OFF / ON 래퍼 exit | 단언/판정 |
|---|---|---|
| S0a 복원 validator | 0 / 0 | 616개, 6 phase, 실패 0 |
| S1 저장장치 | 0 / 0 | 447개, `failure_array=[]` |
| S2 비동기 writer | 0 / 0 | 255개, `failures=[]` |
| S3 팬아웃 전체 | 1 / 1 | 1,628/1,640개, 기준과 같은 휴식 노드 40/41실패 |
| S4 메뉴 재개 | 0 / 0 | writer 15, reader 171, supervisor 9, 실패 없음 |
| S5 전투 checkpoint | 0 / 0 | writer 173/172, reader 170, wait 208, supervisor 16, 실패 없음 |
| S6 종료 폐기 | 0 / 0 | 퇴장 검사 추가 후 writer 257, reader 49, supervisor 9, 실패 없음 |
| S7 재개 진입 polish | 0 / 0 | 84개, `failures=[]` |
| S9 serve | 0 / 0 | normal 21, resume 18, supervisor 18, 실패 없음 |
| S9 geometry | 0 / 0 | 8개, `failures=[]` |
| S9 checkpoint | 0 / 0 | writer 23, reader 22, supervisor 18, 실패 없음 |
| S10 graceful degrade | 0 / 0 | shutdown 33, writer 82, reader 11, legacy reader 12, supervisor 13, 실패 없음 |

S9 초기 누락 자산 문제는 해시가 일치하는 cache 보충으로 해소했다. 보충 후에도 간헐적인
headless renderer `Parameter "t" is null`이 발생했고, 기준 HEAD의 OFF serve에서도
동일 오류를 재현했다. 최종 전체 형제 씰 실행에서는 S9 세 씰 모두 OFF/ON 0이다.
본 후보가 S9 loader 문제를 수정했다는 주장은 하지 않는다.

### 실창 Vulkan

패배·표준 클리어·진엔딩·descend 각각 OFF/ON, 총 8회 모두 writer 실제 kill,
reader 12단언 실패 없음, supervisor 10단언 실패 없음, reader/래퍼 0이다.
원본 해상도는 2020×1246이며 아래 PNG를 함께 보존했다. 생산 Flow가 준비한
정산 renderer와 실제 메뉴 씬의 렌더를 확인했고, 재시작 메뉴는 한국어 새 여정
문구를 표시하며 이어하기가 없다.

| 종료 종류 | 정산 OFF / ON | 재시작 메뉴 OFF / ON |
|---|---|---|
| 패배 | [OFF](qa_evidence/autosave_s11_20260914/ember_0_defeat_settlement.png) / [ON](qa_evidence/autosave_s11_20260914/ember_1_defeat_settlement.png) | [OFF](qa_evidence/autosave_s11_20260914/ember_0_defeat_restart_menu.png) / [ON](qa_evidence/autosave_s11_20260914/ember_1_defeat_restart_menu.png) |
| 표준 클리어 | [OFF](qa_evidence/autosave_s11_20260914/ember_0_standard_clear_settlement.png) / [ON](qa_evidence/autosave_s11_20260914/ember_1_standard_clear_settlement.png) | [OFF](qa_evidence/autosave_s11_20260914/ember_0_standard_clear_restart_menu.png) / [ON](qa_evidence/autosave_s11_20260914/ember_1_standard_clear_restart_menu.png) |
| 진엔딩 | [OFF](qa_evidence/autosave_s11_20260914/ember_0_true_ending_settlement.png) / [ON](qa_evidence/autosave_s11_20260914/ember_1_true_ending_settlement.png) | [OFF](qa_evidence/autosave_s11_20260914/ember_0_true_ending_restart_menu.png) / [ON](qa_evidence/autosave_s11_20260914/ember_1_true_ending_restart_menu.png) |
| descend | [OFF](qa_evidence/autosave_s11_20260914/ember_0_standard_descend_settlement.png) / [ON](qa_evidence/autosave_s11_20260914/ember_1_standard_descend_settlement.png) | [OFF](qa_evidence/autosave_s11_20260914/ember_0_standard_descend_restart_menu.png) / [ON](qa_evidence/autosave_s11_20260914/ember_1_standard_descend_restart_menu.png) |

동일 실창 조건에서 OFF/ON 각각 `confirm_only`, `skip_only`, 표준 클리어의
`defeat_only` 역레그는 모두 래퍼 1이다. 전자는 구버전 정산 파일 잔존을,
나머지는 이전 살아 있는 경계와 이어하기 잔존을 검출했다. 양성 8회와 역레그
6회 모두 engine error 없이 계약 단언으로 판정했다.

### 기준 비교와 추가 퇴장 검사

S3 전체 실패는 기준 HEAD의 실행과 비교했다. 변경한 tracked `.gd` 13개만
임시 hunk로 기준 내용으로 돌려 각 SHA-256을 확인하고, 동일한 private 실행
환경에서 검사한 뒤 후보를 복구해 해시 일치를 확인했다. 새 Git 트리는 없다.
OFF는 기준 1,631 → 후보 1,628 단언, ON은 기준 1,644 → 후보 1,640 단언이다.
실패 배열과 engine-error 배열은 OFF 40개·ON 41개로 각각 **완전히 동일**하다.
휴식/campfire/banana의 기존 계약 문제이며 S11에서 고치지 않았다.

변경 경로만 분리한 S3 `endings` 138개, `ending_choices` 90개,
`combat_event` OFF/ON은 모두 `failures=[]`,
`Smoke summary: PASS=1 FAIL=0 TOTAL=1`, 래퍼 0이다.

마지막 owner 유효성 가드는 S6의 씬 해제 검사로 검증했다. 보정 전에는
writer 244단언의 실패 배열이 비었어도 `previously freed` SCRIPT ERROR로
래퍼 1이었다. 보정 후에는 진입 대기/확인 대기 두 경우를 모두 실행했고,
OFF/ON의 S6 writer/reader/supervisor와 래퍼가 통과했다. 해제된 source는
callback을 부르지 않으며, 이미 승인된 삭제는 계속 완료된다.

15개 스크립트 최종 해시와 가드 보정 전 해시를 증거에 각각 보관한다.
가드가 바뀐 경로는 S6 및 S11 즉시-kill을 OFF/ON 재실행했다. 씬이 살아 있는
나머지 형제 씰·역레그·Vulkan 경로는 보정 전 통과 증거를 재사용했다.
최종 가드는 해당 경로에서 기존 동작을 통과시키며 표시/저장 정책을 바꾸지 않는다.

### 공통 게이트

접촉 `res://` GDScript 15/15 경고 없음, 헤드리스 로드의
`[ApplicationQuitCoordinator] graceful headless shutdown complete` 및
`Godot headless load check passed.`를 확인했다. 두 게이트 모두 0이다.
S6 fixture의 설명 주석 두 줄은 최종 실행 시작 후 정정했고 별도 경고 검사를
수행했다. 실행 코드 변경은 없으며 hash 전후를 증거에 남겼다.

CI/pre-push에 신규 씰을 함께 등록했다. 코드/manifest가 포함된 불변 tree
`a6378892afc23028c9336243140e85354ea8b0c7`에서 inventory는
`tests=527 missing=5 allowed=5 new=0 stale=0 errors=0`, 래퍼 0이다.
기존 allowlist 5개는 수정하지 않았다. harness 검사도 0이며 nightly 실행을
의미하지 않는다.

## 즉시 강제종료 RED의 의미

신규 headless writer는 실제 이전 경계를 두 세대로 저장한 뒤 생산 종료 경로를
호출한다. 다음 process-frame에 handshake를 기록하고, supervisor가 자신이
생성한 PID만 `OS.kill`한다. receipt 대기, 확인 입력, drain, 정상 quit를 하지
않는다. 새 reader가 디스크와 실제 메뉴를 검사한다.

이 시점은 첫 Vulkan 대시보드가 완전히 표시되기보다 이르다. 코디네이터는
요청을 main-thread에서 queue하고 다음 process pass의 직렬 워커가 영속화한다.
따라서 그 사이의 kill에서는 이전 경계가 남고, 새 reader의 메뉴에도 이어하기가
노출된다. 옛 **정산** 저장 방어는 이전 **살아 있는 경계**를 판별하지 못한다.

실창 씰은 생산 0.65초 진입 애니메이션을 표시하고 캡처한 다음 kill한다.
여기에서도 receipt를 기다리지는 않지만, 더 이른 kill까지 보장하는 증거는
아니다. 두 결과를 합쳐 무조건 ‘패배 무르기 불가’라고 주장하지 않는다.

이 창을 완전히 없애려면 화면 공개를 durable 폐기 뒤로 미루거나, 종료를
판별할 별도의 영속 장치를 도입하는 계약 변경이 필요하다. 지시문의 비차단
표시와 기존 S6 저장장치 유지 조건을 임의로 바꾸지 않았다.

## 고정한 생산 전제

1. `PHASE_RUN_SETTLEMENT`의 값과 의미는 `tower_ascent_flow_state` 상수를 따른다.
   codec은 기존 phase 6의 구조 검증을 유지한다.
2. 종료 종류는 생산 `Settlement.VALID_RESULT_KINDS`, 표준 종료 층은
   `TowerAuditionBuildConfig.get_clear_floor()`에서 얻는다.
3. 그래프 seed 771122를 사용한다. 실제 그래프의 gatekeeper를 검색하고,
   진엔딩은 continue, 상층 graph phase 1, 11층 gauntlet의 생산 encounter 수,
   `begin_floor_twelve_true_ending`을 거친다. descend도 실제 선택 함수를 쓴다.
4. 전투 입력 포트는 기존 S3 Owner/Registry/DefeatScoreboard/RouteServe fixture다.
   패배 owner의 stage는 4, chance gems는 0이다. 전투 물리 전체를 실행한 씰은 아니다.
5. source owner를 실제 `SceneTree.current_scene`으로 연결한다. detached 모델은
   사용자 슬롯을 건드리지 않는다. 실제 autoload 이름은 `TowerRunSaveCoordinator`다.
6. 이전 저장은 같은 Flow가 실제 이동으로 만든 `MAP_TRANSITION` 경계다.
   두 번 저장해 backup을 만든다. 새 process는 memory copy 없이 같은 private
   slot을 생산 Store/Entry/메뉴로 읽는다.
7. S11 kill writer/reader는 생산 coordinator를 쓴다. 비차단·대기·실패 검사는
   기존 AsyncFixture의 400ms/180ms 워커 지연, 강제 I/O 실패, ShortWait 20ms를
   사용한다. 정상 production timeout은 기존 4000ms다.
8. 비차단 단언의 entry 호출 상한은 300ms, blocking 역레그는 800ms다.
   이는 의도적 저장 대기 검출이며 무경합 성능 수치나 첫 프레임 성능 승인이 아니다.
9. 기록 순서는 삭제 호출 직전 디스크에서 재생성한 Records의 highest floor,
   clear count, true-ending flag와 패배 run count를 검사한다. 기록 store의
   실제 save를 늦추는 역레그는 이 단언을 실패시킨다.
10. 정산 표시는 in-memory model이다. Vulkan은 2020×1246 / mobile / Vulkan,
    생산 760×750 정산 renderer와 실제 `main_menu.tscn`을 사용한다.
11. 사용자 디렉터리는 autoload 생성 전에 token별 private project 설정으로
    격리한다. 메뉴에는 한국어 `main_menu.start_prompt`가 실제 표시되어야 한다.
12. 역레그는 private fixture subclass 또는 테스트 환경 변수에만 있다.
    생산 코드에는 테스트용 정책 switch가 없다.

## 환경과 범위 밖

- E:는 exFAT이고 재사용 트리에 import cache가 없었다. 새 Git 트리나 대형
  cache copy 대신 C:의 일회용 실행 설정에서 격리 트리 source와 기존 imported
  산출물을 읽었다. 로그·user data·shader cache는 private이다. import/editor
  pass를 실행하지 않았으며 본 트리 소스 및 cache를 쓰지 않았다.
- 소스 직접 참조 closure의 cache donor 대조는 1,442개 중 1,411개가 source와
  `.import` 모두 일치했다. 나머지 31개는 따로 기록하며, 이 실행을 프로젝트
  전체의 정확한 HEAD 자산/게임플레이 승인으로 확대하지 않는다.
- raw image loader가 요구한 Ember capacity icon(2,569,774 bytes)은 HEAD
  LFS SHA-256 `11844f353fc80cf5245d6aae825e4bd82e6d1a245efea54243633340931f932f`를
  확인해 격리 트리에 materialize했다. 자산 변경으로 stage하지 않는다.
- 결과 두루마리 raw PNG(2,250,290 bytes)도 HEAD LFS SHA-256
  `efdeac2c8f59e203b663e3e56f1d3cd9ebb4fd79e6dbf6aafa3cf486ca50d781`과
  일치함을 확인해 materialize했다. 두 PNG의 Git LFS ghost 상태는 제외한다.
- S9 Nekuring cut-in의 누락된 cache는 source와 `.import`가 일치하는 기존
  `bosspong_flow_seal_s8_40b4930de` 산출물 7,043,102 bytes만 private PCK로
  읽었다. PCK와 autoload 설정은 임시 실행 설정에만 있고 후보 소스에 없다.
- 초기 private-project 실행에서는 wrapper의 interactive-game 탐지가 다른
  project path의 게임과 매칭되지 않아 Normal 우선순위를 사용했다. 최종
  실행기는 명시적으로 BelowNormal을 설정·확인하고 `finally`로 복구하며,
  각 wrapper의 `-AllowDuringPlay`와 고유 로그 계약도 유지한다. 초기 실행은
  진단 기록으로 남기며 최종 표는 보정된 실행기를 사용한다.
- 동시 wrapper의 빈 `codex_logs` 제거 경합은 private 디렉터리 sentinel로
  막았다. 초기 실패와 재실행을 구분한다. 사용자의 editor/game은 종료하지 않았다.
- 영구 해금·도감·설정, 기록 포맷·기록 시점, S5/S10 checkpoint 정책, S7/S9
  재개 배선, 정산 대시보드 내용, S1/S2 저장장치 구현, 본 트리 WIP는 변경하지 않았다.
- full nightly 및 무경합 성능 승인은 수행하지 않는다. 범위 밖 휴식 노드 계약은
  S11 수정으로 덮지 않고 기준 비교 결과를 보고한다.
