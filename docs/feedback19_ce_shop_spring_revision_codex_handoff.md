# 지시문 피드백19 CE 수정판 — 둘러보기 재진입 결함·층 씰 공백 (후보 6c4bb653b 반송)

발행: 2026-09-01 관제탑. 대상 후보:
`codex/feedback19-ce-shop-spring-20260901` tip `6c4bb653b` (기준선 700c8187d, 단일 커밋 15파일).
워크트리 `D:\codex_tmp\bosspong_feedback19_ce_700c8187`.
**착지 보류** — 아래 P1 3건을 후보 브랜치에 수정 커밋으로 얹어 재제출하라.
본 트리 편집·통합·푸시 금지. 리베이스 금지(착지 시 관제탑이 3-way 흡수).

## 통과 확인 (재작업 불요)

- **CE-2 는 완전히 깨끗하다.** 진범 지목이 정확했다 — `skip_unlock_reconcile` 은
  sticky 라(해제는 펫 id 변경 또는 pet_id=="" 뿐) 샘터 첫 픽이 켜 놓으면 그 런 내내
  남아, 이후 강화 해금이 부르는 `_apply_current_loadout` 이 reconciler 를 통째로
  건너뛴다. 해금이 로드아웃에 기록되는 유일한 경로가 그 reconciler 이므로 표시도
  발동도 안 됐다. 호출자 전수도 깨끗하다(생산 호출자는
  `grant_and_activate_tower_spring_guardian` 하나뿐, 나머지는 전부 디버그 경유).
  디버그 경로 회귀 없음, 첫 픽 no-op 유지 확인. **손대지 마라.**
- CE-1 **생산 코드**는 정확하다: 배율이 명명 상수 1곳(GRT-054), 층은 1-index 라
  1층 인상 0%가 실제로 성립, 표시·검증·차감이 모두 같은 `stock["price"]` 정수를
  소비해 반올림 어긋남 경로가 없고, 판매가는 `stock["price"]` 가 아니라 원가표
  (`get_shop_active_item_gold_price`)를 읽어 층 무관이다.
- CE-3 새 문구 `KEY_SPRING_BACK` 7로케일 등재 확인, 한국어 엠대시 없음.
- CI 두 목록 미변경으로 322/322 유지, 신규 파일 0건.

## CE-R1 — 둘러보기 재진입이 한 번만 동작한다 (P1·런타임 결함)

`godot/scripts/tower_ascent/tower_ascent_guardian_spring_node.gd:1115`

오퍼 유지를 위해 캐시 분기에서 `browse_sequence` 를 고정한 결과 **둘러보기 액션
ID 가 고정**되고, 거기서 파생되는 프로덕션 `resolution_id` 가 두 번째 재진입에서
이미 커밋된 값과 충돌한다. 그래서 **세 번째 둘러보기 클릭부터 `execute_action` 이
`already_committed` 로 조기 반환**하고, `accepted=true` 라 상태문구조차 뜨지 않는
완전한 무반응이 된다. 세이브/로드가 끼면 history 기반 재등록 때문에 더 일찍 터진다.

CE-3 의 목적 자체가 강화와 둘러보기를 오가는 것이므로, 두 번째 왕복에서 화면이
안 열리면 기능이 성립하지 않는다.

- 수리(택1, 근거 회신):
  - (a) 캐시 재진입에서도 **액션 ID 를 고유화**하되, 재진입 카운터를 **ID 에만**
    반영하고 **오퍼 생성 시드에는 반영하지 않는다**(오퍼 유지 계약 보존).
  - (b) 비용 0 인 브라우즈 열기를 **resolution 트랜잭션 밖으로** 뺀다.
- 씰: 현재 재진입 씰
  (`godot/tests/tower_guardian_spring_runtime_path_smoke.gd:633`)은 프로덕션
  `resolution_id` 파생을 우회하고 복귀 사이클을 1회만 돌려 이 결함을 GREEN 으로
  통과시킨다. **실제 입력 경로로 강화↔둘러보기 왕복을 최소 3회** 돌리고, 매번
  오퍼 화면이 열리며 오퍼 3개가 동일한지 단언하라. 세이브/로드 왕복 레그도 추가.

## CE-R2 — 층 결정이 층>1 에서 한 번도 씰되지 않는다 (P1·씰)

