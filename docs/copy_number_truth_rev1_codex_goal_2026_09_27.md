# G2 설명 숫자 rev1: 착지 보류 사유 3건 수리 (Codex `/goal` 지시문, 2026-09-27)

대상 브랜치: `codex/copy-number-truth-20260926`(현재 끝 `db17f0962`). 같은 브랜치에 이어서 커밋한다.
**본 트리(`D:/main/bosspong`) 편집·통합·푸시 금지. 격리 트리 `E:/codex_tmp/bosspong_copy_number_truth_20260926` 에서
커밋하고 SHA 를 보고하라. 착지는 관제탑.** 원 지시문 `docs/copy_number_truth_codex_goal_2026_09_26.md` 의 원칙
(문구를 수치에 맞춘다, 수치는 바꾸지 않는다, 모든 언어를 같이 고친다)은 그대로다.

## 관제탑 검수 결과 (2026-09-27 00:48~01:12)

검증 방법: HEAD `91053f325` 에 G2 파일 19개를 얹은 착지 후보 트리와 HEAD 트리를 각각 사설 프로젝트로 만들고,
G2 가 만진 스크립트를 참조하는 `*_smoke.gd` 245개를 둘 다 돌려 비교했다.

- 이미 통과로 본 것: 알려진 3건(혈영참 기력 150·축뢰심법·재장약 "최대치까지 한 번에") 수정, 천기보도 문구
  (`runtime_perk_progression.gd` 의 `TREASURE_MAP_MYTHIC_BONUS_PER_LEVEL := 1.50`, 상한 없는 레인이라 G2 판정이 맞다), 엠대시 0건.
- **월담야습은 되돌린다(사용자 결정 2026-09-27 01:30, "180 소모로 변경, 이게 최신 버전").** 최신 설계는 "잠입 진입 한 번에 기력 180 소모,
  참격·폭발 추가 소모 없음"이다. HEAD 의 설정값 180 과 옛 툴팁 문구가 이 설계이고, 그 런타임(`ACTIVATION_COST 180`)은 본 트리에
  미커밋으로 있어 관제탑이 따로 착지한다. HEAD 런타임의 160·100·60·150 은 옛 설계라 문구를 거기에 맞추면 안 된다.
- 후보 245개 중 58 RED. 그중 55개는 HEAD 에서도 같은 첫 오류로 RED 인 기존 실패다(아래 부록).
  `victory_loot_instant_perk_exclusion_smoke` 는 단독 재실행 시 양쪽 GREEN 이라 부하에 따른 흔들림이다.
- **G2 때문에 새로 생긴 RED 3건**이 착지 보류 사유다.

| 테스트 | HEAD | G2 후보 | 원인 |
|---|---|---|---|
| `treasure_map_fusion_cost_smoke` | GREEN | RED (6개 언어 전부) | `:468-474` 가 요약마다 `"150%"` 를 요구한다. G2 요약은 "188%/435%/750% … 이후 150 퍼센트포인트"라 `150%` 문자열이 없다 |
| `mugong_card_terms_tuning_smoke` | GREEN | RED (비한국어 행 11건) | `:77-78` 계약: 비한국어 gold_digger 행은 요약 대체문이고 `40%`·`80%`·`150%` 를 모두 담고 `15%` 는 없어야 한다. G2 가 비한국어 레벨별 행을 `StatsLocalization` 으로 레벨마다 생성하면서 계약이 깨졌다 |
| `mugong_card_copy_style_smoke` | RED (`item_recycle` 만) | RED (10개 항목) | 승인 문구 표와 글자 그대로 비교한다. G2 가 숫자를 고친 `dash_lightweight`·`dash_module_control`·`item_luck`·`downtown_treasure_map`·`combo_amplifier_chip`·`blade_amp` fine_print 와 `dark_blade`·`blade_amp`·`soldier_unlock_net_gun`·`soldier_unlock_bowling_trap` 본문이 표와 달라졌다 |

## 할 일

1. **승인 문구 표**(`mugong_card_copy_style_smoke`): 표의 각 항목에서 **G2 가 고친 숫자·수량 표현만** 새 값으로 바꾼다.
   승인된 문장 구조와 어휘는 유지한다. 바꾼 항목마다 감사표의 해당 행을 근거로 적는다. `item_recycle` 은 HEAD 에서도
   RED 인 기존 실패이니 고치지 말고 보고서에 기존 실패로 적는다.
2. **금화 요약 계약**(`mugong_card_terms_tuning_smoke`): 비한국어 gold_digger 행이 요약 대체문을 쓰는 기존 계약을 지킨다.
   레벨별 생성으로 바꾸는 것이 옳다고 판단하면 고치지 말고 "결정 필요"로 적고 계약을 그대로 둔다. 어느 쪽이든 이 테스트는 GREEN 이어야 한다.
   같은 방식으로 요약 대체 계약을 가진 다른 퍽이 있는지 찾아 함께 확인한다.
