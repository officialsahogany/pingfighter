# 런 자동저장·이어하기 선행 조사 보고서 — Q1·Q2

작성: 2026-09-08. 지시문: [prereq audit directive](tower_run_autosave_resume_prereq_audit_codex_directive.md).

**권고: Q1은 A(승리·보상 세션 저널), Q2는 나(바람·픽업 상태 직렬화).** 둘 다 현재 코드만으로 저장 가능한 상태라는 뜻은 아니다. Q1에는 완결된 카드 작업의 원자적 캡처가, Q2에는 재추첨 없는 재무장과 자원·초기화 부작용의 복원 계약이 필요하다. 전투 중 강제종료 정책 ①·②·③은 결정하지 않았다.

조사는 워킹 트리를 읽고 모든 아래 코드 인용을 `git show cf8de2011:<path>`와 대조했다. **H는 지시문의 고정 기준 `cf8de2011`, W는 조사한 워킹 트리 줄**이다. `W/H 10`은 양쪽 10행의 코드가 같다는 뜻이고, `W 10 / H 8`은 같은 코드의 위치가 다르다는 뜻이다. `H 없음`은 해당 추가 코드가 고정 기준에 없다는 뜻이다. 같은 파일의 다른 부분까지 동일하다고 뜻하지 않는다. 넓은 대응 구간 안의 불씨 추가 행은 별도로 H 없음이라고 표시했으며, 해당 구간의 공통 동작과 추가 동작을 구분했다.

조사 시작 현재 HEAD는 `86b24bb23`였다. 조사 중 `2562a980a`가 나타났고, 이후 현재 HEAD는 같은 불씨 배치 제목의 `7241b944a`로 바뀌었다. 두 상태를 읽기 전용으로 관찰했다. 따라서 지시문의 “불씨 미착지”는 발행 당시 상태다. **비교 기준을 새 HEAD로 바꾸지 않았다.** RunState의 W 스키마 11은 H의 10과 다르다(`tower_ascent_run_state.gd` W 3–6: H의 3행은 버전 10, 나머지 불씨 선언 없음). 이하 “H 없음”을 현재 HEAD에도 없다는 뜻으로 읽으면 안 된다.

이번 작업은 코드·설정 읽기와 정적 호출 추적만 수행했다. Godot·스모크·헤드리스 진단·창 실행을 하지 않았고, 레인을 점유하지 않았다. 스모크 GREEN, 실제 재개 성공, 성능 수치를 주장하지 않는다. 이 보고서 외 파일 편집, 스테이징, 브랜치 생성, 커밋, 착지, 푸시, 사용자 프로세스 종료를 수행하지 않았다.

## 1. Q1 소비자 전수 표

아래 별칭은 모두 `godot/scripts/tower_ascent/` 아래 파일이다. 다른 디렉터리 인용은 `godot/scripts/` 기준 경로를 적었다. 테스트는 `godot/tests/` 기준이다.

| 별칭 | 파일 |
|---|---|
| State | `tower_ascent_flow_state.gd` |
| Map | `tower_ascent_flow_map_progress.gd` |
| Runtime | `tower_ascent_flow_runtime.gd` |
| Economy | `tower_ascent_flow_economy_progress.gd` |
| Snapshot | `tower_ascent_flow_snapshot_progress.gd` |
| Event | `tower_ascent_event_combat_lifecycle.gd` |
| Debug | `tower_ascent_debug_node_progress.gd` |
| Overlay | `tower_ascent_flow_map_overlay_runtime.gd` |
| Cards | `tower_reward_pick_state.gd` |
| Offers | `tower_reward_pick_offer_builder.gd` |
| Pickups | `tower_ascent_route_pickup_state.gd` |
| Wind | `tower_ascent_route_wind_policy.gd` |
| Serve | `tower_ascent_route_serve_runtime.gd` |
| ScriptEvent | `tower_ascent_scripted_event_node.gd` |
| Resolution | `tower_ascent_node_resolution_transaction.gd` |

검색 범위는 `godot/scripts`, `godot/scenes`, `godot/tests`의 GDScript다. 두 필드의 정확한 이름 검색에 문자열 `get/set/call/has_method` 참조와 생산 호출자 추적을 병행했다. **Flow 계열 생산 코드 6파일·45개 참조 행, 디버그 1파일·3행, 테스트 3파일·5행**이다. 한 행이 두 필드를 읽는 경우도 한 참조 행으로 센다. 동명 별도 객체의 14행은 아래에서 분리했다.

의미 분류는 **G=카드 작업 허용, I=결의 문자열·멱등 키의 수명, P=승리 준비/결의 대기·중복 준비 방지, L=초기화·복원 수명 관리**다. G는 실제 UI가 열렸다는 보장이 아니다. 카드 UI를 열기 전의 점수차 보상도 이 게이트를 쓴다.

