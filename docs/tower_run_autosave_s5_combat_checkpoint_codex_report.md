# S5 — 전투 득점 경계 체크포인트 구현 보고

작성: 2026-09-10 KST. **격리 후보이며 본 트리에 착지하지 않았다.**
지시문 §12의 11개 항목에 대응한다. 기능 검증과 시간 진단을 분리한다.
**이 문서의 수치·로그는 1차 제출 이미지의 기록이다.** 최신 보완과 tip 게이트의
정본은 [S5 rev2 보고서](tower_run_autosave_s5_rev2_codex_report.md)다.
`performance_accepted=false`. 이 보고서를 착지 승인으로 해석하지 않는다.

## 1. 경계와 생산 호출 경로

`match_score_event_controller.handle_score_event()`의 마지막 accepted 분기에서
`TowerFlow.combat_checkpoint_gate.accepted_score()`를 호출한다. Odin 사망 유예,
득점 취소, 부활의 모든 조기 반환 아래이며 점수/불씨, 퍽 라운드 효과, Pandora,
Adversity, 보스 반응/정리, 다음 서버, scoreboard/wait, audio 이후다.
취소된 득점은 요청 수가 늘지 않는다. live current scene·Tower COMBAT·run ID를 확인한다.

기존 stable v11을 기본 봉투로 유지하고 독립 version 1 `combat_checkpoint`를
첨부한다. 같은 경계의 live 전체 snapshot을 함께 보관하므로 새 점수에 예전 재화를
합치지 않는다. 일반 COMBAT/ROUTE_AIM의 `export_persistable_snapshot()` 규칙은
바꾸지 않았다. scripted-event COMBAT의 기존 예외도 그대로다.

## 2. 저장 필드 전수표와 재계산 구분

표의 `보존`은 다음 서브에서 다시 추첨·지급·소비하지 않고 저장 값을 주입한다는 뜻이다.
manifest는 현재 stage와 선택 캐릭터의 owner만 요구한다. `$`는 battle scene의
권위 있는 자원 카운터다. 하위 Array/Dictionary는 전체 데이터 내용을 깊은 복사한다.
Node/Callable/Signal/RID는 S2 admission 및 S1 binary guard가 거부한다.

| 묶음 | 필드 | 처리 |
|---|---|---|
| CP 식별 | `version`, `run_id`, `node_id`, `battle_attempt`, `generation`, `base_generation`, `base_sha256`, `sequence`, `complete` | 보존. attempt는 entry당 Crypto 16 byte ID. 실제 generation은 worker encode 시 결합 |
| CP 묶음 | `encounter`, `live_snapshot`, `score`, `owners` | 같은 accepted 경계의 이미지. encounter는 현재 node/연전/이벤트 identity와 대조 |
| score | `player`, `boss`, `ember_mode`, `entry_win_goal`, `entry_loss_goal`, `entry_ember_max`, `next_player_serves`, `terminal` | 보존 |
| score 파생 | `deuce_mode`, `deuce_goal` | 저장하되 실제 MatchScoreState의 force_score 결과와 대조 |
| owners 봉투 | `version`, `stage`, `character`, `state`, `guardian` | 필수 owner 누락 거부 |
| guardian | `save_snapshot`, `companion_skill_persistence` | Lingpet의 실제 transaction rollback codec 전체. 보유/성장/스킬 소비 상태 보존 |
| RNG | 각 manifest의 `rng`, `_rng`, `web_rescue_break_rng` | Object 대신 `{rng_seed, rng_state}`; 복원 시 seed 다음 state |
| 캐릭터 cooldown | `cooldowns`의 모든 skill ID | 기존 owner query로 pause/legacy/음수 시작 보정 후 남은 ms만 저장. 새 process tick으로 재기준화 |
| 기존 v11 기본 봉투 | 기존 stable snapshot 전체, CP 제외 | 마지막 durable 기본 체크포인트. 경제 이력의 표시 `msec`는 0으로 정규화한 뒤 base SHA256 계산; 원래 generation 참조 |
| CP live economy | `ember_current`, `ember_max`, `ember_floor_grant_history`, `ember_card_purchases`, `ember_card_battles`, `ember_shop_floors`, `ember_history`, `ember_gameplay_floor`, `ember_intro_seen`, `gold`, `muhon`, `chance_gems`, `prayer_count`, `prayer_locked` | 동일 시점 보존. 경제 이력의 구형 `msec` 표시 시계는 0으로 정규화 |
| CP live v11 | `schema_version`, `run_id`, `map_graph`, `run_state`, `run_progress` 및 아래 Flow 확장 키 전체 | 기존 owner export/restore 재사용; 소비 후 live 이미지를 설치 |

Flow 확장 키 전수: `map_generator_version`, `map_graph_storage`, `map_seed`,
`current_node_id`, `completed_nodes`, `pending_rewards`, `generated_shop_inventory`,
`purchase_history`, `generated_training_offers`, `training_history`,
`reward_pick_history`, `victory_margin_reward_history`, `generated_fallen_monk_offers`,
`fallen_monk_history`, `fallen_monk_runtime_snapshot`, `fallen_monk_skill_config_snapshot`,
`claimed_decoration_ids`, `build_state`, `guardian_state`, `rest_state`, `rest_history`,
`question_node_pool_state`, `taiji_elder_state`, `taiji_elder_history`,
`scripted_event_state`, `scripted_event_history`, `campfire_presentation_state`,
`taiji_elder_presentation_state`, `scripted_event_presentation_state`, `ending_state`,
`settlement_state`, `gauntlet_state`, `codex_discoveries`, `run_defeat_count`,
`defeat_event_ids`, `gameplay_rng_state`, `training_timing_roll_count`, `route_history`,
`route_source_node_id`, `route_target_ids`, `selected_target_id`, `node_modal_kind`,
`retained_noncombat_background_kind`, `phase`, `selector_position`, `selector_velocity`,
`selector_launched`, `aim_target_x`, `map_transition_progress`, `stable_boundary`.
COMBAT일 때 NPC presentation 세 묶음은 빈 값이다. Tower map selector는 전투 공이 아니다.
build에는 최신 `runtime_perk_snapshot`과 `active_item_inventory_snapshot`을 생산 owner로
다시 캡처한다. 아이템 슬롯/선택 및 기존 build의 경제·지급 receipt도 함께 보존한다.

