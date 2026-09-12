# DC-1 — 이중 촉매(`dual_catalyst`) 효과 교체: "모든 무혼 소모 활동 비용이 1 감소합니다" (Codex 지시문, 2026-09-13)

기준선: 본 트리 `fe6391ebe` 이후 최신 HEAD. **격리 워크트리·격리 브랜치에서 작업하고
커밋해 SHA 를 보고하라. 본 트리(`D:/main/bosspong`) 편집·통합·푸시 금지. 착지는 관제탑.**

## 사용자 결정 (2026-09-13, 원문)

> 이중 촉매 능력치를 다음과 같이 바꿔줘 "모든 무혼소모 활동 비용이 1 감소합니다".
> 모든 무혼 소모의 비용에서 1을 감소시키는 효과. 예를 들어 무공 업그레이드 같은 경우
> 처음에는 무혼 3인데 2로 감소하고, 수련장에서도 처음엔 수련비용이 무혼 1, 무혼 2
> 이런 식인데 무혼 0, 무혼 1 이런 식으로 바뀜.

즉 **기존 "다음 합일 발현 확률 +15%p" 토큰 효과는 폐기**하고, 보유 중인 동안 런 안의
**모든 무혼 지출 비용을 1 깎는 상시 패시브**로 바꾼다. 희귀 등급·아이콘·획득 경로(합일
발현 희귀 풀)는 그대로.

## ★현행 구조 (관제탑 실측 — 재조사 금지)

### 폐기 대상: +15%p 토큰 기계

| 파일 | 현행 |
| --- | --- |
| `godot/scripts/characters/perk_fusion_outcome_rules.gd:20,30-41` | `DUAL_CATALYST_BYPRODUCT_BONUS_PERCENT := 15.0`; `build_outcome_weights(dual_catalyst_armed, ...)` 가 성공 20→5 / 발현 70→85 로 이동. `build_final_outcome_weights` 도 같은 인자 |
| `godot/scripts/characters/perk_fusion_result_builder.gd:34-35,44-46,66-71` | `dual_catalyst_armed` 컨텍스트 → `dual_catalyst_consumed`(풀 비어있지 않을 때만) → `token_consumption.dual_catalyst`·`dual_catalyst_consumed` 결과 필드 |
| `godot/scripts/characters/perk_fusion_state.gd:43,51,66,81,89-90,302,547-553` | `_next_fusion_dual_catalyst` 장전/소비 bool, 스냅샷 키 `next_fusion_dual_catalyst`, `is_dual_catalyst_armed()`, 컨텍스트 `dual_catalyst_armed`, `_apply_token_transaction` 의 장전/소비 |
| `godot/scripts/characters/runtime_perk_fusion_runtime_state.gd:345` | 컨텍스트 `dual_catalyst_armed` 전달 |
| `godot/scripts/characters/runtime_perk_display_projection_state.gd:211,226` | 합일 화면 확률 표시가 `dual_catalyst_armed` 를 읽어 85% 를 미리 보여줌 |
| `godot/scripts/tower_ascent/tower_combat_owner_checkpoint.gd:17` | 자동저장 체크포인트 필드 매니페스트에 `_next_fusion_dual_catalyst` 등재 |
| 씰 | `tests/perk_fusion_dowsing_goggles_bonus_smoke.gd:509 _verify_total_chance_dual_catalyst_and_pool_folding`, `tests/perk_fusion_result_builder_smoke.gd`, `tests/perk_fusion_state_smoke.gd`, `tests/runtime_perk_fusion_modal_integration_smoke.gd:393`, `tests/tower_ascent_taiji_elder_node_smoke.gd:828`·`tests/tower_reward_runtime_mutations_smoke.gd:790`(스냅샷 키 대조) |

### 유지 대상: 카탈로그·표기·아이콘

- `perk_fusion_byproduct_catalog.gd:48` `{"name": "이중 촉매", "detail": ..., "rarity": "rare", "runtime_enabled": true}` — detail 만 교체.
- `perk_fusion_localization.gd:171,177,191,208` KO/EN 이름·짧은 설명, `perk_fusion_localization_data.gd:409-425(이름)·439-507(짧은 설명)` ZH/JA/ES/PT/RU.
- `perk_fusion_result_builder.gd:14 RARE_BYPRODUCT_IDS`, `perk_fusion_byproduct_catalog.gd:16` 풀 등재, `runtime_perk_icon_renderer.gd:157,214,242` 아이콘 — 무변.
- 보유 판정 표면: `runtime_perk_state.has_perk_fusion_byproduct(id)` / `get_perk_fusion_owned_byproduct_ids()` (`runtime_perk_state.gd:436-449`). 상승무공은 런 범위·보유 시 풀에서 전역 제외되므로 한 런에 1회 획득.