| 위치·소비자 | 읽기/쓰기 | 보장받는 의미 | 경로 | H 존재·동일 코드 위치 |
|---|---|---|---|---|
| State 선언 W 155,157 | 두 필드 초기값 쓰기 | P/I/L | 생산 | H 155,157 동일 |
| State `_reset_runtime_state` W 425,428 | false/빈 문자열 쓰기 | P/I/L 해제 | 생산 | H 425,428 동일 |
| State `_resolve_prepare_map_seed` W 804 | prepared 읽기 | P: 이미 준비한 다른 seed 거절 | 생산 | H 804 동일 |
| Runtime `prepare_new_run_map_step/map` W 29,69 | prepared 읽기 | P: 준비 중인 런을 새 런으로 덮지 않음 | 생산 | H 29,69 동일 |
| Runtime `begin_vertical_slice` W 168 | prepared 읽기 | P: 미준비일 때만 prepare 호출 | 생산 | H 168 동일 |
| Runtime 같은 함수 W 185,186 | false/빈 문자열 쓰기 | P/I/L: 결의 뒤 세션 종료 | 생산 | H 185,186 동일 |
| Map `prepare_vertical_slice_combat` W 77 | prepared 읽기 | P: 준비 재호출의 메모이제이션 | 생산 | H 77 동일 |
| Map 같은 함수 W 199,208,219 | ID 생성/transaction에 전달/true 쓰기 | I/P: 미확정 승리 결의 소유 | 생산 | H 199,208,219 동일 |
| Map `get_reward_pick_context` W 491,498 | prepared 게이트, ID 내보내기 | G/I | 생산 | H 491,497 동일 |
| Map 같은 함수 W 495 | ID로 불씨 카드 자격 조회 | I: 전투별 구매 제한 | 생산·불씨 추가 | **H 없음** |
| Map `_get_prepared_victory_margin_reward` W 509 | ID에 suffix 추가 | I: 점수차 보상 receipt 조회 | 생산 | H 508 동일 |
| Map `_complete_prepared_combat_resolution` W 987,1005,1007,1009,1010 | ID로 pending 조회·노드 commit·완료 확인·transaction 정리·pending 제거 | I/P | 생산 | H 982,1000,1002,1004,1005 동일 |
| Economy `apply_victory_margin_reward` W 135,156,171 | 두 값 게이트, 파생 ID, history source ID | G/I: 카드 전 점수차 보상도 포함 | 생산 | H 113,129,144 동일 |
| Economy `apply_reward_pick_purchase` W 200 | prepared 게이트 | G | 생산 | H 173 동일 |
| Economy 같은 함수 W 228,230 | 불씨 자격·grant callback에 ID 바인딩 | I | 생산·불씨 추가 | **H 없음** |
| Economy `apply_reward_pick_upgrade` W 278 | prepared 게이트 | G | 생산 | H 244 동일 |
| Economy `_reward_pick_resolution_id` W 337,341 | generation/slot별 ID 생성 | I | 생산 | H 303,307 동일 |
| Economy `_reward_pick_upgrade_resolution_id` W 346 | upgrade sequence별 ID 생성 | I | 생산 | H 312 동일 |
| Economy `_samjaegaemun_muhon_waiver_opportunity_id` W 352 | ID 읽기; 비어 있으면 현재 노드 ID로 fallback | I: 보상·훈련 공용 면제 기회 | 생산 | H 318 동일; fallback W 353–355 / H 319–321 동일 |
| Economy `finalize_reward_pick` W 422,424 | prepared 게이트·continue ID 생성 | G/I | 생산 | H 388,390 동일 |
| Event `_prepare_event_combat_victory` W 41,42 | 이벤트 ID 설치·true 쓰기 | P/I | 생산 | H 39,40 동일 |
| Event `_begin_event_combat_victory` W 54,55 | false/빈 문자열 쓰기 | L: 이벤트 승리 카드 후 종료 | 생산 | H 52,53 동일 |
| Snapshot `restore_snapshot` W 248,249,250 | 이벤트 status에서 prepared 재구성·ID 설치·분기 읽기 | P/I/L | 생산 복원 | H 246,247,248 동일 |
| Snapshot 같은 함수 W 277,278 | false/빈 문자열 쓰기 | L: 일반 지도 복원에서는 prepared 해제 | 생산 복원 | H 275,276 동일 |
| Debug `debug_open_npc_node` W 36,37,38 | pending 제거용 ID 읽기·ID/flag 해제 | L/P | **디버그** | H 36,37,38 동일 |
| `treasure_map_fusion_cost_smoke.gd` W 347,348 | `set`으로 두 필드 설치 | G/I fixture | **테스트** | H 347,348 동일 |
| `feedback19_cd_samjaegaemun_muhon_waiver_smoke.gd` W 898,899 | `set`으로 두 필드 설치 | G/I fixture | **테스트** | H 898,899 동일 |
| `tower_map_scroll_wiring_contract_smoke.gd` W 4811 | 소스 문자열 `_prepared = true` 위치 검색 | 준비·프리웜 순서 계약 | **테스트** | H 4811 동일 |

**간접 참조·생산 연결점**도 다음과 같다. 아래 호출자가 flag를 직접 읽지 않는다고 분리 회귀에서 제외하면 안 된다.

| 호출자·위치 | 간접 계약·영향 | H 대조 |
|---|---|---|
| `core/battle_scene_match_flow_driver.gd` W 335,368,387,522,524,551,558 | 승리 준비 → 점수차 보상 → 카드 종료 후 Flow begin. has_method 검사 포함 | H 같은 행에 동일 |
| `core/victory_loot_phase_state.gd` W 169–185,230,233,424–430 | 점수차 보상 재호출 → Cards.start → 종료 callback. 중복 점수차 지급 방지 필요 | H 165–181,226,229,420–426 동일 |
| Cards W 116,118,1459,1461 | 최초·새로고침 후보용 context/ID 소비 | H 같은 행에 동일 |
| Cards W 859,1251,1383,1442,1547 | 업그레이드·무공 교체·일반 구매·새로고침·비전 교체 확정의 동적 호출 | H 같은 행에 동일 |
| Cards W 1817,1824–1826 | finalize 후 UI reset·종료 callback | H 1815,1822–1824 동일 |
| Offers W 68–79; W 727–730 | context의 resolution ID를 후보 RNG seed에 사용 | H 68–79; H 714–717 동일 |
| Economy W 214,285; W 220,291,1374 | 구매/업그레이드 파생 ID, 면제 기회 helper. **훈련도 같은 면제 helper 호출** | H 187,251; H 193,257,1332 동일 |
| Map W 64–65,503; Runtime W 73,171–181 | 이벤트 prepare 위임, 점수차 receipt context; 새 런 prepare·이벤트/일반 complete 분기 | H 64–65,502; H 73,171–181 동일 |
| Snapshot W 251; Overlay W 39–42; Debug W 32 | 이벤트 restore가 completion으로 직행; graph 없는 지도 열기의 prepare; debug prepare | H 249; H 39–42; H 32 동일 |

같은 철자의 별도 필드도 확인했다. `tower_node_bgm_controller.gd` W/H 8,24,40,42,43,54,76,95는 **BGM 프리웜** 상태이고, `tower_scripted_event_currency_fx_host.gd` W/H 20,33,55,59,106,138은 **통화 FX host 준비** 상태다. Flow 필드의 소비자가 아니므로 이름 일괄 치환 대상에 포함하지 않는다.

**지시문의 세 번째 의미 예시는 정정해야 한다.** Map W/H 219는 새 런 지도의 준비 완료 표시가 아니라 *승리 pending 생성 후* prepared를 켜는 행이다. 새 런은 W/H 192–197에서 `_new_run_map_pending=true`로 먼저 반환하므로 219에 도달하지 않는다. 실제 혼용은 “카드 작업 허용(G) + resolution 문자열 수명(I) + 승리 결의 준비(P)”이고, 별도의 새 런 flag가 이미 있다.

## 2. Q1 판정

**게이트 분리는 가능하다. 다만 helper 이동만으로 B는 성립하지 않는다. A를 권고한다.**

