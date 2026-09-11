# 지시문 피드백24 배치 A — 수치·규칙 7건: 강자의 여유 개명·비용 사다리 / 수련장 +50%·비용 1/2/3 / 비각축기 / 수호령 회복 비율제 / 팔자윷 회수 / 클리어 무혼 = 상대 불씨 (Codex)

발행: 관제탑 2026-09-11. 원문: `피드백24.hwpx` 2·4·9·15·16·18·19(값만). 참조 `D:/tmp/fb24_ref/image{2,6,11,12}.png`,
색인 `docs/feedback24_review_and_batch_index.md`.
기준 HEAD: 발행 커밋 이후 최신 HEAD. 격리 워크트리 신규 `codex/fb24-a-numbers-20260911`.
**금지**: 본 트리 편집·통합·푸시. 자기 브랜치에 **커밋** 후 보고. 완전 체크아웃 + 형제 트리 임포트 캐시 씨딩.

## A1 — 승자의 여유 → 강자의 여유 (원문 2)

관제탑 확정: `scripts/tower_ascent/ember_localization.gd:7-13 COPY[*][2]`. 소비처 `tower_reward_pick_offer_builder.gd:171 name`.
문서 `docs/ember_run_life_design.md` 외 4 문서에도 옛 이름이 있다(문서는 정본 표기만 갱신, 사고 기록은 그대로).

지시: 7로케일 동기 교체 — ko `강자의 여유` · en `Respite of the Strong` · zh `强者余裕` · ja `強者の余裕` · es `Respiro del fuerte` ·
pt-BR `Respiro do forte` · ru `Передышка сильного`. `rg "승자의 여유|Victor's Respite|胜者余裕|勝者の余裕|Respiro del vencedor|Respiro do vencedor|Передышка победителя" godot`
= 0건(로케일 씰 역방향: ko 만 바꾸고 en 을 남긴 사본에서 RED).

## A2 — 강자의 여유 무혼 비용 1 → 2 → 3 … (원문 4)

관제탑 확정: `tower_reward_pick_offer_builder.gd:168-175` 가 `_append_choice(..., 2, "ember_capacity")` 로 비용 **리터럴 2** 를 넣는다.
구매 횟수는 `tower_ascent_run_state.gd:12 ember_card_purchases`(0~`EMBER_CARD_LIMIT` 5, 세이브 `:220`, 복원 `:474`).
결제는 `tower_ascent_flow_economy_progress.gd:231-246`(`reward_pick_cost` 를 `can_afford` 로 검사 후 `grant_ember_card`).

지시:
1. 비용 = `1 + run_state.ember_card_purchases`(1,2,3,4,5). 빌더 `context` 에 `ember_card_purchases` 를 실어(`tower_ascent_flow_map_progress.gd:502`
   `ember_card_available` 옆) 빌더가 계산한다. 리터럴 2 제거. 카드 하단 "무혼 N" 표기·툴팁·결제·삼재개문 면제 프리뷰(`_preview_samjaegaemun_muhon_waiver`)
   모두 같은 값을 읽음을 확인.
2. 씰: `ember_run_life_rules_smoke.gd:178-215 / :328` 의 리터럴 2 고정 단언을 사다리 단언으로(구매 0→비용 1, 1→2, …, 4→5, 5회째 오퍼 부재).
   역방향: 빌더에 리터럴 2 를 되돌린 사본에서 구매 1 후 비용 2≠3 RED. 세이브 왕복(구매 2 저장→복원→비용 3).
3. 캡처 1장(구매 1회 후 재오퍼 카드 하단 "무혼 2").

## A3 — 수련장 능력치 +50%, 비용 1회 1 / 2회 2 / 3회 3 (원문 9)

관제탑 확정:
- 능력치: `scripts/characters/physique_training_catalog.gd:46-125 DATA[*].amount` — 회기보 4 · 수세결 6 · 비천보 3 · 유운보 3 · 철심공 5 ·
  철산공 2 · 태허심법 30 · 격기심법 7 · 순환결 7 · 조식심법 3 · 수납술 1(칸). "판정 성공 시 최대 N%" 는 amount 파생(×1.5, image6).
- 비용: `tower_ascent_tuning.gd:271-272 TEMP_PHASE_C_TRAINING_STAT_BASE_COST 1 / …_COST_STEP_SUCCESSES 2` →
  `tower_ascent_flow_economy_progress.gd:1051-1059 _get_current_training_cost = BASE + floor(성공수/STEP)` (현 1,1,2,2,3,3…).
  무공 수련 비용 `TEMP_PHASE_C_TRAINING_MUGONG_COST 2` 는 원문 언급 없음 → 유지.

