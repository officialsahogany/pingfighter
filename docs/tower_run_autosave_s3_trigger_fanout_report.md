# S3 저장 트리거 팬아웃 후보 보고서

기준 `7ca50a724720a62b430609bbac943355f4c521fd` (`c43806ff7` 이후 작업 시작 시 최신 HEAD).
브랜치 `codex/autosave-s3-trigger-fanout-20260910`, 격리 트리
`E:/codex_tmp/bosspong_autosave_s3_7ca50a724`. 본 트리 편집·통합·푸시 없음.
후보만 작성하며 착지는 로딩 예산 게이트 수리 이후다. 최종 커밋 SHA는 인수 메시지에
기록하며, 이 보고서와 검증 자료를 포함하는 브랜치 tip이 제출 후보다.

## R1 전수 판정

지시문은 R1을 26행으로 부르지만, 제공된 R1 정본의 표에는 실제 데이터 행이
**24개** 있다. 아래 1–24가 원문 순서와 일대일 대응한다. 복합행 3(일반/불씨 구매),
24(연전/정산)를 3a/3b, 24a/24b로 분리하면 26개 검토 단위가 된다. 원문을 임의로
누락하거나 존재하지 않는 두 행을 발명하지 않았다. 함수 위치는 현재 코드에서 다시 찾았다.