**분리 계약.** 노드 결의 pending과 `reward_session_id / valid / source_resolution_id / lifecycle`를 구분한다. 카드 비용·slot·reroll·upgrade·면제 기회·점수차 receipt는 불변인 source resolution을 사용하고, 세션의 유효성은 별도로 확인해야 한다. 완료된 노드라는 이유만으로 카드를 닫지 않으며, continue가 내구성 있게 끝난 뒤 세션을 닫는다. 늦게 돌아온 외부 모달 callback은 현재 세션 ID/generation과 맞을 때만 적용한다. Cards의 기존 `_reward_session_id`는 start에서도 증가하고 업그레이드 후에도 증가하는 UI revision이므로 그대로 영속 ID로 쓰지 않는다(Cards W/H 162,874).

| 분리 시 접촉 파일 | 변경 계약·회귀 범위 |
|---|---|
| State | 승리 pending/카드 세션 수명 분리, reset·seed guard·새 런 충돌 방지 |
| Map | prepare/context/점수차 receipt의 ID 원천; prepare 재호출이 카드 generation을 초기화하지 않음 |
| Economy | 구매·업그레이드·finalize·점수차·면제 기회의 ID와 유효성; 훈련 fallback 보존 |
| Runtime | 카드 종료와 일반 결의 완료를 각 1회 처리; terminal/ending 분기 보존 |
| Event | 이벤트 전투의 결의와 카드 종료·결과 대사 연결 분리 |
| Snapshot | 세션 codec 검증·복원, 일반 승리와 이벤트 승리를 명시적으로 dispatch |
| Cards | 호출에 세션 identity 전달, 후보·spent·generation 복원, 외부 모달의 늦은 callback 거절 |
| Debug + 위 직접 참조 테스트 3파일 | 새 fixture/setter로 계약을 세우고 “true 강제” 전제를 제거; 디버그 종료 시 세션도 정리 |

이는 **생산 7파일 + 디버그 1파일 + 직접 참조 테스트 3파일**의 분리 예상 범위다. 줄 수나 전체 구현량 실측이 아니다. 이 파일들은 §1에서 H 대응을 확인한 기존 소유자다.

**B를 실제로 앞당겼을 때 생기는 일.**

1. Map W 986–1011 / H 981–1006은 pending bundle을 `apply_once`하고, `_resolution_ids`에 ID를 추가하고, `_completed_nodes`에 node/ID/kind/payload를 기록하며 graph node의 `completed`와 render revision을 바꾼다. 이후 transaction의 프로세스 내 applied 캐시를 지우고 pending을 제거한다. 노드 기록의 구체적 쓰기는 Map W 968–984 / H 963–979, 기본 보상 적용은 Resolution W/H 39–79다.
2. 기본 bundle은 gold/muhon/chance_gems로 정규화한다(Resolution W/H 99–104). 정상 match driver의 context에는 `node_reward_bundle`이 없으므로 일반 생산 호출은 기본적으로 0 bundle이다(Map W/H 200–209; `core/battle_scene_match_flow_driver.gd` W/H 572–581). **점수차 무혼과 카드 구매 이력은 별도 transaction**이다(Economy W 156–177 / H 129–150). “노드 complete가 모든 카드 보상을 확정한다”는 설명은 틀리다.
3. **helper 자체는 prepared/ID를 끄지 않는다.** 끄는 곳은 Runtime W/H 185–186이다. helper만 앞당기면 카드 게이트는 당장 살아 있으나 phase도 그대로다. 일반 승리 준비는 reset에서 `_active=false, PHASE_COMBAT`이 된다(State W/H 416–429; Map W/H 103). 일반 COMBAT은 stable allowlist에 없으므로 **pending이 비어도 `export_persistable_snapshot()=={}`**다(Snapshot W 502–517 / H 500–515). 이는 분기식으로 확인한 정적 결론이며 실행 측정이 아니다.
4. Runtime의 complete+clear 블록까지 옮기면 카드 게이트가 닫힌다. 기존 begin을 그대로 다시 호출하면 pending이 없어 helper가 false를 반환한다(Map W 987–989 / H 982–984). transaction의 멱등성과 이 wrapper의 재호출 성공은 별개다. begin 전체를 앞당기면 modal 진입·지도/terminal 전환과 route RNG 추첨도 앞당긴다(Runtime W/H 173–210). “플레이어에게 보이는 변화 없음”은 보장되지 않는다.
5. B를 성립시키려면 **독립된 보상 세션 저장 kind/phase, 새 validator/restore dispatch, 노드 완료와 지도 activation의 분리**까지 필요하다. 단순 stable 목록 추가나 fake NODE_MODAL은 답이 아니다.
6. 카드 commit 순서는 **grant 및 중첩 모달 확정 → 경제/receipt/history → spent·reroll·upgrade·vision 후처리 → 최신 perk/active/guardian 캡처 → 세션과 같은 generation으로 원자 저장 → 다음 입력 허용**이어야 한다. 실제 새로고침은 Flow payment 이후 새 offer를 설치하고(Cards W/H 1430–1454), 일반 구매는 Flow 반환 이후 spent/vision을 바꾼다(W/H 1383–1395,1568–1583). Economy의 성공 반환 직후만 저장하면 서로 다른 상태를 담는다.
7. rev1의 “export에 perk helper를 넣으면 누락 불가능”도 불충분하다. 일반 승리 W1의 Flow는 `_active_registry=null`이고 helper가 조용히 반환한다(State W/H 417; Economy W 1713–1719 / H 1671–1677). Cards만 registry를 별도로 붙이고(W/H 125–128), Flow 연결은 카드 종료 뒤 Runtime W/H 187–188에서 한다. **캡처 collector에 실제 registry를 명시 전달하거나 reward session이 소유해야 한다.**

**이벤트 전투에도 별도 처리가 필요하다.** 이벤트는 일반 pending helper를 쓰지 않는다. Event W 36–59 / H 34–57이 ScriptEvent의 `prepare_combat_victory`와 `complete_combat_victory`를 호출한다. ScriptEvent W/H 379–392는 `victory_pending`, W/H 406–433은 보상·resolution receipt와 이벤트 visit의 resume phase·history를 확정한다. 따라서 일반 helper만 이동해도 이벤트 W1은 남는다. 이벤트의 기존 COMBAT 안정 경계 예외로 snapshot이 나올 수 있어도, restore는 Cards를 거치지 않고 event completion/결과 대사로 직행한다(Snapshot W 246–251 / H 244–249). B는 이벤트 결의 선행과 **보상 세션 유지**, A는 **이벤트 승리 저널을 먼저 해석하는 복원 분기**가 각각 필요하다.

**A의 최소 내구성 데이터.** 아래는 제안 스키마의 의미 필드이며, 기존 파일에 이미 구현됐다는 뜻이 아니다.

