# 지시문 — 자동저장 설계 선행 조사 2건 (읽기 전용, Codex)

발행: 관제탑 2026-09-08. 기준 HEAD `cf8de2011`, `feature/refactor-ui`, **더티 워킹 트리**.

선행 문서: [설계 rev1](tower_run_autosave_resume_design_rev1.md), [Codex 리뷰 보고서](tower_run_autosave_resume_codex_review_report.md), [리뷰 패킷](tower_run_autosave_resume_codex_review_packet.md).

**이것은 읽기 전용 조사다.** 설계 rev1 이 결론을 내지 못한 두 지점은 코드를 읽으면 답이 나온다. 이 조사 결과가 나와야 사용자 결정 1번(전투 중 종료 정책)과 W2 해법을 확정할 수 있다.

## 허용과 금지

- 허용: 저장소 읽기, `git show`·`git log` 조회, 레인 가드를 준수한 읽기 전용 헤드리스 진단(필요할 때만).
- 금지: **모든 `.gd` 편집**, 브랜치 생성, 커밋, 스테이징, 착지, 푸시, 사용자 프로세스 종료, 창 실행.
- 출력: `docs/tower_run_autosave_resume_prereq_audit_report.md` **한 파일만** 추가한다.
- 불씨 rev2(`f872db908`)는 HEAD 미착지다. 이 조사는 읽기 전용이므로 불씨 착지를 기다리지 않는다.

## ★워킹 트리가 HEAD 보다 앞서 있다

현재 트리에는 불씨 WIP 이 섞여 있다. `tower_ascent_run_state.gd` 는 트리가 v11, **HEAD 는 v10** 이다.

조사는 **워킹 트리 기준**으로 하되, 인용하는 모든 파일·줄에 대해 `git show cf8de2011:<path>` 로 **HEAD 에도 같은 코드가 있는지 표기하라.** 트리에만 있는 코드를 HEAD 기준 설계 근거로 쓰면 나중에 격리 후보 트리에서 파싱 오류가 난다.

---

## Q1 — `_prepared` 계약: 보상 카드 게이트를 분리할 수 있는가

### 배경

전투 승리 후 보상 카드 UI 가 뜨는 동안 Tower 는 아직 노드 결의를 확정하지 않았다. 그래서 그 구간(설계 rev1 의 **W1**)에는 저장 가능한 스냅샷이 없다. 플레이어가 카드를 고민하는 분 단위 창에서 강제종료하면 이긴 전투가 통째로 날아간다.

rev1 §5.3 의 B안은 `_complete_prepared_combat_resolution()` 을 카드 UI **앞으로** 옮겨 노드 완료를 먼저 확정하는 것이다. 그러면 카드 선택이 저장 가능 경계 뒤에 놓인다. 플레이어에게 보이는 변화는 없다.

**문제는 `_prepared` 다.** 관제탑 확인 기준:

| 위치 | 내용 |
|---|---|
| `tower_ascent_flow_runtime.gd:181` | `_complete_prepared_combat_resolution()` 호출 |
| 같은 파일 `:185-186` | 직후 `_prepared = false`, `_prepared_resolution_id = ""` |
| `tower_ascent_flow_economy_progress.gd:200` | `apply_reward_pick_purchase` 가 `not _prepared` 이면 `reward_pick_unprepared` 로 거절 |
| 같은 파일 `:278` | 업그레이드 경로 동일 게이트 |
| 같은 파일 `:422` | `finalize_reward_pick` 동일 게이트 |
| 같은 파일 `:135` | `not _prepared or _prepared_resolution_id.is_empty()` |
| `tower_ascent_flow_map_progress.gd:491` | `get_reward_pick_context` 동일 게이트 |

즉 결의를 앞당기면 `_prepared` 가 먼저 꺼지고 **보상 카드 표면 전체가 죽는다.** 단순 순서 교환이 아니다.

### 요구

1. **`_prepared` / `_prepared_resolution_id` 의 생산 소비자를 전수하라.** 위 표는 관제탑의 1차 조사이며 완전하다고 보장하지 않는다. 읽기·쓰기·간접 참조를 모두 포함하고, 테스트와 디버그 경로는 별도 열로 구분하라.

