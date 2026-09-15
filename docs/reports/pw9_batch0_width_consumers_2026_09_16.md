# PW-9 배치 0 폭 소비자 감사

기준 커밋: `8075ccc48c513335a3bd977eefaa1d82d5515407`.

Git blob의 `get("width"|"play_right", 760|760.0|FIELD_WIDTH)` 검색 전수:
**154개 소비 지점 / 77개 파일**. 아래 줄 번호는 기준 커밋에 고정된다.
일반 크기·반경·격자 상수의 폭 분수 전환은 층 배치 범위이며, 이 목록은
축약 컨텍스트에서 폭이 누락되는 경로를 점검한다.

## 공급 경로와 검증 범위

| 분류 | 생산 호출 경로 | 배치 0 검증 |
| --- | --- | --- |
| A | battle_update_boss_ai_context_builder → boss_ai_state → prediction | owner 폭/오른쪽 경계, width-only evasion 실행. 내부 760 폴백 수정 및 reverse RED |
| B | ball_update_context → update_controller → frame_motion/stepper/event_processor | root width, power→ghost·wheel rebound·overdrive 축약 dict 실제 호출, HUD/route 스모크 |
| C | player_control_config_builder → Smasher/Commando/Viper; effects owner context → skill update | 입력 5종, Commando/Viper 복제 전달, Viper activation, actor/effects root 폭. 개별 스킬 모든 phase 실행은 아님 |
| D | scene_config/build_draw_context, draw_playfield_scene_context → actor context; draw_pillar_context → HUD/stage composition | 8개 root 중 draw/config/pillar 실제 생성. 2–7 기본 서브 Vulkan. 각 아이템/툴팁 시각 상태 전수 캡처는 아님 |
| E/D | effects owner context → stage state; actor/draw context → stage renderer/FX context | 생산 root의 폭 공급 확인. 변형별 기믹·screen-space FX 클립은 후속 층 배치 |
| I | active/mythic item owner width sync → effect context, ball/player control context → item hooks | owner→root 공급 및 기존 shared-bounds 검사. 타이머 위치 기대값의 기준선 RED는 별도 보고 |
| W | weather_event_state.update(owner) → get_weather_context → renderer | 7층×1334/760 실제 update와 visual snapshot의 renderer width 확인 |

폭을 소비하지 않는 power freeze/activation metadata 축약 dict는 그대로 둔다.
Viper actor/collision/AI metadata는 원본 root에 merge되며 root width를 대체하지 않는다.
StagePlayfieldBounds는 explicit play_right 우선, 없으면 width, 마지막으로 정책 기본값을 쓴다.
공급은 이미 8075에 있던 motion 3경로 수정도 포함해 검증했으며 중복 재구현하지 않았다.

## 전수 목록

`godot/scripts/` 아래 경로. 각 항목은 `기준선 줄: 함수`이다.

