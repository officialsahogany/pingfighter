# S0a — 스냅샷 복원 validator·실패 정리·run ID 수리 보고서

작성일: 2026-09-08. 지시문: `docs/tower_run_autosave_s0a_restore_validator_codex_directive.md`.

- 기준: 작업 시작 시 최신 HEAD `4ad6dbef93ba27ac40868da63eb732694e0c9fdd` (`d149ec8f5` 이후, 불꽃 배치 1 포함).
- 격리 브랜치: `codex/autosave-s0a-restore-validator-20260908`.
- 작업 트리: `D:/codex_tmp/bosspong_autosave_s0a_4ad6dbef9`.
- 보고서 작성 시 브랜치 tip / 검증 대상 코드: **`2e6c7c7887568cd133dca2351112643a3a67336c`**. 이 보고서는 해당 tip 다음의 문서 전용 커밋에 보존한다.
- 판정: **결함 1~4 수리 완료, 검토 후보 반송 — 전체 게이트 승인 보류**. 최종 focused·warning GREEN, headless load는 레인 가드 BLOCKED, inventory는 기준 HEAD와 동일한 선재 RED다. 본 트리 편집·통합·푸시는 하지 않았다.
- 원본 증거: `D:/tmp/autosave_s0a_20260908/`. 아래 스모크의 `PASS`는 스크립트 자체 출력에 더해 표준 래퍼 exit=0, `All Godot smoke tests passed.`까지 확인한 경우다.

## 1. 결함별 변경과 판정 근거

| 결함 | 변경 | 실행 근거 |
|---|---|---|
| 1. 잘못된 phase 정상화 | `flow_snapshot_progress.restore_snapshot`에서 키 존재와 `TYPE_INT`를 검사하고 명명된 상수의 allowlist를 적용한다. `clampi`를 제거했다. COMBAT은 실제 복원한 ScriptEvent owner의 `has_unresolved_combat(current_node_id)`가 참인 경우에만 허용한다. | 실제 생산 export로 만든 7개 phase를 각각 복원해 phase 값이 정확히 남는지 확인. `99`, `-3`, 키 없음, 문자열, 실수, bool, null, ROUTE_AIM, 일반 COMBAT을 거절한다. |
| 2. 모든 phase에 적용되던 목표 수 | `_snapshot_route_target_count_valid`로 단계별 계약을 명시했다. 종료 연출·선택·정산에는 0개를 허용한다. source가 비어 있으면 계속 거절한다. | 실제 9층 gate의 outgoing 배열과 생산 ending/settlement/export/restore를 사용했다. 목표 0개 정산이 열리고 실제 확인 입력으로 종료 콜백을 1회 실행했다. |
| 3. 변경한 live owner가 남는 실패 | 첫 live monk 복원 직전에 외부 owner 상태를 보관한다. 이후 직접 false와 간접 bool 반환을 모두 `_reject_snapshot_restore` 또는 `_finish_snapshot_restore`로 모았다. Flow를 정리한 뒤 외부 상태를 되돌린다. | 목표 수 실패·encounter 없음·모달 진입 후 phase 실패에서 저장본 적용과 보상 복원을 각각 실제 호출했다. 정리 제거 시 owner가 `saved`로 남아 RED. 패배 복원 하위 호출의 실패와 기회 보석 표시 보존도 추가했다. |
| 4. 프로세스 경과 시간 ID | 두 생성 경로가 `TowerAscentRunIdentity`의 독립 `RandomNumberGenerator`를 사용한다. 네 번의 32비트 출력을 32자리 소문자 hex로 표현한다. 기존 두 접두사와 주어진 ID/재사용 ID를 보존한다. | 연속 256개 ID, 문자열 구분자, 실제 economy/map 진입, 재사용, resolution ID 구성, 전역 난수열 및 Tower RNG 상태의 차등 비교. 이전 밀리초 방식은 같은 검증에서 고유 ID가 2개였다. |