| owner 경로 | 필드 전수 | 처리 |
|---|---|---|
| `lingpet_egg_runtime` | `_guardian_active_elapsed`, `_duration_warning_stage` | 보존 |
| `dalji_vision_chosik_state` | `cooldown_remaining`, `cooldown_duration` | 보존 |
| `gaksital_vision_chosik_state` | `cooldown_remaining`, `cooldown_duration`, `_rng` | 보존 |
| `cheongringwi_vision_chosik_state` | `cooldown_remaining`, `cooldown_duration`, `_rng` | 보존 |
| `yeonmyo_vision_chosik_state` | `cooldown_remaining`, `cooldown_duration`, `smoke_confusion_consumed` | 보존 |
| `$` | `special_gauge`, `special_gauge_max`, `chance_gems_count`, `chance_gems_max`, `sage_ring_count`, `runtime_laurel_leaf_count`, `tower_ascent_prayer_count`, `tower_ascent_prayer_locked`, `optimus_energy_ratio`, `optimus_energy_initialized` | 보존 |
| `runtime_perk_state` | `runtime_skill_levels`, `starpoint_for_skills`, `gold_from_perks`, `last_selected_id`, `last_selected_choice`, `selected_choice_sequence`, `item_gold_gain_multiplier`, `item_perk_level_bonus`, `viper_ignition_aura_active`, `tower_spring_prayer_count`, `tower_bag_expansion_count` | 보존 |
| `runtime_perk_state._fusion_runtime_state._fusion_state` | `_records`, `_next_fusion_index`, `_revision`, `_next_fusion_core_stabilize`, `_next_fusion_dual_catalyst` | 보존 |
| `runtime_perk_state._fusion_runtime_state._byproduct_runtime` | `_thunder_drive_active`, `_thunder_drive_restore_effective_speed`, `_reverb_remaining_sec`, `_golden_trajectory_round_gold`, `_pending_point_loss_effects` | 보존 |
| `runtime_perk_state._fusion_runtime_state._byproduct_runtime._returning_light_step_state` | `_rolled_this_descent`, `_last_roll_unit`, `_trigger_count` | 보존 |
| `runtime_perk_state._fusion_runtime_state._byproduct_runtime._spellbreaker_guard_state` | `_remaining_sec`, `_last_roll_unit`, `_last_skill_id`, `_last_skill_label`, `_trigger_count`, `_parry_count` | 보존 |
| `runtime_perk_state._mystic_dice_runtime_state._state` | `permanent_raw`, `use_count`, `eligible_offer_screen_count`, `revision` | 보존 |
| `runtime_perk_state._physique_training_runtime_state._state` | `acquired_counts`, `applied_counts`, `total_acquired_count`, `eligible_screen_count_before_dice_exhaustion`, `eligible_screen_count_after_dice_exhaustion`, `revision` | 보존 |
| `runtime_perk_state._angel_blessing_runtime_state._state` | `_rng`, `_buff_pct`, `_active_stage`, `_roll_face`, `_active_buff_ids`, `_triggered_stages`, `_revision` | 보존 |
| `runtime_perk_state._hyeonmun_charyeok_runtime_state._state` | `_active`, `_level_bonus`, `_remaining_sec`, `_total_duration_sec` | 보존 |
| `runtime_perk_state._stage_start_item_grant_state` | `_processed_entries`, `_last_result` | 보존 |
| `mythic_item_runtime` | `inventory_items`, `equipped_items`, `next_inventory_id`, `dowsing_goggles_bonus_triggered`, `sensor_enabled`, `sensor_cooldown_timer_frames`, `sensor_auto_dash_tokens`, `sensor_auto_dash_token_max`, `sensor_auto_dash_recharge_timer_frames`, `smartphone_cooldown_frames`, `smartphone_last_auto_item`, `adversity_armor_pending_invincible`, `adversity_armor_serve_speed_boost_pending`, `adversity_armor_invincible_timer_frames`, `adversity_armor_invincible_total_frames`, `adversity_armor_last_trigger_roll_pct`, `adversity_armor_last_triggered` | 보존 |
| `mythic_item_runtime.revival_state` | `used`, `last_loss_type` | 보존 |
| `mythic_item_runtime.odins_eye_state` | `active`, `state`, `revival_used`, `penalty_active`, `revival_timer_sec`, `death_timer_sec`, `last_loss_type`, `last_trigger_roll_pct`, `last_triggered`, `revival_finalize_ready`, `death_finalize_ready`, `death_explosion_edge_ready`, `death_disintegration_edge_ready`, `death_explosion_edge_triggered`, `death_disintegration_edge_triggered`, `death_hide_player_paddle` | 보존 |
| `mythic_item_runtime.pandora_legacy_selection_state` | `pending_choices`, `active`, `items`, `selected_index`, `timer_frames`, `last_trigger_roll_pct`, `last_triggered` | 보존 |
| `mythic_item_runtime.horn_strawberry_mask_state` | `active`, `state`, `transform_timer_sec`, `event_timer_sec`, `used_this_stage`, `transform_duration_sec`, `paddle_size_bonus_pct`, `eat_paddle_growth_bonus_pct` | 보존 |
| `mythic_item_runtime.horn_strawberry_bomb_state` | `thrown_count`, `cooldown_sec`, `cooldown_pending`, `last_explosion_count`, `last_boss_hit_count`, `_next_bomb_id` | 보존 |
| `mythic_item_runtime.horn_strawberry_eat_state` | `cooldown_sec`, `last_hit_count`, `_next_projectile_id` | 보존 |
| `mythic_item_runtime.horn_strawberry_field_state` | `cooldown_sec`, `gauge_consumed`, `last_reflect_count`, `_next_barrier_id` | 보존 |
| `mythic_item_runtime.horn_strawberry_horn_charge_state` | `cooldown_sec`, `last_hit_count` | 보존 |
| `mythic_item_runtime.baal_boots_weather_state` | `pending_weather_type`, `trigger_timer_frames`, `activated_this_round`, `absorbed_weather_type`, `round_weather_type`, `round_effect_active`, `sand_absorbed_total`, `gauge_given` | 보존 |
| `active_item_runtime.effect_controller` | `aipill_active`, `long_boost_active`, `long_boost_timer_frames`, `long_boost_initial_timer_frames`, `long_boost_scale`, `milk_bottle_active`, `milk_bottle_scale`, `vitamin_pill_active`, `vitamin_pill_timer_frames`, `vitamin_pill_initial_timer_frames`, `strange_vial_active`, `strange_vial_timer_frames`, `strange_vial_initial_timer_frames`, `strange_vial_effect_type`, `strange_vial_scale`, `strange_vial_target_scale`, `strange_vial_speed_multiplier`, `strange_vial_target_speed_multiplier`, `doping_potion_active`, `doping_potion_timer_frames`, `doping_potion_initial_timer_frames`, `doping_potion_use_count`, `stopwatch_active`, `stopwatch_timer_frames`, `stopwatch_initial_timer_frames`, `stopwatch_recovery_timer_frames`, `stopwatch_post_recovery_grace_frames`, `magnet_field_active`, `magnet_field_timer_frames`, `magnet_field_initial_timer_frames`, `holy_barrier_active`, `holy_barrier_timer_frames`, `holy_barrier_initial_timer_frames`, `dash_boost_active`, `dash_boost_timer_frames`, `dash_boost_initial_timer_frames`, `brick_walls`, `pending_brick_wall`, `brick_wall_installing`, `brick_wall_install_timer_frames`, `brick_wall_install_initial_frames`, `trampolines`, `campfires`, `campfire_player_in_range`, `campfire_vigor_accumulator`, `campfire_cooldown_bonus_msec_carry` | 보존 |
| `stage1_dalji_whip_skill_state` | `boss_special_gauge` | 보존 |
| `stage1_dalji_boss_skill_cooldown_state` | `skill_runtime` | 보존 |
| `stage1_gaksital_boss_skill_cooldown_state` | `skill_runtime` | 보존 |
| `stage1_pododaejang_boss_skill_cooldown_state` | `skill_runtime` | 보존 |
| `stage1_gaksital_fan_throw_skill_state` | `rng` | 보존 |
| `stage1_gaksital_fan_wind_skill_state` | `rng` | 보존 |
| `stage1_pododaejang_patrol_guards_skill_state` | `rng` | 보존 |
| `stage2_boss_skill_state` | `active_variant`, `rng`, `boss_special_gauge`, `boss_launch_guard_pending`, `quake_cooldown`, `water_cannon_delay`, `water_cannon_delay_total` | 보존 |
| `stage2_boss_rage_state` | `crisis_triggered`, `pending`, `active`, `timer`, `stomp_count`, `final_stomp_done`, `ai_mode` | 보존 |
| `stage2_boss_skill_state.arachne_state` | `rng`, `web_rescue_break_rng`, `web_rescue_opportunity_consumed`, `rage_pending`, `rage_triggered`, `rage_active`, `rage_cooldown`, `rage_frame_accumulator`, `rage_frame`, `rage_targets` | 보존 |
| `stage2_boss_skill_state.molewang_state` | `rng`, `friend_moles_pending`, `friend_moles_triggered`, `friend_moles_active`, `friend_moles_duration_ticks_remaining`, `friend_moles_cooldown_ticks_remaining`, `friend_moles_spawn_timer`, `friend_moles` | 보존 |
| `stage3_boss_skill_state` | `active_variant`, `rng`, `boss_special_gauge` | 보존 |
| `stage3_boss_skill_state._kuromi_awakening_state` | `kuromi_petrified`, `kuromi_awakening`, `kuromi_awakening_timer`, `kuromi_awakening_explosion_spawned`, `kuromi_awakened` | 보존 |
| `stage3_boss_skill_state.alice_state` | `rng`, `mirror_activation_serial`, `mirror_dialogue_index` | 보존 |
| `stage3_boss_skill_state.alice_state._kuromi_awakening_state` | `kuromi_petrified`, `kuromi_awakening`, `kuromi_awakening_timer`, `kuromi_awakening_explosion_spawned`, `kuromi_awakened` | 보존 |
| `stage3_boss_skill_state.teddy_bear_state` | `rng`, `cotton_bomb_event_serial` | 보존 |
| `stage3_boss_skill_state.teddy_bear_state._kuromi_awakening_state` | `kuromi_petrified`, `kuromi_awakening`, `kuromi_awakening_timer`, `kuromi_awakening_explosion_spawned`, `kuromi_awakened` | 보존 |
| `stage4_map_state` | `brazier_lit`, `destruction_pending_next_round`, `phase2_bgm_started`, `enraged_trigger_seen`, `current_stage` | 보존 |
| `stage4_ponk_skill_state` | `rng`, `boss_special_gauge`, `boss_special_ready` | 보존 |
| `stage4_ponk_skill_state._illusion_state` | `illusion_unlocked`, `illusion_awaken_stage`, `illusion_first_cast_delay_frames`, `illusion_awaken_burst_frames`, `illusion_awaken_burst_played`, `illusion_active`, `illusion_timer_frames`, `illusion_cooldown_seconds`, `illusion_aura_enraged` | 보존 |
| `stage5_hongryun_state` | `rng`, `dragon_orb_count`, `inferno_ready`, `fireball_cooldown`, `fireball_cooldown_total` | 보존 |
| `stage6_tetriser_state` | `_rng`, `boss_gauge` | 보존 |
| `stage6_tetriser_state._crystal_shield` | `pending_activation`, `score_trigger_consumed`, `phase`, `animation_timer`, `shield_blocks`, `hit_cooldown_sec` | 보존 |
| `stage6_tetriser_state._tetromino_state` | `_timer_sec`, `_timer_total_sec` | 보존 |
| `stage6_tetriser_state._guard_state` | `_timer_sec`, `_timer_total_sec` | 보존 |
| `stage6_tetriser_state._wall_state` | `_timer_sec`, `_timer_total_sec` | 보존 |
| `stage7_akamu_state` | `_rng`, `boss_special_gauge`, `_has_score_round_generation`, `_last_score_round_generation` | 보존 |
| `stage7_akamu_state._awakening_state` | `awakened`, `trigger_armed`, `intro_pending`, `intro_done`, `active`, `hit_count`, `depleted`, `recharge_remaining_sec`, `hit_cooldown_remaining_sec`, `free_clone_queued` | 보존 |
| `stage7_akamu_state._superspeed_state` | `cooldown_remaining_sec` | 보존 |
| `stage7_akamu_state._escape_state` | `episode_active`, `attempted`, `ready_remaining_sec`, `pity_failures`, `last_released_net_count` | 보존 |
| `stage7_akamu_state._cloud_state` | `cooldown_remaining_sec`, `cooldown_total_sec`, `pity_failures` | 보존 |
| `stage7_akamu_state._clone_state` | `cooldown_remaining_sec`, `pity_failures`, `next_id` | 보존 |
| `stage7_akamu_state._shuriken_state` | `scheduler_armed`, `cooldown_remaining_sec`, `cooldown_total_sec` | 보존 |
| `stage8_minotaur_state` | `boss_special_gauge`, `awakened`, `_has_score_round_generation`, `_last_score_round_generation`, `_awakening_trigger_armed`, `_awakening_intro_pending`, `_awakening_intro_done`, `_rng` | 보존 |

