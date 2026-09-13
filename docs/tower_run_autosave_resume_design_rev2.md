# 런 자동저장·이어하기 설계 rev2 — 선행 조사 반영 (관제탑)

작성: 관제탑 2026-09-08. **rev1 을 대체한다.** rev1 의 두 권고안이 조사로 뒤집혔다.

선행 문서: [설계 rev1](tower_run_autosave_resume_design_rev1.md), [선행 조사 지시문](tower_run_autosave_resume_prereq_audit_codex_directive.md), [선행 조사 보고서](tower_run_autosave_resume_prereq_audit_report.md), [Codex 설계 리뷰](tower_run_autosave_resume_codex_review_report.md).

**구현 지시문이 아니다.** 구현·브랜치·커밋·착지·푸시 없음.

기준: HEAD `7241b944a`. **불씨 배치 1 이 착지했다**(스키마 v11 이 이제 HEAD 에 있다). rev1 §9-2 의 "워킹 트리가 HEAD 보다 앞선다" 경고는 해소됐다.

MF-C 추가(2026-09-12, 사용자 승인 E): 스냅샷 v12는 최상위 `guest_guardian = {pet_id: "", status: ""}` 필드를 보관한다. 허용 값은 빈 쌍 또는 `pet_id: "monkeyring"`과 `status: "pending" | "active"`이다. 기존 v8~v11의 필드 누락은 빈 쌍으로 복원한다. `RunState`가 소유하며 flow 일반/전투 스냅샷과 디스크 코덱이 같은 계약을 쓴다. 소유 수호령 저장에는 게스트를 기록하지 않는다. `monkey_forest` 전투의 승리 커밋 영수증만 대기를 지급하며 중복 결과 처리는 재지급하지 않는다.

활성 게스트의 전투 체크포인트는 `owners.guardian.guest_runtime`에 두 액티브의 남은 쿨다운·발동 횟수·공유 쿨다운을 별도로 담는다. 개인 수호령 이미지에는 중단 당시의 개인 상태만 담고, 소유자 복원 완료 후 게스트를 재설치하여 소비 상태를 복원한다. 승리 노드 해결·최종 패배·런 리셋은 게스트를 해제하며 생명의 보석 재도전은 유지한다.

---

## 1. 조사 결과 요약과 관제탑 판정

조사 보고서의 두 권고를 **모두 수용한다.** 관제탑이 rev1 에서 낸 판단 두 개가 각각 뒤집혔다.

| 항목 | rev1 관제탑 | 조사 판정 | rev2 |
|---|---|---|---|
| W1(카드 창) 해법 | B(결의 선행)가 "구조적으로 옳다" | **A(승리·보상 세션 저널)** | **A 채택** |
| W2(경로 조준) 해법 | 진입 저장 + 복원 시 조준 재시작 | **나(바람·픽업 상태 직렬화)** | **나 채택** |

조사가 지적한 rev1 의 사실 오류 4건을 관제탑이 직접 코드로 재확인했다. **4건 모두 조사가 옳다.**

| # | rev1 의 틀린 서술 | 확인된 사실 |
|---|---|---|
| 1 | §4: 퍽 캡처 호출자가 "훈련·타락승 선택·모닥불 정화" | **타락승·정화가 아니다.** `tower_ascent_flow_node_progress.gd:1182` 는 `_execute_taiji_elder_action` 안의 **태극 노인 교환 성사** 분기, `:1510` 은 `_execute_rest_action` 안의 **`ACTION_COOK_BANANA`(바나나 조리)** 분기다. 정화(`ACTION_REST`)는 캡처하지 않는다 |
| 2 | §4: `export_snapshot()` 에 퍽 캡처를 넣으면 "누락이 구조적으로 불가능" | **불가능하지 않다.** `prepare_vertical_slice_combat` 이 `_reset_runtime_state(true)`(`flow_map_progress.gd:103`)를 부르고 그것이 `_active_registry = null`(`flow_state.gd:417`)로 만든다. registry 재부착은 카드 종료 뒤 `flow_runtime.gd:188` 이다. 즉 **W1 구간 내내 registry 가 null 이고** `_capture_runtime_perk_build_state()` 는 첫 줄 가드에서 조용히 반환한다 |
| 3 | §5.2: 중단된 비행의 픽업 재획득은 "같은 claim id 라 재시도" | **`claimed_decoration_ids` 에 생산 추가 소비자가 0건이다.** 선언·clear·carry·restore·export 뿐이고 어디서도 append 하지 않는다. 멱등 근거로 쓸 수 없다. 골드·무혼은 애초에 가산이다 |
| 4 | 지시문 Q1 배경: "`flow_map_progress.gd:219` 는 새 런 지도 준비 완료" | **아니다.** 새 런은 `:192-197` 에서 `_new_run_map_pending = true` 로 조기 반환한다. `:219` 의 `_prepared = true` 는 승리 경로에서만 도달한다 |