이번 변경은 자동저장 기능을 추가하지 않는다. 저장소·writer·트리거·bootstrap·디스크 포맷은 그대로다. `export_snapshot()`의 stable boundary 목록도 바꾸지 않았다.

핵심 코드 전후는 다음과 같다.

| 결함 | 전 | 후 |
|---|---|---|
| 1 | `int(snapshot.get("phase", PHASE_NODE_MODAL))` → `clampi(...)` | 키·`TYPE_INT`·상수 allowlist 검사 → `_phase = snapshot_phase` |
| 2 | 모든 phase에서 `size() not in [1, 2]` | `_snapshot_route_target_count_valid(snapshot_phase, size())` |
| 3 | 일부 경로의 직접 `return false`, 나머지는 Flow reset만 수행 | 첫 live 설치 전 `rollback.capture(...)`; 설치 이후 실패는 `_reject_snapshot_restore(...)`로 Flow reset과 외부 owner 보상 |
| 4 | 두 생성점의 `Time.get_ticks_msec()` | 공통 `_new_run_id(prefix)` → 별도 RNG의 네 `randi()` 출력을 hex로 결합 |

## 2. phase별 목표 수 계약과 실제 export

새 씰의 `_build_fixtures`는 생산 지도 생성, 실제 노드 도달, ending/gauntlet/event 상태 전이와 `export_persistable_snapshot()`을 사용한다. 종료 fixture에서는 실생성 gate를 현재 노드/source로 놓고 해당 gate의 실제 `_outgoing_target_ids`를 사용한다. 전체 1~11층 플레이를 재현했다고 주장하지 않는다.

| phase | 허용 목표 수 | 실제 내보낸 목표 수 | fixture의 생산 경로 |
|---|---|---:|---|
| NODE_MODAL | 1, 2 | 2 | 실제 guardian spring 도달 후 모달 개방 |
| MAP_TRANSITION | 1, 2 | 2 | 실제 route launch → arrival flash 종료 |
| COMBAT | 1, 2; 미해결 ScriptEvent 추가 조건 | 2 | 테스트 descriptor를 기존 event owner에 공급 → 실제 선택·receipt 확인·전투 dispatch |
| FAKE_ENDING_TEASER | 0, 1, 2 | 0 | `floor_09_gatekeeper` → `begin_floor_nine_resolution` 첫 클리어 |
| ENDING_CHOICE | 0, 1, 2 | 0 | 고유 테스트 record store에 이전 clear 기록 → 같은 gate 재클리어 |
| RUN_SETTLEMENT | 0, 1, 2 | 0 | 첫 클리어 연출 확인 → 생산 `begin_run_settlement` |
| GAUNTLET_TRANSITION | 1, 2 | 2 | 실제 upper graph의 `floor_11_gatekeeper` → gauntlet 시작·첫 encounter 승리 |

종료 계열의 1·2개는 기존에 허용하던 중간 진입/패배 경로의 호환성을 보존한다. gauntlet의 경기 사이 전환은 이 그래프에서 말단 종료가 아니므로 0개 허용 범위에 포함하지 않았다. NODE_MODAL·MAP_TRANSITION·이벤트 COMBAT에 목표 0·3개를 주면 거절한다. 모든 단계에서 3개는 허용하지 않는다.

빈 목표의 소비자는 다음과 같이 확인했다.

- `_refresh_route_target_cache`: available 배열과 aim cache를 비우고, 길이 0인 배열에 대한 루프를 실행하지 않는다. 위치 계산도 호출하지 않는다.
- 종료 단계: route 입력 대신 해당 ending/settlement/gauntlet 처리기로 분기한다. 정산 fixture에서 `is_active`, `blocks_battle_physics`, settlement view model, 빈 aim cache를 확인했다.
- 정산의 실제 `InputEventKey(KEY_SPACE)`가 처리되고 종료 콜백은 1회, pause/resume은 각각 1회였다. 이것은 정산 상태·입력 경로의 GREEN이며 픽셀/Vulkan GREEN은 아니다.