| 캐릭터별 추가 owner | 필드 전수 | 처리 |
|---|---|---|
| smasher/viper/blacksmith/optimus skill_config | `equipped_skills`, `runtime_cooldown_multiplier`, `item_cooldown_multiplier` | 순서/설정 보존 |
| commando skill_config | `equipped_permanent`, `runtime_cooldown_multiplier`, `item_cooldown_multiplier` | 순서/설정 보존 |
| smasher/viper/commando skill_config 추가 | `item_skill_slot_bonus` | 보존 |
| smasher/viper/commando/blacksmith skill_state | `cooldowns` | 남은 ms 보존, pause stamp는 -1 |
| commando_weapon_controller | `permanent_owned`, `equipped_permanent`, `rental_weapons`, `base_weapon_runtime`, `current_weapon_id`, `prepared_stage_id` | 탄약/호출권/대여/남은 duration 포함 보존 |
| blacksmith_thor_shield_state | `umbrella_gauge`, `umbrella_recharge_timer` | 보존 |
| optimus_energy_state | `drain_buffer`, `initialized` | 보존 |
| viper_jetpack_state | `overheat` | 보존 |

보존하지 않는 전투 공 위치·속도, hitstop, 입력 latch, transient FX/audio handle은
기존 match reset/next-serve 소유자가 정규화한다. 지속 gameplay wall/field의 데이터
위치는 공의 이전 랠리 위치와 구분한다. BGM·로딩·paddle/HUD projection은 재구축한다.
완료된 entry intro는 다시 재생하지 않는다. 퍽 display cache는 무효화한다.
설치형 아이템의 `Rect2`는 CP 내부 `$combat_rect2` 네 숫자 태그로 변환하고 복원한다.
S1 wire allowlist를 넓히지 않으며 잘못된 태그를 거부한다. 수호령의 per-pet store는
매 프레임 갱신되지 않으므로 active pet의 현재 skill snapshot을 private image에
합친다. transaction restore 뒤 live skill owner에도 이를 적용하여 남은 쿨다운과
trigger count를 잃지 않는다. 경제 이력의 절대 표시 tick은 base/live 양쪽에서 제거한다.
기존 stable-only 파일은 CP가 없을 때 S4 경로로 들어가며 0:0 임의 합성을 하지 않는다.

