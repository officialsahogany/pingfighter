# 리뷰 패킷 — 런 자동저장·이어하기(강제종료 즉시 저장, 메인 메뉴 클릭 = 마지막 진행 재개) (Codex 리뷰 전용)

발행: 관제탑 2026-09-08. 기준 HEAD `d29542561`(feature/refactor-ui). **이 문서는 구현 지시문이 아니라 설계 리뷰 요청이다.**
허용: 저장소 읽기, 헤드리스 측정(레인 가드 준수, `-AllowDuringPlay` 표준 래퍼만). 금지: 본 트리 편집, 브랜치·커밋 생성, 푸시, 지시문 선착지.
출력: `docs/tower_run_autosave_resume_codex_review_report.md` 한 파일(§8 형식). 리뷰 결과와 사용자 결정(§4)을 합쳐 관제탑이 정식 지시문을 발행한다.

## 1. 사용자 요구(2026-09-08)

1. 플레이 중 강제종료(창 닫기·프로세스 kill·크래시)가 나도 진행이 **즉시** 저장돼 있어야 한다.
2. 다시 실행해 메인 메뉴에서 클릭하면 캐릭터 선택이 아니라 **마지막 진행 상황에서 재개**한다.

## 2. 현재 상태(관제탑 조사, 사실)

| 항목 | 상태 | 근거 |
|---|---|---|
| 런 스냅샷 직렬화 | **있음.** 스키마 v10. 지도 전체 그래프·현재 노드·완료 노드·pending 보상·경제·상점 재고·구매/훈련/보상 이력·무공·액티브 아이템 빌드·샘터·모닥불·태극 노인·이벤트·엔딩/정산/연전 상태·게임플레이 RNG·경로 상태 | `godot/scripts/tower_ascent/tower_ascent_flow_snapshot_progress.gd:430-509` `export_snapshot`, `:511` `export_persistable_snapshot`, `:3` `restore_snapshot` |
| 저장 가능 경계 | `stable_boundary` = NODE_MODAL·MAP_TRANSITION·FAKE_ENDING_TEASER·ENDING_CHOICE·RUN_SETTLEMENT·GAUNTLET_TRANSITION, 또는 COMBAT 이면서 미해결 스크립트 이벤트 전투. **COMBAT(일반 전투)·ROUTE_AIM 은 저장 불가.** pending 보상이 남아 있으면 `{}` 반환 | 같은 파일 `:494-509`, `:511-515`; 페이즈 상수 `tower_ascent_flow_state.gd:131-138` |
| 복원 전제 | 기능 플래그 on, 스키마 정책 `current`, `stable_boundary` true, `map_graph_storage == full_graph`, 생성기 버전 일치(v19 호환 유지), 페이즈 2개, 보스 노드 identity 수리 통과 | `tower_ascent_flow_snapshot_progress.gd:3-60` |
| 디스크 저장 소유자 | **없음.** `export_persistable_snapshot`·`restore_snapshot` 의 생산 호출자 0(테스트·`tower_ascent_debug_node_progress.gd` 만). `user://` 런 저장 파일 없음 | `rg` 전수; 계획서도 동일하게 등재 `docs/tower_ascent_run_map_plan.md:788` "런 스냅샷 저장/복구의 프로덕션 소유자 착지(현재 호출자 0건)" |
| 계획서의 이어하기 계약 | 필수 필드·"저장 가능 시점 = 노드 커밋 완료 후 안정 경계로 제한(전투 중·보상 지급 중 금지)"·`user://`/`config/name="pingfighter"` 호환 | `docs/tower_ascent_run_map_plan.md:746-761` |
| 부팅·진입 흐름 | `boot_flow.tscn` → `main_menu.tscn` → 시작 클릭 `_on_start_pressed`(`:327`) → `_change_to_character_select`(`:360`) → `character_select.tscn` → `main.tscn`(전투 씬) 안의 탑 오버레이. 새 런은 `battle_scene_match_flow_driver.gd:530` `try_start_tower_new_run_map` → `FlowOwner.begin_new_run_map` | `godot/scripts/ui/main_menu_scene.gd`, `godot/scripts/core/battle_scene_match_flow_driver.gd:530-541` |
| 스냅샷 밖에 있는 런 상태 | 캐릭터 id·런타임 캐릭터 id·리그·스테이지·보스 변형·탑 시드 = `GameSelectionState` 오토로드(메모리만). 수호령 런타임 = `lingpet_save_store`(`user://lingpet_save.cfg`, `battle_scene_update_callbacks.gd:188` 저장 / `battle_scene_lifecycle.gd:68` 복원). 골드 정산 = `plaza_save_store`(`user://plaza_save.cfg`). `runtime_perk_state.gd:675` 주석대로 퍽 상태는 어디에도 저장되지 않고 스냅샷 `build_state` 경유로만 복원 | `godot/scripts/core/game_selection_state.gd:20-35`, `godot/scripts/lingpet/lingpet_save_store.gd`, `godot/scripts/plaza/plaza_save_store.gd` |
| 기존 저장소 패턴 | ConfigFile + `.last_good.cfg` 백업 + BOM 제거 + 파싱 파손 감지 + 스키마 버전 | `plaza_save_store.gd:66,565-587`, `story_cinematic_progress_store.gd:64-109` |
| 종료 훅 | `ApplicationQuitCoordinator` 가 `NOTIFICATION_WM_CLOSE_REQUEST` 를 `request_quit()` 로 받음(`auto_accept_quit=false`). kill·크래시는 못 받음 | `godot/scripts/core/application_quit_coordinator.gd:33-49` |
| 전시 리셋 | F10 → `GameSelectionState` 초기화 + 메인 메뉴 복귀. 저장 파일은 건드리지 않음. 별도 전시 모드 플래그 없음 | `godot/scripts/core/exhibition_reset_handler.gd:39-55` |
| 기존 씰 | `tests/tower_ascent_snapshot_recovery_smoke.gd`(메모리 왕복·패배 재시도), `tests/ember_run_life_rules_smoke.gd:303/322`(RunState 만 복원; 불씨 배치 1 rev2 가 4경계 FlowOwner 왕복으로 확장 중) | `docs/ember_run_life_rules_rev2_save_phase_r1_codex_handoff.md` §1 |