지시:
1. amount ×1.5: 회기보 6 · 수세결 9 · 비천보 4.5 · 유운보 4.5 · 철심공 7.5 · 철산공 3 · 태허심법 45 · 격기심법 10.5 · 순환결 10.5 ·
   조식심법 4.5. 수납술 1 유지(칸 수). 실효 천장(`effective_ceiling`)·포화 판정·표시/적용 패리티(`physique_training_display_apply_parity_smoke`)
   가 소수 amount 에서 깨지지 않는지 확인(표시 포맷 `_format_number` 가 4.5 를 "4.5" 로 내는지).
2. 비용 사다리: `STEP_SUCCESSES 2 → 1`(= 1,2,3,4…). 상수 이름의 의미가 유지되므로 개명 불필요.
3. 씰: `physique_training_category_smoke.gd:55` 등 amount 리터럴 갱신, 비용 사다리 씰(성공 0→1, 1→2, 2→3) 신설 또는 기존 갱신.
   역방향: STEP 2 복귀 시 2회째 비용 1≠2 RED. 7로케일 문구는 수치 파생이라 신규 문자열 없음 예상 — 있으면 동기.
4. 캡처 1장(수련장 카드 4장 "N 무혼"·능력치 문구).

## A4 — 비각축기 짧은 활주 타격 기력 50 / 100 / 170% (원문 15)

관제탑 확정: `runtime_perk_progression.gd:256 "knee_pads": _converted_lane([18.0, 41.0, 70.0], 12.5)`, 카탈로그 문구
`runtime_perk_catalog.gd:934-936`, 오버플로 포맷 `runtime_perk_overflow_descriptions.gd:129`, 런타임 `mythic_item_knee_pads_runtime.gd:22-25`(clamp 500).

지시: `[50.0, 100.0, 170.0]`, 오버플로 스텝 12.5 → **35**(마지막 구간 70 의 절반; 관제탑 제안값, 사용자 조정 가능 표기).
카탈로그 문구 3줄 갱신. 씰 `knee_pads_port_smoke.gd`·`perk_conversion_catalog_smoke.gd` 의 18/41/70 리터럴 갱신, 역방향 RED 1레그.
7로케일: 문구가 "짧은 활주 타격 기력 +N%" 파생이면 신규 없음.

## A5 — 수호령 생명력 충전: 비율제 + 30% 빠르게 (원문 16)

관제탑 확정: `scripts/lingpet/lingpet_duration_state.gd:26-27 DRAIN_PER_SECOND 1.0 / REST_RECOVERY_RATIO 1/3`,
`advance_pool :178-184` — 몸속(비소환) 회복 = 초당 **절대 1/3 초**. 최대치가 35~60(강화)·샘터 100~200 이면 완충 시간이 105~600초로
갈라진다. 사용자: "비율 충전 — 생명력 수치와 무관하게 충전 속도는 같아야 한다" + "지금보다 30% 빠르게".

지시:
1. 회복을 **최대치 비율**로: `_pool_current += _pool_max / REST_FULL_RECHARGE_SECONDS * rest_recovery_multiplier * delta`.
   `REST_FULL_RECHARGE_SECONDS` 기본 **100.0**(관제탑 산정: 초기 롤 평균 42.5 의 현행 완충 127.5 초 ÷ 1.3 ≈ 98 → 100. 상수 한 줄로
   사용자 조정 가능하게 두고 보고에 명시). `REST_RECOVERY_RATIO` 는 소비처가 없어지면 제거.
2. 소환 중 드레인(:172-177)·재소환 임계 30%·`rest_recovery_multiplier` 소비처(패시브/샘터 배율)는 불변.
3. 씰: `lingpet_duration_pool_owner_smoke.gd`·`feedback12_r5_soul_slot_state_contract_smoke.gd` 의 절대 회복 단언을 비율 단언으로 —
   max 35 와 max 200 이 같은 delta 후 같은 **비율**을 회복(역방향: 절대식 복귀 시 두 비율이 갈라져 RED). 100초에 0→max.
4. 캡처 불필요(수치). 보고에 max 35/50/60/150 각각의 완충 시간 표 첨부.

## A6 — 액티브 아이템 팔자윷(mystic_dice) 회수 (원문 18)

