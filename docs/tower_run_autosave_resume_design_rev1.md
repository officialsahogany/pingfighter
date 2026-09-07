# 런 자동저장·이어하기 설계 rev1 — Codex 리뷰 반영 보완안 (관제탑)

> **★이 문서는 [rev2](tower_run_autosave_resume_design_rev2.md) 로 대체됐다 (2026-09-08).** 선행 조사가 rev1 의 권고 두 개를 뒤집었고 사실 오류 4건을 지적했으며, 관제탑이 전부 재확인해 수용했다. 특히 **§4 의 처방(`export_snapshot` 에서 퍽 캡처 1회 통일)은 폐기됐다.** 그 구간에 registry 가 null 이라 조용히 no-op 된다. **§5.2 의 ROUTE_AIM 재진입안과 §5.3 의 B안 선호도 폐기됐다.** rev1 은 이력 보존용이며 구현 근거로 쓰지 않는다.

작성: 관제탑 2026-09-08. 선행 문서: [리뷰 패킷](tower_run_autosave_resume_codex_review_packet.md), [Codex 설계 리뷰 보고서](tower_run_autosave_resume_codex_review_report.md), [Claude 전달 핸드오프](tower_run_autosave_resume_claude_handoff.md).

**이 문서는 설계 보완안이며 구현 지시문이 아니다.** 구현·브랜치 생성·커밋·착지·푸시는 수행하지 않았다. §8 의 배치 초안은 사용자 결정 3건과 불씨 착지가 끝난 뒤에야 지시문으로 발행한다.

검증 기준: HEAD `10c46023e`, `feature/refactor-ui`, **더티 워킹 트리**. 아래 "관제탑 확인" 표기는 이번에 직접 코드를 읽어 확인한 것이고, "리뷰 인용"은 재실행 없이 보고서를 수용한 것이다.

---

## 1. 종합 판정

**리뷰의 종합 판정(보완 후 발행)을 수용한다.** 리뷰의 지적 중 관제탑이 직접 확인한 것은 전부 사실이었고, **반박할 항목은 없다.** 다만 두 곳에서 설계 방향을 리뷰보다 구체화하거나 좁힌다.

1. 승리 후 저장 공백의 해법으로 리뷰는 "별도 버전 checkpoint 또는 durable journal"을 열어 두었다. 관제탑은 이를 **두 개의 서로 다른 창(W1·W2)으로 분해**하고, W2 는 신규 checkpoint 없이 **ROUTE_AIM 진입 경계 승격**으로 닫을 것을 제안한다(§5.2).
2. 직렬화 형식은 리뷰가 세 후보를 제시했다. 관제탑은 **ConfigFile 봉투 + `var_to_bytes` base64 페이로드**를 권고안으로 확정한다(§5.1).

그리고 **리뷰가 지목하지 않은 확정 결함 1건**을 추가로 찾았다(§4, 보상 카드 구매 후 퍽 빌드 미갱신). 이것은 재개 시 "돈은 나갔는데 카드는 없다"로 직결된다.

---

## 2. 리뷰 지적 판정표