3. **천기보도 요약 테스트**(`treasure_map_fusion_cost_smoke`): `150%` 대신 고친 요약 형식(Lv.1/2/3 = 188%/435%/750%,
   이후 유효 경지마다 150 퍼센트포인트)을 검사하도록 바꾸고, -1·-3·무료 고정 검사는 유지한다.
4. **월담야습 변경 전부 되돌림**(위 사용자 결정): `smasher_skill_orb_tooltip_renderer.gd` 의 `wall_leap_raid` 세 줄을 HEAD 문구
   ("기력 180 소모", "추가 소모 없음 · 둔화 5초", "추가 소모 없음 · 기절 3초")로 되돌리고, `WallLeapRuntime` preload 와
   `_get_effective_skill_cost` 의 `wall_leap_raid` 분기를 지운다. `battle_ui_localization.gd` 에 G2 가 넣은 월담야습 세 번역 키,
   `copy_number_truth_smoke.gd` 의 월담야습 단언과 `WallLeap` preload, 시각 QA 도구의 월담야습 항목도 지운다. 감사표의 월담야습 행은
   "사용자 결정 2026-09-27: 진입 한 번 180 소모가 최신 설계, 런타임은 관제탑이 따로 착지"로 고친다. 월담야습 설정값과 런타임은 건드리지 않는다.
5. **넓은 회귀 비교**: G2 가 만진 스크립트를 `res://` 로 참조하는 `godot/tests/*_smoke.gd` 전부를 브랜치 끝과 기준선에서 돌려
   비교한다. 새 RED 0 이어야 한다. 한쪽만 RED 이면 단독 재실행으로 흔들림인지 가린다. 기존 RED 는 아래 부록 목록과 대조한다.

## 완료 조건 (전부 충족해야 끝)

1. 위 3개 테스트가 브랜치 끝에서 GREEN 이다(`mugong_card_copy_style_smoke` 는 `item_recycle` 한 건만 남는 것도 허용하되,
   그 경우 첫 오류가 `item_recycle` 인 래퍼 출력을 붙인다).
2. 넓은 회귀 비교 결과: 대상 수, 기준선 RED 목록, 브랜치 RED 목록, 새 RED 0 이 보고서에 있다.
3. 승인 문구 표에서 바꾼 항목마다 이전 값→새 값과 감사표 근거 행이 있다.
4. `copy_number_truth_smoke` GREEN 과 반증 RED 를 다시 보였다.
5. 만진 `.gd` 에 `run_warning_scan.ps1 -Paths` GREEN, `run_headless_load_check.ps1` GREEN, `git diff --check` 깨끗.
6. 브랜치 커밋 SHA 보고, 본 트리에 쓴 파일 0, 푸시 0.
7. 브랜치 전체 변경분(`8d21e065a..끝`)에 `WallLeapRuntime`·`ENTRY_COST`·`기력 160 이상` 문자열이 0건이고, `wall_leap_perk_acquisition_smoke` GREEN 이다.

## 부록: 관제탑 환경에서 HEAD 판도 RED 인 기존 실패 55개

active_item_dokkaebi_bundle_rebrand, active_item_tobyeokpae_rebrand, angel_blessing_catalog, boss_skill_card_trigger_marker_contract,
character_info_lingpet_duration_bar, character_info_overlay_prewarm, character_info_stat_source_attribution, character_selection_viper_start,
chosik_slot_full_swap_offer, commando_firearm_tooltip, commando_perk_catalog, commando_pistol_enhance, commando_skill_tooltip_preview,
commando_supply_drop_item_candidates, commando_ui_text_audit, common_mugong_collection_rebrand, common_mugong_dash_rebrand,
cooldown_floor_policy, dash_token_slot_cost, ember_round_presentation, feedback12_r6_laurel_leaf_projection, guardian_spirit_water,
item_alchemy_perk_port, lingpet_permanent_collection_surface, localization_coverage, mugong_card_copy_style(item_recycle),
mythic_perk_offer_chance, mythic_perk_ornament, peerless_mugong_rebrand, perk_conversion_acquisition_removal, perk_conversion_gate_batch2,
perk_conversion_offer_exposure, perk_fusion_confirm_readability, perk_fusion_display_consumer, perk_offer_owned_upgrade_priority,
perk_slot_limit, plaza_academy_menu, posture_correction_mugong_merge, revival_mugong_removal, runtime_perk_display_surface,
runtime_perk_progression_equivalence, smasher_default_chosik_swap_gate, smasher_void_phantom, soul_summon_art_egg_grant,
speedgear_mugong_removal, stutter_f_boot_split, tower_ascent_rest_node, tower_ascent_run_stats, tower_reward_pick,
tower_reward_pick_upgrade_rework, training_mastery_mugong, viper_emp_strike_port, viper_ignition_aura_port, yeonhwa_character_select,
yeonmyo_vision_bonghongwe (모두 `_smoke.gd`). 관제탑 사설 프로젝트는 자산·임포트 캐시를 본 트리에서 빌려 쓰므로, 격리 트리에서
GREEN 인 항목이 있어도 이상하지 않다. 판정은 같은 환경의 기준선 대비로 한다.