### 무혼 지출 경로 전수 (표시·가부·거래 3점이 각 사이트에 따로 있다)

거래 관문은 `TowerAscentRunState.can_afford / apply_economy_transaction`
(`tower_ascent_run_state.gd:292-333`) 과 그것을 감싸는
`tower_ascent_node_action_transaction.gd apply_once(resolution_id, costs, ...)`. 그러나 **표시
금액·"listed" 가부 판정은 각 사이트가 지역 `cost` 로 따로 계산**하므로 run_state 한 곳에서
깎으면 카드/모달에 적힌 숫자와 실제 차감이 갈라진다. 선례는 두 개:

- 보물지도 합일 감액 레인: `tower_reward_pick_state.gd:1732 _get_effective_reward_pick_cost` →
  `runtime_perk_state.get_downtown_treasure_map_fusion_muhon_cost(base)` (표시·가부·거래가
  같은 함수를 지난다). **이 형태를 따른다.**
- 삼재개문 무혼 면제: `tower_ascent_flow_economy_progress.gd:404-460 _preview/_commit_samjaegaemun_muhon_waiver`
  (`runtime_perk_muhon_waiver_policy.gd`, `normalized_cost <= 0` 이면 롤 없음). 감액 **뒤에** 적용된다.

| # | 활동 | 파일:라인 | 기본 비용 | 감액 후 |
| --- | --- | --- | --- | --- |
| 1 | 무공 업그레이드 | `tower_reward_pick_state.gd:40-41,676,836-837,877` `UPGRADE_BASE_COST 3 + n` | 3,4,5… | 2,3,4… |
| 2 | 보상 카드 구매 (무공 2·활주증폭 3·합일 3·새로고침 1·가방확장 2·초식 4) | `tower_reward_pick_offer_builder.gd:36-42,222,321`, `tower_reward_pick_state.gd:1268(교체),1383(_purchase),1688(disabled 사유),1732(_get_effective_reward_pick_cost)`; 거래 `tower_ascent_flow_economy_progress.gd:245-320 apply_reward_pick_purchase`·`322- apply_reward_pick_upgrade` | 위 | 각 -1, 합일은 보물지도 감액과 **합산, 바닥 0** |
| 3 | 수련장 능력치 수련 | `tower_ascent_flow_economy_progress.gd:1062-1100 _get_current_training_cost` (`TEMP_PHASE_C_TRAINING_STAT_BASE_COST 1 + 성공수`), 표시 `1133-1210 _build_training_action`(`cost_muhon`), 거래 `1335-1350`·`1429-1460` | 1,2,3… | 0,1,2… |
| 4 | 수련장 무공 수련 | `tower_ascent_tuning.gd:272 TEMP_PHASE_C_TRAINING_MUGONG_COST 2` — 사용처를 grep 으로 확정하고 같은 헬퍼로 | 2 | 1 |
| 5 | 수호령 샘 기도 | `tower_ascent_guardian_spring_node.gd:612-640 _build_prayer_action` (`count * TEMP_SPRING_PRAYER_COST_STEP(2)`), 거래 `~290-310` | 0,2,4… | 0,1,3… |
| 6 | 수호령 샘 강화 | `tower_ascent_guardian_spring_node.gd:939-990`, `tower_ascent_tuning.gd:288 guardian_spring_enhance_cost` | 기본+n | -1 |
| 7 | 타락승 초식 습득 | `tower_ascent_fallen_monk_node.gd:186,199,300,322,432-458` `CHOSIK_SELECTION_MUHON_COST 4` | 4 | 3 |
| 8 | 스크립트 이벤트 비용 표기 | `tower_ascent_scripted_event_node.gd:724-740 _cost_text` — 현재 카탈로그에 `"muhon": N>0` 비용이 있는지 grep 으로 확정. 있으면 같은 헬퍼, 없으면 헬퍼 경유만 하고 씰 대상 제외 |
| 9 | `cost_muhon` 발행자 전수 | `grep -rn cost_muhon godot/scripts --include=*.gd` — 위 표 밖 발행자가 나오면(캠프파이어 렌더러 `tower_ascent_flow_renderer.gd:8281` 의 공급원 등) 보고서에 적고 같은 규칙 적용 |

표시 0 처리: 수호령 샘은 `cost == 0` 이면 `KEY_COST_FREE`(`tower_ascent_guardian_spring_node.gd:624-631`),
노드 모달 공용 정규화 `tower_ascent_node_modal_state.gd:2595-2620 normalize_node_choice_cost_text` 는
`{amount: 0}` 문구를 빈 문자열로 접는다. 카드 글리프 `muhon_cost_glyph.gd` 는 `> 0` 일 때만 그린다.
**감액으로 0 이 된 비용은 이 기존 "무료" 표기 경로를 그대로 타야 한다** — 새 문구 금지.

## 구현 계약