| # | 리뷰 지적 | 판정 | 근거 |
|---|---|---|---|
| 1 | 스키마는 v10 이 아니라 **v11**(불씨), v10 마이그레이션 수용 | **수용** | 관제탑 확인: 워킹 트리 `tower_ascent_run_state.gd:3` `SNAPSHOT_SCHEMA_VERSION := 11`, `:4` `PRE_EMBER_SCHEMA_VERSION := 10`. **HEAD 는 아직 10.** 패킷의 v10 을 구현 기준으로 복사하면 안 된다. |
| 2 | 승리·보상 확정 후 ROUTE_AIM 에서 persistable 이 빈다 | **수용, 최우선** | 관제탑 확인: `tower_ascent_flow_runtime.gd` 에서 `_complete_prepared_combat_resolution()` → `_prepared = false` → `_enter_route_aim()` 가 한 호출 안에서 이어지고, `flow_snapshot_progress.gd:502` 의 `stable_boundary` 목록에 ROUTE_AIM 이 없다. 이미 이긴 전투와 카드 구매가 되돌아간다. |
| 3 | 단일 페이즈 setter 가 없고 transaction 내부 저장은 불완전 | **수용** | 관제탑 확인: `_phase =` 대입이 `flow_runtime`·`flow_map_progress`·`flow_ending_progress`·`event_combat_lifecycle` 에 분산. 최외곽 commit 알림이 필요하다. |
| 4 | `accepted=true, applied=false, reason=phase_advanced` 이벤트를 놓친다 | **수용** | 관제탑 확인: `tower_ascent_scripted_event_node.gd:243` 에 해당 반환이 실재한다. `applied` 만 보는 훅은 이벤트 대화 진행을 통째로 놓친다. |
| 5 | ConfigFile 텍스트 왕복에서 실수 정밀도 손실 | **수용(재실행 안 함)** | 리뷰 인용. `enraged_roll` 18개 변화, 최대 오차 약 2.9e-8. 메커니즘은 Godot 텍스트 float 표기 특성과 일관된다. 구현 시 확인 픽스처를 필수로 둔다. |
| 6 | 기본 JSON 은 typed Array·Packed·Vector2·64bit 정수를 잃는다 | **수용** | 리뷰 인용. `selector_position`/`selector_velocity` 가 Vector2 인 것은 관제탑 확인. raw JSON 은 채택하지 않는다. |
| 7 | 복원 validator 가 **모든** phase 에 route target 1~2 를 요구 | **수용** | 관제탑 확인: `flow_snapshot_progress.gd:174` `if _route_source_node_id.is_empty() or _route_target_ids.size() not in [1, 2]: return false`. terminal RUN_SETTLEMENT(targets=0)은 저장돼도 복원이 거절된다. |
| 8 | `clampi` 가 알 수 없는 phase 를 조용히 정상화 | **수용** | 관제탑 확인: `flow_snapshot_progress.gd:182` `_phase = clampi(snapshot_phase, PHASE_NODE_MODAL, PHASE_GAUNTLET_TRANSITION)`. 손상값이 유효 phase 로 둔갑한다. |
| 9 | 복원 실패 전에 live owner 를 이미 바꾼다 | **수용** | 관제탑 확인: `_fallen_monk_node.restore_runtime(owner, registry)`, `_guardian_spring_node.restore_runtime(...)`, 퍽·아이템 빌드 설치, `_modal_lifecycle.enter(owner, ...)`, `_open_node_modal()` 이후에도 teaser·choice·settlement·gauntlet 검사에서 `return false` 가 남아 있다. `false` 반환이 원상복구를 뜻하지 않는다. |
| 10 | stage 1 재개가 plaza 를 새 게임으로 reset | **수용** | 관제탑 확인: `battle_scene_selection_startup_lifecycle.gd` `reset_plaza_progress_if_new_game(entry_stage, ...)` 이 `entry_stage == 1` 에서 `reset_gold_and_ap_for_new_playthrough()` 를 부른다. resume 표식이 bootstrap 보다 앞서야 한다. |
| 11 | 시작 카드 요청이 **지도 시드를 재추첨** | **수용** | 관제탑 확인: `game_selection_state.gd` `request_tower_start_card_entry()` 가 `rng.randomize()` 로 `tower_map_seed` 를 새로 뽑는다. 재개 경로는 이 함수를 절대 부르면 안 된다. |
| 12 | lingpet 저장소는 최신 런 수호령 정본이 아니다 | **수용** | 관제탑 확인: `lingpet_save_store.gd:141` `_is_volatile_run_snapshot()` 이 egg·hatching·companion·active·owned·hatched 및 비어 있지 않은 `owned_pet_ids` 를 휘발로 판정해 저장·로드에서 비운다. |
| 13 | run_id 가 프로세스 경과 시간 기반 | **수용** | 관제탑 확인: `flow_economy_progress.gd:94` `"tower-run-%d" % Time.get_ticks_msec()`, `flow_map_progress.gd:106` `"vertical-slice-%d" % ...`. 프로세스를 넘는 유일성이 없다. |
| 14 | 래퍼에 user-data-dir 전달 인자가 없다 | **수용** | 관제탑 확인: `godot/tools/*.ps1` 과 `project.godot` 에 `user-data-dir`·`custom_user_dir` 문자열이 0건. 미검증 옵션을 지시문에 넣지 않는다. |
| 15 | 정산 열기와 정산 확인을 구분해야 한다 | **수용** | 관제탑 확인: `flow_ending_progress.gd` 에서 `_record_store.record_floor_reached(...)` 가 `_phase = PHASE_RUN_SETTLEMENT` 보다 **앞선다.** 정산 열기 시점에 삭제하면 정산 화면 재개가 불가능해진다. |
| 16 | 불씨 rev2 를 먼저 착지한 뒤 자동저장 통합 | **수용** | 관제탑 확인: `git merge-base --is-ancestor f872db908 HEAD` 실패(미착지). 브랜치 `codex/ember-run-life-rules-20260907` tip 이 `f872db908`. |
| 17 | 4경계 증거가 여러 테스트 파일에 분산, RunState 단독 왕복 ≠ 4경계 디스크 검증 | **수용** | 리뷰 인용. acceptance 문구에 그대로 반영한다. |
| 18 | 첫 지도 intro·overlay 가 복원되지 않는다 | **수용(재실행 안 함)** | 리뷰 인용. `_new_run_map_intro_active`·`_map_overlay_active` 가 export 목록에 없는 것은 관제탑 확인. |