## 3. 복원 순서와 목표 리셋 함정

S4 메뉴 inspect/install이 session과 마지막 durable image/generation을 보존한다.
Flow prepare는 CP 및 live snapshot을 검증하고 COMBAT activation에서 저장 encounter로
기존 전환 로딩을 호출한다. 로딩 중 필요한 owner를 준비하고 match-only reset을 선택한다.
새 층 도착용 guardian 회복/성장, commando 강제 refill 및 fresh intro를 피한다.

stage setup 이후, 로딩 화면을 해제하기 전에 live build/inventory → 세부 owner image →
`configure_ember_goal(entry_loss_goal, entry_win_goal)`(OFF는 reset) →
`force_score(player, boss)` → Ember binding/sync → next server/wait → scoreboard sync
순서로 설치한다. `score_for()`나 `Ember.accept_score()`로 과거 득점을 재생하지 않는다.
목표 설정이 점수를 지우므로 순서 역전은 씰의 0:3 단언에서 실패해야 한다.
owner 복원 실패 시 로딩/input barrier를 해제하지 않는다.

## 4. durable 게이트와 실패 정책

기존 scoreboard의 hold 종료 지점이 S4 completion receipt를 poll한다. 아직 durable이
아니면 `UPDATE_NONE`과 active scoreboard를 유지한다. worker 파일 쓰기는 S2 Thread,
S1 prepare/rename 계약을 그대로 사용한다. 다음 serve 또는 terminal result는 durable
성공 후 한 번만 전달한다. 요청 admission은 완료로 간주하지 않는다.