관제탑 확정: `mystic_dice` 참조 78파일(런타임 `runtime_perk_state.gd` 71건·전용 모듈 `runtime_perk_mystic_dice_runtime_state.gd`·
`mystic_dice_overlay_renderer.gd`·`mystic_dice_offer_planner.gd`·`mystic_dice_display_projection.gd`·씰 9종). 획득 경로: 카탈로그
`active_item_catalog.gd:55-93 CATALOG_ORDER/FIELD_SPAWN_ORDER`, 상점 가격표 `tower_ascent_tuning.gd:245`, 디버그 스폰 `active_item_debug_spawn_menu.gd:30/:421`,
태극노인 출처 판정 `tower_ascent_taiji_elder_node.gd:525`, 오퍼 정책 `is_mystic_dice` 3곳, 체크포인트 `tower_combat_owner_checkpoint.gd:18/:117`.
선례: `active_item_catalog.gd:51-53 LEGACY_DISABLED_ACQUISITION_NAMES {"strange_vial"}` → `build_item_by_name :98` 이 빈 사전 반환.

지시(2단계 중 **1단계만** 이 배치):
1. 획득 회수: `LEGACY_DISABLED_ACQUISITION_NAMES` 에 `mystic_dice` 추가, `FIELD_SPAWN_ORDER`·상점 가격표·디버그 스폰·보물지도/크레인/뽑기 풀
   (있으면 — `rg mystic_dice` 78건을 획득/표시/런타임/씰로 분류해 보고)에서 제거. 카탈로그 순서 배열(`CATALOG_ORDER`)은 호환 유지.
2. 세이브 정화: 기보유 `mystic_dice` 슬롯을 로드 시 제거(빈 슬롯), `_mystic_dice_runtime_state` 체크포인트 필드는 읽되 무시. 팔자윷 모달이
   열리는 경로(`begin_mystic_dice_active_item`)가 어떤 세이브에서도 닿지 않음을 씰로.
3. 런타임 모듈·렌더러·씰 파일 **삭제는 2단계**(별도 지시) — 이 배치에서는 삭제하지 않는다. 다만 획득 불가로 죽는 씰(`mystic_dice_*_smoke` 9종·
   `tower_shop_item_price_table_smoke`)은 "획득 불가" 단언으로 바꾸거나 CI 목록에서 내리고 보고(락스텝 유지).
4. 역방향: 회수 목록에서 제거한 사본에서 필드 스폰 후보에 다시 나타나면 RED.

## A7 — 전투 클리어 무혼 보상 = 상대 불씨 개수 (원문 19, 값만; 연출은 배치 E)

관제탑 확정: `tower_ascent_flow_economy_progress.gd:150-171` — 불씨 모드면 `amount = _ember_battle_state.get_clear_bonus()`
(`ember_run_life_state.gd:86-101` 실점 기준 1~5 티어). 상대 불씨 = `ember_run_life_state.boss_max`(= `score.get_win_goal()` = 노드
`boss_ember`, `tower_ascent_tuning.gd:10-19` 층별 2~7).

지시:
1. `amount = _ember_battle_state.boss_max`(승리 시 boss_current==0 이므로 "소모한 불씨" = boss_max). 비불씨 모드 GRT-054 식은 불변.
2. `get_clear_bonus`/`clear_bonus_for` 와 `entry_ember_max` 소비처를 정리(다른 소비처 없으면 제거), 씰 `ember_run_life_rules_smoke.gd:498-530 k 티어`
   를 "보상 = boss_max" 단언으로 교체. 역방향: 티어식 복귀 시 boss_max 5 노드 무실점 클리어 보상 5==5 가 우연히 GREEN 이 되지 않게
   boss_max 3·실점 2 케이스(티어 2 vs 신규 3)로 RED.
3. 승리 보상 화면 잔액 행(`build_tower_reward_balance_rows`)·기록 `victory_margin_reward_history.amount` 가 새 값을 싣는지 확인.
   연출 훅: E 배치가 읽을 수 있게 결과 record 에 `"boss_ember_total": boss_max` 를 함께 기록.

## 공통
표준 게이트 전체(접촉 .gd 경고 스캔 `-Paths`, headless load, `git diff --check`), CI/pre-push 락스텝, 7로케일 동기.
접촉 파일에 타 세션 WIP 가 있을 수 있다(`lingpet_duration_*`·`runtime_perk_state` 계열) — 최소 헝크. 세이브 스키마 변경 없음(팔자윷은 정화만).

## 보고
항목별 diff 요지, 씰 정/역 라인, 캡처(A2 1·A3 1), A5 완충 시간 표, A6 78건 분류표, 브랜치 tip SHA·접촉 경로.