| 소비 파일 | 지점 | 공급 경로 |
| --- | --- | --- |
| `ai/boss_ai_prediction_state.gd` | `403: _simulated_evasion_clears_the_ball` | A: internal simulation fixed |
| `ai/boss_ai_state.gd` | `220: update`, `267: _apply_lingpet_sand_prison_clamp`, `306: _apply_molotov_fire_barrier`, `376: _update_motion`, `848: _try_start_boss_dash`, `905: _update_boss_dash_motion`, `972: _try_start_chained_boss_dash`, `1132: _update_serve_feint_target`, `1376: _apply_soap_slip_blend` | A |
| `ball/ball_frame_motion_controller.gd` | `242: apply_power_motion`, `530: apply_smasher_wheel_rebound`, `558: apply_smasher_overdrive` | B |
| `ball/ball_motion_collision_detector.gd` | `51: check_hud_obstacles`, `506: check_holy_barrier` | B |
| `ball/ball_motion_event_processor.gd` | `142: _build_step_context`, `372: _process_hud_obstacle`, `376: _process_hud_obstacle`, `1039: _notify_smasher_wheel_boss_guard` | B |
| `ball/ball_motion_stepper.gd` | `16: step` | B |
| `ball/ball_update_context.gd` | `42: _apply_hud_obstacle_owner_state` | B |
| `ball/ball_update_controller.gd` | `419: _try_release_stage5_hongryun_holy_barrier` | B |
| `characters/cheongringwi_vision_chosik_renderer.gd` | `18: draw` | D |
| `characters/cheongringwi_vision_chosik_state.gd` | `119: update`, `559: _build_rocks` | C |
| `characters/commando_firearm_runtime.gd` | `652: _sync_playfield_width`, `839: consume_bowling_trap_boss_guard` | C |
| `characters/dalji_vision_chosik_state.gd` | `64: update`, `453: _advance_tops` | C |
| `characters/gaksital_vision_chosik_state.gd` | `229: _advance_projectiles` | C |
| `characters/runtime_perk_active_unlock_flight.gd` | `183: build_layout_state` | D |
| `characters/smasher_cleanse_state.gd` | `76: update_input`, `109: update_effects`, `288: _trigger_cleanse` | C |
| `characters/smasher_ghost_shot_state.gd` | `117: apply_motion` | C |
| `characters/smasher_nimbus_ride_state.gd` | `160: update_input`, `222: update_input` | C |
| `characters/smasher_overdrive_state.gd` | `614: _resolve_auto_break_sign` | C |
| `characters/smasher_player_dash_controller.gd` | `99: try_start_sensor_dash`, `191: _start_dash` | C |
| `characters/smasher_void_phantom_state.gd` | `169: try_launch_on_player_hit`, `226: apply_charge_ball_motion`, `286: apply_ball_path_tick` | C |
| `characters/smasher_warp_gate_state.gd` | `57: sync_movement_config`, `221: update_effects` | C |
| `characters/smasher_wheel_state.gd` | `670: _get_field_width` | C |
| `characters/viper_skill_chaos_spear_runtime.gd` | `33: start` | C |
| `characters/viper_skill_core_flip_runtime.gd` | `118: _update_wall_climb_phase` | C |
| `characters/viper_skill_geometry.gd` | `23: shadow_step_predicted_ball`, `251: blade_horizontal_control_motion`, `447: dive_shockwave_boss_reach_radius`, `464: dive_shockwave_ring_touches_boss`, `488: emp_slip_start_state`, `522: emp_slip_boss_motion`, `562: kick_guard_knockback_velocity`, `570: center_to_player_pos`, `625: nerve_strike_return_target_pos`, `628: nerve_strike_return_target_pos`, `710: locked_startup_player_pos`, `729: core_flip_bank_velocity`, `840: core_flip_wall_climb_center` | C |
| `characters/viper_skill_marshal_kick_runtime.gd` | `42: start_kick`, `85: update_kick`, `121: update_kick`, `292: _apply_charge_hit`, `295: _apply_charge_hit` | C |
| `characters/viper_skill_ricochet_slash_runtime.gd` | `201: _update_swing`, `231: apply_ball_motion` | C |
| `characters/viper_skill_shadow_step_runtime.gd` | `16: update_lockon`, `40: try_dash_activation`, `60: try_dash_activation`, `123: _near_ball_target`, `220: apply_hit` | C |
| `characters/viper_skill_wall_leap_runtime.gd` | `611: _update_lateral_position`, `640: _update_blade_flight`, `1187: _ball_arrival_return_pos` | C |
| `core/battle_draw_actor_context.gd` | `437: build`, `440: build`, `453: build` | D |
| `core/battle_playfield_effects_drawer.gd` | `834: _build_node_fx_layout`, `840: _build_node_fx_layout`, `841: _build_node_fx_layout` | D |
| `core/battle_scene_bootstrap.gd` | `13: initialize` | D |
| `core/battle_scene_drawer.gd` | `118: draw`, `119: draw`, `630: _draw_transformed_playfield_scene`, `755: _resolve_playfield_transform`, `786: _build_draw_surface` | D |
| `core/battle_scene_pillar_draw_pass.gd` | `25: draw` | D |
| `core/battle_scene_player_control_config_builder.gd` | `150: _apply_wide_movement_scale` | D |
| `hud/active_item_use_tutorial_hint.gd` | `150: get_highlight_rect`, `160: get_highlight_rect` | D |
| `hud/skill_orb_tooltip_hover_state.gd` | `49: update_hover_state` | D |
| `hud/skill_orb_tooltip_overlay.gd` | `31: _draw` | D |
| `hud/skill_orb_tooltip_tutorial_hint_geometry.gd` | `34: get_highlight_rect` | D |
| `items/active_item_aipill_behavior.gd` | `18: apply_player_control` | I |
| `items/active_item_effect_renderer.gd` | `437: _draw_strange_vial_effect` | I |
| `items/active_item_geumgang_barrier_renderer.gd` | `42: draw` | I |
| `items/active_item_heupinjin_renderer.gd` | `43: draw` | I |
| `items/horn_strawberry_field_state.gd` | `220: _get_barrier_rect` | I |
| `items/mythic_item_field_effect_renderer.gd` | `491: _draw_venom_mist_effect` | I |
| `items/mythic_item_ragnarok_runtime.gd` | `131: apply_boss_hit` | I |
| `items/mythic_item_runtime.gd` | `2594: apply_baal_boots_player_hit`, `2600: apply_baal_boots_boss_hit` | I |
| `stages/common/weather_event_renderer.gd` | `101: draw`, `118: draw_wind_particles`, `133: build_visual_snapshot`, `471: _draw_particles` | W |
| `stages/stage1/stage1_active_item_hud_scene_drawer.gd` | `21: draw`, `33: draw` | D |
| `stages/stage1/stage1_dalji_spinning_top_skill_state.gd` | `316: _update_tops` | E/D |
| `stages/stage1/stage1_gaksital_fan_throw_skill_state.gd` | `181: _update_fans` | E/D |
| `stages/stage1/stage1_pillar_hud_scene_drawer.gd` | `254: draw`, `757: _prepare_top_bar_currency`, `782: _prepare_top_bar_currency` | D |
| `stages/stage1/stage1_pillar_scene_drawer.gd` | `67: draw`, `80: draw`, `135: draw_pillar_background_overlay`, `143: draw_pillar_background_overlay` | D |
| `stages/stage1/stage1_player_actor_renderer.gd` | `519: draw`, `2185: build_possession_plan` | D |
| `stages/stage1/stage1_playfield_renderer.gd` | `136: draw` | D |
| `stages/stage1/stage1_pododaejang_patrol_guards_skill_state.gd` | `103: _spawn_guards`, `270: _update_exiting_guards` | E/D |
| `stages/stage1/stage1_top_mini_scoreboard_scene_drawer.gd` | `84: _draw_hud` | D |
| `stages/stage2/stage2_molewang_boss_state.gd` | `576: _resolve_tunnel_emerge_pos` | E/D |
| `stages/stage2/stage2_pillar_background.gd` | `709: draw_playfield_overlay`, `790: draw_playfield_obstacles` | D |
| `stages/stage2/stage2_pillar_scene_drawer.gd` | `84: draw`, `145: draw_pillar_background_overlay` | D |
| `stages/stage2/stage2_playfield_renderer.gd` | `146: draw` | D |
| `stages/stage3/stage3_actor_renderer.gd` | `160: _draw_kuromi_awakening_overlay` | D |
| `stages/stage3/stage3_alice_mirror_fx_host.gd` | `229: draw_identity_background`, `270: sync_effect` | E/D |
| `stages/stage3/stage3_pillar_scene_drawer.gd` | `22: draw` | D |
| `stages/stage3/stage3_playfield_renderer.gd` | `171: draw` | D |
| `stages/stage4/stage4_pillar_scene_drawer.gd` | `15: draw` | D |
| `stages/stage4/stage4_ponk_fx_context_builder.gd` | `133: build_illusion`, `181: _resolve_render_scale` | E/D |
| `stages/stage5/stage5_hongryun_pillar_scene_drawer.gd` | `136: draw`, `202: draw_pillar_background_overlay` | D |
| `stages/stage5/stage5_hongryun_playfield_renderer.gd` | `126: draw` | D |
| `stages/stage5/stage5_hongryun_state.gd` | `807: _get_field_width` | E/D |
| `stages/stage5/stage5_pillar_scene_drawer.gd` | `28: draw`, `71: draw_pillar_background_overlay` | D |
| `stages/stage6/stage6_tetriser_pillar_scene_drawer.gd` | `74: draw`, `135: draw_pillar_background_overlay` | D |
| `stages/stage7/stage7_akamu_cloud_state.gd` | `202: try_start` | E/D |
| `stages/stage7/stage7_akamu_escape_state.gd` | `169: try_start` | E/D |
| `stages/stage7/stage7_akamu_pillar_scene_drawer.gd` | `71: draw`, `134: draw_pillar_background_overlay` | D |
| `stages/stage8/stage8_minotaur_pillar_scene_drawer.gd` | `71: draw`, `134: draw_pillar_background_overlay` | D |
| `tower_ascent/tower_monkey_combat_state.gd` | `198: draw_playfield` | D |