### A. 단일 권위 모듈 (GRT-054: 수치는 한 곳)

`godot/scripts/characters/perk_fusion_muhon_cost_policy.gd` (RefCounted, static):

```
const BYPRODUCT_ID := "dual_catalyst"
const MUHON_COST_REDUCTION_PER_OWNED := 1
static func get_reduction(owned_byproduct_ids: Array) -> int
static func apply(base_cost: int, owned_byproduct_ids: Array) -> int   # maxi(0, base - reduction)
```

런타임 표면 (`runtime_perk_state.gd`, 기존 `get_downtown_treasure_map_fusion_muhon_cost` 옆):

```
func get_perk_fusion_muhon_cost_reduction() -> int
func get_effective_muhon_cost(base_cost: int) -> int
```

플로우 소유자 `tower_ascent_flow_economy_progress.gd` 에 `_get_effective_muhon_cost(base)` 를
두고 표 1~9 의 **표시·listed 가부·거래 비용이 전부 이 한 함수를 지나게** 한다. 노드 모듈
(수호령 샘·타락승·스크립트 이벤트)은 이미 `owner`/`run_state` 를 받으므로 owner 경유로 같은
함수를 호출한다(`has_method` 가드 시 GRT-048: 가드 안의 호출 arity 를 씰이 직접 관통).

### B. 적용 순서와 합산

`effective = 삼재개문_면제( maxi(0, base - 보물지도_감액(합일만) - 이중촉매_감액) )`

- 보물지도 합일 감액과 이중 촉매는 합산, 바닥 0. 이중 촉매 단독으로도 바닥 0.
- 삼재개문 면제는 감액 뒤 값이 `> 0` 일 때만 롤(기존 `normalized_cost <= 0` 분기 그대로).
  0 이면 영수증 `waived=false`·알림 없음.
- 거래 기록(`_reward_pick_history`·`_training_history` 등)의 `base_cost` 는 **감액 전 목록가**,
  `cost` 는 실제 차감액으로 유지하고 `muhon_cost_reduction: int` 필드를 추가한다.
- 가부(`enabled`/`disabled_reason`/`shortfall`)는 감액 후 비용 기준. 무혼 0 보유 + 비용 1→0 이면
  버튼이 켜져야 한다(수련장 첫 수련의 핵심 사례).

### C. +15%p 토큰 기계 제거

- `perk_fusion_outcome_rules.gd`: `DUAL_CATALYST_BYPRODUCT_BONUS_PERCENT`·`dual_catalyst_armed`
  인자 제거. 가중은 항상 20/10/70(빈 풀 90/10/0). `build_outcome_weights(byproduct_count_shift_percent, max_byproduct_count)` 로 시그니처 정리하고 호출자 전수 갱신.
- `perk_fusion_result_builder.gd`: `dual_catalyst_armed/consumed` 및 `token_consumption.dual_catalyst`,
  `dual_catalyst_consumed` 결과 필드 제거. `core_stabilize` 토큰 레인은 무변.
- `perk_fusion_state.gd`: `_next_fusion_dual_catalyst`, `is_dual_catalyst_armed`, 컨텍스트
  `dual_catalyst_armed`, `_apply_token_transaction` 의 dual_catalyst 분기 제거. 스냅샷 복원은
  구 세이브의 `next_fusion_dual_catalyst` 키를 **무시**(에러·경고 없이).
- `runtime_perk_fusion_runtime_state.gd:345`, `runtime_perk_display_projection_state.gd:211-226`
  의 전달·표시 분기 제거.
- `tower_combat_owner_checkpoint.gd:17` 매니페스트에서 `_next_fusion_dual_catalyst` 제거
  (자동저장 씰이 필드 목록을 대조하므로 락스텝).

### D. 문구 (7개 언어 동기화)

- 카탈로그 detail(KO): `모든 무혼 소모 활동의 비용이 1 감소합니다.`
- 짧은 설명(KO, `perk_fusion_localization.gd:191`): `모든 무혼 소모 비용 -1`
- EN detail/short: `Every activity that spends Martial Souls costs 1 less.` / `All Martial Soul costs -1`
- ZH/JA/ES/PT/RU 는 기존 `dual_catalyst` 항목(이름은 유지)의 짧은 설명만 같은 뜻으로 교체.
  무혼의 기존 번역어(`KEY_COST_MUHON`: 武魂 / 武魂 / Almas marciales / Almas marciais / Боевой дух)를 그대로 쓴다.
- 이름(이중 촉매 / Dual Catalyst / 双重催化剂 / 二重触媒 / Catalizador doble / Catalisador duplo / Двойной катализатор) 무변.
- 한국어 카피에 엠대시 금지, 존댓말.
- `docs/perk_fusion_system_plan.md:178` 표 행을 새 효과로 갱신. `docs/feedback12_dowsing_goggles_redesign_codex_handoff.md` 는 역사 기록이므로 손대지 않는다.