**반박 0건.** 표본 재실행 없이 수용한 항목(5·18과 실측 수치 전반)은 구현 acceptance 에서 픽스처로 다시 잡는다.

---

## 3. 리뷰 수치의 취급

리뷰의 ms·바이트 표는 **공유 CPU·warm cache 헤드리스 진단**이며 보고서 스스로 `performance_accepted=false` 로 못박았다. 관제탑은 이를 **설계 판단 근거로만** 쓰고 성능 수용으로 승격하지 않는다.

| 쓰임 | 채택 여부 |
|---|---|
| "경계 1회 동기 쓰기가 후보로 가능하다" 는 방향 판단 | 채택 |
| "p95 3.9~5.0ms 이므로 프레임 안전" | **불채택.** 냉간 디스크·백업 회전·실제 렌더 프레임 미측정. |
| base64 페이로드가 byte equality 3/3 | 채택하되 구현 씰로 재확인 |
| 57KB 라는 크기 | **초반 런 표본으로만 취급**(§7-1 참조) |

---

## 4. 관제탑이 추가로 찾은 확정 결함 — 보상 카드 구매 후 퍽 빌드가 갱신되지 않는다

리뷰 §R3 은 "보상 카드 구매에서 Flow 의 퍽 build 캡처가 없다"고 적었다. 관제탑이 호출자를 전수해 **결함을 확정**했다.

`_build_state["runtime_perk_snapshot"]` 을 쓰는 유일한 함수는 `flow_economy_progress.gd:1713` `_capture_runtime_perk_build_state()` 이고, 호출 지점은 셋뿐이다.

| 호출 지점 | 무엇 |
|---|---|
| `flow_economy_progress.gd:1438` | 훈련 구매 |
| `flow_node_progress.gd:1182` | 타락승 선택 |
| `flow_node_progress.gd:1510` | 모닥불 정화 |

**보상 카드 구매(`apply_reward_pick_purchase`)·업그레이드·시작 카드 확정에는 없다.** 그리고 `export_snapshot()`(`flow_snapshot_progress.gd:436`)은 `_capture_active_item_build_state()` 만 부르고 퍽 캡처는 부르지 않는다.

복원 쪽은 `_restore_runtime_perk_build_state()` 가 `_build_state["runtime_perk_snapshot"]` 을 그대로 설치한다.

귀결은 둘이다.

1. **보상 카드를 사고 저장하면, 재개 시 구매 이력과 지출은 남고 퍽은 구매 전 상태로 설치된다.** 플레이어가 돈만 잃는다.
2. `_build_state` 의 초기 shape(`flow_state.gd:470`)에 `runtime_perk_snapshot` 키 자체가 없다. 훈련·타락승·모닥불을 한 번도 거치지 않은 런은 이 키가 **부재**하고, `_restore_runtime_perk_build_state()` 는 부재를 `return true`(no-op)로 처리한다. 즉 **보상 카드만으로 성장한 런은 퍽 복원이 통째로 조용히 생략된다.**

이것은 자동저장이 만들어 내는 결함이 아니라 **기존 복원 경로에 이미 있는 결함**이며, 자동저장을 붙이는 순간 플레이어에게 보이게 된다. GRT-031(반쪽 랜딩) 계열이다.

**요구:** 캡처와 복원의 대칭을 먼저 수리한다. 권고는 개별 호출 지점을 늘리는 대신 **`export_snapshot()` 안에서 액티브 아이템과 동일하게 퍽 캡처를 1회 수행**하는 것이다. 이러면 호출 지점 누락이 구조적으로 불가능해진다. 다만 `export_snapshot()` 이 이미 순수 조회가 아니라는 리뷰 §3.1 의 지적과 같은 방향이므로, "export 는 캡처를 겸한다"를 **명시 계약으로 문서화**하고 그 전제 위에서 통일한다.

