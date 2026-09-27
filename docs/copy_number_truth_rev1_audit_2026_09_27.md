BASE: `8d21e065a2c6f6cb765935c559ad20109bb7493e`; rev1 시작: `db17f096298944d75b31f6f5feddc8441f0024f9`

# G2 설명 숫자 rev1 감사 — 2026-09-27

지시문은 `da03a3629:docs/copy_number_truth_rev1_codex_goal_2026_09_27.md`를 읽었다. 기존 브랜치 `codex/copy-number-truth-20260926`와 격리 트리 `E:/codex_tmp/bosspong_copy_number_truth_20260926`를 사용한다.

**관제탑 승인 반영 및 필수 검증 완료. 격리 브랜치의 rev1 제출본이며 착지 상태는 review_pending이다. 본 트리 편집·통합·푸시는 하지 않았다.**

## 변경과 범위

- 월담야습: 사용자 결정에 맞춰 진입 180 소모, 참격·폭발 추가 소모 없음으로 툴팁 3행을 복구했다. G2 전용 preload·비용 분기·번역 3키·씰 단언·시각 QA 항목을 제거했다. 설정의 해당 블록과 런타임 전체는 BASE와 같다. 런타임의 최신 설계 착지는 관제탑이 따로 맡는다.
- 취금결: 비한국어 6종은 기존 40%/80%/150% 요약을 모든 경지에서 유지한다. `resolve_stats_text`와 연마를 거치는 표시 경로 모두 이를 보존한다. 한국어와 직접 수치 생성기는 기존 실효값 계산을 유지한다.
- 천기보도: 6개 언어 요약을 188%/435%/750%, 이후 유효 경지마다 150 퍼센트포인트로 검사한다. 비용 -1·-3·무료 고정 검사 및 나머지 실 production 차감 검사는 유지했다.
- 승인 문구 표와 스타일 스모크 두 파일은 사용자 지시에 따라 `c73561b42` 판을 출발점으로 삼았다. G1의 item_recycle·blade_amp·회선철수 4필드를 유지하고 G2 숫자 수정 11필드를 얹었다. 96개 행, accepted 81개와 기존 문장·필드 구조를 유지한다. item_luck fine_print 추가에 따라 G1의 accepted fine_print 기대 개수 25를 26으로 바꾸고, 오래된 출력 숫자 24도 26으로 맞췄다. 두 파일의 나머지 내용이 G1과 같음을 전체 구조와 문자열 비교로 검증했다.
- 본 트리 작업 파일 편집 **0**, 통합 **0**, 푸시 **0**. 게임 수치 변경 **0**. 사용자 게임/에디터 종료 **0**.

## 승인 문구 표: 이전 값 → 새 값

근거는 [최초 수치 감사표](copy_number_truth_audit_2026_09_26.md)의 명명된 행이다. 아래 11필드만 G1 판 위에 추가한 G2 수치 변경이다.