| 묶음 | 반드시 저장할 내용·이유 |
|---|---|
| 봉투·소속 | schema/rules/offer version, save generation, run ID, graph seed, node/encounter/boss identity, battle attempt, source resolution ID, 카드 session ID/valid/lifecycle. 잘못된 런·이전 callback 재사용 거절 |
| 승리 영수증 | 승리 확정 결과와 보상 계산에 필요한 score/규칙 결과, pending 기본 bundle, 이벤트라면 combat status/attempt/rewards/resume phase. margin 적용 여부와 실제 결과·ID |
| 일관된 런 상태 | 해당 generation의 graph·completed/resolution IDs·pending·경제·각 history·run/build/guardian/active/perk 상태. 예전 checkpoint에 최신 지출만 덧붙이지 않음 |
| 카드판 | **완성된 offer/choices 전부**, 순서·비용·kind·후보 payload, offer generation, spent flags, upgrade purchase count, offered vision ID와 burn/skip, 면제/불씨 구매 제한 receipt. 새로고침 때마다 갱신 |
| RNG | 아래의 **offer seed identity+domain/version**와 확정된 후보 결과. 별도로 Flow `gameplay_rng_state={seed,state}`를 같은 런 generation에 보존. 둘은 서로 대체 불가 |
| 진행 중 작업 | 마지막 완결된 카드판과 작업 ID/종류·slot·generation·필요한 확정 선택/result 또는 preimage. 외부 모달 중간의 “돈만 낸 상태” 저장 금지. 복원은 미완료 작업 전 상태로 전체 rollback하거나 저장한 결과를 같은 receipt로 완료 |
| 종료 연결 | 카드 continue receipt, 일반/이벤트/terminal의 다음 경로. 다음 checkpoint가 durable해지기 전 저널 폐기 금지 |

**카드 후보 RNG의 정확한 정체.** Offers W/H 74–79는 `resolution_id:boss_slot_id:offer_generation:OFFER_VERSION`으로 seed key를 만들고, W 727–730 / H 714–717은 `hash(seed_key + ":" + domain)`으로 매번 독립 RNG를 만든다. Flow의 `_gameplay_rng_state`를 소비하지 않는다. 따라서 “gameplay RNG 하나 저장하면 카드 재추첨 방지”는 거짓이다. 첫 카드판도 Offers가 읽는 현재 runtime levels와 신화 옵션에 의존한다(W/H 64–85). **구매 후 build에서 같은 seed로 재생성하면 후보 풀 자체가 달라질 수 있으므로 이미 제시한 카드판은 materialized payload로 저장한다.** 향후 새로고침은 저장한 generation·version·동일한 복원 빌드를 입력으로 한 *새로운 합법 작업*이다. 전체 global RNG를 덤프할 이유는 없다.

승리 저널은 UI start 한 곳만 저장해서는 W1 전체를 닫지 못한다. 생산 경로는 prepare → margin/연출 → Cards.start다(`core/battle_scene_match_flow_driver.gd` W/H 328–345; loot W 169–185 / H 165–181). **승리 영수증 단계와 후보 확정 단계**를 구별하되 같은 저장 봉투·generation 체계를 사용한다. 승리 직후 영수증에는 후보 생성 전 입력을 고정하고, 최초 후보를 만들면 사용자 입력을 열기 전에 카드판까지 durable하게 만든다.

또한 기존 `export_pending_reward_journal`은 run ID와 pending만 담고, recovery는 보상을 적용하고 노드를 commit한다(Snapshot W 519–562 / H 517–560). **A의 승리·카드 저널과 동일한 기능이 아니며 그대로 재사용하면 카드 대기 구간을 복원하지 못한다.**

| 같은 비교 축 | A: 승리·보상 세션 저널 | B: 결의 선행 + 보상 세션 |
|---|---|---|
| 기존 생산 소유자 예상 | §분리의 7파일 + match driver + victory loot = **9** | 같은 **9** |
| 신규 논리 소유자 예상 | 세션 journal/codec 소유자 **1** | 세션 state/codec 소유자 **1** |
| Q1 핵심 생산 접촉 수 | **10 예상** | **10 예상** |
| 동일하게 제외한 공통 작업 | 외부 save store/파일 writer/메뉴/bootstrap/등록·문서·테스트. 다른 배치와 합치는 방식에 따라 실제 수 변동 | 좌동 |
| 핵심 회귀 | 동일 카드·구매·reroll·외부 모달·margin을 복원하고 continue 후 기존 결의 흐름으로 연결 | A와 같은 카드 복원 전부 + 노드 완료 시각·기본 보상 가용 시각·pending 없는 begin·terminal·이벤트 visit 진행 시각 |
| durable 경계 | 현재 일반 snapshot의 허용 조건을 속이지 않는 `victory_reward` 저장 kind | 완료된 노드 뒤에도 카드를 남기는 새 reward phase/kind 및 일반 snapshot·activation 분리 |
| 이벤트 | event victory receipt를 복원할 때 기존 completion 직행보다 먼저 분기 | event completion과 결과 modal 표시를 분리하고 재호출 의미도 보강 |
| 구현 복잡성 판단 | 기존 노드 완료 순서를 유지하면서 W1을 모델링 | 파일 수가 비슷해도 결의·표시·활성 수명을 함께 재배치 |

이 숫자는 **동일 범위로 비교한 설계 추정**이다. B만 카드판 codec을 생략하거나 A만 저장 인프라를 포함해 싸고 비싸다고 비교하지 않았다. B가 원천적으로 불가능해서가 아니라, **B도 A와 같은 보상 세션 저장 문제를 풀어야 하고 추가로 완료 순서를 바꾸기 때문에 A를 권고**한다. 정상적인 카드 continue 이후 노드 complete라는 현 계약은 유지한다.

## 3. Q2 반증 검증

**핵심 반증은 참이다. 다만 “두 번”과 “항상 결과가 달라짐”은 정확히 고쳐 써야 한다.**