---

## 5. 설계 수정안 (패킷 §3 → rev1)

### 5.1 저장 형식 — ConfigFile 봉투 + base64 바이너리 페이로드 (확정 권고)

| 항목 | rev1 |
|---|---|
| 파일 | `user://tower_run_save.cfg` |
| `[meta]` (평문 텍스트) | `disk_format_version`, `snapshot_schema_version`, `codec_version`, `engine_version`, `run_id`, `generation`(단조 증가), `payload_sha256`, 저장 시각(진단용) |
| `[session]` (평문) | `GameSelectionState` 화이트리스트: 캐릭터 id·런타임 캐릭터 id·리그·스테이지·보스 변형·`stage1_boss_variant_explicit`·`tower_map_seed`·seed available |
| `[run]` | `var_to_bytes(snapshot)` → base64 문자열 1개 |

**근거:** 리뷰 실측에서 base64 바이너리만 전체 snapshot byte equality 3/3 을 만족했다. 텍스트 ConfigFile 은 실수 정밀도를 잃고, raw JSON 은 타입 codec 을 새로 만들어 영구 유지해야 한다. 크기 증가(약 57KB → 약 102KB)는 이 용도에서 무시할 수준이다.

**필수 안전 조건**

- `bytes_to_var` 는 **`allow_objects = false`** 로만 호출한다. Object·Resource 역직렬화를 절대 허용하지 않는다.
- `engine_version`·`codec_version` 불일치는 **크래시가 아니라 거절**이다. 격리 후 사유 로그, 새 시작 폴백.
- `[meta]`·`[session]` 을 평문으로 남기는 이유는 사람이 손상 파일을 진단할 수 있게 하기 위함이다. 페이로드가 못 읽혀도 어떤 런이었는지 알 수 있어야 한다.
- BOM 제거·파싱 파손 감지·`.last_good` 회전은 `plaza_save_store.gd` 패턴을 그대로 복제한다(GRT-001).

### 5.2 저장 경계 — 승리 후 공백을 두 창으로 분해

리뷰 §R1 의 "저장 공백"은 실제로 **성격이 다른 두 창**이다. 하나로 묶어 하나의 해법을 만들면 과설계가 된다.

| 창 | 구간 | 성격 | rev1 해법 |
|---|---|---|---|
| **W1** | 전투 승리 → 보상 카드 UI → 플레이어 선택 완료 | Tower 가 `_active=false`, `_prepared=true` 인 구간. 플레이어가 카드를 고민하는 **분 단위** 창 | §5.3 의 두 안 중 사용자·구현 판단 필요 |
| **W2** | Tower `begin()` 진입 → `_enter_route_aim()` 성공 → 경로 목표 확정 | Tower 상태는 이미 일관됨. `stable_boundary` 목록에 ROUTE_AIM 이 없어서만 막힘 | **ROUTE_AIM 진입 경계로 승격** |

**W2 승격안의 근거.** `_enter_route_aim()` 성공 직후 상태는 이미 복원 가능하다. `_current_node_id` 가 `_route_source_node_id` 로 설정돼 있고, `_route_target_ids` 가 1~2개로 채워져 §2-7 의 validator 를 통과하며, `_completed_nodes` 에 방금 이긴 노드가 들어 있고 `_pending_rewards` 는 비어 있다.

휘발성인 것은 조준·발사 상태뿐이다. `_selector_position`, `_selector_velocity`, `_selector_launched`, `_aim_target_x`.

따라서 계약은 이렇게 둔다.

- **ROUTE_AIM 진입 시 1회만 저장한다.** 비행 중에는 저장하지 않는다.
- **복원 시 조준을 처음부터 다시 한다.** `_selector_launched = false` 로 정규화하고 기존 serve 소유자로 재무장한다.
- 중단된 비행에서 주운 픽업(골드·무혼·`claimed_decoration_ids`)은 저장본에 없으므로 **재비행에서 다시 줍는다.** 같은 claim id 를 다시 claim 하는 것이므로 중복 지급이 아니라 재시도다.