초기 증거: `fixture_baseline_tower_ascent_restore_validator_smoke_ember0_20260907224942817.log`의 `S0A_EXPORT`와 후속 `final_*` 로그. 정확한 파일 목록은 증거 디렉터리에서 prefix로 찾을 수 있다.

## 3. 실패 정리 범위

`_reset_runtime_state()`만으로 외부 runtime의 저장본 설치를 되돌릴 수 없다는 것을 확인했다. Flow 상태 초기화와 외부 상태 보상을 분리하되, 기존 복원 순서는 유지했다. 임시 전체 런을 만들거나 별도 staged validator를 도입하지 않았다.

| 대상 | 정리/복원 방법 |
|---|---|
| Flow 그래프·이력·경제·nested owner·콜백 상태 | 기존 `_reset_runtime_state()` |
| 모달·스킬 쿨다운·resume safety | 기존 modal `leave()` → `_resume_skill_cooldowns_for_choice`, `_try_arm_resume_safety`; late failure fixture에서 각 1회 |
| Flow 소유 detached currency FX, route BGM/serve/pickup/arrival presentation | 기존 reset의 소유자별 release/reset/cancel 경로 유지 |
| 반복 오디오 | 모달 `enter()`의 `GameplayLoopAudioCleanup.stop_all` 유지. 실패 후 정리에서 루프를 임의 재시작하지 않음. 테스트는 실제 STOP_METHODS의 `stop_dash_delay` 호출을 관찰 |
| runtime perk build | 복원 전 `build_unlock_save_snapshot` → 실패 시 `apply_unlock_save_snapshot` 및 owner sync |
| 선택 캐릭터 skill config/장착 기술 | full save API 우선, 기존 owner와 같은 equipped fallback. 필요 시 commando weapon controller 재동기화 |
| 수호령/동료 영구 기술 저장 상태 | 기존 `build_tower_spring_replace_rollback_snapshot`와 정확한 replace rollback API 우선. 해당 API가 없는 포트는 save snapshot fallback |
| active item inventory | 기존 Tower inventory snapshot/build 및 restore API |
| 기도 수·잠금·봉인/초혼 owner projection | 별도로 보관하고 원래 값으로 복원 |
| 기회 보석 count/max owner projection | recorded-event defeat의 `ensure_run_started`가 정산 실패 전에 동기화할 수 있어 별도 보관·복원 |

`restore_snapshot`의 첫 live owner 변경 이후의 모든 명시적 false 반환을 보상 경로로 연결했다. 기존 직접 누락 지점인 목표 수 검사와 encounter 없음 외에도 `_begin_event_combat_victory`, `resolve_defeat`, retired-event `_enter_route_aim`의 false 반환을 감쌌다. 보상 API 자체가 실패하면 `[TowerAscent] snapshot rollback failed; live runtime restoration incomplete` 오류를 남기고 false를 유지한다.

초기 schema/map/graph 실패는 live monk·guardian·build 설치 이전이므로 외부 runtime 보상 대상이 아니다. 기존 Flow 초기화 동작은 유지했다. 이미 열린 Flow를 초기화하는 경로에서는 기존 modal leave가 수행될 수 있으므로, 초기 실패를 “어떤 내부 상태도 변하지 않음”으로 확대 해석하지 않는다.

검증은 생산 Flow에 runtime 포트 테스트 대역을 연결해 수행한다. 실패 전에 perk/pet이 `saved`로 적용됐고 보상 후 `before`로 돌아왔음을 호출 횟수와 owner 필드로 확인한다. 실제 게임 전체의 물리 위치·모든 transient FX·모든 오디오 상태가 비트 단위로 되감기는 테스트는 아니다. 기존 소유자 API의 복원 계약과 lifecycle 정리를 사용한다.

## 4. run ID 소비자 전수 조사와 RNG

`godot/scripts`와 `godot/scenes`에서 `run_id` 및 `get_run_id`를 검색했다. 새 generator를 제외한 생산 소비자는 다음 13개 파일이다.