| ID / 필드 | 이전 값 | 새 값 | 근거 |
|---|---|---|---|
| `dash_lightweight` / `fine_print` | (없음) | 다른 감소 효과와 함께 적용되며 실제 재충전은 최소 0.1초입니다. | `P-dash_lightweight` |
| `dash_module_control` / `fine_print` | (없음) | 다른 감소 효과와 함께 적용되며 실제 후딜은 최소 1프레임입니다. | `P-dash_module_control` |
| `item_luck` / `fine_print` | (없음) | 표시 수치는 스폰 대기 시간의 감소분입니다. 계산된 간격은 최소 0.001초이며 실제 스폰은 갱신 틱에 처리됩니다. | `P-item_luck` |
| `downtown_treasure_map` / `fine_print` | 등장 확률은 성급에 따라 최대 +750%입니다. 합일 비용은 1성 -1, 2성 -3, 극성부터는 기본 비용이 올라도 0으로 고정됩니다. | 등장 확률은 극성에서 +750%이며 유효 경지가 오르면 더 증가합니다. 합일 비용은 1성 -1, 2성 -3, 극성부터는 기본 비용이 올라도 0으로 고정됩니다. | `P-downtown_treasure_map` |
| `combo_amplifier_chip` / `fine_print` | 공속 증폭은 성급마다 계속 오르지만 벽력타 커브 증폭은 3성에서 상한입니다. | 공속 가산분은 벽력타 6콤보, 천뢰격 5콤보부터 상한입니다. 최종 공속에는 감쇄와 전체 속도 상한도 적용됩니다. 커브와 감쇄 감소의 기본 성장분은 극성에서 멈춥니다. | `P-combo_amplifier_chip` |
| `dark_blade` / `detail` | 선풍각·무영발·연환무영각·화랑비천각이 공을 맞히면 1초 동안 붉게 빛나고, 그때 공중에서 위(W)를 누르면 강화 검기를 쏩니다. 기력 200, 쿨타임 45초. | 선풍각·무영발·연환무영각·화랑비천각이 공을 맞히면 1초 동안 붉게 빛나고, 그때 공중에서 위(W)를 누르면 강화 검기를 쏩니다. 기본 기력 150, 기본 쿨타임 45초. | `P-dark_blade` |
| `soldier_unlock_net_gun` / `detail` | 화기 구슬에 투망총통이 추가됩니다. 탄환은 재장약으로 1발씩 채웁니다. | 화기 구슬에 투망총통이 추가됩니다. 탄환은 재장약으로 최대치까지 한 번에 채웁니다. | `P-soldier_unlock_net_gun` |
| `soldier_unlock_bowling_trap` / `detail` | 화기 구슬에 질려포통이 추가됩니다. 탄환은 재장약으로 1발씩 채웁니다. | 화기 구슬에 질려포통이 추가됩니다. 탄환은 재장약으로 최대치까지 한 번에 채웁니다. | `P-soldier_unlock_bowling_trap` |
| `soldier_unlock_suicide_drone` / `detail` | 화기 구슬에 화조뢰가 추가됩니다. 탄환은 재장약으로 1발씩 채웁니다. | 화기 구슬에 화조뢰가 추가됩니다. 탄환은 재장약으로 최대치까지 한 번에 채웁니다. | `P-soldier_unlock_suicide_drone` |
| `soldier_unlock_bazooka` / `detail` | 화기 구슬에 벽력완구가 추가됩니다. 탄약은 재장약으로 1발씩 채웁니다. | 화기 구슬에 벽력완구가 추가됩니다. 탄약은 재장약으로 최대치까지 한 번에 채웁니다. | `P-soldier_unlock_bazooka` |
| `soldier_pistol_perk` / `fine_print` | 탄속 +20%, 정확도 +30%. 탄약 12발은 재장약으로만 채웁니다. 세 총열을 잇달아 격발하도록 손봐서 산채에서는 세눈이라 부릅니다. | 탄속 +20%, 탄퍼짐 -30%. 탄약 12발은 재장약으로만 채웁니다. 세 총열을 잇달아 격발하도록 손봐서 산채에서는 세눈이라 부릅니다. | `P-soldier_pistol_perk` |

### 사용자 승인에 따라 유지한 G1 변경 4필드

2026-09-27 관제탑 승인으로 확정 리브랜드 `02173f4a1`의 명칭을 숫자 제한의 예외로 반영했다. 다음 4필드는 G2가 새로 만든 문장이 아니라 지정 출발점 `c73561b42`에서 그대로 가져온 내용이다. 원 지시문의 item_recycle 유지 조건은 두 파일의 출발점을 새로 지정한 이번 승인으로 대체된다.

| ID / 필드 | 격리 BASE의 값 | G1에서 유지한 값 | 근거 |
|---|---|---|---|
| `item_recycle` / `fine_print` | 스스로 돌아오는 부메랑은 대상이 아닙니다. | 스스로 돌아오는 회선표는 대상이 아닙니다. | `P-item_recycle`, `c73561b42` |
| `blade_amp` / `detail` | 월영참과 혈영참의 검기가 더 크고 빨라집니다. | 월영참과 혈영참의 검기가 더 크고 빨라지며 기력 소모가 줄어듭니다. | `P-blade_amp`, `c73561b42` |
| `blade_amp` / `fine_print` | (없음) | 기력 소모는 월영참 200, 혈영참 150에서 줄어들며 100 아래로는 내려가지 않습니다. | `P-blade_amp`, `c73561b42` |
| `reinforced_boomerang_gauntlet` / `detail` | 부메랑이 강철 부메랑이 되어 더 세게 날고, 필드에도 더 자주 나옵니다. | 회선표가 강철 회선표가 되어 더 세게 날고, 필드에도 더 자주 나옵니다. | `P-reinforced_boomerang_gauntlet`, `c73561b42` |

## 같은 요약 계약을 가진 소비자 확인

- `mugong_card_terms_tuning_smoke`: dash_spirit·jetpack_enhance·commando_arm·gold_digger의 7언어 본문과 경지 행을 검사한다. 금화의 모든 비한국어 행에 40/80/150이 함께 있어야 하는 계약은 유지했다.
- `common_mugong_dash_rebrand_smoke`: 비한국어 dash_amplification의 catalog 경지 행이 요약 대체문을 쓰는 계약을 확인했다. G2는 `LanguageSettings.localize_perk_data`나 이 catalog 경지 행을 바꾸지 않았다.
- `common_mugong_item_rebrand_smoke`, `common_mugong_foundation_rebrand_smoke`, `common_mugong_cheolsan_yuun_rebrand_smoke`: 본문 요약의 번역·이름 계약이며 수치 생성기와 별도다. 모두 넓은 회귀 대상에 포함했다.
- `perk_choice_per_card_description_smoke`와 `runtime_perk_card_description_renderer.gd`: 모든 경지의 요약이 같으면 hover에서 별도 상세로 전환하지 않는다. 취금결 캡처도 이 실제 계약을 검사한다.