| 항목 | 정적 판정·근거 |
|---|---|
| 바람 추첨 후 권위 state 갱신 | 참. Map W 647–651 / H 646–650. Wind W/H 22–41이 입력 seed/state를 실제 RNG에 설치하고 진행한 state를 반환 |
| 그 다음 픽업 추첨 후 다시 갱신 | 참. Map W 652–664 / H 651–662. W 655–656의 run_state 추가 인자는 **H 없음**, H 654에는 후보만 전달. Pickups W 55–93,101–109 / H 53–91,93–101이 currency 개수·active 선택·배치를 같은 RNG로 결정 |
| “권위 RNG”인가 | 바람의 실제 힘/조준 범위, 픽업의 종류·위치·보상에 쓰이는 **Tower 경로 gameplay stream**이 맞다. 단 모든 gameplay가 이 하나만 쓰는 것은 아니다. 카드 RNG는 §2와 같고, 훈련은 이 state가 안 바뀌었는지 비교한다(Economy W 1479–1482 / H 1437–1440) |
| “난수를 정확히 두 개 소비”인가 | **거짓. 두 추첨 단계**다. 바람만도 calm 1회, windy 3개의 RNG 메서드 호출(Wind W/H 32–34). 픽업은 개수·선택·배치 재시도 때문에 가변(Pickups W 64–93,182–199 / H 62–91,174–191) |
| 재개마다 바람·픽업이 반드시 달라지는가 | **항상 다르다는 명제는 거짓. 동일 결과가 우연히 나올 수 있다.** 하지만 post-roll state에서 재호출하므로 동일 배치를 보장하지 못하며 stream을 불필요하게 더 전진시킨다는 반증은 유효 |
| feedback가 권위 state를 읽기만 하는가 | 참. `tower_ascent_route_pickup_feedback_state.gd` W/H 18,24–32는 입력의 숫자를 읽고 자체 `_presentation_rng` seed에 salt 적용. 입력 Dictionary에 쓰지 않음 |
| arrival flash도 같은가 | 참. `tower_ascent_route_arrival_flash_state.gd` W/H 18,28–43은 독립 RNG에 seed를 설치. Flow의 state 쓰기 없음 |
| snapshot에 model/layout/count가 있는가 | 없음. Snapshot W 432–511 / H 430–509의 전체 export에 gameplay seed/state와 selector만 있음. wind/pickups/wind count 없음 |
| Pickups에 export/restore가 있는가 | 없음. 단 “begin/clear만 있다”는 표현은 부정확. `get_pickup/get_pickups/consume/reset/get_roll_count`도 있음(Pickups W 113–149 / H 105–141) |

따라서 **“진입 직후의 post-roll RNG 저장 → restore에서 기존 `_enter_route_aim` 호출”은 승인할 수 없다.** 현재 restore가 이미 그렇게 완성돼 있다는 주장도 아니다. rev1의 제안대로 이를 추가했을 때 발생하는 반증이다.

별도 경계도 있다. Serve의 실제 발사는 공유 ball driver를 거쳐 `ball/ball_speed_policy.gd` W/H 29–36의 global `randf()`를 호출한다. 이는 Flow Dictionary와 다른 스트림이고, 선택한 서브 속도는 Serve W/H 266–277에서 다시 덮어쓴다. **“재추첨 없는 route 복원”을 구현해도 전 게임 RNG 결정론까지 입증한 것은 아니다.**

## 4. Q2 판정

**나: 바람·픽업 상태 직렬화를 권고한다. 진입 1회 checkpoint와 조준 재시작은 유지할 수 있지만, 재추첨·공유 라운드 초기화를 다시 실행하는 것과 분리해야 한다.**

| 비교 축 | 가. 추첨 직전 RNG 저장·재생 | 나. 확정 상태 직렬화·설치 |
|---|---|---|
| 저장 내용 | pre-roll seed/state **및** post-roll seed/state/결과 검증값, 입력 targets·후보/규칙 버전·진입 빌드 identity | wind 정규 모델, 모든 pickup 데이터·consumed, post-roll seed/state, route identity/targets/규칙 버전 |
| 결정론 조건 | 같은 엔진/알고리즘·동일 순서 targets·같은 후보 순서/가중치·같은 unlock/owner/runtime 상태일 때만 동일 | 저장한 gameplay 결과를 설치. 재개 시 후보 풀을 다시 조회할 필요 없음 |
| 현재 “복원된 빌드면 충분” 여부 | **불충분.** 아래 후보 풀이 build 외 상태에도 의존 | layout identity 검증과 item 허용 버전 검증은 여전히 필요하나 재추첨 문제는 없음 |
| 구현 접촉의 최소 경로 | State/Map/Snapshot/Serve 약 **4파일**, 규칙 입력까지 고정하려면 Pickups/candidate 계약으로 확대 | State/Map/Snapshot/Pickups/Serve 약 **5파일** |
| 숨은 비용 | 재현 입력을 모두 저장하면 사실상 별도 후보 snapshot; RNG 전진 전 값과 런의 현재 값을 혼동할 위험 | Pickups export/restore 신설, malformed layout validator, restore 전용 재무장 |
| 공통 제외 범위 | 저장 writer/메뉴와 §자원 계약 보강·테스트는 별도 | 좌동 |

수는 배치 분할을 정하기 위한 예상치다. 가의 4파일만 고치면 acceptance가 충족된다는 뜻이 아니다. **나의 한 소유자 추가가 가의 넓은 입력 동일성 증명보다 명확하다.**

**후보 풀 재생이 숨기는 입력.** Pickups W 26–37 / H 25–36은 `active_item_field_spawn_pool.build_spawn_candidates`를 사용한다. `items/active_item_field_spawn_pool.gd` W/H 295–326은 unlock store, 획득 정책, owner, 신화 가중치를 읽는다. W/H 502–521은 wall/boomerang/aipill 확률을 바꾸고, W/H 524–554는 슬롯의 알 보유, cached lingpet runtime, 영혼수 드롭 허용, league/access를 읽는다. 따라서 **동일 perk build만 복원한 fresh registry와 기존 registry가 같은 후보를 만든다고 단정할 수 없다.** null/RefCounted owner fixture에는 fallback 아이템도 있으므로 fixture의 결정론은 생산 Node의 증명이 아니다(Pickups W 28–36 / H 27–35). 불씨 추가는 current/max에 따라 별도 해시 RNG로 픽업을 더 만든다(Pickups W 95–100, **H 없음**). 가에서는 이것도 고정 입력이다.

**나의 제안 상태와 복원 순서.**