| 소비자 | 사용 계약 / 확인 |
|---|---|
| `tower_ascent_flow_economy_progress.gd` | economy 시작의 생성점, prewarm 결과 반환. `tower-run-` 유지 |
| `tower_ascent_flow_map_progress.gd` | map 생성·reentry·run ID getter·encounter. `vertical-slice-` 유지. 시작한 런에 context run ID가 없으면 기존 ID 보존 |
| `tower_ascent_flow_snapshot_progress.gd` | snapshot과 pending journal에 전체 문자열 저장·비교. 복원한 기존 ID를 다시 생성하지 않음 |
| `tower_ascent_flow_state.gd` | `%s:%s:%s` resolution ID 구성. 새 ID에 `:` 없음 |
| `tower_ascent_flow_ending_progress.gd` | ending/gauntlet resolution ID의 런 식별 문자열 |
| `tower_ascent_ending_state.gd` | trim·빈 값 검사·ending identity 구성. 길이/숫자 coercion 없음 |
| `tower_ascent_run_state.gd` | 문자열 저장, snapshot 왕복, 빈 값 검사 |
| `tower_ascent_node_resolution_transaction.gd` | pending의 run ID 동등 비교. 전체 문자열 유지 |
| `tower_start_card_offer_builder.gd` | run ID를 별도 offer RNG의 seed hash에 사용. 새 런 ID가 달라지면 offer seed도 달라지는 기존 의미 유지 |
| `tower_start_card_state.gd` | 준비된 offer의 cache key와 run 식별. 전체 문자열 유지 |
| `runtime_perk_stage_start_item_grant_state.gd` | 길이를 포함하는 entry key 및 재지급 방지. 길이 변화에 대응하는 기존 형식 |
| `runtime_perk_gold_award_flow.gd` | Tower run ID의 빈 값 검사로 보상 소유자 선택 |
| `stage1_pillar_hud_scene_drawer.gd` | run ID가 빈 값인지 검사. ID 자체를 그리는 용도가 아님 |

표의 basename은 기존 `tower_ascent/`, `characters/`, `stages/stage1/` 경로에 해당한다. 추가 간접 표시 소비자는 `flow_runtime.get_header_subtitle`와 `flow_renderer`의 map header/prewarm 경로다. 기준 HEAD에서는 진단용 전체 ID가 제목에 포함됐으므로, 표시 getter가 기존 현지화 `KEY_HEADER_TITLE`을 반환하도록 했다. 보존되는 snapshot ID와 표시 제목을 분리했다. 이 getter의 동등한 변경이 본 트리 WIP에도 있었지만, 본 트리 파일을 수정하거나 WIP를 일괄 복사하지 않았다.

새 ID는 접두사를 포함해 `tower-run-` 42자, `vertical-slice-` 47자다. 새로 생성하는 부분은 소문자 hex와 기존 hyphen뿐이다. `:`, `|`, slash/backslash, Windows 파일명 예약 문자, 공백, 줄바꿈을 생성하지 않는다. 주어진 legacy/context ID를 이 형식으로 강제 마이그레이션하지 않는다. 32자리 출력이 곧 128비트의 독립 OS 엔트로피라는 보장은 주장하지 않는다.

- 양성: 256개 고유 ID, production 두 생성점과 boot→map 재사용 확인, `run:node:kind`의 세 부분 유지.
- 차등 시드: 전역 RNG를 같은 seed로 다시 시작한 뒤 ID 생성 호출 유무를 비교. 다음 난수열이 동일하고 Tower `_gameplay_rng_state`도 동일했다.
- 역레그: generator를 전역 `randi()`로 바꾸면 난수열 검증 실패. 이전 `Time.get_ticks_msec()` 방식으로 바꾸면 256회 생성의 고유 ID가 2개로 감소했다.
- 긴 ID 표시: 전체 ID가 표시 제목에 포함되지 않고 현재 헤더의 사용 가능 폭 안에 들어오는지 검사한다. 이번 배치의 Vulkan 캡처는 지시문에 따라 수행하지 않는다.

## 5. 스모크 전후 및 역레그

### 기존 4종과 신규 씰