**이것은 리뷰가 반대한 두 가지와 다르다.** 리뷰는 "ROUTE_AIM 을 가짜 NODE_MODAL 로 저장"과 "`stable_boundary=true` 만 강제"에 반대했다. 위 안은 ROUTE_AIM 을 **자기 이름을 가진 1급 경계**로 추가하고 복원 정규화 규칙을 명시한다.

**착수 전 확인이 필요한 전제 1건:** ROUTE_AIM 진입 또는 발사가 소비하는 자원(불씨·기회 보석·1회성 권리)이 있으면 재비행이 이중 소비가 된다. `tower_ascent_route_serve_runtime.gd` 와 불씨 규칙에서 이를 먼저 확인한다. 소비가 있으면 소비 receipt 를 진입 저장에 포함한다.

> **★정정 (2026-09-08, 관제탑 자체 반증).** 위 "복원 시 조준을 다시 한다"는 **이대로는 성립하지 않는다.** `tower_ascent_flow_map_progress.gd:635` `_enter_route_aim()` 은 진입 과정에서 권위 게임플레이 RNG 를 **두 번 소진한다.** `:647-650` 바람 추첨, `:652-664` 픽업 배치 추첨이다. 그런데 `export_snapshot()` 에는 바람 모델도 픽업 상태도 `_route_wind_roll_count` 도 없고, `tower_ascent_route_pickup_state.gd` 에는 export/restore 자체가 없다. 따라서 진입 직후를 저장하고 복원 때 재진입하면 **이미 전진한 RNG 에서 다시 굴려** 바람·픽업이 달라지고 권위 RNG 가 경로당 두 번씩 추가 소진된다.
>
> 해법 후보는 둘이다. **가.** 추첨 **직전**의 RNG 를 저장해 재진입이 동일 추첨을 재생하게 한다. **나.** 바람·픽업 상태를 직렬화해 재추첨 없이 설치한다. 어느 쪽인지는 [선행 조사 지시문](tower_run_autosave_resume_prereq_audit_codex_directive.md) Q2 의 결과로 확정한다. **그 답이 나오기 전에는 §5.2 를 구현 근거로 쓰지 않는다.**

### 5.3 W1(보상 카드 창) 두 안 — 판단 필요

| 안 | 내용 | 비용 | 위험 |
|---|---|---|---|
| **A. 승리 저널** | 전투 승리 확정 시 `(run_id, node, battle_attempt, 승리 결과, 제시된 카드 후보, RNG)` 를 durable 저널로 기록. 재개 시 카드 선택 화면을 같은 후보로 다시 연다 | 중간. 신규 저널 소유자 + 후보 재현 계약 | 카드 후보 재추첨 금지를 씰로 잡아야 함 |
| **B. 결의 선행** | `_complete_prepared_combat_resolution()` 을 카드 UI **앞으로** 옮겨 노드 완료를 먼저 확정하고, 카드 선택을 그 뒤의 저장 가능 경계로 만든다 | 낮아 보이나 **`_prepared` 계약을 건드린다.** `apply_reward_pick_purchase` 가 `_prepared` 를 요구한다 | `_prepared` 를 소비하는 전 경로 회귀. 플레이어에게 보이는 변화는 없음 |

관제탑 의견은 **B 가 구조적으로 옳지만 `_prepared` 계약 감사가 선행**이라는 것이다. 감사 결과가 나오기 전에는 어느 쪽도 확정하지 않는다. 사용자가 전투 정책 ①을 고른다면 W1 은 "이긴 전투를 다시 한다"로 떨어지므로, **정책 결정과 W1 해법은 같이 결정해야 한다.**

### 5.4 저장 트리거 — 최외곽 commit 알림

- 내부 transaction 종점이 아니라 **최상위 작업의 모든 후처리가 끝난 뒤** 1회 발행한다. 중첩 작업은 최외곽에서만 발행한다.
- 판정 조건은 `accepted && applied` 가 아니라 **`accepted` 이고 런 상태가 실제로 변했는가**다. `reason=phase_advanced`(§2-4)를 반드시 포함한다.
- 실패·거절·동일 resolution 재호출은 저장을 발생시키지 않는다.
- 대사 한 글자·FX 시간·조준 좌표처럼 매 프레임 변하는 값은 트리거가 아니다. 의미 있는 단계 완료만 트리거다.
- 리뷰 §R1 표의 변경 지점 전체가 acceptance 목록이다. 그 표를 지시문에 그대로 옮긴다.