**#2 가 가장 아프다.** rev1 §4 는 결함을 찾아 놓고 처방을 틀렸다. 한 줄 추가로 닫히지 않는다.

조사가 관제탑 반증을 **부분 정정**한 것도 수용한다. ROUTE_AIM 진입이 "난수 두 개"를 쓰는 게 아니라 **추첨 두 단계**이며(바람만도 조건에 따라 1~3회 호출, 픽업은 재시도로 가변), "재개마다 반드시 다르다"도 과장이다. 우연히 같을 수 있다. **핵심 반증(post-roll 상태에서 재호출하면 동일 배치를 보장 못 하고 스트림을 불필요하게 전진시킨다)은 유효하다.**

---

## 2. 확정된 설계 (rev1 에서 바뀐 것만)

### 2.1 W1 — 승리·보상 세션 저널 (A 채택)

**B 를 버리는 이유는 불가능해서가 아니다.** B 도 A 와 똑같은 보상 세션 저장 문제를 풀어야 하고, **추가로** 노드 완료 시점·기본 보상 가용 시점·표시 수명을 재배치해야 한다. 접촉 파일 수는 비슷한데 B 만 순서 변경 위험을 더 진다.

조사가 확인한 B 의 구체적 실패는 셋이다.

- 결의 helper 자체는 `_prepared` 를 끄지 않는다. 끄는 곳은 `flow_runtime.gd:185-186` 이다. **helper 만 앞당기면 카드 게이트는 살아 있지만 phase 도 그대로다.**
- 일반 승리 준비는 reset 으로 `_active=false, PHASE_COMBAT` 이 된다. 일반 COMBAT 은 안정 목록에 없으므로 **pending 이 비어도 `export_persistable_snapshot()` 은 여전히 `{}`** 다. 노드만 완료시켜도 저장이 생기지 않는다.
- clear 블록까지 옮기면 카드 게이트가 닫힌다. begin 전체를 옮기면 모달 진입·지도 전환·경로 RNG 추첨까지 앞당겨진다. "플레이어에게 보이는 변화 없음"은 **거짓**이다.

**저널의 필수 데이터**는 조사 §2 표를 정본으로 삼는다. 관제탑이 강조할 것 셋.

1. **카드판은 materialized payload 로 저장한다.** 후보 RNG 는 Flow 의 `gameplay_rng_state` 를 쓰지 않는다. `tower_reward_pick_offer_builder.gd` 가 `resolution_id:boss_slot_id:offer_generation:OFFER_VERSION` 으로 seed key 를 만들어 독립 RNG 를 돌린다. 게다가 후보 풀이 **현재 runtime levels·신화 옵션**에 의존한다. 즉 구매 후 빌드에서 같은 seed 로 재생성하면 **후보 풀 자체가 달라질 수 있다.** "게임플레이 RNG 하나 저장하면 재추첨이 막힌다"는 거짓이다.
2. **저장 시점은 Economy 성공 반환 직후가 아니다.** 새로고침은 결제 뒤 새 offer 를 설치하고, 일반 구매는 반환 뒤 spent·vision 을 바꾼다. 반환 직후 저장은 서로 다른 세대를 섞는다. 순서는 **grant·중첩 모달 확정 → 경제/receipt/history → spent·reroll·upgrade·vision 후처리 → 빌드 캡처 → 같은 generation 으로 원자 저장 → 다음 입력 허용**이다.
3. **기존 `export_pending_reward_journal` 을 재사용하지 않는다.** run_id 와 pending 만 담고, recovery 는 보상을 적용하고 노드를 commit 한다. 카드 대기 구간을 복원하지 못한다.

**이벤트 전투는 별도 분기다.** 이벤트는 일반 pending helper 를 쓰지 않고 `tower_ascent_event_combat_lifecycle.gd` 가 `tower_ascent_scripted_event_node.gd` 의 prepare/complete 를 부른다. 현재 복원은 카드를 거치지 않고 event completion 으로 직행한다. **A 는 이벤트 승리 저널을 그 직행보다 먼저 해석하는 분기가 필요하다.**

### 2.2 W2 — 바람·픽업 상태 직렬화 (나 채택)