| 표준 래퍼로 실행한 test | 기준 HEAD off | 기준 HEAD on | 수리본 off | 수리본 on |
|---|---|---|---|---|
| `tower_ascent_snapshot_recovery_smoke` | PASS | PASS | PASS | PASS |
| `tower_event_combat_lifecycle_smoke` | PASS | PASS | PASS | PASS |
| `ember_run_life_rules_smoke` | PASS | PASS | PASS | PASS |
| `tower_ascent_vertical_slice_smoke` | PASS | PASS | PASS | PASS |
| `tower_ascent_restore_validator_smoke` | 결함 재현 | 미실행 | PASS, 620 assertions | PASS, 620 assertions |

위 수리본은 기회 보석 하위 실패 보완까지 포함한 최종 코드다. 기존 몇몇 스모크는 자체적으로 on/off를 전환한다. 외부 환경도 각각 `TOWER_ASCENT_EMBER_RULES=0/1`로 지정해 실행했다.

기준 증거는 on `before_*_ember1_*`, off `baseline_ready_*_ember0_*`이며 각각 `Smoke summary: PASS=1 FAIL=0 TOTAL=1`이다. 최종 수리본은 `final_matrix_ember0_20260908013040634.log`, `final_matrix_ember1_20260908013133375.log`이며 각 모드에서 다섯 테스트를 묶어 실행했다. 두 실행 모두 wrapper exit=0, `Smoke summary: PASS=5 FAIL=0 TOTAL=5`, `All Godot smoke tests passed.`를 확인했다.

### 실제 수리 제거 역레그

| 되돌린 부분 | 실제 결과 | 증거 |
|---|---|---|
| strict phase 검사/정확한 phase 설치 | RED, assertions 실패 5건. 문자열·실수·bool·키 누락이 수용되거나 일반 COMBAT이 정상화됨. null에서는 이전 `int` constructor 오류도 발생 | `reverse_phase_*` |
| phase별 목표 수 구분 | RED, 4건. terminal 정산의 복원·개방·종료가 실패 | `reverse_targets_*` |
| 외부 owner 보상 호출 | RED, 61 assertions 중 15건 실패. 네 leg의 perk/pet이 `saved`, 적용 횟수 1/1로 남고, 패배 하위 호출의 기회 보석 projection도 원래 값과 다름 | `reverse_rollback_v2_*` |
| 독립 RNG 대신 전역 `randi()` | RED, 차등 난수열 1건 실패 | `reverse_identity_*` |
| 이전 밀리초 ID 생성 | RED, 257건. 고유 ID 2/256 및 이전 짧은 ID 형식 검출 | `reverse_ticks_*` |

역레그는 생산 수정 자체를 임시로 바꾼 뒤 동일한 표준 래퍼를 실행했다. 모두 wrapper exit=1, `PASS=0 FAIL=1 TOTAL=1`이었다. 이후 `apply_patch`로 해당 수정만 복구했다. git checkout/reset/stash/restore를 사용하지 않았다.

## 6. 정식 게이트와 선재/환경 분리

| 게이트 | 결과 |
|---|---|
| 기존 4종 + 신규 off/on | 최종 코드 10/10 PASS, 두 래퍼 모두 exit=0 |
| touched `.gd` warning scan | 최종 코드 8/8 검사, wrapper exit=0, `Godot warning scan passed with no GDScript warnings.` (`warnings_final.log`) |
| headless load wrapper | BLOCKED. 10:40:57 KST 표준 래퍼 exit=1, `Godot headless load check blocked: the exclusive performance measurement lane is busy`; 엔진 실행 전 가드 차단, 로드 성공/실패 판정 불가 |
| diff whitespace 검사 | PASS |
| CI/pre-push 신규 씰 등록 | 두 목록에 동일하게 1개 추가 |
| focused inventory verifier | 기준 438개/후보 439개, 동일한 기존 테스트 8개 누락으로 둘 다 RED. 신규 누락·목록 불일치 0 |
| 신규 회귀 | 실행한 최종 focused off/on 및 touched warning 검사에서 0; 전체 로드는 BLOCKED이므로 전체 프로젝트 회귀 0으로 확대하지 않음 |
| Vulkan/픽셀·성능 인과 실험·nightly 전체 | 이번 범위에서 미실행, 승인 주장 없음 |