## 3. 관제탑 설계 초안(리뷰 대상)

### 3.1 소유자

- 신설 `godot/scripts/tower_ascent/tower_ascent_run_save_store.gd`(RefCounted). 경로 `user://tower_run_save.cfg`. `set_save_path` 로 씰 격리(공유 `user://` 위험: `docs` 메모 "스모크 user:// 비격리").
- 파일 구조: `[meta]` 스키마 버전·run_id·저장 시각·앱 빌드 식별, `[session]` `GameSelectionState` 필드(캐릭터 id·런타임 캐릭터 id·캐릭터 이름·리그·스테이지·보스 변형·탑 시드), `[run]` `export_persistable_snapshot()` 전체(직렬화 방식은 R2 리뷰 대상: `ConfigFile.set_value` Dictionary 그대로 vs JSON 문자열).
- `.last_good.cfg` 백업 + BOM 제거 + 파싱 파손 감지 = `plaza_save_store` 패턴 복제. 쓰기는 임시 파일 → `DirAccess.rename_absolute` 로 교체(부분 쓰기 파일이 정본이 되지 않게).
- 카탈로그 등록(`gameplay_core_module_catalog.gd`), 모듈 원장·아키텍처 문서 소유권 기록.

### 3.2 저장 트리거(본체)

- FlowOwner 페이즈 전이 지점 **한 곳**에 훅. 전이 후 `export_persistable_snapshot()` 이 비어 있지 않으면 즉시 디스크 쓰기. 비어 있으면(전투 중·ROUTE_AIM·pending 보상) **아무것도 하지 않는다**(기존 파일 유지). 전투 시작이 빈 스냅샷으로 직전 저장을 덮어쓰는 것은 결함.
- 안정 경계 안에서 상태가 바뀌는 트랜잭션(상점 구매·훈련·보상 확정·모닥불·샘터·태극 노인·이벤트 선택·엔딩 선택) 커밋 뒤에도 저장. 훅 위치 후보: `tower_ascent_node_action_transaction.gd`·`tower_ascent_node_resolution_transaction.gd` 커밋 종점(R1 리뷰 대상).
- 캐릭터 선택 확정 시 `[session]` 기록(그 시점엔 `[run]` 없음 = "런 시작 전" 상태로 취급, 재개 대상 아님).
- 보조: `ApplicationQuitCoordinator.request_quit` 진입 시 마지막 안정 스냅샷 재기록(전투 중이면 no-op). kill·크래시 대비는 위 경계 저장이 본체다.