**가(추첨 직전 RNG 저장 후 재생)를 버리는 결정적 이유:** 픽업 후보 풀이 빌드 외 상태에 의존한다. `tower_ascent_route_pickup_state.gd` 가 `items/active_item_field_spawn_pool.gd` 를 쓰는데, 그것이 unlock store·획득 정책·owner·신화 가중치·슬롯의 알 보유·캐시된 영물 런타임·영혼수 드롭 허용·리그/접근 권한까지 읽는다. **동일 퍽 빌드만 복원한 fresh registry 가 같은 후보를 낸다고 단정할 수 없다.** 가로 가면 이 입력을 전부 고정해야 하고, 그러면 사실상 별도 후보 스냅샷이 된다.

**저장 대상:** `route_instance_id = (run_id, source_node_id, route_generation)`, target ID 와 geometry identity, 규칙 버전, 정규화된 바람 모델, `gameplay_rng_after`, 픽업 전체 배열(id·kind·position·radius·amount·item_name·**consumed**).

**주의:** 현재 `get_pickups()` 는 consumed 항목을 버린다. 전용 export 는 원본 전체를 복사해야 한다. 진입 시점 저장이면 consumed 는 전부 false 지만, 필드를 보존해 "경제는 획득 후인데 consumed 를 전부 false 로 재생성"하는 오류를 막는다.

**복원 순서:** 런·빌드·수호령 설치 → route 소속·target 검증 → 바람·픽업·post RNG 설치 → UI·공 재무장. **`_enter_route_aim()` 전체를 재호출하지 않는다.**

**픽업 재획득의 판정을 정정한다.** rev1 의 "같은 claim id 라 재시도"는 근거가 없었다(§1-3). 올바른 계약은 이렇다.

| 재개 방식 | 판정 |
|---|---|
| 진입 시점의 경제·퍽·아이템·수호령·권리·post RNG·layout 으로 **전부 롤백** | **재시도.** ID 가 멱등해서가 아니라 먼저 받은 것도 함께 되돌렸기 때문 |
| 획득 결과를 남긴 채 픽업만 unconsumed 로 재설치 | **중복 지급** |
| 진행 저장본에 최신 경제와 같은 세대의 consumed·receipt 를 함께 보존 | 안전. 단 이번 entry-only 정책 밖의 확장 |

즉 **진입 1회 저장 정책에서는 비행 중 지급을 전부 "미커밋 시도"로 취급하고 통째로 롤백**한다. 이것이 성립 조건이다.

### 2.3 진입·발사가 실제로 소비하는 것 — rev1 의 유보를 닫는다

rev1 은 "소비가 있으면 receipt 를 넣는다"로 유보했다. 조사가 전수했다. **불씨와 기회 보석의 발사비는 없다.** 그러나 **조건부 소비와 권리 소멸이 있다.**

| 대상 | 확인된 동작 |
|---|---|
| `adversity_armor` 신화 | 서브 경로에서 pending 이면 **1회 보너스 권리를 실제로 consume 한다.** 라운드 정리는 active FX 만 지우고 pending 은 보존하므로 "진입 reset 이 알아서 없앤다"고 할 수 없다 |
| 대시 pending | 진입 reset 이 `boost_charging_pending_dash_refund` 와 `next_rally_gold_multiplier_armed` 를 끈다. 토큰 개수 차감은 아니지만 **라운드 권리가 소멸**한다 |
| 영물 미완료 선택 | 라운드 리셋의 영물 reset 이 `commit_overflow_absorb` 를 호출한다. **선택 plan 을 consume 하고 컬렉션·로드아웃을 바꿀 수 있다.** 단순 연출 정리가 아니다 |
| 캐릭터 리셋 | 바이퍼 계열은 미적중 스킬 쿨다운을 **조건부 환급**한다. 커맨도는 탄약을 소비하지 않지만 지원 FX·임시 발사 상태를 초기화한다 |

**요구:** 재무장이 기존 serve begin 을 무조건 재호출해서는 안 된다. 진입 **이후** 상태를 캡처하고, 복원 때 이미 끝낸 리셋을 중복 수행하지 않는다. receipt 의미는 `route_instance_id + operation_id/launch_sequence + right_id + before/after + result` 다. 기존 pending 권리 codec 이 없으므로 이것은 **후속 구현 acceptance 조건**이며 해결됐다고 표시하지 않는다.

### 2.4 §4 퍽 캡처 결함 — 처방을 교체한다

**결함 자체는 유효하다.** 보상 카드 구매·업그레이드·시작 카드에 퍽 캡처가 없다. 캡처하는 곳은 훈련, 태극 노인 교환 성사, 바나나 조리 셋뿐이다(§1-1로 정정).

**rev1 의 처방(`export_snapshot` 에서 1회 통일)은 폐기한다.** W1 구간에 `_active_registry` 가 null 이라 조용히 no-op 된다(§1-2).