처음 생성한 격리 트리에는 `.godot` 캐시가 없어 preload/texture 오류가 발생했다. 소스와 `.import` SHA-256이 일치하는 항목만 task-local `.godot/imported`에 복사했다. 그 뒤 수정하지 않은 기준 HEAD의 네 스모크를 다시 실행해 on/off 모두 PASS를 확인했다. 이 초기 bootstrap 오류를 선재 게임 로직 RED나 수리의 회귀로 세지 않는다. 캐시와 로그는 커밋하지 않는다. 전체 warning scan의 선재 상태는 측정하지 않았으며, touched 8개 경로의 결과와 혼동하지 않는다.

inventory는 실제 체크아웃 index를 바꾸지 않고 별도 `GIT_INDEX_FILE`에 13개 코드/테스트/목록 경로만 넣어 만든 immutable tree와 원래 기준 tree에 각각 실행했다. 기준 tree `64eee94295991a4ec56ebf21e5667c2c62dbdec1`은 `tests=438 missing=8 errors=8`, 후보 tree `c1e49296ad70b661d342a59492d4f881dde7b1b9`는 `tests=439 missing=8 errors=8`이었다. 새 씰의 해당 tree 내 존재도 `git cat-file -e` exit=0으로 확인했다. 두 실행 모두 verifier exit=1이며 이를 전체 GREEN으로 표기하지 않는다. 증거: `inventory_baseline.log`, `inventory_checked.log`.

커밋 후에도 `-Treeish 2e6c7c7887568cd133dca2351112643a3a67336c`로 verifier를 다시 실행해 같은 tree·8건·exit=1을 확인했다(`inventory_code_commit.log`). 검증한 private tree와 코드 커밋의 `git diff --exit-code`는 exit=0이다.

동일하게 누락된 파일은 `godot/tests/` 아래 `battle_fx_map_boundary_smoke.gd`, `battle_fx_scope_contract_smoke.gd`, `character_select_live2d_touch_cursor_smoke.gd`, `mika_hanmiryang_fullmotion_runtime_smoke.gd`, `mika_hanmiryang_max_idle_runtime_smoke.gd`, `serin_chest_click_runtime_smoke.gd`, `serin_click_runtime_smoke.gd`, `serin_max_idle_runtime_smoke.gd`다. 이번 변경에서 이 테스트를 삭제·등록 해제하거나 본 트리 WIP를 포트하지 않았다.

모든 Godot 실행은 기존 표준 래퍼를 통과한다. 래퍼는 `-AllowDuringPlay`, 검증된 BelowNormal 우선순위, PID/시간이 고유한 로그, finally의 우선순위 복원을 제공한다. 사용자 게임·에디터와 다른 세션 프로세스를 종료하지 않았다. 08:03:28 KST에 다른 세션이 측정 레인을 점유한 후 추가 실행이 가드에서 차단되어 대기했다. 레인 토큰을 읽거나 복제하거나 flag를 제거하지 않았다.

레인 해제 후 최종 스모크·warning을 완료했으나 10:32:44 KST에 다시 점유되어 headless load만 남았다. 이번 작업의 대기 helper만 정리하고 10:40:57 KST에 표준 load 래퍼를 호출했으며 위 가드 차단을 확인했다. 증거는 `headless_load_guard_attempt_20260908014057161.log`와 `headless_load_guard_attempt.console.txt`다. 백그라운드 재시도는 남기지 않았다. 다음 검증 세션에서 레인이 비었을 때 같은 격리 `godot/`의 `./tools/run_headless_load_check.ps1`을 실행해야 한다. BLOCKED를 선재 코드 오류 또는 수리 회귀로 세지 않는다.

## 7. 브랜치·변경 경로·통합 상태