## 넓은 회귀 비교 방법

G2가 BASE 이후 바꾼 production `.gd` 11개 각각의 `res://` 경로를 BASE와 브랜치 `godot/tests/*_smoke.gd`에서 찾았다. 양쪽 중 어느 쪽이든 참조가 있으면 포함했다. 기존 공통 **244개**, 새 씰 **1개**, BASE에만 존재하는 대상 **0개**다. 새 씰은 BASE에 존재하지 않으므로 공통 회귀 분모에 넣지 않고 별도로 GREEN/RED를 검증한다. 합계 대상은 **245개**다.

- BASE 프로젝트는 Git archive로 고정 SHA의 scripts/tests/scenes/tools/shaders/addons/config를 추출했다. 실제 위치는 `C:/Users/woduq/AppData/Local/Temp/copy_number_truth_rev1_base8d_20260927/godot`다. E:는 exFAT라 junction이 지원되지 않아 소형 소스 스냅샷만 C:에 둔다.
- 양쪽은 G2가 변경하지 않은 격리 트리의 assets/lingpet/voice/imported 캐시를 공유한다. BASE의 `.godot` 메타데이터·로그와 APPDATA는 별도다. 본 트리 소스나 미커밋 변경을 복사하지 않았다.
- 새 대상의 동적 현노학 초상화 6종 캐시는 원본과 `.import`의 해시가 같은 본 트리 캐시만 격리 캐시에 보충했다. 캐시 준비는 양쪽 비교 시작 전에 끝냈다. 증거: `portrait_cache_receipt.json`.
- 매 테스트는 저장소 `run_smoke_tests.ps1 -GodotExe <4.6.2 console 경로> -ProjectPath <side> -Tests res://tests/<name>.gd`로 실행한다. wrapper exit와 마지막 줄을 개별 로그에 보존한다. 호출자 BelowNormal을 설정·확인하고 wrapper의 `-AllowDuringPlay`, 고유 로그, finally 우선순위 복구를 유지한다. 실행 중 실제 Godot console/engine 4개도 BelowNormal임을 확인했다.
- 한쪽만 실패하는 항목은 단독 재실행으로 확인한다. 첫 오류 비교에서는 두 사설 프로젝트의 절대 경로 접두사만 정규화하며 원문은 보존한다.
- 02:54 이후 새 테스트를 시작하지 않아 300초 timeout과 정리 시간을 확보한다. 03:00~06:00에는 Godot을 실행하지 않는다.
- 이 비교는 **직접 소비자 회귀 245개 범위**다. 전체 nightly 완료로 보고하지 않는다.

### 결과

| 실행 | PASS | FAIL | TOTAL | 실제 완료 표식 |
|---|---:|---:|---:|---|
| BASE 전체 비교 | 173 | 71 | 244 | `REV1_COMPARISON_TERMINAL side=baseline total=244 pass=173 fail=71 completed=true` |
| 브랜치 전체 비교 | 177 | 67 | 244 | `REV1_COMPARISON_TERMINAL side=branch total=244 pass=177 fail=67 completed=true` |

원본 전체 비교의 **새 RED 0**이며 양쪽 RED의 첫 오류는 프로젝트 경로 접두사만 정규화했을 때 모두 같다. 기존 RED 내부의 오류 전체도 비교했다. `commando_firearm_tooltip_smoke`의 G2 추가 단언 2개를 교정한 후 단독 재검사에서는 BASE의 기존 이름 오류 5개만 남으며, 다른 기존 RED에도 새 오류가 없다. 원본 집계를 재검사로 덮어쓰지 않았다.

한쪽만 RED였던 4개 모두 양쪽에서 단독 재실행했다.

| 테스트 (`_smoke.gd`) | 전체 BASE / 브랜치 | 단독 BASE / 브랜치 | 판정 |
|---|---|---|---|
| `perk_polish_amplify` | RED / GREEN | RED / GREEN | 문구 수정으로 개선 |
| `treasure_map_perk_port` | RED / GREEN | RED / GREEN | 문구 수정으로 개선 |
| `viper_skill_tooltip_preview` | RED / GREEN | RED / GREEN | 문구 수정으로 개선 |
| `victory_loot_instant_perk_exclusion` | RED / GREEN | GREEN / RED | 아래 기존 간헐 실패 |