**교체 처방:** 캡처 collector 에 **실제 registry 를 명시 전달**하거나, **보상 세션 소유자가 캡처를 소유**한다. 즉 §2.1 의 A 저널이 이 결함의 수리 지점을 함께 가진다. S0 를 자동저장과 완전히 분리하려던 rev1 §8 의 가정도 이 때문에 약해진다(§3 참조).

---

## 3. 배치 재편 (rev1 §8 교체)

불씨가 착지했으므로 선행 조건 하나가 풀렸다. 대신 §2.4 때문에 S0 의 독립성이 줄었다.

| 배치 | 범위 | 선행 | rev1 대비 |
|---|---|---|---|
| **S0a** | 복원 validator 보강(phase allowlist, phase별 route target), run_id 충돌 저항화 | 없음(불씨 착지 완료) | **지금 발행 가능** |
| **S0b** | 퍽 캡처·복원 대칭. **registry 전달 계약 포함** | S0a. 완전 분리는 불가 — §2.4 | rev1 S0 에서 축소 |
| **S1** | 저장 소유자. 봉투·codec(base64 바이너리)·`.last_good`·tmp+rename·tombstone | S0a | 변경 없음 |
| **S2** | 저장 트리거. 최외곽 commit + 리뷰 R1 표 전수 | S1 | 변경 없음 |
| **S3** | 재개 진입. **이벤트 승리 분기를 event completion 직행보다 먼저** | S2 | 이벤트 분기 추가 |
| **S4** | W1 승리·보상 세션 저널(A) + W2 바람·픽업 직렬화(나) | S3 | 두 해법 확정됨 |
| **S5** | 전투 정책, 새 여정 UI, 전시 모드 | 사용자 결정 3건 | 변경 없음 |
| **선행 별건** | 래퍼 userdir 격리 | 없음. S1 앞이 최선 | 변경 없음 |

**S0a 는 사용자 결정 없이 지금 발행할 수 있다.** validator 결함과 run_id 는 자동저장과 무관하게 현재 복원 경로의 결함이다.

---

## 4. 조사가 새로 찾은 위험 (rev1 §7 에 추가)

1. **경로 진입은 원자적이지 않다.** phase 와 바람 RNG·카운터를 먼저 바꾼 뒤 후보 없음·배치 실패로 false 를 반환한다. serve begin 실패도 픽업·FX 만 정리한다. **복원 실패 후 재시도가 안전하다고 가정할 수 없다.** validate → prepare → commit 또는 실패 롤백이 후속 설계 조건이다.
2. **ROUTE_AIM 이라는 phase 만으로 저장 시점을 정할 수 없다.** 도착 flash 시작 시 serve 와 픽업을 먼저 끝낸다. 그 구간을 진입과 같은 저장 종류로 취급하면 **픽업이 지워진 layout 을 내보낸다.** route session substate 로 금지 구간을 구분해야 한다.
3. **융합 카드는 중첩 모달이 닫히기 전에 비용·spent 가 확정될 수 있다.** 융합 모달을 *시작*한 성공이 grant 성공으로 반환된다. "Flow accepted 직후 저장"은 **결제했는데 융합 선택을 잃은 저장**을 만든다.
4. **`claimed_decoration_ids` 는 아무도 쓰지 않는다.** 스냅샷 필드로 왕복하지만 생산 append 소비자가 0건이다. 죽은 필드이거나 미착지 기능의 잔해다. 자동저장과 별개로 처분을 정해야 한다.
5. **전 게임 RNG 결정론은 별개 문제다.** 실제 발사는 공유 볼 드라이버를 거쳐 전역 `randf()` 를 부른다. "재추첨 없는 경로 복원"을 구현해도 그것까지 입증한 것은 아니다.

---

## 5. 사용자 결정 (변동 없음)

1. 전투 중 강제종료 복귀 정책 ①·②·③. **조사의 A 권고는 이 선택을 의미하지 않는다.** 조사도 명시적으로 정책을 정하지 않았다.
2. 새 여정 진입점 UI.
3. 전시 모드. 전시 플래그는 여전히 코드에 없다.

---

## 6. 이 조사의 증거 수준

정적 코드 읽기와 고정 기준 대조다. Godot 실행·스모크·헤드리스 진단이 없다. **스모크 GREEN, 실제 재개 성공, 성능 수치를 주장하지 않는다.** 후속 구현은 일반/이벤트 승리, margin 중복, 구매·reroll·upgrade·면제·외부 모달, terminal, 빈 후보·serve 실패, fresh registry, consumed 와 경제의 원자성, 조건부 일회성 권리를 정방향·역방향으로 검증해야 한다.