1차 제출은 dirty/영수증 retrying을 유지했지만 시간 상한과 실패 UI가 없어 반송됐다.
rev2에서는 accepted 경계부터 10초 상한, 저장 중 표시, 재시도/저장 없이 계속의
명시적 선택을 추가했다. 미접수 CP는 gate에서, 접수된 쓰기는 coordinator에서 dirty를
유지한다. 어느 선택도 실패 영수증을 durable로 바꾸지 않는다. 상세 계약과 실제 검증은
rev2 보고서 §1~2에 기록한다.

메인 스레드는 snapshot capture/copy, admission, 완료된 worker harvest와 receipt
poll만 수행한다. 실행 중 worker join·파일 flush 대기는 하지 않는다. copy 비용은
0이라고 주장하지 않으며 §6에 실제 진단 시간을 분리한다.

## 5. 마지막 점과 GRT-053

ScoreCheckpoint는 실제 score owner에서 `victory/defeat/serve`를 결정한다. 복원한
terminal scoreboard는 START_SERVE가 아니라 RESET_GAME을 반환하여 기존 MatchFlowDriver의
victory presentation 또는 defeat owner 분기에 들어간다. Ember terminal은 생산
`boss_phase_trigger_score()`의 -1 규칙을 따르며 새 pending boss phase보다 우선한다.
보스 정책 값이나 불씨 수치는 수정하지 않았다.

씰은 실제 terminal 점수 이벤트를 durable 파일로 기록하고 별도 reader에서 복원한다.
후속 결과 dispatcher는 생산 코드이고 그 끝의 presentation/settlement 함수는 spy다.
보상 카드 전체 클릭·정산 UI 완주나 W1 보상 journal의 멱등성을 증명하는 씰은 아니다.

## 6. 타이밍 실측

실제 score owner, Coordinator `_process`, scoreboard polling을 main thread에서 계측했다.
첫 점은 생산 scoreboard의 1,750 ms hold를 실제 벽시계로 기다린다. 둘째·셋째 점은
fixture가 hold를 조기에 끝내고 200 ms 지연 worker/쓰기 실패 1회로 durable barrier를 검사한다.
후자의 약 0.4~0.6초 대기는 인위적 스트레스 조건이며 정상 플레이 지연으로 제시하지 않는다.

| 로그 / 불씨 | capture (ms) | main score + poll + coordinator (ms) | score→gate release (ms) | 자연 hold 포함 전체 벽시계 (ms) | hold 대비 원시 초과 (ms) | durable 미완료로 추가된 gate wait (ms) |
|---|---:|---:|---:|---:|---:|---:|
| `matrix_0_positive.log` / OFF | 13.735 | 101.709 | 1,764.050 | 1,885.100 | 135.100 | 0 |
| `matrix_1_positive.log` / ON | 13.848 | 222.870 | 1,770.599 | 1,997.006 | 247.006 | 0 |
| `hardening_on_01.log` / ON, 보강 중간 이미지 | 8.730 | 228.144 | 1,768.941 | 2,004.887 | 254.887 | 0 |

실제 줄(단위 µs):

```text
TOWER_COMBAT_DURABLE sequence=1 generation=2 capture_usec=13735 score_to_release_usec=1764050 gate_added_wait_usec=0 result=1
S5_TIMING natural_hold_usec=1750000 wall_usec=1885100 additional_wait_usec=135100 main_score_poll_coordinator_usec=101709 performance_accepted=false
TOWER_COMBAT_DURABLE sequence=1 generation=2 capture_usec=13848 score_to_release_usec=1770599 gate_added_wait_usec=0 result=1
S5_TIMING natural_hold_usec=1750000 wall_usec=1997006 additional_wait_usec=247006 main_score_poll_coordinator_usec=222870 performance_accepted=false
```

관찰한 자연 hold 레그에서는 저장 완료 대기가 서브 개방을 더 늦추지 않았다.
그러나 main 합계에는 기존 score 후속 효과/fixture cold owner 작업도 있고 wall에는 공유 CPU
스케줄링이 섞인다. 동일 조건 baseline 차분이 없으므로 원시 초과를 S5 비용으로 귀속하거나
체감 지연이 없다고 승인하지 않는다. 늦은 런 최대 payload/독점 cold entry/실제 GPU 프레임은
미측정이며 **`performance_accepted=false`**. 관찰한 초기 런 저장 파일은 174,356 B다.

## 7. 양성·역레그 및 공식 게이트

증거 root는 `E:/tmp/autosave_s5_20260910/`. `verify.ps1`이 후보의 표준 wrapper를 호출한다.
`evidence_manifest.json`에 각 raw log의 SHA256, child PID/exit, 단언 수, 실패 배열 전체와
wrapper exit를 보존했다. 역레그는 fixture의 명시적 고의 결함 주입이다. production 파일을
임시 되돌리거나 실제 사용자 슬롯을 사용하지 않는다. supervisor는 별도 writer/reader OS PID,
실제 exit, terminal, engine error를 검사한다.
현재 manifest SHA256: `b46556e5c1150186d1e13c23ac4dbad2a6c5ef67c731050749360e071eef0720`.