`godot/tests/tower_ascent_shop_node_smoke.gd:406`

새 단언이 기대값을 생산 `_current_shop_floor_number()` 와 **문자 그대로 같은 식**
으로 재유도한다(자기참조, GRT-040). 게다가 픽스처 상점은 구조적으로 항상 1층이라
배율이 항등원이 되어, 층별 단언들이 전부 기존 원가 단언으로 붕괴한다.

결과: 생산의 층 출처를 `revealed_floor` 로 바꾸거나 0-index 로 바꿔도 **322 스위트
전체가 GREEN** 이다. 유일한 리터럴 가격표(200/220/293)는 빌더를 리터럴 층으로 직접
호출해 `_current_shop_floor_number()` 를 완전히 우회한다. 역방향 레그
`FEEDBACK19_CE_REMOVE_SHOP_FLOOR_SCALING` 은 배율만 0으로 만들 뿐 층 출처를 보지 않는다.

- 수리: **층>1 상점에 실제로 도달하는 픽스처**를 만들어(또는 노드 층을 주입해)
  생산 경로 `_get_or_create_shop_inventory()` 를 관통한 가격이 층별 리터럴 표와
  일치하는지 단언하라. 기대값은 생산 수식 복제가 아니라 **리터럴**이어야 한다.
- 반증: 층 출처를 `revealed_floor` 로 바꾸면 RED 가 되는지 확인해 보고하라.

## CE-R3 — 판매가 층 무관이 1층에서만 단언된다 (P1·씰)

`godot/tests/tower_ascent_shop_node_smoke.gd:867`

드래그 판매 프리뷰와 실지급 단언이 쓰는 픽스처도 1층이라 `base == price` 다.
따라서 생산이 원가표 대신 `stock["price"] * 0.50` 을 읽도록 회귀해도 같은 수치가
나와 GREEN 이다. 지시문 "CE-1 씰: 층별 구매가 상승 + **판매가 불변**"의 후반부가
미충족이다. 층별 표 함수는 판매에 대해 `_expect` 가 0건이고 print 만 한다.

- 수리: **층 5 상점에서** 구매가 293 과 판매가 100(=원가 200 의 50%)이 동시에
  성립함을 단언하라. 인상된 구매가의 50%(=146)가 아님을 명시적으로 배제하라.

## 관찰 (권고·차단 아님)

1. `tower_ascent_shop_inventory.gd:24` INVENTORY_VERSION v5→v6 승격이 재고 RNG
   시드에 들어가 **미방문 상점 품목 구성을 전부 재굴림**한다. 정작 버전 자체는
   아무것도 게이트하지 않는다. 의도라면 회신하고, 아니라면 시드에서 빼라.
2. `tower_ascent_flow_economy_progress.gd:622` 폴백 층이 노드 층이 아니라 단조 증가
   최고수위(`get_revealed_floor()`)이고 이 분기는 어떤 테스트도 통과하지 않는다.
3. 환경변수 킬스위치 3종(`FEEDBACK19_CE_REMOVE_SHOP_FLOOR_SCALING`,
   `..._RESTORE_SPRING_UNLOCK_NOOP`, `..._RESTORE_SPRING_BROWSE_EXIT`)이 **생산 코드**에
   실려 출하된다. 이 저장소의 기존 반증 패턴이긴 하나, 그중
   `RESTORE_SPRING_BROWSE_EXIT` 는 플레이어 노출 문구를 되돌리는 스위치다.
   최소한 셋 다 실제로 스모크가 설정해 RED 를 만드는지 확인하라 —
   설정하는 곳이 없으면 버그 재도입 스위치만 남는다.
4. `tower_guardian_spring_runtime_path_smoke.gd:63` `SchemaGatedOwner.rejected_keys`
   가 기록만 되고 어떤 단언도 읽지 않는다(GRT-017 탐지기 반쪽).
5. 비주얼 QA 가 저장하는 `feedback19_ce_browse_back.png` 가
   `floor_5_elite_cards.png` 와 바이트 동일 사본이다. 내용은 맞으나 캡처 2장처럼
   보이니 실제 다른 프레임을 저장하라.

## 완료 기준

표준 게이트 전체 + 실창 캡처(층 5 상점 가격, 강화↔둘러보기 3회 왕복).
격리 후보에 수정 커밋을 얹어 tip 을 회신하라.