### E. 씰 (CI `.github/workflows/godot-ci.yml` · `godot/tools/run_pre_push_checks.ps1` 락스텝)

신설 `godot/tests/perk_fusion_dual_catalyst_muhon_cost_smoke.gd` — 실제 소유자 경로로:

1. 정책 모듈 단독: `apply(3, ["dual_catalyst"]) == 2`, `apply(1, [...]) == 0`, `apply(0, [...]) == 0`, 미보유 `apply(3, []) == 3`.
2. 보상 카드: 보유 시 업그레이드 3→2(구매 1회 후 4→3), 무공 2→1, 초식 4→3, 합일 3 + 보물지도 감액 합산 바닥 0. 실제 `apply_reward_pick_purchase`/`apply_reward_pick_upgrade` 거래 후 `_muhon` 차감이 감액 후 값과 같고 기록 `base_cost/cost/muhon_cost_reduction` 이 맞다.
3. 수련장: 보유 시 첫 수련 비용 0 → 무혼 0 보유 상태에서 `enabled=true`·거래 성공·차감 0, 두 번째 1. 삼재개문 보유 상태에서 비용 0 이면 면제 롤이 일어나지 않는다(`_muhon_waiver_policy` 스냅샷 롤 수 불변).
4. 수호령 샘 기도·강화, 타락승 초식: 액션 `cost_muhon`·`cost_text`·`enabled` 가 감액 후 값. 0 이면 `KEY_COST_FREE`/빈 문구 경로.
5. **역방향**: 미보유 런에서 위 전부 기본값 그대로(감액 0). `dual_catalyst` 를 획득하는 합일 레코드 적용 직후 다음 목록가가 즉시 -1.
6. 확률 표: 보유 여부와 무관하게 `build_final_outcome_weights(false)` == 20/10/70, 결과에 `dual_catalyst_consumed` 키 없음.
7. 구 스냅샷 `{"next_fusion_dual_catalyst": true}` 복원이 조용히 무시된다.
8. 공허 GREEN 반증: 정책 상수를 임시 0 으로 토글(`DC_REDUCTION_OVERRIDE=0` 환경변수 등 **씰 전용 옵트인**)하면 2·3·4 가 RED 임을 러너 출력으로 남긴다. 옵트인 씰만 GREEN 인 채 제품 조건이 공허해지지 않도록 기본 실행은 env 없이 제품 경로.

기존 씰 갱신: `perk_fusion_dowsing_goggles_bonus_smoke.gd:509`(이중 촉매 절 삭제·풀 폴딩 절 유지),
`perk_fusion_result_builder_smoke.gd`, `perk_fusion_state_smoke.gd`, `runtime_perk_fusion_modal_integration_smoke.gd:393`,
`perk_fusion_byproduct_catalog_smoke.gd`(detail 문구), `tower_ascent_taiji_elder_node_smoke.gd:828`·`tower_reward_runtime_mutations_smoke.gd:790`(스냅샷 키 제거),
자동저장 체크포인트 씰(매니페스트 변경분), `feedback19_cd2_rare_ascension_icon_wiring_smoke.gd`(아이콘 무변 — 통과 확인만).

### F. 게이트

- 신설·갱신 씰 전부 래퍼 종료줄과 함께 PASS. 반증(8) RED 출력 첨부.
- `godot/` 에서 `./tools/run_headless_load_check.ps1`, 접촉 `.gd` 에 `./tools/run_warning_scan.ps1 -Paths ...` 경고 0, `git diff --check`.
- 실창 캡처 2020x1246 Vulkan, `content_scale` DISABLED: (a) 보상 카드 화면에서 업그레이드 비용 글리프 2, (b) 수련장 첫 수련 "무료"/비용 없음 표기, (c) 미보유 대조 캡처 1장. `docs/qa_evidence/dual_catalyst_muhon_cost_20260913/`.
- 보고서 `docs/dual_catalyst_muhon_cost_reduction_codex_report_2026_09_13.md`: 격리 브랜치 SHA, 표 9 의 `cost_muhon` 발행자 전수 결과, 표 4·8 의 grep 확정, 씰 결과 표, 캡처 목록, 락스텝 diff.

## 금지

- 본 트리 편집·통합·푸시. 격리 브랜치 커밋 후 SHA 보고.
- run_state.can_afford 한 곳에만 감액을 넣고 표시는 그대로 두는 반쪽 착지(표시 3 · 차감 2 갈림).
- 새 "무료" 문구 신설. 기존 `KEY_COST_FREE`/0 접기 경로만.
- 이중 촉매 이름·희귀 등급·아이콘·획득 경로 변경. `core_stabilize` 토큰 레인 변경.
- 헤드리스 `--import` (에디터 열려 있음). 라이브 로그 재사용.