### 5.5 재개 진입 순서

리뷰 §R6 의 순서를 그대로 채택하고, 관제탑이 확인한 가드 두 개를 명시한다.

1. 메뉴에서 파일 검증 → `[session]` 설치. **`request_tower_start_card_entry()` 를 부르지 않는다**(§2-11, 시드 재추첨).
2. resume 표식을 **bootstrap 이전에** 전달해 `reset_plaza_progress_if_new_game()` 을 억제한다(§2-10).
3. 기존 캐릭터 선택·전투 진입 프리웜 경로를 그대로 탄다. **resume 전용 로딩 경로 신설 금지**(GRT-042).
4. 활성화는 `battle_scene_match_flow_driver.gd:530` 부근의 명시적 resume 분기에서, **`has_pending_new_run_map()` 검사보다 먼저**. `battle_scene_stage_intro_flow_lifecycle.gd:62` 의 가드도 같이 다룬다.
5. 검증·준비는 로딩 게이트 안에서, 최종 activation 은 준비 완료 후 1회.
6. 실패는 1회 폴백. **부분 복원을 되돌린다**(§2-9). 되돌릴 수 없으면 사전 검증으로 옮긴다.

### 5.6 복원 validator 보강

| 대상 | rev1 |
|---|---|
| route target 수 | phase 별 validator 로 분리. terminal·RUN_SETTLEMENT 는 targets=0 허용 여부를 명시(§2-7) |
| phase | `clampi` 제거. allowlist 밖 값은 **거절**(§2-8) |
| 그 외 | 노드·간선 실재성, encounter identity, 배열 길이, 유한수, 경제 범위, 이력 중복, session 과 graph seed 일치 |

### 5.7 삭제와 tombstone

- 삭제 시점은 **정산 확인 완료**이지 정산 열기가 아니다(§2-15).
- 5종: 승리 정산 확인, 패배 정산 확인, 진엔딩 완료, 새 여정 확정, F10.
- primary·`.last_good`·메모리 resume 토큰·대기 중 writer 가 **같은 tombstone 을 관찰**한다. 주 파일만 지우면 백업으로 부활한다.
- 일시정지의 "메인 메뉴로"는 삭제하지 않는다.
- 영구 기록·도감은 이 삭제 범위 밖이다.

### 5.8 run_id

`Time.get_ticks_msec()` 기반을 폐기한다(§2-13). 게임플레이 RNG 를 소비하지 않는 충돌 저항 ID 와 persisted generation 을 쓴다. 기존 `run_id` 소비자(이력·resolution 소속 검증)의 회귀를 동반한다.

---

## 6. 사용자 결정 항목 (그대로 유지)

관제탑도 Codex 도 임의로 확정하지 않는다.

1. **전투 중 강제종료 복귀 정책** ①전투 직전 복귀 / ②득점 경계 복귀 / ③패배 처리. §5.3 의 W1 해법과 **같이** 결정해야 한다.
2. **새 여정 진입점** UI 형태.
3. **전시 모드** 자동 이어하기 off. 기술 전제: 현재 전시 플래그가 **존재하지 않는다.** F10 핸들러는 있으나 모드 플래그는 없으므로 신설 비용이 든다.

---

## 7. 리뷰에 없던 추가 위험 3건

### 7-1. 저장 크기가 런 진행에 따라 커진다 — 쓰기 증폭

리뷰 표본은 초반 런(노드 65개, 약 57KB)이다. snapshot 은 구매·훈련·보상·휴식·샘터·타락승·이벤트·경로 **이력 배열을 전부 담는다.** 이력은 런이 진행될수록 단조 증가하고, ConfigFile 은 부분 쓰기가 없어 **매 commit 마다 전체를 다시 쓴다.**

즉 런 후반으로 갈수록 저장 1회 비용이 커지는데, 저장 빈도는 줄지 않는다. 12층 종반의 commit 이 가장 비싸고 가장 잦다.

**요구:** acceptance 에 **런 종반 스냅샷 실측**을 넣는다. 초반 표본만으로 동기 쓰기를 승인하지 않는다. 상한이 문제가 되면 이력 압축 또는 비동기 쓰기를 검토하되, 비동기는 세대 순서 보장과 "저장 완료 전 성공 표시 금지"를 함께 가져간다.

### 7-2. 라이브 게임과 병행 스모크의 같은 `user://` 경합