2. **각 소비자가 `_prepared` 에서 실제로 무엇을 보장받는지 분류하라.** 최소 세 부류로 나뉠 것으로 본다. 다르면 다르다고 보고하라.
   - 보상 카드 표면이 열려 있다는 표시
   - `_prepared_resolution_id` 라는 **문자열 자원**을 쓰기 위한 전제
   - 새 런 지도 준비 완료(`flow_map_progress.gd:219`) 같은 **다른 의미**의 prepared

   같은 플래그가 서로 다른 의미로 쓰이고 있으면 그 자체가 결론이다.

3. **분리 가능성을 판정하라.** 보상 카드 게이트를 `_prepared` 에서 떼어 전용 토큰(예: 카드 선택 세션 id + 유효 플래그)으로 옮길 수 있는가. 옮긴다면 접촉 파일과 회귀 범위를 표로 내라.

4. **B안의 실제 비용을 내라.** `_complete_prepared_combat_resolution()` 을 앞당길 때:
   - 무엇이 노드 완료로 확정되는가(완료 노드·기본 보상·이력).
   - 그 시점에 `export_persistable_snapshot()` 이 비어 있지 않게 되는가. **이것이 B안의 성립 조건이다.**
   - 카드 구매가 그 뒤에 일어나면 `_capture_runtime_perk_build_state()` 부재(rev1 §4)와 겹쳐 어떤 순서 요구가 생기는가.
   - 이벤트 전투 경로(`tower_ascent_event_combat_lifecycle.gd:41-42`)도 같은 재배치가 필요한가.

5. **A안(승리 저널)과 비교하라.** 저널로 갈 때 필요한 최소 필드와, 카드 후보 재추첨을 막기 위해 저장해야 할 RNG 를 지목하라. 두 안의 접촉 파일 수와 회귀 범위를 같은 축으로 비교하라.

6. **판정을 하나 내라.** A·B 중 어느 쪽을 권고하는지, 또는 둘 다 부적합하고 제3안이 있는지. 근거는 파일·줄이다.

### 하지 말 것

- 어느 쪽도 구현하지 마라. 이 조사는 판정까지다.
- 사용자 결정 1번(전투 중 종료 정책)을 대신 확정하지 마라. B안이 가능하다는 결론이 정책 ①을 자동 승인하지 않는다.

---

## Q2 — ROUTE_AIM 진입은 권위 RNG 를 두 번 굴린다

### 배경

설계 rev1 §5.2 는 승리 후 저장 공백의 후반부(**W2**)를 "ROUTE_AIM 진입 시 1회 저장하고, 복원 때 조준을 처음부터 다시 한다"로 닫으려 했다.

**이 지시문을 쓰다가 관제탑이 반증을 찾았다.** `tower_ascent_flow_map_progress.gd:635` `_enter_route_aim()` 은 진입 과정에서 **권위 게임플레이 RNG 를 두 번 소진한다.**

| 줄 | 내용 |
|---|---|
| `:647-650` | `TowerAscentRouteWindPolicy.roll_from_gameplay_state(_gameplay_rng_state)` — 바람 추첨, `_gameplay_rng_state` 전진 |
| `:651` | `_route_wind_roll_count += 1` |
| `:652-664` | `_route_pickup_state.begin(_gameplay_rng_state, ...)` — 픽업 배치 추첨, `_gameplay_rng_state` 재전진 |
| `:669` | `_route_serve_runtime.begin(...)` |

그리고 `export_snapshot()` 에는 **바람 모델도, 픽업 상태도, `_route_wind_roll_count` 도 없다.** `_gameplay_rng_state` 만 있다. `tower_ascent_route_pickup_state.gd` 에는 `begin()` 과 `clear_route()` 만 있고 **`export_state`/`restore_state` 가 아예 없다.**