승리 전리품 테스트는 결과와 무관하게 정해 둔 추가 3쌍을 실행했다. BASE는 GREEN/GREEN/RED, 브랜치는 GREEN/RED/GREEN으로 각각 **2 PASS / 1 FAIL**이다. 모든 실패의 첫 오류는 `the pierce leg should open exactly one box`다. 마지막 단독 결과만 보면 브랜치에만 RED가 있으므로 `comparison_analysis.json`의 `accepted_new_red`에 그 원본 사실도 남겼다. 양쪽 재현과 다음 분기 반증을 함께 반영한 `regression_new_red`는 빈 배열이다. **새 회귀 0, 기존 간헐 실패 1종 미수정**으로 판정한다.

간헐 실패의 원인은 별도 사본에서 확률 분기를 고정해 재현했다. 테스트가 선택한 `gaksi`는 `tower_ascent_boss_reward_catalog.gd:20`에서 각시탈 보스로 연결되므로 보스 비전 20% 추첨 대상이다. `victory_loot_phase_state.gd:650`의 추첨에 당첨되면 일반 보상 resolver를 거치지 않아서 테스트의 `roll_calls == 1` 기대가 깨진다. 기존 `set_vision_offer_roll_for_tests`에 0을 넣은 사본은 같은 첫 오류로 RED(exit1), 1을 넣은 사본은 GREEN(exit0)이다. 부하 원인으로 단정하지 않는다. 관련 런타임 2파일과 테스트는 BASE부터 브랜치까지 변경 0이며, 고정용 2행은 외부 반증 사본에만 넣었다. 증거는 `vision_roll_0.0.log`, `vision_roll_1.0.log`, `vision_counterproof_runner.log`다.

관제탑 부록 55개는 이 고정 BASE에서도 모두 RED였다. 추가 16개도 아래 별도로 적었다. 관제탑의 더 최신 HEAD와 사설 자산 환경에서 얻은 수치를 이 BASE의 결과로 대체하지 않는다.

### BASE RED 전수: 71개

아래 이름은 모두 `res://tests/<name>_smoke.gd`다.

```text
active_item_dokkaebi_bundle_rebrand
active_item_tobyeokpae_rebrand
angel_blessing_catalog
boss_skill_card_trigger_marker_contract
character_info_lingpet_duration_bar
character_info_overlay_prewarm
character_info_stat_source_attribution
character_selection_viper_start
chosik_slot_full_swap_offer
commando_firearm_tooltip
commando_perk_catalog
commando_pistol_enhance
commando_skill_tooltip_preview
commando_supply_drop_item_candidates
commando_ui_text_audit
common_mugong_collection_rebrand
common_mugong_dash_rebrand
cooldown_floor_policy
dash_token_slot_cost
ember_round_presentation
feedback12_r6_laurel_leaf_projection
feedback16_t3_perk_hud_activation_fx
feedback19_cd_samjaegaemun_muhon_waiver
guardian_spirit_water
item_alchemy_perk_port
lingpet_permanent_collection_surface
localization_coverage
mugong_card_copy_style
mythic_perk_offer_chance
mythic_perk_ornament
peerless_mugong_rebrand
perk_conversion_acquisition_removal
perk_conversion_gate_batch2
perk_conversion_offer_exposure
perk_fusion_confirm_readability
perk_fusion_display_consumer
perk_offer_owned_upgrade_priority
perk_polish_amplify
perk_slot_limit
plaza_academy_menu
posture_correction_mugong_merge
remaining_mugong_collection_rebrand
revival_mugong_removal
runtime_perk_display_surface
runtime_perk_progression_equivalence
smasher_default_chosik_swap_gate
smasher_void_phantom
soul_summon_art_egg_grant
speedgear_mugong_removal
stutter_f_boot_split
tower_ascent_fallen_monk_node
tower_ascent_guardian_spring_node
tower_ascent_rest_node
tower_ascent_run_stats
tower_ascent_scripted_event
tower_ascent_taiji_elder_node
tower_ascent_training_node
tower_guardian_spring_chosik_bridge
tower_guardian_spring_presentation
tower_guardian_spring_slot_and_prayer
tower_reward_pick
tower_reward_pick_upgrade_rework
tower_start_card
training_mastery_mugong
treasure_map_perk_port
victory_loot_instant_perk_exclusion
viper_emp_strike_port
viper_ignition_aura_port
viper_skill_tooltip_preview
yeonhwa_character_select
yeonmyo_vision_bonghongwe
```

### 브랜치 원본 RED 전수: 67개