### 3.3 삭제 트리거

정산 완료(승리·패배 양쪽), 진엔딩 완료, "새 여정" 확정, F10 전시 리셋. 일시정지 "메인 메뉴로 돌아가기"(`pause.desc.exit_to_main`)는 **삭제하지 않는다**(재개 대상 유지).

### 3.4 재개 경로

- 메인 메뉴 시작 클릭 → 저장 파일 존재·스키마 정책 `current`·생성기 버전 호환 검사 → 유효하면 `GameSelectionState` 를 `[session]` 으로 복원하고 `character_select` 를 건너뛰어 전투 씬 로딩. **기존 캐릭터 선택 → 전투 로딩·프리웜 경로를 그대로 탄다**(새 로딩 경로 신설 금지, GRT-042 콜드 스톨 재발 방지). 프리웜 키가 캐릭터/스테이지에 의존하면 `[session]` 복원이 프리웜 시작보다 앞서야 한다.
- 전투 씬 진입 후 `try_start_tower_new_run_map` 자리에서 `begin_new_run_map` 대신 `restore_snapshot(snapshot, finish_callback, owner, registry, gauntlet_cb)` 호출. 복원 실패 시 저장 폐기(백업은 남김) → 로그 → 캐릭터 선택으로 폴백. 조용한 빈 진입 금지(GRT-040 계열).
- 재개 시 표시: 노드 모달 경계면 그 모달을 다시 연 상태, 지도 전환 경계면 지도. 전투 직전 경계에서 재개하면 그 전투는 처음부터.
- 저장이 없으면 현행 그대로 캐릭터 선택(역레그).

### 3.5 새로 시작 진입점(사용자 결정 §4-2 대기)

관제탑 추천: 저장이 있을 때 시작 버튼 아래 작은 "새 여정" 버튼. 확인 모달 → 저장 삭제 → 캐릭터 선택. 카피는 한국어 기본, 7언어 카탈로그 동기.

## 4. 사용자 결정 대기(리뷰에서는 기술 의견만)

1. **전투 중 강제종료 복귀 정책.** ① 전투 시작 직전으로 복귀(1차, 단순. 불씨 규칙에서 "지는 판 강제종료 = 무료 재도전" 구멍 존재) ② 득점마다 서브 대기 시점에 점수·불씨·보스 페이즈 최소 상태를 저장해 그 점수에서 재개(쿨다운·FX 초기화) ③ 전투 중 종료를 패배 처리(크래시에 가혹, 관제탑 비추천). 관제탑 추천 ①로 시작, ②는 2차.
2. **새로 시작 진입점.** §3.5 추천안 vs 다른 형태.
3. **전시 모드.** 다음 관람객이 이전 런을 이어받는 문제. F10 이 저장을 지우는 것 + 전시 플래그(신설 필요)에서 자동 이어하기 off.

## 5. 리뷰 요청 항목(전부 답하라)