따라서 진입 직후 상태를 저장하고 복원 때 `_enter_route_aim()` 을 다시 부르면, **이미 전진한 RNG 에서 바람과 픽업을 다시 굴린다.** 결과는 두 가지다. 재개할 때마다 바람과 픽업이 달라지고, 권위 RNG 가 경로 1회당 두 번씩 추가로 소진된다. rev1 §5.2 의 "재비행에서 다시 줍는다" 는 이 전제 위에서 성립하지 않는다.

### 요구

1. **위 반증을 검증하라.** 관제탑의 읽기가 맞는지, `_gameplay_rng_state` 가 실제로 권위 스트림인지(연출용 분리 RNG 와의 경계 포함) 확인하라. `_route_pickup_feedback_state`·`_route_arrival_flash_state` 가 읽기 전용 스냅샷을 쓴다는 주석(`:665-668`)의 실제 여부도 확인하라.

2. **두 후보를 평가하라.**

   | 안 | 내용 | 확인할 것 |
   |---|---|---|
   | **가. 사전 RNG 저장** | 바람·픽업 추첨 **직전**의 `_gameplay_rng_state` 를 저장하고, 복원 시 `_enter_route_aim()` 재호출로 **동일한 추첨을 재생** | 재생이 결정론적인가. `_route_pickup_state.build_active_candidates(_active_registry, _active_owner)` 가 복원된 빌드에서 동일 후보를 내는가. `_route_wind_roll_count` 유실이 무엇에 영향을 주는가 |
   | **나. 상태 직렬화** | 바람 모델과 픽업 상태를 스냅샷에 넣고 복원 시 **재추첨 없이 설치** | `_route_pickup_state` 에 export/restore 를 신설하는 비용. 픽업의 획득 여부까지 담아야 하는가 |

3. **권고안을 하나 내라.** 근거는 결정론과 접촉 범위다.

4. **소비 자원을 확인하라.** ROUTE_AIM 진입 또는 발사가 **불씨·기회 보석·1회성 권리**를 소비하는가. `tower_ascent_route_serve_runtime.gd:59` `begin()` 은 `_serve_attempt_count = 0` 으로 리셋하는 것으로 보이나, 그 뒤 발사 경로에서 소비가 있는지 전수하라. 소비가 있으면 재비행이 이중 소비가 되므로 소비 receipt 를 저장 대상에 넣어야 한다.

5. **픽업 획득의 재현 안전성을 판정하라.** 중단된 비행에서 이미 주운 골드·무혼·`claimed_decoration_ids` 가 재비행에서 다시 획득될 때, 그것이 **재시도인가 중복 지급인가.** `claimed_decoration_ids` 처럼 id 로 멱등한 것과 골드처럼 가산인 것을 구분하라.

6. **`_route_wind_roll_count` 의 소비자를 지목하라.** `flow_map_progress.gd:720` 게터가 있는데 실제로 무엇이 읽는가. 스냅샷에 없어도 되는지 판정하라.

### 하지 말 것

- 어느 안도 구현하지 마라.
- 관제탑의 반증이 틀렸으면 **틀렸다고 하라.** rev1 §5.2 를 방어할 이유가 없다.

---

## 보고 형식 (`docs/tower_run_autosave_resume_prereq_audit_report.md`)

1. **Q1 소비자 전수 표** — 위치, 읽기/쓰기, 보장받는 의미의 분류, HEAD 존재 여부.
2. **Q1 판정** — 게이트 분리 가능 여부, A·B 비교 표, 권고안 1개와 근거.
3. **Q2 반증 검증** — 관제탑 읽기의 참/거짓, 근거 줄.
4. **Q2 판정** — 가·나 비교, 권고안 1개, 소비 자원 전수 결과, 픽업 재현 안전성 판정, `_route_wind_roll_count` 처분.
5. **rev1 수정 요구** — 이 조사로 rev1 의 어느 문장이 틀렸는지 지목하라. §5.2 는 이미 관제탑이 흔들었으니 나머지도 같은 눈으로 보라.
6. **조사 중 발견한 별건** 1건 이상, 없으면 "없음" 과 근거.

인용하는 모든 줄에 HEAD 존재 여부를 표기한다. 읽기 전용 조사이므로 스모크 GREEN 을 주장하지 않는다.