```text
active_item_dokkaebi_bundle_rebrand
active_item_tobyeokpae_rebrand
angel_blessing_catalog
boss_skill_card_trigger_marker_contract
character_info_lingpet_duration_bar
character_info_overlay_prewarm
character_info_stat_source_attribution
character_selection_viper_start
chosik_slot_full_swap_offer
commando_firearm_tooltip
commando_perk_catalog
commando_pistol_enhance
commando_skill_tooltip_preview
commando_supply_drop_item_candidates
commando_ui_text_audit
common_mugong_collection_rebrand
common_mugong_dash_rebrand
cooldown_floor_policy
dash_token_slot_cost
ember_round_presentation
feedback12_r6_laurel_leaf_projection
feedback16_t3_perk_hud_activation_fx
feedback19_cd_samjaegaemun_muhon_waiver
guardian_spirit_water
item_alchemy_perk_port
lingpet_permanent_collection_surface
localization_coverage
mugong_card_copy_style
mythic_perk_offer_chance
mythic_perk_ornament
peerless_mugong_rebrand
perk_conversion_acquisition_removal
perk_conversion_gate_batch2
perk_conversion_offer_exposure
perk_fusion_confirm_readability
perk_fusion_display_consumer
perk_offer_owned_upgrade_priority
perk_slot_limit
plaza_academy_menu
posture_correction_mugong_merge
remaining_mugong_collection_rebrand
revival_mugong_removal
runtime_perk_display_surface
runtime_perk_progression_equivalence
smasher_default_chosik_swap_gate
smasher_void_phantom
soul_summon_art_egg_grant
speedgear_mugong_removal
stutter_f_boot_split
tower_ascent_fallen_monk_node
tower_ascent_guardian_spring_node
tower_ascent_rest_node
tower_ascent_run_stats
tower_ascent_scripted_event
tower_ascent_taiji_elder_node
tower_ascent_training_node
tower_guardian_spring_chosik_bridge
tower_guardian_spring_presentation
tower_guardian_spring_slot_and_prayer
tower_reward_pick
tower_reward_pick_upgrade_rework
tower_start_card
training_mastery_mugong
viper_emp_strike_port
viper_ignition_aura_port
yeonhwa_character_select
yeonmyo_vision_bonghongwe
```

### 부록 55개 외 BASE RED: 16개

```text
feedback16_t3_perk_hud_activation_fx
feedback19_cd_samjaegaemun_muhon_waiver
perk_polish_amplify
remaining_mugong_collection_rebrand
tower_ascent_fallen_monk_node
tower_ascent_guardian_spring_node
tower_ascent_scripted_event
tower_ascent_taiji_elder_node
tower_ascent_training_node
tower_guardian_spring_chosik_bridge
tower_guardian_spring_presentation
tower_guardian_spring_slot_and_prayer
tower_start_card
treasure_map_perk_port
victory_loot_instant_perk_exclusion
viper_skill_tooltip_preview
```

### 최종 승인 반영 후 회귀 판정

위 244개 원본 비교 이후 바뀐 소스는 사용자 지정 fixture와 스타일 스모크 두 파일뿐이다. `approved_g1_20260927/overlay_receipt.json`이 이전 검증 시점과 현재 파일 해시를 비교해 나머지 소스 변동 0을 증명한다. fixture를 참조하는 테스트도 `godot/tests`의 `.gd` 파일에서 전수 검색하여 스타일과 `tower_card_mugong_tooltip_smoke` 두 개임을 확인했고 둘 다 다시 GREEN을 얻었다. 기존 244개 결과를 폐기하거나 전체 재실행했다고 보고하지 않는다.

승인 반영 후 판정은 **GREEN 177개, 확정 기존 RED 66개, 기존 간헐 실패 1종, 새 RED 0**이다(합계244). 스타일 스모크가 추가로 GREEN이 됐다. 확정 RED 66개는 위 브랜치 원본 목록에서 `mugong_card_copy_style`을 뺀 목록이며, 전수 명단은 `approved_g1_20260927/final_validation.json`의 `final_confirmed_existing_red`에도 있다. 간헐 실패는 이전 양쪽 재현과 확률 분기 반증을 그대로 보존한다.

## 씰 반증

다른 회귀 프로세스에 영향을 주지 않도록 BASE 소스에 현재 브랜치 변경 파일을 얹은 사설 반증 프로젝트를 만들었다. `counterproof_source_receipt.json`에 파일 해시를 남겼다. 그 프로젝트에서만 drive 콤보 상수의 `0.03456 * DRIVE_EFFECT_MULT`를 `0.04 * DRIVE_EFFECT_MULT`로 바꿨다.