**증거 귀속:** 아래 완전 OFF/ON × 11 매트릭스는 구현 `b7e53fd4f` 이미지다.
이후 설치물 Rect2·수호령 live 소모·공통 초식 cooldown 보강 중간 이미지는 ON 201개와
warning 13개를 통과했다. 마지막으로 추가한 base 이력 clock 정규화, 충돌 폭 동기화,
복원 후 첫 새 득점 단언까지 포함한 `768aeeea6`에 이전 PASS를 전용하지 않는다.

| 양성 로그 | writer / reader / supervisor 단언 | 실제 child exit | wrapper / terminal |
|---|---|---|---|
| `matrix_0_positive.log` OFF | 37 / 143 / 9 = 189, 전부 `failures=[]` | write PID 45096: 0 / read PID 39632: 0 | exit 0, `Smoke summary: PASS=1 FAIL=0 TOTAL=1` |
| `matrix_1_positive.log` ON | 37 / 143 / 9 = 189, 전부 `failures=[]` | write PID 47392: 0 / read PID 42300: 0 | exit 0, `Smoke summary: PASS=1 FAIL=0 TOTAL=1` |
| `hardening_on_01.log` ON | 39 / 153 / 9 = 201, 전부 `failures=[]` | write/read 0 | exit 0, `Smoke summary: PASS=1 FAIL=0 TOTAL=1` |

양성은 실제 0:3 디스크 왕복, 두 번 새 이미지 복원, 불씨 불변, 취소 요청 0, durable 전
scoreboard barrier, 실패 후 재시도, 승패 terminal dispatcher, 실제 비어 있지 않은 융합,
소비 인벤토리/사용 횟수, 캐릭터 5종 owner, stage1~7 필수 상태를 검사한다.

```text
S5_CHILD_CHECKS mode=write assertions=37 failures=[] ember=0 reverse=
S5_CHILD_DONE mode=write failures=0
S5_CHILD_CHECKS mode=read assertions=143 failures=[] ember=0 reverse=
S5_CHILD_DONE mode=read failures=0
S5_COMBAT_SUPERVISOR assertions=9 failures=[] ember=0 reverse=
S5_WRAPPER_EXIT=0 mode=positive ember=0 reverse=
S5_CHILD_CHECKS mode=write assertions=37 failures=[] ember=1 reverse=
S5_CHILD_CHECKS mode=read assertions=143 failures=[] ember=1 reverse=
S5_COMBAT_SUPERVISOR assertions=9 failures=[] ember=1 reverse=
S5_WRAPPER_EXIT=0 mode=positive ember=1 reverse=
```

아래 각 행은 OFF/ON 둘 다 실행했다. 파일명은 `matrix_0_<leg>.log`와
`matrix_1_<leg>.log`. **20개 모두 wrapper exit 1, engine_errors=0**이고 의도한 단언이
RED였다. 단순 파싱 오류나 레인 차단을 고의 결함 검출로 세지 않았다.

| leg | writer / reader / supervisor | 실제 실패 배열(반복은 복원 2회 때문) |
|---|---|---|
| entry_max | 37 / 9 / 9 | `["production prepare checkpoint resume"]` |
| order | 37 / 143 / 9 | `["fresh restored score remains 0:3", "fresh restored score remains 0:3"]` |
| replay | 37 / 143 / 9 | 아래 원문 배열 참조 |
| cancel | 37 / 미실행 / 5 | `["cancelled score has no write request"]` |
| durable | 37 / 미실행 / 5 | `["admission cannot open next serve before durable", "scoreboard remains input barrier while writer delayed", "durable receipt releases exactly one next serve"]` |
| terminal | 37 / 145 / 9 | 아래 원문 배열 참조 |
| boss | 37 / 143 / 9 | `["once receipt restored stage2_boss_skill_state.arachne_state.rage_triggered"]` |
| consumption | 37 / 143 / 9 | `["doping use count not restored to unused", "doping use count not restored to unused"]` |
| clock | 37 / 143 / 9 | `["relative cooldown rebased to new clock", "relative cooldown rebased to new clock"]` |
| export | 37 / 143 / 9 | `["resume does not broaden general COMBAT export", "resume does not broaden general COMBAT export"]` |

```text
replay OFF failures=["fresh restored score remains 0:3","restored boundary opens serve through scoreboard","fresh restored score remains 0:3","restored boundary opens serve through scoreboard","terminal routes settlement/reward, no serve victory","production result branch reaches correct terminal owner victory","terminal routes settlement/reward, no serve defeat","production result branch reaches correct terminal owner defeat"]
replay ON failures=["fresh restored score remains 0:3","repeat resume never decrements ember","restored boundary opens serve through scoreboard","fresh restored score remains 0:3","repeat resume never decrements ember","restored boundary opens serve through scoreboard","terminal routes settlement/reward, no serve victory","production result branch reaches correct terminal owner victory","terminal routes settlement/reward, no serve defeat","production result branch reaches correct terminal owner defeat"]
terminal OFF/ON failures=["terminal routes settlement/reward, no serve victory","terminal attempted to reset ball for a new serve","production result branch reaches correct terminal owner victory","terminal routes settlement/reward, no serve defeat","terminal attempted to reset ball for a new serve","production result branch reaches correct terminal owner defeat"]
```

reader 실패 레그의 supervisor 배열은 `["actual child exit read", "child terminal read"]`,
cancel/durable writer 실패 레그는 `["actual child exit write", "child terminal write"]`다.
실제 실패 child exit는 1이다. `entry_max`는 잘못된 파일을 prepare 단계에서 거부하는 검출이며
누락 상태를 억지로 복원하여 목표가 틀어지는 플레이를 허용한 시험이 아니다.