브랜치 `codex/autosave-s0a-restore-validator-20260908`의 검증 코드 tip은 `2e6c7c7887568cd133dca2351112643a3a67336c` (`fix(tower): validate snapshot restores and compensate failed installs`)이다. 이 보고서를 추가하는 후속 커밋에는 런타임 변경이 없다. 최종 문서 커밋을 포함한 branch tip은 완료 응답에도 명시한다. 브랜치와 잠근 작업 트리는 검토용으로 보존한다. 보고서 작성 중 본 트리 HEAD는 `23d60619d5d76512149fc5da220b8cc0d4b3734e`로 전진했다(층 제목 씰 및 ember 표시 배치 2 착지). 이 후보의 기준은 작업 시작 당시의 `4ad6dbef9`이며, 이후 main 변경을 포함하거나 착지했다고 주장하지 않는다.

전체 변경 경로:

1. `.github/workflows/godot-ci.yml`
2. `godot/tools/run_pre_push_checks.ps1`
3. `godot/scripts/tower_ascent/tower_ascent_flow_snapshot_progress.gd`
4. `godot/scripts/tower_ascent/tower_ascent_flow_state.gd`
5. `godot/scripts/tower_ascent/tower_ascent_flow_map_progress.gd`
6. `godot/scripts/tower_ascent/tower_ascent_flow_economy_progress.gd`
7. `godot/scripts/tower_ascent/tower_ascent_flow_runtime.gd`
8. `godot/scripts/tower_ascent/tower_ascent_run_identity.gd`
9. `godot/scripts/tower_ascent/tower_ascent_run_identity.gd.uid`
10. `godot/scripts/tower_ascent/tower_ascent_snapshot_restore_rollback.gd`
11. `godot/scripts/tower_ascent/tower_ascent_snapshot_restore_rollback.gd.uid`
12. `godot/tests/tower_ascent_restore_validator_smoke.gd`
13. `godot/tests/tower_ascent_restore_validator_smoke.gd.uid`
14. `docs/tower_run_autosave_s0a_restore_validator_codex_report.md`

본 트리의 CI/pre-push WIP는 이 후보로 가져오지 않았다. inventory checker는 기준 HEAD에 없으므로 본 트리에 존재하는 도구를 읽기 전용으로 호출하고 `-RepoRoot`와 `-Treeish`를 후보로 고정한다. 본 트리 편집·커밋·통합·푸시는 하지 않는다. 격리 브랜치의 커밋만 지시문에 따라 만든다.

## 8. 범위 밖 및 후속 설계 제안

- 자동저장 store/writer, 디스크 원자성, autosave trigger, 게임 재시작 진입, Continue UI, 종료/부활 방지 정책은 구현하지 않았다.
- export stable boundary 목록과 ROUTE_AIM 계약을 바꾸지 않았다. phase별 목표 ID 존재/중복 등 전체 snapshot 스키마 강화로 범위를 넓히지 않았다.
- 전체 snapshot을 임시 데이터에 사전 검증한 뒤 live owner에 한 번 설치하는 구조는 후속 설계로 권한다. 이번 후보는 기존 설치 순서와 owner API를 유지하면서 실패 시 보상을 추가한 범위다.
- 보상 API 자체의 오류나 외부 콜백의 예외까지 원자적 되감기를 보장하는 새 transaction 시스템은 만들지 않았다. 해당 오류는 숨기지 않는다.
- 수호령·아이템·연출·불꽃 규칙의 별도 기능을 변경하지 않았다. 새 UI 문구도 발명하지 않고 기존 현지화 제목을 사용했다.
- 캐시 복사는 source/import 호환성 확인을 거친 격리 검증 준비일 뿐, asset promotion이나 본 트리 reimport가 아니다.

통제탑은 이 보고서의 **검증 코드 SHA**를 기준으로 후보를 검토하고, 착지를 선택하는 별도 작업에서는 그때의 실제 최신 HEAD와 CI/pre-push 목록 및 표시 getter의 중첩 변경을 다시 확인해야 한다.