RED wrapper exit **1**: 저작 경지 1/2/3 숫자와 실제 production launch 경지 1/3/5/7이 함께 실패했다.

```text
Smoke summary: PASS=0 FAIL=1 TOTAL=1
Failed smoke tests:
  - res://tests/copy_number_truth_smoke.gd: res://tests/copy_number_truth_smoke.gd failed with exit code 1
Godot smoke suite failed: 1 of 1 tests failed
```

같은 줄 복구 후 GREEN wrapper exit **0**:

```text
copy_number_truth_smoke: ok (authored constants; production combo/reload; 7 locales; overflow/floors)
Smoke summary: PASS=1 FAIL=0 TOTAL=1
All Godot smoke tests passed.
```

실제 브랜치의 런타임 상수는 변경하지 않았다. 현재 브랜치에서도 씰과 `wall_leap_perk_acquisition_smoke`를 마지막으로 함께 실행했다. `branch_seal_wall_final.log`: `Smoke summary: PASS=2 FAIL=0 TOTAL=2`, `All Godot smoke tests passed.`, 실제 wrapper exit0.

## 완료된 필수 gates

- 최종 지정 3개 스모크와 씰·월담야습 acquisition: `approved_g1_20260927/focused.log`, PASS5/FAIL0, 실제 wrapper exit0. fixture의 나머지 소비자 `tower_card_mugong_tooltip_smoke`도 `tower_consumer.log`에서 PASS1/FAIL0, 실제 wrapper exit0.
- `.gd` 20개 `run_warning_scan.ps1 -Paths`: `warnings_final.log`, checked20/20, 실제 wrapper exit0. 승인 후 바뀐 유일한 `.gd`인 스타일 스모크는 `approved_g1_20260927/warning.log`에서 checked1/1과 경고0을 다시 확인했다. 나머지 19파일 해시는 이전 검증과 같아 기존 증거를 재사용한다.
- 최종 `run_headless_load_check.ps1`: `approved_g1_20260927/load.log`, graceful shutdown 및 `Godot headless load check passed.`, 실제 wrapper exit0.
- 타워 카드 스모크의 texture prewarm 지연과 ObjectDB 종료 경고는 기준선·원본 브랜치 로그에도 같은 경고가 있다. 이번 실행도 wrapper GREEN이며 경고 원문을 보존했다. 해당 기존 경고가 해결됐다고 주장하지 않는다. focused 실행의 4종 settlement texture 누락 경고도 로그에 남겼다.
- Vulkan 2020×1246 캡처 59장: `visual_final.log`, `COPY_NUMBER_CAPTURE_ENGINE_EXIT=0 SERIOUS_ERRORS=0`, `COPY_NUMBER_VULKAN_TERMINAL wrapper_exit=0`. 월담야습 7장을 삭제하고 취금결 7장을 추가했다. 비한국어 6종 취금결은 fits_height=true, discarded_line_count=0, swaps=false이며 40/80/150이 모두 화면에 남는다. 영어·러시아어 실제 픽셀도 확인했다.
- `git diff --check`: 출력 없음, exit0. BASE부터 전체 변경분에서 rev1이 지정한 금지 문자열 3종의 출현 수 **[0, 0, 0]**. 월담야습 설정 블록·런타임은 BASE와 같다. 승인 전 검사는 `invariants.json`, 승인 후 G1 상속과 G2 수치 변경 구분은 `approved_g1_20260927/overlay_receipt.json`에 보존했다.

## 보존한 중간 실패

- `focused_initial.log`: PASS2/FAIL3. 새 대상이 동적으로 여는 초상화 캐시 6종 누락, 새 요약 테스트의 번역 구문 및 오류 문장 퍼센트 escape, 승인 표의 남은 옛 수량 표현을 확인했다. 캐시와 테스트를 교정한 후 별도 GREEN을 남겼다.
- `visual.log`: 실제 취금결 요약은 화면에 전부 보였지만 QA가 존재하지 않는 별도 hover의 discarded_line_count를 요구해 6개 언어에서 실패했다. 기존 renderer와 collapsed-summary smoke 계약을 확인한 뒤 실제 rest-face 높이·누락·숫자 보존 단언으로 바꿨다. production layout은 바꾸지 않았다. 수정 후 `visual_final.log` GREEN.
- `seal_red.log`는 위 개발 중 실패와 구분한 의도적 상수 반증이다. 원본 로그는 삭제하지 않았다.
- 첫 비교 실행기는 테스트마다 실행 파일을 다시 탐색해 약30초씩 썼다. 01:57에 Godot 자식이 없는 자체 PowerShell 실행기 두 개만 종료하고, 완료 결과(BASE35개/브랜치34개)를 보존해 명시한 실행 파일 경로로 재개했다. 첫 재개 도구의 JSON 배열 정규화 오류도 Godot 실행 전 발생한 도구 오류로 분리했고, 고친 뒤 미완료 항목만 이어서 실행했다. 원본 실행기 로그와 미완료 로그 사본을 보존했다.
- 기존 RED인 `commando_firearm_tooltip_smoke` 안에서 G2 문구 변경 때문에 추가된 두 단언 실패를 찾았다. 재장약의 최대치 일괄 보충과 탄퍼짐30% 감소를 기대하도록 해당 두 단언만 고쳤다. `commando_firearm_tooltip_recheck.log`에서는 BASE와 동일한 기존 무기 이름 기대 오류5개만 남는다. 원본의 추가 오류2개와 재검사 결과를 `branch_rechecks.json`으로 분리한다.

