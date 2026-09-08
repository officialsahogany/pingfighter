# S1 보고 — 런 저장 소유자

작성: 2026-09-09. 지시문: `tower_run_autosave_s1_save_store_codex_directive.md`.

상태: **S1 구현·필수 검증 완료, 격리 후보 검수 대기**. 본 트리 편집·통합·푸시 없음. S0a 트리를 재사용하지 않고 새 격리 트리를 만들었다.

- 기준: `61682e166b9073ea1d9c1527f91a596f76aee255`. 생성 직전 본 트리 HEAD로 고정했고 `a4b89184b`의 후손임을 확인했다.
- 격리 브랜치: `codex/autosave-s1-save-store-20260909`.
- 격리 트리: `D:/codex_tmp/bosspong_autosave_s1_61682e166`.
- 검증 코드 tip: `41bfb9972f564500c489db8e1ed5644eb808d1b8`. 이 보고서를 담는 문서 전용 후속 커밋은 런타임 변경이 없다.
- 실측·원문 로그: `D:/tmp/autosave_s1_20260909/`. 본 보고서 §3의 경로를 그대로 열어 대조할 수 있다.

## 1. 봉투·codec·디스크 계약

`tower_ascent_run_save_store.gd`를 RefCounted 소유자로 신설했다. 카탈로그 등록 외 생산 호출자는 0이다. GameSelectionState, Flow, 전투, 메뉴를 호출하거나 변경하지 않는다. codec와 바이너리 사전 검사기는 이 소유자의 작은 전용 의존 모듈이다.

| API | 결과와 책임 |
|---|---|
| `set_save_path(path)` | 경로 주입 및 해당 인스턴스의 메모리 상태 초기화. `res://`·상대 경로·빈 값은 거절 |
| `save(selection, snapshot)` | 화이트리스트 선택, 데이터 검증, 분리한 retry 버퍼, 디스크 commit. 결과에 `ok`, `reason`, `generation` |
| `retry()` | 실패한 유효 요청을 재시도. 호출자의 이후 Dictionary 변경에 영향받지 않는 복사본 사용 |
| `load()` | 매번 디스크를 다시 읽음. `{found, session, snapshot, meta, generation, reason}` 또는 `{found:false, reason}` |
| `delete(run_id)` | 현재 런 ID 대조 후 디스크 tombstone commit. 메모리 pending 폐기. 다른 런 ID의 삭제는 거절 |
| `get_generation()`, `is_dirty()` | 확인한 commit 세대 및 미저장 요청 상태. 실패를 완료로 표시하지 않음 |

기본 경로는 `user://tower_run_save.cfg`, 백업은 `.cfg.last_good`이다. `[meta]`에는 지시된 8개 항목과 `kind`, `envelope_sha256`을 평문으로 둔다. `[session]`은 아래 10개 항목, `[run]`에는 `payload` 문자열 하나만 둔다. `payload_sha256`은 원본 바이너리의 SHA-256이고, 추가 봉투 hash는 고정 순서의 meta·session·payload hash를 함께 묶는다. 서로 다른 파일의 session과 run을 조합하지 않는다.

실제 종반 저장 파일 예시다. payload만 앞부분으로 잘랐으므로 아래 예시 자체를 복구 파일로 사용하면 안 된다. 전체 실물은 `D:/tmp/autosave_s1_20260909/example_late.cfg`에 있다.

```ini
[meta]
disk_format_version=1
snapshot_schema_version=11
codec_version=1
engine_version="4.6.2-stable (official)"
run_id="s1-run"
generation=7
payload_sha256="11a062eda75727154831c77a206d4c0c73b2bc353e4d95f34ba30f931a19d322"
saved_at_utc="2026-09-08T20:24:44"
kind="snapshot"
envelope_sha256="cd2ee149b09fee7a142d2b231709111e7ffcf3119cb9b647eaf9b9a897413bc7"

[session]
character_id="ufo_player"
runtime_character_id="smasher"
character_name="스매셔"
league_mode="champion"
stage_id=1
stage1_boss_variant="dalji"
stage1_boss_variant_explicit=false
stage_boss_variant=""
tower_map_seed=771122
tower_map_seed_available=true

[run]
payload="GwAAADcAAAAEAAAADgAAAHNjaGVtYV92ZXJzaW9uAAACAAAACwAAAAQAAAAGAAAAcnVuX2lkAAAEAAA...[truncated]"
```