| R1 | 변경 지점 | 판정·최종 발행 위치 / 제한 |
|---|---|---|
| 1 | 새 런 지도 | 배선. `begin_new_run_map`의 overlay·intro·floor reveal·BGM·redraw 준비 완료 뒤. 실패/재호출은 없음. |
| 2 | 최초 노드 진입 | 배선. `_complete_map_transition_scoped`의 `_open_node_modal`, 방문/후보 생성, 층 지급, fade 완료 뒤. `_open_node_modal` 자체는 복원에서도 쓰므로 발행하지 않음. |
| 3a | 상점 구매 | 배선. `_execute_shop_purchase`의 sold·이력·빌드·피드백 구성 완료 뒤. |
| 3b | 불씨 구매 | 배선. 같은 최종 구매 경로. 불씨 off에서는 기존 상품 노출 계약대로 생략. |
| 4 | 상점 판매 | 배선. `_execute_shop_sale`의 슬롯·골드·빌드·사운드 완료 뒤. `build_state.shop_sale_history`에 receipt를 넣고 snapshot/reentry 복원에서 ID를 재구성. |
| 5 | 훈련 구매/판정 | 배선. `_execute_training_action`의 비용·면제·퍽·이력·모달 완료 뒤. `_resolve_training_timing` 범위가 결과 strike 피드백까지 묶음. |
| 6 | 타이밍 시작/취소 | 배선. `_begin_training_timing_action`의 roll count/선택/prompt 완료 뒤와 `_cancel_training_timing` 완료 뒤. 기존 codec은 실행 타이머를 카드 화면으로 정규화하며 소비한 roll count를 보존. |
| 7 | 모닥불 세 선택 | 배선. `_execute_rest_action`의 이력·퍽·액티브 캡처·결과 대사 준비 뒤. 정화는 `rest:rest` 기존 경로. |
| 8 | 다음 전투 full gauge 소비 | 범위 밖. S4 전투 checkpoint/소비 정책. 기존 소비 함수를 변경하지 않음. |
| 9 | 샘터 행동 | 배선. `_execute_guardian_spring_action_scoped`의 runtime cache/projection·모달·auto-route 준비 뒤. pending 초식 교체는 확정 전이므로 발행하지 않음. |
| 10 | 지연 의식/교체 | 배선. `_complete_guardian_spring_ritual_action`의 중첩 실행/피드백을 한 범위로 묶음. `commit_guardian_spring_chosik_swap_scoped` 최종 runtime/projection/feedback 뒤. 취소는 pending이 실제 있었을 때만. |
| 11 | 샘터 열람/비교/구매/취소 | 배선. 공통 행동 경로와 `return_guardian_spring_browse`, `cancel_guardian_spring_browse_compare`, `commit_guardian_spring_browse_purchase_scoped` 완료 뒤. 기존 pending browse codec/복원 정책 유지. |
| 12 | 수호령 정체 공개 | 배선. `record_guardian_identity_reveal`의 기도 잠금·도감·projection·모달 갱신 뒤. 실제 변경 비교. 중첩 구매에서 외곽만 export. |
| 13 | 타락승 선택/교체 | 배선. `_execute_fallen_monk_action_scoped` 및 교체 함수의 타락승 분기에서 빌드/runtime 캡처·모달 완료 뒤. 미확정 교체 진입은 없음. |
| 14 | 태극 노인 | 배선. `_advance_node_dialogue_scoped`가 `_mark_taiji_elder_confirmation_ready_if_requested`까지 마친 뒤 발행. `_execute_taiji_elder_action`은 확정 후 빌드/표현 완료 뒤. |
| 15 | 이벤트 중간 선택 | 배선. 기존 `_request_scripted_event_autosave`가 일반 헬퍼로 위임. accepted=true/applied=false phase_advanced도 발행. |
| 16 | 이벤트 최종/전투 | 배선. 이벤트 선택, `_start_scripted_event_combat_scoped`, `prepare_vertical_slice_combat`의 이벤트 분기, `_begin_event_combat_victory_scoped`, `resolve_defeat_scoped`, retry/recovery 완료 뒤. unresolved event COMBAT의 기존 예외만 사용. |
| 17 | 의미 있는 대사 단계 | 배선. `_advance_node_dialogue_scoped`가 line/phase/scope/완료 상태만 비교. 글자 reveal·선택 hover·FX 시간은 제외. 모닥불 점화는 `_ignite_campfire_with_autosave`. |
| 18 | 시작 카드 | 배선하되 기존 불안정 구간은 no-op. `record_start_card_result`의 receipt 변경을 통지하고 최초 안정 지도 저장이 receipt를 포함. S0b 실제 퍽 캡처 대칭은 이번 범위 밖. |
| 19 | 보상 카드 | 범위 밖. S4 W1 승리/보상 저널 및 S0b. 훅만으로 보호된다고 주장하지 않음. |
| 20 | 비전 소각/차등 보상 | 범위 밖. S4 W1. |
| 21 | 경로 재화/장식 | 경로 재화는 범위 밖(S4 W2 ROUTE_AIM). 보물탐색/장식 획득 대상은 폐지된 생산 경로로 판정. 기존 호환 snapshot 키는 유지. |
| 22 | 경로 목표/층 도착 | 배선. `_resolve_route_target`의 selector·history·fade 완료 뒤. 도착은 행 2와 동일 외곽 범위. 동일 전이 재호출 no-op. 일반 전투 도착은 기존 빈 경계 유지. |
| 23 | 엔딩 선택/티저 확인 | 배선. `begin_floor_nine_resolution` 완료 뒤, `choose_ending_route`와 `_dismiss_fake_ending_teaser`는 후속 지도/정산까지 범위에 포함. |
| 24a | 연전 | 배선. `begin_floor_eleven_gauntlet` 상태 변경 및 `resolve_gauntlet_victory_scoped`의 GAUNTLET_TRANSITION 완성 뒤. 다음 전투 확인은 COMBAT이므로 발행 없음. 마지막 승리의 보상 구간은 W1. |
| 24b | 최종 정산 | 배선. `begin_run_settlement`의 영구 기록/정산 payload/모달 완료 뒤. `begin_floor_twelve_true_ending`은 중첩 정산을 외곽까지 묶음. 정산 확인의 삭제는 S5이므로 미변경. |

줄 번호가 낡아 재탐색한 항목은 위 표 전부다. 특히 모닥불의 현재 액티브 아이템은
`campfire`, 질문 노드의 모달 배정은 독립 pool, 스크립트 이벤트는 다중 reply/전투
상태를 갖는다. 기존 R1의 보물탐색/장식 생산 경로는 폐지됐지만 호환 키는 남아 있다.

## 공용 헬퍼와 경계

Flow당 `RunSaveTrigger` 인스턴스가 동기 호출 깊이·변경 bit·원래 씬을 보관한다.
각 도메인 호출자는 후처리가 끝났을 때 실제 변경 여부와 accepted 결과만 전달한다.
중첩 요청은 snapshot을 만들지 않으며 최외곽 반환 뒤 한 번 export한다. 살아있는
씬, `tree.current_scene == source`, coordinator/selection 존재, 빈 export 가드는
한 곳에 유지한다. 전투 진입처럼 `_active_owner`가 정리되는 경로는 진입 시 씬을
보관한다. 복원은 기존 생산 전이를 재사용하되 요청을 억제한다.