| 공식 게이트 | 실행 결과와 한계 |
|---|---|
| 접촉 13개 `.gd` warning | `warning_03.log`, `warning_04.log`: `gd_warning_scan: checked 13/13`, `Godot warning scan passed with no GDScript warnings.`, wrapper 0. 최신 추가분 재실행 대기 |
| 선행 6종 OFF/ON 회귀 | `regression_0.log` PASS=2 FAIL=4 / `regression_1.log` PASS=3 FAIL=3. 캐시 오류 포함이므로 게이트 FAIL; §9에서 단언 결과와 분리 |
| cache 보충 후 회귀 | `regression_0_retry.log`: wrapper 1, 레인 차단, Godot 미시작 |
| headless load | `load_01.log`: engine 0이나 missing cache/source 오류 때문에 wrapper 1. `load_02.log`: 레인 차단, Godot 미시작 |
| CI/pre-push lockstep | `inventory_02.log`, 코드 tip `768aeeea6` tree `1de29cf77d3803e1a079173674eb4cb3f6901268`: tests=460 missing=6 allowed=6 new=0 stale=0 errors=0, exit 0 |
| diff check | 접촉 경로 대상으로 PASS. hydration asset 표시는 staging 제외 |

재현 명령(후보 wrapper가 매 launch 레인을 다시 검사):

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File E:/tmp/autosave_s5_20260910/verify.ps1 -Mode positive -Ember 0
powershell -NoProfile -ExecutionPolicy Bypass -File E:/tmp/autosave_s5_20260910/verify.ps1 -Mode positive -Ember 1
powershell -NoProfile -ExecutionPolicy Bypass -File E:/tmp/autosave_s5_20260910/verify.ps1 -Mode regression -Ember 0
powershell -NoProfile -ExecutionPolicy Bypass -File E:/tmp/autosave_s5_20260910/verify.ps1 -Mode regression -Ember 1
powershell -NoProfile -ExecutionPolicy Bypass -File E:/tmp/autosave_s5_20260910/verify.ps1 -Mode warning
powershell -NoProfile -ExecutionPolicy Bypass -File E:/tmp/autosave_s5_20260910/verify.ps1 -Mode load
```

검토용 고정 raw log SHA256:

- `matrix_0_positive.log`: `abd0a36e56e96b0cee21c2137ee262ef1d4582d3a340d9150b07b469dd89c555`
- `matrix_1_positive.log`: `9916bbb5791c77dbf28e44ba07178cc3827dd1c58228a834cf28effe61fdff4d`
- `hardening_on_01.log`: `b4fc589a3ca6d45b85302dee161ff6c907d8436f35b2778c0158797a1514b42f`
- `warning_04.log`: `db88a359c971308f66b1b55f90744e595cc21d67ebb6d5e3cc25b777cc3468aa`

## 8. 생산 전제와 씰의 한계

- 선행 S4 및 기준 HEAD는 사용자 지정 `23dbaac5d8b00ea11a9b3a5aa9367d435ac95a64`.
  지시문 머리의 이전 후보 `6ba290e6c` 대신 실제 착지 SHA를 적용했다.
- 같은 엔진 4.6.2, 기존 v11/full-graph 및 S1 data/size/version guard를 전제로 한다.
- 기본 7점/듀스 값과 stage identity는 생산 MatchScoreState/roster resolver를 사용한다.
  0:3 fixture의 ON entry loss 9 / boss goal 5는 입장 최대와 현재 불씨의 차이를 드러내기
  위한 시험 값이며, 게임 기본값을 바꾸거나 그 값이라고 주장하지 않는다.
- 시작 fixture는 생성된 지도에서 stage1 boss node를 선택하고 cursor/COMBAT을 설치한다.
  실제 인간 route flight는 생략한다. 모든 저장은 autoload보다 먼저 지정한 별도 user dir.
- writer와 reader는 별도 OS PID이며, reader가 두 번 복원한다. 다른 네 캐릭터의 세부
  owner 표는 같은 reader 내 roundtrip이다. 이들을 모두 별도 전투 플레이로 표현하지 않는다.
- stage1~7 owner 표의 필수 필드/일회성 bool 왕복, Arachne 실제 score reaction의 중복
  rage 예약 방지를 검사한다. 모든 boss의 intro/VFX/다음 랠리 physics를 플레이한 것은 아니다.
- Stage 8 전제 정정: 기준 `23dbaac5d`와 후보의 catalog에는 등록이 없으나,
  현재 본 트리 **워킹 카피**에는 미커밋 등록이 있다. boss roster의 STATUS_PORTED와
  manifest 8필드는 기준에도 있다. rev2에서 후보의 실제 capture `{}`와 누락 owner를
  재측정했으며 실패 화면으로 가는 유한 경계를 확인했다. 본 트리 WIP 등록은 가져오지 않았다.
- 헤드리스 기능 검증이므로 실제 windowed/Vulkan 시각 검사와 독점 성능 승인은 미실행.
- owner payload의 필수 키·RNG·cooldown·Rect2 tag와 S1 data/size 제한을 검증하며,
  복원 전에 목적 owner 필드의 실제 타입을 대조한다. 각 배열 내부의 모든 업무 값에 대한
  별도 정적 semantic validator나 모든 보스/수호령 소환 엔티티의 게임 플레이 완주는 아니다.

## 9. 선재 RED와 환경 분리

본 트리의 Ponk threshold/단언 관련 WIP는 읽기만 했으며 후보에 가져오지 않았다.
기준 tree 및 main worktree 차이와 기존 빠진 focused seal 목록은 S5의 GREEN으로 덮지 않는다.
현재 후보의 빠진 focused seal은 과거 보고의 8개가 아니라 **6개(allowed=6)**다.
이는 기존 허용 목록과 맞는다는 뜻이며 그 씰을 실행하거나 수리했다는 뜻이 아니다.

선행 회귀에서 확인한 단언은 S0a 620 / failures=0 / 7 phases, S1 442 / failure_array=[],
S2 214 / failures=[], S3 OFF 1665·ON 1678 / failures=[]였다. S4 writer 15·reader 191의
실패 배열은 비었으나 supervisor는 `["child has no engine errors: read"]`로 실패했다.
SnapshotRecovery/S1/S4와 일부 OFF S3는 엔진 리소스 오류가 있어 wrapper PASS가 아니다.
S4 reader의 구체적 파싱 오류는 main_menu_fog_left/right/lower.png preload 부재였다.
**오귀속 정정:** 세 파일은 기준 이후 메인메뉴 드리프트에서 추가된 것으로, 당시
격리 환경의 리소스/시점 차이다. 본 트리의 선재 코드 RED로 세지 않는다.
load의 engine exit 0과 graceful terminal도 missing `.ctex`/LFS pointer PNG 오류가 있으므로
load wrapper의 exit 1을 뒤집지 않는다. 캐시 보충 전 결과만으로 선재 코드 RED라고 단정하지 않는다.

격리 tree의 일부 LFS source는 pointer 상태, imported cache는 빈 상태였다. main 또는
기존 보존 worktree를 읽기 전용 donor로 하여 source LFS OID/실제 SHA256와 `.import`
해시가 같은 파일만 candidate에 materialize했다. 에디터 import나 main cache 변경은 없었다.
이 과정의 asset 변경 표시는 코드 staging에서 제외한다. 초기 hydration의 cap 중단 전 일부
복사는 종료 시 journal에 남지 않았지만 복사 전 source/import hash 조건을 적용했다.
추가 44개·2,787,795,504 B의 `hydration_planned.jsonl`과 UI donor 14개의
`donor_hydration.jsonl`, 초기 hydration journal 및 helper는
`E:/tmp/autosave_s5_20260910/`에 보존한다.

18:08 및 18:48 레인 점유는 wrapper가 Godot 시작 전에 차단했다. 플래그 삭제나 토큰
모방을 하지 않았다. 이후 실행은 매 launch의 가드가 정상 허용한 경우만 진행했다.
19:16:26 KST 갱신된 플래그가 다시 살아 있어 보충 후 load/회귀를 시작하지 못했다.

## 10. 후보·브랜치·접촉 경로

- worktree: `E:/codex_tmp/bosspong_autosave_s5_23dbaac5d` (잠금/보존).
- branch: `codex/autosave-s5-combat-checkpoint-20260910`.
- 기준: `23dbaac5d8b00ea11a9b3a5aa9367d435ac95a64`. 최초 구현 `b7e53fd4f47e2da0cb4c3d22302091bc745ead03`; 구현 tip `768aeeea6a7cc7a17a5d73ad1ba3fdd8a03a205c`.
- 본 트리는 작업 도중 `8b29f013f057f3c5779cbae9a19236230b4f5fda`까지 별도로 진행했다.
  19:35 관찰에서 본 트리 index는 비어 있었고 score driver +1줄 및 Ponk +2/-1 WIP를 보존했다.
  이 드리프트를 후보에 통합하지 않았다. 본 문서를 후속 문서 커밋으로 보존한다.
- 본 트리 편집/통합/푸시: 수행하지 않음. 후보와 착지 증거는 별개다.
- lifecycle: owner `codex-autosave-s5-20260910`, 초기 cache 계획 1 GiB.
  load/선행 회귀에서 부족하여 추가 2,787,795,504 B를 실측하고 4 GiB로 조정했다.
  재확인 available 236,566,216,704 B - 계획 3,500,000,000 B > reserve 85,899,345,920 B.
  새 checkout 없이 같은 tree만 보충했다. 다른 worktree 삭제/재사용 없음.

접촉 경로 전수(캐시/source hydration은 staging 제외):

1. `godot/scripts/core/match_score_event_controller.gd`
2. `godot/scripts/core/battle_scene_match_event_driver.gd`
3. `godot/scripts/hud/scoreboard_state.gd`
4. `godot/scripts/tower_ascent/tower_ascent_flow_snapshot_progress.gd`
5. `godot/scripts/tower_ascent/tower_ascent_resume_entry.gd`
6. `godot/scripts/tower_ascent/tower_ascent_run_save_codec.gd`
7. `godot/scripts/tower_ascent/tower_ascent_run_save_coordinator.gd`
8. `godot/scripts/tower_ascent/tower_combat_checkpoint.gd`
9. `godot/scripts/tower_ascent/tower_combat_checkpoint_gate.gd`
10. `godot/scripts/tower_ascent/tower_combat_owner_checkpoint.gd`
11. `godot/scripts/tower_ascent/tower_combat_score_checkpoint.gd`
12. `godot/tests/tower_combat_checkpoint_smoke.gd`
13. `godot/tests/support/tower_combat_checkpoint_fixture.gd`
14. `.github/workflows/godot-ci.yml`
15. `godot/tools/run_pre_push_checks.ps1`
16. `docs/godot_port_architecture.md`
17. `docs/godot_module_ownership_ledger.md`
18. `docs/tower_run_autosave_s5_combat_checkpoint_codex_report.md`

## 11. 범위 밖 및 정책 한계

F10·전시장에서 남의 진행 차단, 보상 W1 journal, ROUTE_AIM W2 승격, Ember 수치와
보스 phase 정책, Stage8 등록, unrelated Ponk WIP는 수정하지 않았다.

다만 **진행 중이던 한 랠리의 재시도는 남는다.** 이미 확정된 여러 실점과 불씨를 되살리는 문제를 막는 정책이지, 강제종료 악용을 완전히 없애는 정책은 아니다.