쓰기 codec는 `var_to_bytes(snapshot)` → `Marshalls.raw_to_base64`이다. 읽기는 **`bytes_to_var`만 사용**한다. 생산 코드에는 Object 허용 decoder, ResourceLoader 복구, ConfigFile 객체 표현식 평가가 없다. 외부 바이너리를 읽기 전에 header·길이·중첩·값 수·typed container 종류를 검사하여 Object, Object-as-ID, Object/script typed container를 모두 거절한다. ConfigFile도 원시 문자열·정수·bool 문법만 통과시킨 후 parse하므로 평문 섹션의 `Object(...)` 우회도 거절한다. 이 사전 검사는 Godot의 [객체 비허용 API](https://docs.godotengine.org/en/4.6/classes/class_%40globalscope.html#class-globalscope-method-bytes-to-var)와 [바이너리 header 명세가 구현된 원본](https://github.com/godotengine/godot/blob/4.6/core/io/marshalls.cpp)에 맞췄다.

`Array[Dictionary]`, typed String 배열, `PackedStringArray`, `StringName`, `Vector2`, 64비트 정수와 실수를 유지한다. decode 후 재인코딩한 바이너리가 원본과 다르면 거절한다. 유한하지 않은 scalar 실수, 객체, 순환·과도한 깊이와 크기도 쓰기 전에 거절한다.

| 상한 | 적용 |
|---|---|
| payload 1,048,576바이트 | base64 길이 및 실제 바이너리 크기, decode 전 검사 |
| 파일 1,500,000바이트 | 파일 전체 할당 전 length 검사 |
| 깊이 32, 값 100,000개 | 쓰기 전 데이터 순회 및 읽기 전 wire 순회 |
| 식별자·session 문자열 512자 | metadata/session의 무제한 문자열 거절 |

쓰기 순서는 같은 폴더의 PID·instance·시간·순번 고유 tmp에 전체 쓰기 → flush/close → 다시 열어 checksum·타입·호환·의미·전체 바이트 검증 → 기존 주 파일 검증 → 유효하면 `.last_good`로 rename, 손상본이면 고유 quarantine로 rename → tmp를 비어 있는 주 경로로 rename이다. **손상된 주 파일을 백업으로 복사하는 경로는 없다.** 주 파일을 직접 삭제하지 않는다. Windows의 Godot rename은 기존 대상을 먼저 지우므로 주 경로에 덮어쓰기를 요청하지 않도록 했다. 회전과 승격 사이에는 최신 완전 세대가 백업 경로에 남는다. [Godot Windows rename 구현](https://github.com/godotengine/godot/blob/4.6/drivers/windows/dir_access_windows.cpp#L254).

최종 승격 성공 뒤에만 새 `generation`과 완료 상태를 게시한다. 실패는 단계·Godot error 번호·error 설명·generation·dirty로 반환하고 로그한다. 디스크 여유 부족 사전 검사, 쓰기 실패, 권한/잠금 코드, 회전·승격 실패를 구별한다. 실제 디스크를 가득 채우거나 ACL을 변경한 실험은 하지 않았다. 쓰기·권한·잠금 실패는 씰의 I/O seam에서 해당 error를 반환시켜 증명했다.

읽기는 BOM 제거(GRT-001) → 원시 Config 문법 → 필수 타입 → engine/codec/schema → 봉투·payload checksum → binary guard → byte equality → 데이터 의미 검증 순이다. 주 파일 불가 시 `.last_good`의 **전체 봉투**를 같은 순서로 검증한다. 손상·비호환 파일은 고유 quarantine로 보존하고 사유를 기록한다. 읽기 I/O 오류를 손상으로 오인해 격리하지 않는다. 미승격 tmp는 읽거나 승격하지 않는다.

schema 정본은 `RunState.snapshot_restore_policy`이다. 현재 정책이 수용하는 **8·9·10·11**을 따르며 7·12와 미지원 버전을 거절한다. v10을 v11로 고쳐서 저장했다고 가장하지 않고, 원래 버전과 바이트를 보존하여 이후 생산 restore가 기존 migration을 수행하게 한다. 지도는 `full_graph`와 현재 생성기 또는 `tower_map_v19_question_event_pool`만 받으며, 씰이 Flow의 allowlist와 대조한다. `engine_version`과 `codec_version` 불일치는 거절한다. 생성기로 손상 저장을 다시 만들지 않는다.

S1의 의미 검증은 안정 phase, pending 없음, graph shape·노드/edge·cursor·target, seed/session 일치, defeat 수, selector, ending/settlement/gauntlet 및 미해결 이벤트 combat record 계약까지다. 이벤트 descriptor는 생산 registry가 나중에 설치하므로 빈 기본 catalog로 저장 이력을 삭제하지 않는다. **실제 소유자 설치와 모든 런타임 restore 성공 판정은 기존 Flow 및 S3 책임**으로 남겼다.

`delete`는 물리 파일 두 개를 순서대로 지우는 방식이 아니다. `.cfg.tombstone`에 폐기 세대를 commit하고, 두 데이터 파일의 그 세대 이하를 모두 재개 불가로 처리한다. tombstone 자체도 검증된 tmp/백업 회전을 쓴다. 따라서 주 파일이 없어지고 예전 백업만 남아도 부활하지 않는다. 이후 새 런은 더 큰 세대로 저장하며 barrier는 유지한다. barrier가 손상되면 제거하거나 무시하지 않고 `tombstone_unreadable`로 닫힌다. 주/백업의 옛 바이트는 진단용으로 남을 수 있다.

현재 API는 동기식이며 경로당 단일 writer가 전제다. 다중 프로세스 동시 writer lock을 구현했다는 주장이 아니다. flush와 각 파일 rename 사이의 프로세스 중단 상태를 검증했으며, 전원 차단·저장장치 고장·디렉터리 fsync 내구성을 인증한 것은 아니다.

## 2. GameSelectionState 전수 표

기준 파일: `scripts/core/game_selection_state.gd:20`의 모든 var와 `get_selection()`의 파생 필드. 실제 소비처는 `battle_scene_selection_startup_lifecycle.gd:25`, `:119`, `:157` 및 `battle_scene_match_flow_driver.gd:584`를 읽어 대조했다.

| 필드 | 저장 | 근거 |
|---|---|---|
| `character_id` | String | 캐릭터 선택 식별자를 생산 owner에 설치 |
| `runtime_character_id` | String | 실제 캐릭터 런타임 타입/스킬 소유자 선택 |
| `character_name` | String | 선택한 표시 이름 유지 |
| `league_mode` | String | junior/champion/limit/mythic 난이도·룰 선택 |
| `stage_id` | int | 생산 진입 스테이지. 정본과 같은 하한 1만 적용 |
| `stage1_boss_variant` | String | 1스테이지 보스 변형 선택 값 |
| `stage1_boss_variant_explicit` | bool | 명시 선택 여부가 legacy 보스 선택 분기에 쓰임 |
| `stage_boss_variant` | String | 일반 스테이지 보스 catalog 조회 |
| `tower_map_seed` | int | Tower 결정론/보스 선택 기준. available일 때 payload seed와 일치 필수 |
| `tower_map_seed_available` | bool | 0이라는 값과 seed 부재를 구별하는 상태 |
| `_character_runtime` | 제외 | 정규화 helper Object. 진행 데이터가 아니며 객체 직렬화 금지 |
| `skip_battle_logo_once` | 제외 | `consume_skip_battle_logo_once`가 1회 소비 |
| `_character_prologue_entry_requested` | 제외 | 프롤로그 진입 요청. consume 후 false |
| `_tower_start_card_entry_requested` | 제외 | 새 런 시작 카드 요청. 복구 때 재소비할 지속 상태가 아님 |
| `_pending_online_match_request` | 제외 | 네트워크 연결 요청. consume/cancel 대상 |
| `_online_match_skip_logo_armed` | 제외 | 온라인 요청에 딸린 일회성 로고 생략 표시 |
| `online_match_pending` | 제외 | `get_selection()`이 pending 요청에서 계산하는 파생 bool |

signal·상수·메서드는 저장 데이터가 아니다. 씰은 실제 Selection 인스턴스에 소비형 상태를 켜서 저장하고, 읽은 session이 정확히 10개 필드이며 원래 Selection의 소비형 상태는 그대로임을 확인한다. 새 필드가 생기더라도 whitelist에 명시적으로 넣기 전에는 저장하지 않는다. 이 모듈은 `consume_*`나 선택 적용을 호출하지 않는다.

## 3. 씰·역검증·표준 게이트

| 최종 게이트 | 실제 종료·terminal | 판정 |
|---|---|---|
| S1 smoke / 불씨 끔 | `S1_SAVE_STORE checks=443 failures=0 failure_array=[]`; `Smoke summary: PASS=1 FAIL=0 TOTAL=1`; `All Godot smoke tests passed.`; `wrapper_exit=0` | PASS |
| S1 smoke / 불씨 켬 | `S1_SAVE_STORE checks=443 failures=0 failure_array=[]`; `Smoke summary: PASS=1 FAIL=0 TOTAL=1`; `All Godot smoke tests passed.`; `wrapper_exit=0` | PASS |
| 접촉 warning 6개 | `gd_warning_scan: checked 6/6`; `Godot warning scan passed with no GDScript warnings.`; `wrapper_exit=0` | PASS |
| headless load | `Godot headless load check passed.`; `wrapper_exit=0` | PASS |
| immutable HEAD inventory | `tree=1eb2a15b95777bd4b092c30b8a80d797ffa70276 tests=443 missing=7 allowed=7 new=0 stale=0 errors=0`; process exit0 | 신규 불일치 없음. 기존 missing 7건 유지 |
| 전체 후보 diff / staging diff | `git diff ... --check`, `git diff --cached --check` exit0 | PASS |

정상 로그의 `S1_SAVE_STORE`는 실제 단언 수, 실패 수와 실패 배열을 출력하고, 씰은 실패가 있으면 `quit(1)` 한다. 래퍼는 Godot exit뿐 아니라 오류 출력과 종료 marker까지 확인한다. 모든 마지막 실행은 고유 로그, 명시적 `-AllowDuringPlay` 표준 래퍼, 검증한 BelowNormal 우선순위와 finally 원상복구를 사용했다.

| 요구 씰 | 양성 증거 | 부정/역레그 증거 |
|---|---|---|
| 4경계 | `four_boundaries added_failures=0 disk_reopen=4` | 반환 Dictionary를 변경해도 새 인스턴스의 disk read는 원본. 실제 NODE_MODAL/MAP_TRANSITION/이벤트 COMBAT/RUN_SETTLEMENT export 사용 |
| 타입 충실도 | `type_fidelity added_failures=0` 및 전체 byte equality | `S1_FLOAT_NEGATIVE changed=18 first=snapshot.map_graph.phases[0].nodes[0].enraged_roll`; JSON의 typed Array/PackedStringArray/Vector2/int64 타입 손실. 아래 독립 RED 실행 |
| Object 거부 | `object_refusal added_failures=0 safe_disk_rejected=true` | 직접 만든 무해 Resource만 객체 허용 API로 읽으면 `unsafe_local_materialized=true`. 외부 파일은 이 API에 넣지 않음 |
| 원자적 쓰기 | `atomic_generation added_failures=0 fault_points=7` | during_write/before_verify/before_rotate/before_promote/corrupt_tmp/rotate/promote 중단. 부분·완성 orphan tmp를 남긴 채 read/retry 검증 |
| 최신 세대 보존 | 각 `S1_ATOMIC ... survivor=2 retry=3` | gen1 백업으로 gen2 주 파일이 덮이면 실패. 주 경로가 비어도 최신 gen2 백업으로 복구 |
| 손상 폴백 | `corruption_fallback added_failures=0 cases=8` | BOM, 절단, 문법, checksum, 필수 필드, 백업만 손상, 양쪽 손상, 백업 없이 주 파일 손상. 손상 주 파일 위 직접 save도 유효 백업 byte 보존 |
| 버전·의미 | `versions_semantics added_failures=0` | schema7/12, engine/codec/disk 불일치, 임의 phase·빈 target·잘못된 generator·seed/session 혼합·없는 node·누락 필드 거절 |
| tombstone | `tombstone added_failures=0` | 두 memory owner, 주 파일 제거 뒤 옛 백업 주입, 새 런 손상 뒤 옛 백업, 실패한 delete 재시도 |
| generation | 실패 `generation=2 dirty=true`, retry=3 | 실패 세대를 3으로 잘못 게시하는 독립 역실행에서 14단언 RED |
| 경로 격리 | `session added_failures=0`, live save hash·외부 sentinel 불변 | `set_save_path` 누락을 I/O 전에 검출하는 역실행. 기존 record owner에도 테스트 경로 주입 |
| 크기·깊이 | `limits added_failures=0` | 초과 깊이 wire, 초과 byte, 과도한 배열 count와 trailing byte 거절 |

역실행은 정상 테스트 결과를 RED라고 부른 것이 아니라, 별도 프로세스에서 해당 위반을 넣고 실제 실패를 확인했다. `text`/`json`은 대체 codec를 거친 값을 디스크 경로에 넣는다. `objects`는 로컬 무해 객체 허용 읽기를 반대 계약으로 판정한다. `generation`은 실패 뒤 잘못된 메모리 세대를 주입한다. `backup`/`tombstone`은 테스트 경로의 보호 파일을 없애고, `isolation`은 경로 주입을 빠뜨린 인스턴스를 I/O 전에 검사한다. 생산 환경변수나 사용자 저장 파일을 우회시키는 장치는 없다.

| 역실행 | 실제 실패 수 | 래퍼 exit / terminal |
|---|---:|---|
| `text` | 1 | 1 / `PASS=0 FAIL=1 TOTAL=1` |
| `json` | 2 | 1 / 동일 |
| `objects` | 1 | 1 / 동일 |
| `generation` | 14 | 1 / 동일 |
| `backup` | 1 | 1 / 동일 |
| `tombstone` | 5 | 1 / 동일 |
| `isolation` | 1 | 1 / 동일. 단언 6개 중 경로 위반 1개 |

`text`·`json`은 최종 코드 tip에서 다시 실행했으며 각각 단언 415개/실패 1개, 409개/실패 2개다. 나머지 5개 독립 RED는 구현 커밋 `dfb308d55`에 해당하는 코드에서 수행했다. 후속 커밋은 stage 계약 정합성과 타입·orphan 양성 단언을 보강했고, 기존 실패 주입 및 검출 조건은 유지했다. 정상 최종 off/on 443개에는 그 부정 입력 검증도 모두 포함된다.

원문 로그 위치는 모두 `D:/tmp/autosave_s1_20260909/` 아래다. 긴 한 줄이 PowerShell 출력 폭으로 줄바꿈되어 있으며, `evidence.json`은 이어 붙인 줄과 각 로그 SHA-256을 보존한다.

| 증거 | 파일 |
|---|---|
| 최종 smoke 끔 | `Smoke_ember0__11548_20260908202242754.console.txt` |
| 최종 smoke 켬 | `Smoke_ember1__28368_20260908202431203.console.txt` |
| 최종 warning | `Warning_ember1__25824_20260908202450491.console.txt` |
| 최종 load | `Load_ember1__34532_20260908202453862.console.txt` |
| RED text | `Smoke_ember0_text_46684_20260908203850774.console.txt` |
| RED json | `Smoke_ember0_json_44092_20260908204033781.console.txt` |
| RED objects | `Smoke_ember0_objects_31044_20260908200859650.console.txt` |
| RED generation | `Smoke_ember0_generation_44328_20260908200910333.console.txt` |
| RED backup | `Smoke_ember0_backup_43484_20260908200921796.console.txt` |
| RED tombstone | `Smoke_ember0_tombstone_35004_20260908200933249.console.txt` |
| RED isolation | `Smoke_ember0_isolation_24252_20260908200945763.console.txt` |
| 기준·최종 inventory | `inventory_base.txt`, `inventory_final.txt` |
| 재현 진입점 | `run.ps1 -Gate Smoke -Mode 0` / `-Mode 1`; `-Gate Warning`; `-Gate Load`; `-Reverse <위 이름>` |

레인은 처음에는 비어 있었다. 마지막 보완 후 05:13:10 갱신 표시로 시작 전 차단됐으며, 표시가 사라진 뒤 표준 가드로 재개했다. 최종 off/on 사이에도 05:22:58 갱신 표시를 확인해 98초 이상 기다린 후 재개했다(시각은 KST). flag 삭제·변조·token 복제·사용자 프로세스 종료는 하지 않았다. 차단 시도는 테스트 FAIL로 합산하지 않았다.

최종 타입 역실행도 레인 해제 후 각각 05:38:50·05:40:33에 표준 래퍼로 시작했다. `run.ps1`이 출력한 `wrapper_exit`과 outer PowerShell process exit가 일치함을 실행 제어 스크립트에서 확인했다. `final_audit.json`에는 최종 코드와 파일 hash, 최종 4게이트 및 7개 독립 RED의 로그 hash를 남겼다.

## 4. 종반 크기·저장 시간 실측

표본은 실제 `export_persistable_snapshot()`이다. `early`는 생산 arrival로 연 NODE_MODAL. `late_route`는 현재 생성기의 두 graph에서 연결된 경로를 따라 생산 `_resolve_route_target`·`_commit_node_resolution`·RunState Ember 기록 함수를 호출한 뒤 **생성된 마지막 층의 정산**에서 export했다. 완료 이력 61개, route 이력 30개, Ember 이력 240개다. 전투 입력을 끝까지 플레이한 인간 런이라고 주장하지 않는다.

`late_history_stress`는 같은 경로에서 손실/회복 기록 쌍을 늘려 Ember 이력을 1,920개로 만든 부하 표본이다. 임의로 빈 Dictionary를 크게 복제한 파일이 아니라 생산 owner가 쌓은 이력을 export한 것이다. schema의 기록 증가가 무한히 안전하다는 상한 증명은 아니다.

바이트는 base64 변환 전/후와 실제 UTF-8 파일을 구별했다. 배수·증가율은 각 불씨 모드의 early 대비다.

| 불씨 | 표본 | payload B | base64 B | 파일 B | payload 증가 | 파일 증가 | 저장 ms min / median / max | median 배수 |
|---|---|---:|---:|---:|---:|---:|---:|---:|
| 끔 | early | 78,760 | 105,016 | 105,657 | 기준 | 기준 | 54.848 / 113.219 / 117.408 | 1.000× |
| 끔 | late_route | 144,436 | 192,584 | 193,229 | +83.4% | +82.9% | 103.226 / 219.896 / 249.592 | 1.942× |
| 끔 | late_history_stress | 456,916 | 609,224 | 609,869 | +480.1% | +477.2% | 369.038 / 755.185 / 791.256 | 6.670× |
| 켬 | early | 79,264 | 105,688 | 106,329 | 기준 | 기준 | 61.939 / 123.080 / 126.056 | 1.000× |
| 켬 | late_route | 144,940 | 193,256 | 193,901 | +82.9% | +82.4% | 119.401 / 226.291 / 243.291 | 1.839× |
| 켬 | late_history_stress | 457,420 | 609,896 | 610,541 | +477.1% | +474.2% | 398.741 / 781.632 / 831.724 | 6.351× |

각 행 7회 실제 `save()` wall time이며 첫 commit과 6회 회전을 포함한다. 인코딩·메모리 복사·데이터 검증·기존 파일 검증·tmp 재읽기·디스크 I/O·rename을 모두 포함한 API 비용이다. 순수 SSD 쓰기 지연이나 frame time으로 읽으면 안 된다.

최대 관측 payload 457,420B에 대해 1MiB는 **2.29배**, 최대 파일 610,541B에 대해 1,500,000B는 **2.46배**다. 1MiB payload의 base64는 최대 1,398,104B이므로 파일 상한은 평문 봉투 공간도 포함한다. 관측 최대 깊이 9에 대해 제한 32, 관측 최대 값 수 34,482에 대해 제한 100,000으로 정했다. 초반 57KB를 런 상한으로 삼지 않았다. 유효한 미래 초대형 이력도 상한을 넘으면 dirty 상태로 명시 거절하며, 자동 절단하거나 저장 완료로 표시하지 않는다.

모든 행은 **`performance_accepted=false`**다. BelowNormal 공유 머신의 헤드리스 진단이며 독점 성능 레그를 수행하지 않았다. 그래도 이 API 전체를 가시 프레임의 동기 경로에 바로 붙일 근거는 없다. S2에서는 분리한 snapshot/session의 worker 전달 또는 비가시 경계의 실행 예산을 정하고 별도 측정해야 한다. S1에서 저장 시점·thread·trigger를 구현하지 않았다.

## 5. 선재 RED·환경·신규 회귀

| 항목 | 기준 HEAD | 후보 | 분류 |
|---|---|---|---|
| focused inventory | 442개, missing=7 allowed=7 new=0 | 443개, missing=7 allowed=7 new=0 | 동일한 기존 coverage 부채. 허용 목록 때문에 verifier exit0이지만 7개 smoke PASS 아님 |
| 신규 디스크 씰 | 없음 | 최종 불씨 off/on 모두 PASS | 관찰한 신규 회귀 0 |
| 접촉 warning | 관련 신규 파일 없음 | 6/6 PASS | 현재 후보 증거 |
| headless load 최초 | 격리 cache 부재 | 메뉴 fog `.ctex` 3개 누락으로 실패 | 환경. source/.import hash가 같은 캐시만 보충 후 PASS |
| 새 트리 초기 smoke | 격리 cache 부재 | preload/화면 자원 캐시 미준비 | 환경. 중간 깨진 의존성 실행은 정상 씰 증거로 쓰지 않음 |
| 레인 점유 | 외부 측정 표시 존재 | Godot 시작 전 차단 | 미실행. 런타임 실패 아님 |

기준 tree `cc03bef265730bebfbd325cb1882f51427fe2622`와 후보 inventory 로그를 각각 보존했다. 기존 누락은 `battle_fx_map_boundary`, `battle_fx_scope_contract`, `mika_hanmiryang_fullmotion_runtime`, `mika_hanmiryang_max_idle_runtime`, `serin_chest_click_runtime`, `serin_click_runtime`, `serin_max_idle_runtime`의 `_smoke.gd` 7개다. 두 목록의 기존 등록 및 allowlist는 손대지 않고 새 씰 한 줄씩만 추가했다. nightly 전체 완료나 무관한 main WIP의 검증을 주장하지 않는다.

신규 트리 생성 예산은 예상 cache 0.25GiB, 잔여 reserve 80GiB로 PASS했다. 실제 가져온 캐시는 **81개 / 107,711,075바이트**이고, 매 항목의 source와 `.import`가 donor인 본 트리와 같은 경우만 후보 내부에 복사했다. 본 트리 cache 전체 복제·공유·headless import는 하지 않았다. 클래스 cache도 원본 script가 같은 3개 항목만 준비했다.

`git diff --check`와 staging diff 검사를 통과했다. 새 UID 5개는 정규 왕복과 저장소 내 유일성을 확인했다. 테스트 중 최초 빈 tombstone 인코딩의 Godot 오류, 특정 실수 control이 손실되지 않는다는 잘못된 가정은 수정했고, 오류 출력이 있는 중간 실행을 PASS로 승격하지 않았다.

## 6. 브랜치·접촉 경로

- 브랜치: `codex/autosave-s1-save-store-20260909`.
- 코드 tip: `41bfb9972f564500c489db8e1ed5644eb808d1b8`; 구현 커밋 `dfb308d55f47f8fe13b51d7fe2da54de4a97ea86`과 좁은 후속 보완 커밋으로 구성된다. 보고서까지 포함한 기준 대비 diff가 아래 경로뿐임을 확인했다.
- 문서 전용 마지막 커밋 식별: `git log -1 --format=%H codex/autosave-s1-save-store-20260909 -- docs/tower_run_autosave_s1_save_store_codex_report.md`.
- disposition: **review_pending, 미착지**. 후보 브랜치·트리·외부 증거를 보존한다.

접촉 경로 전체 16개:

```text
.github/workflows/godot-ci.yml
godot/tools/run_pre_push_checks.ps1
godot/scripts/resources/gameplay_core_module_catalog.gd
godot/scripts/tower_ascent/tower_ascent_run_save_store.gd
godot/scripts/tower_ascent/tower_ascent_run_save_store.gd.uid
godot/scripts/tower_ascent/tower_ascent_run_save_codec.gd
godot/scripts/tower_ascent/tower_ascent_run_save_codec.gd.uid
godot/scripts/tower_ascent/tower_ascent_run_save_binary_guard.gd
godot/scripts/tower_ascent/tower_ascent_run_save_binary_guard.gd.uid
godot/tests/tower_ascent_run_save_store_smoke.gd
godot/tests/tower_ascent_run_save_store_smoke.gd.uid
godot/tests/support/tower_ascent_run_save_fixture.gd
godot/tests/support/tower_ascent_run_save_fixture.gd.uid
docs/godot_port_architecture.md
docs/godot_module_ownership_ledger.md
docs/tower_run_autosave_s1_save_store_codex_report.md
```

본 트리에 이미 더티였던 manifest·아키텍처·원장과 다른 WIP는 이 트리의 입력으로 복사하지 않았다. 본 트리 파일 편집·staging·통합·푸시는 수행하지 않았다. 외부 작업용 스크립트와 로그는 위 `D:/tmp` 경로에만 있다.

## 7. 범위 밖으로 판단해 하지 않은 것

저장 trigger(S2), 재개 진입/메뉴/bootstrap(S3), 승리·보상 journal 및 ROUTE_AIM 승격/바람·pickup 직렬화(S4), 전투 중 종료 정책·새 여정 UI·전시 모드(S5), 퍽 캡처 대칭(S0b)을 구현하지 않았다. `export_snapshot()`의 stable boundary와 S0a 수리 파일도 변경하지 않았다. delete를 정산 확인·새 여정·F10에 연결하지 않았다.

따라서 현재 플레이에는 자동 저장·Continue·복원 진입이 새로 생기지 않는다. 이 배치의 완료 범위는 호출자 없는 저장 소유자와 그 검증까지다.