`stable_boundary` 목록, S1 삭제 API, S2 worker/디스크 소유자, 재개 UI/bootstrap,
승리·보상 저널, ROUTE_AIM 승격, 퍽 캡처 대칭은 변경하지 않았다. 비동기 admission은
durable 완료가 아니며, 이번 팬아웃이 S4의 저장 공백을 해결했다고 해석하면 안 된다.

### 실제 저장으로 드러난 코덱 호환성 수리

기존 S1 저장 경로에 상점/엔딩의 실제 payload가 처음 들어오면서 다음 결함이 확인됐다.
팬아웃이 파일까지 완료되려면 필요한 수리이며 schema/format 버전과 안정 경계는 그대로다.

- 상점 stock의 `color`는 실제 `Color`다. 종전 데이터 allowlist가 이를 거부했다.
  binary guard에 Color의 16바이트(4×f32) 형식을 추가했다. typed Color 배열 왕복,
  모든 바이트 절단, 허용되지 않은 precision flag, NaN 채널 거절을 새 씰에서 검사한다.
  형식 근거는 [Godot 4.6.2 marshalls.cpp](https://raw.githubusercontent.com/godotengine/godot/4.6.2-stable/core/io/marshalls.cpp)다.
- 진엔딩 계속 선택은 phase 1 지도와 10층 목표를 설치하면서 9층 source를 유지한다.
  종전 validator의 단일 phase 커서 검사가 정상 전이를 거부했다. 활성 phase 1,
  MAP_TRANSITION, 해금 상태, 동일 current/source, 단일 selected target, 9→10층인
  경우만 허용했다. 실제 복원 성공과 가짜 source/해금 없는 변형 거절을 확인한다.

초기 연전 fixture는 phase 1 진입을 생략하여 잘못된 빈 route target을 만들었다.
실제 계속 선택→phase 1→11층 경로의 스냅샷은 기존 route count 검사로 저장·복원된다.
따라서 연전 route count 완화는 최종 후보에서 제거했다. 정상 연전 복원과 잘못된
gauntlet_state 거절을 추가 검사했으며, runtime 복원기의 경계/target 개수는 미변경이다.

초기 회귀 검사에서 새 도착 phase 방어 때문에 Ember 단언 4개가 실패했다. 생산
도착 함수는 target만 설정한 확인도 지원하므로, 이미 소비된 빈 target만 차단하도록
고쳤다. 이 실패를 선재 문제로 분류하지 않았으며 수리 후 관련 검사를 다시 실행했다.

## 씰과 실측

전체 팬아웃 양성은 OFF `S3_CHECKS assertions=1665 failures=[]`, ON
`S3_CHECKS assertions=1678 failures=[]`. 양쪽 모두
`tower_ascent_run_save_fanout_smoke: ok`, `Smoke summary: PASS=1 FAIL=0 TOTAL=1`,
`S3_WRAPPER_EXIT=0`을 확인했다. 파일 전체 payload를 행동 후 상태와 바이너리로
비교하고, 정상 발행은 generation +1, 거절/중복은 bytes·mtime·generation 불변을 검사한다.

| 설정/런 | 노드 전체 행동 수 | snapshot 생성 합계 | 누적 메인 스레드 시간 | 마지막 payload |
|---|---:|---:|---:|---:|
| OFF 초반 | 25 | 14 | 83.915 ms | 76,848 B |
| OFF 종반 | 25 | 14 | 105.968 ms | 135,144 B |
| ON 초반 | 25 | 14 | 54.827 ms | 77,352 B |
| ON 종반 | 25 | 14 | 82.711 ms | 135,848 B |

측정 범위는 실제 질문 노드 도착부터 대사·네 선택·ROUTE_AIM 종료까지다. 저장 가능한
행동은 각각 export 1회이고, 타이핑/중복 등은 0회다. 빈 안정 경계 확인용 행동은
export 1회 후 저장 요청 0회다. 시간에는 기존 게임 행동과 export/admission이 포함되며
worker 대기는 제외된다. 종반은 생성된 양쪽 지도의 연결 경로와 실제 이력을 누적했다.
이번 payload는 초반의 약 1.76배이며 S1의 별도 6배 stress payload와 같다고 주장하지 않는다.
독립 기능 검사가 CPU를 공유한 진단이므로 **모든 수치는 `performance_accepted=false`**다.
콜드 첫 아이템 지급 시간은 기존 runtime 준비 비용도 포함하므로 autosave 증가분으로 해석하지 않는다.

직전 기능 검사에서는 OFF 초반/종반 59.000/81.679ms, ON 65.779/87.840ms였다.
이 변동 때문에 위 1회 값을 성능 합격이나 개선으로 판정하지 않는다.

| 역레그 | OFF / ON 단언 수 | 실제 검출 줄(일부) | 래퍼 exit |
|---|---:|---|---:|
| 중첩 내부 발행 | 186 / 186 | `spring_browse_purchase snapshot exports expected=1 actual=3` | 양쪽 1 |
| applied만 허용 | 311 / 252 | `event_remain snapshot exports expected=1 actual=0` | 양쪽 1 |
| 거절에도 발행 | 57 / 57 | `rejected_action bytes generation mtime unchanged` | 양쪽 1 |
| current-scene 가드 제거 | 58 / 58 | `not_current_scene snapshot exports expected=0 actual=1` | 양쪽 1 |
| 빈 snapshot 파일 쓰기 | 57 / 57 | `empty_boundary_0 bytes generation mtime unchanged` | 양쪽 1 |
| 승리 효과 제거, 이력 유지 | 251 / 242 | `event victory gold granted once`, `event victory muhon granted once` | 양쪽 1 |
| 상점 불씨 효과 제거 | 해당 없음 / 91 | `shop grants one actual Ember`, `restored shop Ember effect remains exactly once` | ON 1 |
| 층 불씨 효과 제거 | 해당 없음 / 323 | `late arrival applies real floor Ember`, `restored floor grant is not repeated` | ON 1 |

양성은 해당 역레그 설정 없이 전체 묶음으로 검사했다. 역레그는 실제 helper/호출자를
시험 subclass 또는 메모리상 script 변형으로 고장 내며, production 파일을 바꾸지 않는다.
전체 실패 배열·단언 수·원본 로그 SHA256은 제출 증거 JSON에 남긴다. 현재 씬 가드
반증도 실제 사용자 슬롯 대신 사전에 설정한 private slot에 대한 쓰기를 검출한다.

| 표준 검사 | OFF | ON |
|---|---|---|
| S1 store | `checks=442 failures=0 failure_array=[]`, `: ok` | 동일 |
| S2 async | `assertions=214 failures=[]`, `: ok` | 동일 |
| S0a restore validator | `checks=620 failures=0 phases=7`, `: ok` | 동일 |
| snapshot recovery | `tower_ascent_snapshot_recovery_smoke: ok` | 동일 |
| event combat lifecycle | `checks: 96`, `tower_event_combat_lifecycle_smoke: ok` | 동일 |
| vertical slice | `tower_ascent_vertical_slice_smoke: ok` | 동일 |
| Ember life rules | `ember_run_life_rules_smoke: ok` | 동일 |

각 7개 묶음의 실제 결과는 `Smoke summary: PASS=7 FAIL=0 TOTAL=7`,
`S3_GATE_EXIT=0`이다. S1의 기존 checks 443→442는 Color를 금지형 목록에서 뺀
동적 negative 목록 변화이며, 새 Color wire 양성/절단/flag/NaN 검사가 이를 보강한다.
접촉 경로 13개 `.gd`를 `res://`로 전달한 warning scan은 경고 0으로 통과했다.
헤드리스 로드는 OFF/ON 모두 `[ApplicationQuitCoordinator] graceful headless shutdown complete`
및 `Godot headless load check passed.`를 확인했다. 전체 warning scan/nightly/Vulkan
또는 성능 승인 증거는 아니다. 이번 변경은 표시 자산/렌더링을 바꾸지 않는다.

지점별 제거는 **OFF 33개 / ON 32개 전부 semantic RED, 실제 래퍼 exit 1**이다.
ON은 패배가 정산으로 가므로 `resolve_defeat_scoped`의 재시도 분기 제거가 해당 없고,
그 설정의 `begin_run_settlement` 제거를 별도로 검사했다. 일반/불씨 구매, 두 초식
교체 분기, 새/기공개 수호령 구매, 이벤트 전투 진입/승리/복구/재시도, 엔딩과 연전까지
포함한다. 각 함수명과 전체 실패 배열은
[제출 증거](qa_evidence/tower_run_autosave_s3_20260910.json)의 `matrices.drop`와
`matrices.drop_on`에 일대일로 기록한다. 총 14개 정책/효과 역레그도 같은 파일에 있다.

### 선재 실패와 신규 회귀

| 검사 | 기준 HEAD | S3 후보 | 판정 |
|---|---|---|---|
| loading I, OFF/ON | scripts=349, audio=220, textures=59, synthetic_frames=4; failures=1, exit=1 | 동일 | 선재 audio 상한 214 초과. 착지/푸시 전 게이트 BLOCKED |
| 관련 7개 회귀 + S3 양성 | 기준 전체 재실행은 안 함 | 위 모든 관련 양성 GREEN | 검증 범위 내 남은 신규 회귀 0 |
| Ponk/미커밋 stage4_map_state | 본 트리 WIP 가져오지 않음 | Ember life rules GREEN | 미커밋 파일 발 실패를 후보에 전가하지 않음 |

기준 재현은 새 checkout 없이 격리 트리의 S3 생산 코드 11개 파일에만 역 hunk를
적용했다. 이때 scripts/scenes/project.godot/loading 씰의 `git diff --quiet HEAD`
exit 0과 `BASELINE_PRODUCTION_DIFF_EXIT=0`을 확인한 뒤 표준 래퍼를 실행했다.
두 실행 모두 `loading_i_budget_tripwire_smoke: FAILED failures=1`,
`ERROR: confirmed audio budget exceeded`, `S3_GATE_EXIT=1`이었다. 그 뒤 정방향
hunk를 재적용하고 저장해 둔 전체 생산 diff와 일치함
(`S3_FORWARD_PATCH_RESTORED_EXACT=true`)을 확인했다. 본 트리 파일/HEAD는 건드리지 않았다.
로딩 상한을 올리거나 allowlist로 이 실패를 우회하지 않았다.

## 생산 전제

- 시험용 이벤트 ID가 생산 catalog에 없다는 것만 고정한다. catalog 총개수는 고정하지 않는다.
- 초반 노드 시드는 현행 생성기와 Arrival fixture에서 검색한다. 검색 상한은 기존 fixture의 512/2048이며 seed 자체를 고정하지 않는다.
- 별도 새 런 지도 시험은 seed 771122와 Smasher owner/skill config를 사용한다. 모든 캐릭터 빌드 조합을 검사한 것은 아니다.
- shop/training/spring/monk 행동은 현재 enabled action에서 고른다. 상품·훈련·초식 목록 길이를 고정하지 않는다.
- 정화/바나나/모닥불, 샘터 operation ID, 태극 노인, graph phase 0/1 및 9/11/12층 엔딩 계약은 생산 API 의미에 의존한다.
- 실재 Banana Master Lv1, 소비된 banana, 지급된 campfire, next-battle gauge, 구매 비용/보상량을 효과와 함께 확인한다.
- 연전 횟수는 생산 sequence 크기에서 가져온다. 초식 슬롯 채우기는 실제 skill config의 full 판정을 사용한다.
- 이벤트 대사/선택은 격리된 시험 descriptor다. 보상 17 gold/3 muhon, 초기 충분한 재화, 시작 카드 시험 receipt는 fixture 값이다.
- late 진단은 생성된 양쪽 graph의 연결 경로를 생산 route/resolution 함수로 전진하되 전투를 생략한다. 실제 인간 플레이나 GPU 프레임 증거가 아니다.
- 작은 FakeOwner/registry와 수호령 runtime 대역을 사용한다. 테스트는 실제 Flow·node·transaction·snapshot·coordinator·disk owner를 통과한다.
- route flight는 기존 null-owner fixture 모드로 시작한 뒤 저장 source만 실제 Node로 둔다. 실제 전투 물리의 증거가 아니다.
- 종반 question pool은 생산 직렬화 상태를 유지하고 시험-facing descriptor만 이벤트로 매핑한다. 실제 catalog 내용/개수는 바꾸지 않는다.
- 태극 노인 fixture는 실제 RuntimePerkState에 item_luck Lv2와 dash_acceleration Lv3을 준비한다. 해당 생산 prerequisite를 전제로 한다.
- Color wire 단언은 현재 Godot 4.6 계열 형식에 의존한다. 사용자 슬롯을 훼손하는 역레그는 없고, 씬 가드 제거도 사전에 private endpoint로 우회한다.
- 모든 저장·도감·기록 endpoint는 private temp로 돌린다. 실사용 primary/backup/tombstone hash 불변도 확인한다.

## 격리·레인·접촉 경로

M2 점유 중 새 worktree 필요와 대용량 checkout 위험을 알리고, E 드라이브에 no-checkout
등록 및 소량 code-only materialization으로 구현했다. M2 보고서의 08:04:35 KST
반환 기록, flag 부재, Godot 프로세스 부재를 확인한 뒤 08:13:14에 표준 가드로 S3
레인을 확보했다. 확장 I/O 전에 다시 알렸고 64GiB cache 예산과 80GiB reserve를
검사했다. import/source hash가 같은 M2 cache만 독립 복사했으며 공유 cache 연결,
본 트리 import, 사용자 프로세스 종료는 하지 않았다.

최종 검사 후 09:26:30 KST에 표준 release를 실행했다.
`S57_WINDOW_END ... godot=0 flag_deleted=True`를 확인했으며, 커밋 직전에
측정 레인 flag 부재를 다시 확인한다. 후보 워크트리는 후속 검토를 위해 보존한다.

접촉 경로 전체(모두 이 격리 브랜치에만 포함):

```text
.github/workflows/godot-ci.yml
docs/godot_module_ownership_ledger.md
docs/godot_port_architecture.md
docs/tower_run_autosave_s3_trigger_fanout_report.md
docs/qa_evidence/tower_run_autosave_s3_20260910.json
godot/scripts/tower_ascent/tower_ascent_event_combat_lifecycle.gd
godot/scripts/tower_ascent/tower_ascent_flow_economy_progress.gd
godot/scripts/tower_ascent/tower_ascent_flow_ending_progress.gd
godot/scripts/tower_ascent/tower_ascent_flow_map_progress.gd
godot/scripts/tower_ascent/tower_ascent_flow_node_progress.gd
godot/scripts/tower_ascent/tower_ascent_flow_runtime.gd
godot/scripts/tower_ascent/tower_ascent_flow_snapshot_progress.gd
godot/scripts/tower_ascent/tower_ascent_flow_state.gd
godot/scripts/tower_ascent/tower_ascent_run_save_binary_guard.gd
godot/scripts/tower_ascent/tower_ascent_run_save_codec.gd
godot/scripts/tower_ascent/tower_ascent_run_save_trigger.gd
godot/tests/support/tower_ascent_run_save_fanout_fixture.gd
godot/tests/support/tower_ascent_run_save_fanout_fixture.gd.uid
godot/tests/tower_ascent_run_save_fanout_smoke.gd
godot/tests/tower_ascent_run_save_fanout_smoke.gd.uid
godot/tools/run_pre_push_checks.ps1
```

로컬 원본 로그와 cache/레인 영수증은 `.tmp/s3_validation/`에 보존한다. 커밋에는
요약/실패 배열과 각 로그 SHA256을 담은 JSON만 넣는다. CI/pre-push의 명시 목록에
신규 fanout 씰을 같은 위치로 등록하며, 제출 tree에 대한 inventory 검증을 수행한다.

불변 tree inventory 결과: `tests=458 missing=7 allowed=7 new=0 stale=0 errors=0`,
`Focused smoke inventory: ok`, 실제 exit 0. 기존 `ALLOWED` 7개는 타 배치의
미착지 누락 부채이며 실행 성공으로 계산하지 않는다. 신규 fanout 씰은 allowlist 없이
실제 파일 존재와 양쪽 목록 등록이 확인됐다. `git diff --check`도 exit 0이다.