## 승인 표 차단 해소

승인 전 스타일 스모크는 기존 item_recycle과 회선철수 명칭 불일치 2건으로 RED였다. 원본 `branch_logs/mugong_card_copy_style_smoke.log`와 미적용 제안 패치는 이력으로 보존했다. 사용자 승인 후 G1 판과 G2 수치 변경을 조합했고, 현재 결과는 다음과 같다.

```text
mugong_card_copy_style_smoke: ok (details=96 accepted=81 fine_print=26 discarded=0)
Smoke summary: PASS=5 FAIL=0 TOTAL=5
All Godot smoke tests passed.
REV1_WRAPPER_EXIT=0
```

위 합계는 지정 3개 및 씰·월담야습 스모크를 함께 실행한 최종 래퍼의 결과다. item_recycle 예외를 사용하지 않고 스타일 검사 전체가 GREEN이다.

## 완료 조건 판정

| 조건 | 판정 | 근거 |
|---|---|---|
| 1. 지정 3개 스모크 | 충족 | 모두 GREEN. item_recycle 포함 스타일 전체 GREEN |
| 2. 넓은 비교, 새 RED 0 | 충족 | 공통 244개 양쪽 완료, 원본 새 RED0. 단독과 고정 확률 반증으로 기존 간헐 실패 분리 |
| 3. 승인 표 이전→새 값/근거 | 충족 | G2 11필드와 G1 상속 4필드 전수 및 감사표 행 ID |
| 4. 씰 GREEN 및 반증 RED | 충족 | 외부 사본 상수 변경 RED, 복구 GREEN, 현재 브랜치 씰 GREEN |
| 5. 경고·로드·diff 검사 | 충족 | touched .gd 20개 GREEN, headless load GREEN, diffcheck exit0 |
| 6. rev1 커밋 SHA와 격리 | 제출 커밋에 포함 | 이 문서를 포함한 커밋의 SHA는 최종 응답과 외부 `approved_g1_20260927/commit_receipt.json`에 기록. 본 트리 작업 파일 편집0·통합0·푸시0 |
| 7. 월담야습 전체 되돌림 | 충족 | 전체 diff 금지 문자열 수 [0,0,0], 설정 블록/런타임 불변, acquisition 스모크 GREEN |

## rev1 변경 파일

이 rev1 변경은 아래 11개 파일로 제한한다. 이전 G2 커밋의 전체 변경 목록은 원 감사표에 있다.

- `docs/copy_number_truth_audit_2026_09_26.md`
- `docs/copy_number_truth_rev1_audit_2026_09_27.md`
- `godot/scripts/characters/runtime_perk_overflow_descriptions.gd`
- `godot/scripts/core/battle_ui_localization.gd`
- `godot/scripts/hud/smasher_skill_orb_tooltip_renderer.gd`
- `godot/tests/commando_firearm_tooltip_smoke.gd`
- `godot/tests/copy_number_truth_smoke.gd`
- `godot/tests/fixtures/mugong_card_copy_20260912.json`
- `godot/tests/mugong_card_copy_style_smoke.gd`
- `godot/tests/treasure_map_fusion_cost_smoke.gd`
- `godot/tools/copy_number_truth_visual_qa.gd`

## 증거 위치와 해시

외부 증거는 `E:/codex_tmp/copy_number_truth_work/rev1/`에 있다. `comparison_manifest.json`에는 대상별 참조 경로, `baseline_results.json`·`branch_results.json`에는 시간·실제 wrapper exit·개별 로그 경로가 있다. `comparison_analysis.json`에는 원문 첫 오류와 경로 정규화 결과, 원본·재검사·간헐 실패 판정을 각각 보존했다. 개별 회귀 로그 SHA256도 그 JSON에 있다.