이 저장소의 표준 작업 방식은 **플레이 중에도 스모크를 돌리는 것**이다(`-AllowDuringPlay`). 자동저장이 붙으면 라이브 게임이 `user://tower_run_save.cfg` 에 계속 쓰는 동안 병행 스모크가 같은 경로를 건드릴 수 있다.

이것은 가설이 아니다. 2026-09-08 에 **씰이 실사용 기록 파일에 써서 일시 손상과 파싱 RED 를 낸 사고가 이미 있었다**(`reference_smoke_shared_user_dir_hazard`). 자동저장은 그 표면적을 크게 넓힌다.

**요구:** 래퍼의 userdir 격리를 **자동저장 착지의 선행 조건**으로 승격한다. 현재 래퍼에 전달 인자가 없으므로(§2-14) 이것은 별도 작업 항목이다. 격리 전까지는 모든 신규 씰이 `set_save_path` 로 자기 경로를 명시하고, 부팅 시 실사용 경로와 다름을 assertion 한다.

### 7-3. 전시 크래시 후 자동 재개

전시장 기기가 런 도중 크래시하면 다음 관람객이 **모르는 사람의 런을 이어받는다.** F10 은 사람이 누르는 것이므로 크래시에는 작동하지 않는다.

**요구:** 전시 모드에서는 자동 이어하기를 끄는 것만으로 부족하고, **부팅 시 기존 저장을 폐기**해야 한다. §6-3 의 사용자 결정에 이 조항을 포함한다.

---

## 8. 구현 지시문 배치 초안 (미발행)

발행 전제: 사용자 결정 3건 + 불씨 rev2 착지 + §5.3 의 `_prepared` 계약 감사.

| 배치 | 범위 | 선행 |
|---|---|---|
| **S0** | 선행 결함 수리. §4 퍽 캡처·복원 대칭(`export_snapshot` 통일), §5.6 validator 보강(phase allowlist·phase별 route target), §5.8 run_id. **자동저장과 무관하게 현재 복원 경로의 결함이므로 단독 착지 가능** | 불씨 rev2 |
| **S1** | 저장 소유자 신설. §5.1 봉투·codec·`.last_good`·tmp+rename·tombstone. 디스크 I/O 만, 트리거 없음. 4경계 디스크 왕복 씰 | S0 |
| **S2** | 저장 트리거. §5.4 최외곽 commit + 리뷰 §R1 표 전수. 전투·ROUTE_AIM no-op 보존 씰 | S1 |
| **S3** | 재개 진입. §5.5 순서, 메뉴 분기, 프리웜 키 동일성, 실패 폴백·cleanup | S2 |
| **S4** | §5.2 ROUTE_AIM 진입 경계 승격 + W1 해법(결정 후) | S3, 사용자 결정 1 |
| **S5** | 전투 정책 구현(결정 후), 새 여정 UI, 전시 모드 | 사용자 결정 1·2·3 |
| **선행 별건** | 래퍼 userdir 격리(§7-2) | 없음. S1 보다 앞서면 가장 좋다 |
| **선행 조사** | [Q1 `_prepared` 계약 · Q2 ROUTE_AIM RNG](tower_run_autosave_resume_prereq_audit_codex_directive.md). 읽기 전용, 불씨 착지 불필요 | 없음. **지금 발행됨** |

**S0 를 분리한 이유:** §4 결함은 자동저장이 없어도 이미 존재하며, 자동저장 배치에 섞으면 "새 기능이 낸 버그"로 오독된다. 단독 착지하면 회귀 범위도 좁다.

---

## 9. 착지 순서와 지시문 작성 시 함정

1. **불씨 rev2 가 먼저다.** `f872db908` 은 HEAD 에 미착지다(§2-16).
2. **★워킹 트리가 HEAD 보다 앞서 있다.** 현재 트리는 v11 이지만 HEAD 는 v10 이다(§2-1). 지시문이 지목하는 코드가 **HEAD 에 없을 수 있다.** 격리 후보 트리에서 파싱 오류로 나타난다. 지시문에는 기준 SHA 를 명시하고, 대상 경로마다 `git show <base>:<path>` 로 존재를 확인하도록 요구한다(`reference_directive_target_may_be_main_tree_wip`).
3. 리뷰의 헤드리스 진단 완료를 **기능 GREEN 이나 성능 수용으로 승격하지 않는다.** 가시 작업은 실창 Vulkan 검증이 별도로 필요하다.