- **R1 저장 훅 위치.** 페이즈 전이 단일 훅 + 트랜잭션 커밋 훅 조합이 맞는가. 안정 경계 안에서 상태가 바뀌는데 페이즈 전이가 없는 지점을 전수 나열하라(상점·훈련·모닥불·샘터·태극·이벤트·엔딩 선택·정화·기도·카드 구매). 누락되면 그 지점 뒤 강제종료가 롤백된다.
- **R2 직렬화 비용·형식.** 현재 스냅샷 크기(전체 그래프 full storage, 2페이즈)를 실측하라: Dictionary 깊이·바이트, `ConfigFile` var_to_str 쓰기 vs `JSON.stringify` 쓰기의 ms(안정 경계 프레임에서 동기 쓰기 허용 가능한지 판단). `Array[Dictionary]`·`PackedStringArray`·`Vector2`(`selector_position` 등) 가 왕복에서 타입을 잃는 지점을 지목하라.
- **R3 스냅샷 밖 상태 누락 감사.** §2 표의 "스냅샷 밖" 목록이 전부인가. `GameSelectionState` 의 소비형 플래그(`_tower_start_card_entry_requested`·`skip_battle_logo_once`·프롤로그 요청)를 재개 시 어떻게 둘지, `lingpet_save_store` 의 저장 시점이 런 스냅샷과 어긋나는 창(수호령은 새 상태, 런은 옛 상태)이 있는지, `plaza_save_store` 골드 정산과 `run_state.gold` 의 이중 원장이 재개에서 중복 지급되지 않는지.
- **R4 §4-1 정책 3안 기술 비용.** 특히 ② 득점 경계 저장: 점수판·불씨 현재치·보스 페이즈(`rage_pending` 등 GRT-053 표)·활성 스킬 카드 상태 중 무엇을 저장해야 "그 점수에서 재개" 가 성립하는지, 스냅샷 `stable_boundary` 계약과 충돌 없이 얹을 수 있는지.
- **R5 불씨 배치 1 과의 충돌.** `codex/ember-run-life-rules-20260907` rev2 가 확장하는 4경계 FlowOwner 왕복 씰·RunState 불씨 필드와 이 설계의 접촉 파일을 대조하라. 착지 순서는 불씨 배치 1 뒤가 맞는지, 앞서도 되는지.
- **R6 재개 진입 경로.** `main_menu_scene.gd` 의 캐릭터 선택 프리웜(`character_select_prewarm`)이 이미 백그라운드로 돌고 있는데 재개 분기에서 그 프리웜을 취소·배수하는 비용, 전투 씬 로딩 경로에서 `[session]` 복원이 프리웜 키 결정보다 앞서는지, `restore_snapshot` 을 부를 정확한 지점(`try_start_tower_new_run_map` 자리 vs `battle_scene_lifecycle` 진입).
- **R7 복원 실패·손상·버전.** 손상 → `.last_good` → 새 시작 폴백 사슬, 생성기 버전 불일치 시 폐기 정책, run_id 불일치, 씰이 실사용 `user://` 에 쓰지 않도록 하는 격리(`set_save_path` + 래퍼 `--user-data-dir` 후보).
- **R8 씰 목록 검토.** 디스크 왕복(4경계), 손상 파일 폴백, 전투 중 no-op(직전 저장 보존), 삭제 트리거 5종, 메인 메뉴 분기 역레그, 재개 시 이중 지급 0, 프리웜 키 동일성. 빠진 역레그가 있으면 추가하라.

## 6. 함정·경계(준수 확인)

GRT-001(ConfigFile BOM), GRT-040(조용한 레그 abort 공허 GREEN: 복원 실패를 빈 진입으로 넘기지 말 것), GRT-042(재개용 새 로딩 경로 금지), GRT-058(재개 직후 모달 개폐 훅 상속), GRT-034(재개 직후 루프 오디오 유지). 스모크는 실사용 `user://` 에 쓰지 않는다. 표준 래퍼·레인 가드·고유 로그 경로.

## 7. 착지 순서 메모

불씨 배치 1(rev2·최종 병합 커밋 대기, `d29542561` 지시문)이 같은 스냅샷 경계를 건드린다. 관제탑 가정은 "자동저장은 불씨 배치 1 뒤". R5 에서 반박이 있으면 근거와 함께 써라.

## 8. 보고 형식(`docs/tower_run_autosave_resume_codex_review_report.md`)

1. §3 각 절에 대해 동의/반대/보완 판정 + 근거 파일:줄.
2. R1 누락 지점 전수 표, R2 실측 표(크기·ms·타입 손실 지점), R3 누락 상태 목록.
3. R4 3안 비용 표(저장 필드·접촉 파일·예상 씰).
4. R5 접촉 파일 대조 표와 착지 순서 의견.
5. R6~R8 답변.
6. 관제탑 초안에 없는 위험 1개 이상(없으면 "없음" 과 그 근거).