아래는 승인 전 원본 비교·반증·시각 증거의 해시다. fixture·스타일의 최종 증거는 뒤의 승인 후 표로 구분했다. 승인 후 production 표시 경로의 소스 변동은 0이어서 Vulkan 59장과 상수 반증은 재사용한다. 최종 실행은 10시대(KST)에 수행했으며 03:00~06:00에는 Godot을 실행하지 않았다.

| 증거 | SHA256 |
|---|---|
| `comparison_manifest.json` | `db03ba755e12e8773a038d5969cffd9f2fb62f9485a2bbd31d6a130a683931e3` |
| `baseline_results.json` | `e033464810d51308b5fac0fb5b9680db23cce8671c5becf228bbf6c15a172f2e` |
| `branch_results.json` | `e0084113792789f828fa92fa9d412c9382c7b3403b4d70ad379dc5bdb63a1dbe` |
| `comparison_analysis.json` | `9cfd045ad5a1c8aa6dcbd1e03af48ec581e55f8ff32fdffe4cf6362adeff110e` |
| `baseline_resume_final_runner.log` | `de82de00f3f8ffe4f0d5dee488a048dd21f7ea0729469993faca39ba3fb9e224` |
| `branch_resume_final_runner.log` | `4c4cfedc89515be5725654334543f002d5d6bd98d4d13c393b64e5b1e437058c` |
| `single_rechecks_runner.log` | `6bea623813e72a3ca9e3af077166173cdaea6bf3520eb37052d112da03869a51` |
| `flake_results.json` | `76d26d9943311991e52cdbe3892ebc9e5507793ec5f74d3d0e471a8f3338e0ee` |
| `vision_roll_0.0.log` | `2448b26dfc2708a1868b12c1e7c60588fbdfadd4616d99d8666c0e488b90e0e9` |
| `vision_roll_1.0.log` | `30d63e0d55936eaa56b8ec2c1e134a08976389211560fda2edc9ef48af007c9c` |
| `focused_final.log` | `277c617f4d3b08ac76b38170cd534258e037f81318d52fb95bb9567bae477569` |
| `branch_logs/mugong_card_copy_style_smoke.log` | `26f5afbf9cf082d74b7ab6f60e3ca8087751156776e2517d58bbf8a0a903d53e` |
| `commando_firearm_tooltip_recheck.log` | `cc82201963cdc29d32997eaa9afd9a5dd83124f20ca09d6e3a9ad81c1ec59c18` |
| `seal_red.log` | `3315d314337adc00610c9929351964424dd1464ee9eb14f1d7d1687bf70107c5` |
| `seal_green.log` | `0c88ded20d51db7eeb83407c37acb8142e1cc7960b79cd9a177ceb32939b1f6d` |
| `branch_seal_wall_final.log` | `632c28febbb3ca650e48611035a13550fe9384d6f83b9610283b181a6c192cf5` |
| `warnings_final.log` | `7404ce216a5c2aade0574c1fa76647d56d055feca15124dd93a35eac1c587bc6` |
| `load.log` | `a2806bcb352c929ea56ffe582e2519edc92c2550ec6e9ce9392a93e5a189b074` |
| `visual_final.log` | `4d1070556bfba9323f04f49d7b5d1b4456a1ff9e799a6c1450d57f3e645a397a` |
| `visual_final/capture_receipt.json` | `248fe9d562a8d6296975701702c0269f0548c864af7049703d2b8241fa0ec41e` |
| `invariants.json` | `6d4fcfcd1a723274b1d2c82c1c9b7cb56205ce81a78b75d421b9195ab451ddf8` |

### 승인 후 최종 증거

| 증거 (`approved_g1_20260927/`) | SHA256 |
|---|---|
| `overlay_receipt.json` | `6fdc201a7039d7576a782ee3994cebee6bae81d44da1cbe8a757fd89a0cdc180` |
| `focused.log` | `3045e50b1ecdc3fd6cb0c772868d7faadb132c8c5175cbc11f345638e324e5a3` |
| `warning.log` | `418de8e81a4a4066e4748c32df3b153135890baba50f9cc36e3355573505b990` |
| `load.log` | `1f46dcfcd2929dea907567b9f76e81f08cbc375006fa10bd54a341efc999b8da` |
| `tower_consumer.log` | `8c7e974285dff148adfa061ce60f849062081a9fc17c486d9792793c3fda916e` |
| `runner.log` | `fa2430e0af3d1a67d751c3b081e613320c8f7e6a52da8f2c9c8d8e8709684508` |
| `tower_runner.log` | `94376705dd947aa173360bf071a15bd94cf11009d1b19f60c44f75b5354cbe43` |
| `final_validation.json` | `c0b5bc5df7b4d66e8b8ba9b6f949df8f4d20f7a881c5f51257f6e391cb4b4e9f` |