- `route_instance_id=(run_id, source_node_id, route_generation)`, target IDs와 geometry identity, 규칙 버전, 정규화된 wind, `gameplay_rng_after`, pickup 전체 배열을 저장한다. pickup은 id/kind/position/radius/amount/item_name/**consumed**를 갖는다(Pickups W 167–178 / H 159–170).
- 현재 `get_pickups()`는 consumed 항목을 버린다(Pickups W 122–127 / H 114–119). 전용 export는 원본 전체를 복사하고 restore는 개수·중복 ID·kind·유한 좌표·반경·경제 범위·item ID를 검증한다. live RNG를 호출하거나 새 보상을 지급하지 않는다.
- 진입 때만 저장하면 정상 entry payload의 consumed는 전부 false다. 그래도 필드를 보존해 “경제는 획득 후인데 consumed를 모두 false로 재생성”하는 오류를 차단한다. 향후 진행 저장이 생기면 같은 generation의 경제·item/guardian 변경과 consumed를 함께 commit해야 한다.
- 복원은 런/빌드/guardian 설치 → route 소속/targets 검증 → wind/pickups/post RNG 설치 → UI·공 재무장이다. `_enter_route_aim` 전체를 재호출하지 않는다. 조준 좌표·속도·흡수 FX는 재시작할 수 있다.
- 초기 진입 완료 뒤에 저장하는 상태와 “진입을 다시 수행할 명령”을 구분한다. Serve.begin은 단순 시각 초기화가 아니므로 아래 자원·경계 작업을 재개 시 무조건 반복하지 않는다.

**진입·발사 및 이어지는 생산 경로의 자원 감사.**

| 자원·경계 | 생산 추적과 판정 | 저장 설계 요구 |
|---|---|---|
| 경로 발사 횟수 | Serve W/H 59–97에서 count=0; update W/H 138–173 → `_serve_live_ball` W/H 266–277에서 성공 시 +1. 횟수 자체는 요금/기회 잔액이 아님 | 횟수 0 초기화만 보고 무료·무부작용이라고 판정하지 말 것 |
| 불씨 | Map의 진입/발사에는 차감 호출 없음. WIP `core/ember_run_life_state.gd` W 60–68은 실제 boss 득점에 -1, **H에 파일 없음**. Serve W/H 434–448은 상단 반사/하단 wrap으로 처리하며 score resolver를 호출하지 않음. Map W 808–810의 불씨 픽업은 +1이고 **H 없음** | 이번 범위의 entry/launch 비용 receipt로 불씨 -1을 만들 근거 없음. 픽업 +1은 경제 snapshot에 포함 |
| 기회 보석 | `tower_ascent_run_state.gd` W 380–384 / H 340–344가 실제 -1, `tower_ascent_defeat_resolver.gd` W 77–83 / H 73–79의 continue 경로가 호출. 위 route wrap/serve 경로는 이를 호출하지 않음 | route 재비행 자체의 보석 차감 없음 |
| 일반 입력·대시 | Serve W/H 327–364는 수평 이동만 수행하고 전투 스킬/아이템 사용 dispatch를 하지 않음. 진입 reset은 `ball/ball_round_actor_cleanup.gd` W/H 26–28 → `characters/smasher_dash_state.gd` W/H 24–29 → token transient reset. 토큰 수를 차감/충전하는 동작은 아님 | 다만 pending dash refund와 next-rally gold multiplier 권리는 지워짐. 단순 count 재무장과 분리할 것 |
| 대시의 일회성 pending | `characters/smasher_dash_token_state.gd` W/H 52–58은 `boost_charging_pending_dash_refund=false`; dash state W/H 29는 `next_rally_gold_multiplier_armed=false` | 지속 토큰 수와 라운드 권리 소멸을 구분. entry **후** 상태를 캡처하고 복원 때 과거 권리를 되살리지 않음 |
| 캐릭터 탄약·쿨다운 | `ball/ball_round_actor_cleanup.gd` W/H 44–62가 캐릭터 reset을 호출. `characters/commando_weapon_controller.gd` W/H 328–334는 소유·대여 무기를 유지하며 탄약을 소비하지 않음. `characters/commando_firearm_runtime_lifecycle_state.gd` W/H 80–100은 지원 FX/임시 발사 상태를 초기화하고 일부 trap을 carry. `characters/commando_supply_drop_state.gd` W/H 121–134는 hold/crash transient 정리. `characters/viper_jetpack_state.gd` W/H 54–66도 동작·과열·FX 정리. 반면 `characters/viper_skill_reset_runtime.gd` W/H 6–7,62–75는 미적중 shadow/marshal/core flip의 쿨다운을 **조건부 환급** | 발사비 차감은 아니어도 권리 상태를 바꾸는 경계임. entry 이후 쿨다운/보존된 runtime을 기준으로 재개하고 이미 끝낸 reset을 중복 수행하지 않음 |
| **`adversity_armor` 서브 보너스** | Serve → `core/battle_scene_ball_update_driver.gd` W/H 43–69 → `ball/ball_round_controller.gd` W/H 44–68, W 107–132 / H 106–131 → `items/mythic_item_runtime.gd` W/H 1727–1729 → `items/mythic_item_adversity_armor_runtime.gd` W/H 137–144. **활성 perk/장비이며 pending이면 1회 보너스 권리를 실제로 consume** | pending 상태·권리 identity와 적용 receipt 또는 명시적인 route 비소비 계약 필요. 현재 “소비 자원 없음”으로 승인 불가 |
| 위 pending이 진입 reset에서 없어지는가 | 항상 없어지지 않음. Serve W/H 498–502 → ball reset/cleanup → `items/mythic_item_lifecycle_runtime.gd` W/H 37–54의 `clear_round_state`; adversity W/H 175–186은 active FX만 지우고 pending은 보존. 전체 clear W/H 167–172와 다름. round deps에 mythic이 실제 포함(`ball/ball_dependency_context.gd` W/H 243–266) | 정상 승리마다 pending이 남는다는 실증은 하지 않았음. 그러나 생산 발사에 **조건부 소비 경로가 존재**하므로 전면 부정할 수 없음 |
| 일반 라운드 효과·예약 | `ball/ball_round_cleanup.gd` W/H 10–56,65–136은 vision/power/상태/신화 효과를 초기화. active item reset은 신령환 효과 등을 해제(`items/active_item_runtime.gd` W/H 93–101), 양의회춘은 wave 제거(`items/mythic_item_yangui_hoechun_runtime.gd` W/H 83–89). Angel 예약은 보존하면서 연출 취소·현재 획득 예약 해제(`characters/runtime_perk_angel_blessing_modal_flow.gd` W/H 319–338). 현문차력은 임시 level bonus 제거(`characters/runtime_perk_hyeonmun_charyeok_runtime_state.gd` W/H 83–96) | 경제 차감과 효과/예약 초기화를 섞지 말 것. entry reset을 끝낸 뒤 캡처, resume arm에서 반복할 이유가 없는 경계 훅 분리 |
| **영물의 미완료 선택·드롭 권리** | `ball/ball_round_actor_cleanup.gd` W/H 68–70의 영물 reset → `lingpet/lingpet_egg_runtime.gd` W 2654–2688 / H 2632–2666. pending natural-drop 취소, overflow 미완료 선택은 `commit_overflow_absorb` 호출. 해당 함수 W 1377–1400 / H 1389–1412는 선택 plan을 consume하고 collection/loadout을 바꿀 수 있음 | 보석 비용은 아니지만 **선택권을 확정하는 부작용**. 결과 guardian/collection을 entry generation에 포함; 재개에서 중복 흡수·선택 재오픈 금지 |
| 영물 라운드 한도 | `lingpet/lingpet_round_resetter.gd` W/H 21–38은 round caps·skill transient 초기화. spirit water의 pending 취소는 consumed latch를 재무장하지 않음(`lingpet/lingpet_spirit_water_drop_state.gd` W/H 35–52) | route 재무장을 실제 새 라운드로 처리해 한도·일회성 드롭을 새로 열지 않음 |

`adversity_armor`는 일반 서브 속도를 보정한 뒤 Serve가 기본 route velocity로 덮어쓴다(Serve W/H 267–275). 그래서 **권리는 소모되지만 원래 속도 보정이 그대로 적용된다고도 할 수 없다.** impact boost 등 나머지 필드는 따로 남을 수 있어 효과가 완전히 0이라고 단정하지 않았다.

권고하는 receipt 의미는 `route_instance_id + operation_id/launch_sequence + right_id + before/after + result`다. **진입 1회만 저장할 때는 이후 경제·빌드·권리 소비를 모두 미커밋 시도로 취급하고 entry 상태로 통째로 되돌리는 계약**이어야 한다. 그러면 다시 발사해 권리를 쓰는 것은 동일 시도의 재실행이지 영구 잔액의 두 번째 차감이 아니다. 반대로 소비 결과를 다른 저장소에 이미 반영하거나 중간 snapshot을 쓰면 receipt와 after-state도 같은 세대로 저장해야 한다. 진입 당시 false인 “소비 여부” 한 칸만 저장해서 이후 모든 소비를 해결했다고 할 수 없다. 기존 pending 권리 codec이 없으므로 이 부분은 **후속 구현 acceptance 조건**이며 이번 조사에서 해결된 것으로 표시하지 않는다.

**픽업은 언제 재시도이고 언제 중복 지급인가.**

| 재개 상태 | 판정 |
|---|---|
| entry의 경제·perk·active inventory·guardian·권리·post RNG·layout으로 전부 rollback하고 미완료 비행의 지급을 모두 버림 | 동일 배치를 다시 주워도 **재시도**. 골드 ID가 멱등이라서가 아니라 먼저 받은 값도 함께 되돌렸기 때문 |
| 획득 후 gold/muhon/build를 남긴 채 pickup을 처음부터 unconsumed로 설치 | **중복 지급**. 일부만 복원하면 같은 ID여도 막히지 않음 |
| 진행 저장본에 최신 경제/획득 결과와 같은 세대의 consumed/receipt를 함께 보존 | 이미 consumed인 픽업을 건너뛰므로 안전한 재개 가능. 이번 entry-only 정책과는 별도 확장 |

Map W 790–843 / H 788–838은 local consumed를 먼저 확인하고 지급 **뒤** `consume(id)`한다. gold/muhon은 Economy W 40–72 / H 18–50에서 단순 가산으로, resolution ID를 받지 않는다. active item도 Map W 827–842 / H 822–837에서 기존 `collect_item_by_name`을 호출하므로 inventory·영물 등의 결과까지 같은 복원 경계여야 한다. 통화의 분수 보너스는 Map W 877–897 / H 872–892의 run/node/pickup/kind 해시로 결정한다. **같은 난수 결과와 멱등 지급은 다른 성질**이다.

`claimed_decoration_ids`는 이번 경로에서 멱등 근거가 아니다. 전체 검색 결과는 State W/H 181,469의 선언/clear, Map W/H 27,251,311의 carry/restore, Snapshot W 106,457 / H 104,455의 restore/export뿐이다. 테스트는 `tower_ascent_vertical_slice_smoke.gd` W 935 / H 926의 필드 존재 확인이다. **생산 claim 추가·중복 검사 소비자가 없다.** 따라서 “그처럼 id로 멱등하다”는 전제도 여기서는 성립하지 않는다. 실질적인 멱등 가드는 Pickups W 137–145 / H 129–137의 route-local consumed다. ID 자체도 `route_pickup_<kind>_<index>`로 재사용되므로(Pickups W 168 / H 160), 영속 receipt에는 route identity를 붙여야 한다.

**wind count 처분.** 생산에서는 State W/H 200,491의 선언/reset, Map W 651,720–721 / H 650,718–719의 증가/getter만 있다. getter의 호출자는 아래 테스트뿐이다.

| 테스트 | W / H | 확인 목적 |
|---|---|---|
| `tower_ascent_route_serve_smoke.gd` | 1345,1351 / 1336,1342 | 진입 1회, 대기 중 재추첨 없음 |
| `tower_route_serve_wind_target_smoke.gd` | 193,196 / 같은 행 | 진입 1회·180 frame 유지 |
| `tower_ascent_guardian_spring_node_smoke.gd` | 555,571,605,622,754 / 553,569,603,620,752 | 샘터 상호작용 유지·다음 진입·자동/수동 동일 |

**gameplay 저장 필수 필드에서는 제외하고 프로세스 내 진단 counter로 정의할 것을 권고**한다. 복원 자체는 0회 roll이어야 하며 이전 프로세스 누적치를 회복할 이유가 없다. route identity나 난수 position으로 이 숫자를 재사용하지 않는다. 향후 “런 누적 진입 횟수”가 필요하면 별도 persisted route generation으로 모델링한다. counter를 저장해도 wind/layout 누락은 해결되지 않는다.

## 5. rev1 수정 요구

아래 문서 위치도 `tower_run_autosave_resume_design_rev1.md`의 **W/H 대조 결과**다. 문서 내용은 이 조사에서 수정하지 않았다.

| rev1 문장·위치 | 필요한 정정 |
|---|---|
| §1 W/H 15, §5.2 W/H 116: “stable_boundary 목록에 ROUTE_AIM이 없어서만 막힘” | 모델·layout·소비/초기화 결과·복원 dispatch가 빠져 있다. allowlist만의 문제가 아님 |
| §5.2 W/H 118–120: “성공 직후 이미 복원 가능”, “휘발성은 조준·발사 상태뿐” | 기존 snapshot만으로는 불가. wind/pickup/권리/guardian 경계 결과가 권위 상태이며 entry 기록에 포함돼야 함 |
| §5.2 W/H 124–126: “같은 claim id라 중복 지급이 아닌 재시도” | gold/muhon은 가산, claimed_decoration_ids는 경로 claim 가드 아님. 전체 entry rollback일 때만 재시도라는 조건으로 교체 |
| §5.2 W/H 130: 소비 자원 확인 유보 | 불씨·보석 발사비는 없으나 조건부 adversity 서브 권리 소비와 dash pending 제거·영물 선택 확정이 있음. receipt 및 재무장 계약을 acceptance에 넣기 |
| §5.2 W 132–134의 자체 정정 (**H 없음**) | 핵심 반증 유지. “두 개 난수/매번 반드시 다른 결과”로 읽히지 않게 두 추첨 단계·동일성 미보장으로 수정. 나를 권고안으로 기재 |
| §5.3 W 140 / H 136: A의 “후보, RNG” | materialized 카드판·generation·spent·upgrade·외부 모달 경계까지 명시. RNG를 Flow stream과 offer 해시 seed identity로 구분. 기존 pending journal과 구별 |
| §5.3 W 141–143 / H 137–139: B가 낮은 비용·구조적으로 옳음·표시 변화 없음 | helper 자체는 flag를 안 끄며 먼저 실행해도 일반 persistable은 빈 값. phase/restore·카드 수명·event/terminal을 추가 분리해야 함. 비용 우위는 확인되지 않음 |
| §4 W/H 71–72,81: capture caller를 “타락승 선택/모닥불 정화”로 분류 | 실제는 **태극 노인 교환/바나나 조리**. `tower_ascent_flow_node_progress.gd` W/H 1169–1182,1497–1510. 훈련 caller는 Economy W 1438 / H 1396으로 맞음 |
| §4 W/H 85: export에 perk capture를 넣으면 누락이 구조적으로 불가능 | W1에서는 Flow registry가 null. 실제 registry를 받는 collector와 후처리 완료 시점까지 지정해야 함. helper 호출 한 줄만 추가하는 해법은 부족 |
| §5.4 W 147–151 / H 143–147: 모든 의미 있는 상태 변경을 최외곽 commit | §5.2 entry-only와 충돌하지 않도록 **비행 중 pickup 지급은 entry trial의 미커밋 변경**임을 명시하거나, consumed·경제를 한꺼번에 저장하는 별도 정책을 선택 |
| §5.5 W 155–162 / H 151–158: 일반 resume 순서 채택 | victory/reward session을 기존 event victory_pending completion보다 먼저 dispatch. 세션/빌드 복원 없이 결과 대사로 직행하는 현재 분기를 그대로 쓰지 않음 |
| §6 W 190 / H 186: 전투 종료 정책과 W1 해법 같이 결정 | 사용자 결정으로 유지. 이번 A 권고는 전투 중 종료 정책 ①·②·③의 선택을 의미하지 않음 |

지시문 자체의 “complete를 앞당기면 prepared가 먼저 꺼진다”는 설명도 **helper만 이동/호출자 clear 블록까지 이동**을 구분해야 한다. 또 “새 런 지도 준비 완료(Map 219)”는 §1의 실제 조기 반환으로 정정한다.

## 6. 조사 중 발견한 별건

1. **W1의 registry 소유권 때문에 export 캡처 추가만으로 빌드 누락이 해결되지 않는다.** State W/H 416–417, Map W/H 103, Cards W/H 125–128, Runtime W/H 187–188, Economy W 1713–1719 / H 1671–1677의 연결로 확인했다. rev1의 처방을 무효화하는 선행 조건이다. 별도 코드 수정은 하지 않았다.

2. **융합 카드는 중첩 모달이 끝나기 전에 비용·spent가 확정될 수 있다.** Cards W/H 1406–1416은 fusion modal을 *시작*한 성공을 grant 성공으로 돌려준다. W/H 1383–1395,1568–1583은 그 뒤 payment 결과를 받아 spent를 설정하고 rollback snapshot을 비운다. 외부 modal 반환 W/H 1523–1531은 정리만 한다. 따라서 “Flow accepted 직후 저장”은 결제했지만 융합 선택을 잃은 save를 만들 수 있다. 마지막 완결된 세션 preimage를 별도 소유하거나 확정 result/receipt를 저장하는 경계가 필요하다. 정적 위험 확인이며 실제 파일 손상 재현은 하지 않았다.

3. **route 진입 실패도 RNG/phase에 부작용을 남긴다.** Map W 645–664 / H 644–662는 먼저 phase와 wind RNG/count를 바꾼 뒤 후보 없음/배치 실패로 false를 반환한다. Serve.begin 실패 W 674–679 / H 672–677도 pickup/FX만 정리한다. caller에 별도 reset이 있는 경우와 별개로, 이 함수는 원자적인 “진입 시도”가 아니다. 복원 실패 후 재시도를 안전하다고 가정할 수 없다. validate/prepare 후 commit 또는 실패 rollback이 후속 설계 조건이다.

4. **ROUTE_AIM이라는 phase만으로 저장 시점을 정할 수 없다.** Map W 784–785 / H 782–783은 target arrival flash 시작 시 serve와 pickup을 먼저 끝낸다. 실제 route 확정 전 flash 구간을 entry와 같은 save kind로 취급하면 pickup이 지워진 layout을 내보낼 수 있다. entry checkpoint를 보관하고 재사용하거나, route session substate로 금지 구간을 구분해야 한다.

5. **재무장은 영물의 미완료 선택까지 확정할 수 있다.** §4의 `lingpet_egg_runtime.reset_round` → `commit_overflow_absorb`는 단순 렌더 정리를 넘어선다(W 2666–2667 / H 2644–2645; W 1377–1400 / H 1389–1412). 나의 no-reroll 설치 경로도 기존 Serve.begin을 무조건 호출하면 충분하지 않다는 추가 근거다.

판정의 증거 수준은 **정적 코드·고정 기준 대조**다. 후속 구현 시에는 일반/이벤트 승리, margin 중복, 구매·reroll·upgrade·면제·외부 모달, terminal, 빈 후보/serve 실패, fresh registry, consumed와 경제의 원자성, 조건부 일회성 권리의 정방향·부정 경로를 검증해야 한다. 이 목록은 이번에 실행한 테스트 목록이 아니다.

문서 검증: 6개 요구 섹션·표 열 수·UTF-8을 확인했고, `git diff --no-index --check -- NUL <report>`에 공백 오류 출력이 없었다(새 파일 비교의 종료 코드 1은 차이 존재). 보고서 작성 직전/직후 기록한 인용 소스 51개의 SHA-256이 동일했고, 그 구간의 HEAD `7241b944a`·브랜치·index hash도 동일했다. 보고서는 미추적 파일로 남겼다. 앞서 관찰한 다른 작업의 HEAD 변경을 이 조사에서 수행한 착지로 보고하지 않는다.
