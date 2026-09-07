# 불씨 rev1 점수 페이크 전수 감사

`rg "class Fake.*Score" godot/tests`와 `Mutable.*Score` 보충 검색: 63개. 이는 정적 호출 경로 감사이며 63개 전부를 실행했다는 뜻은 아닙니다.

승리 게이트에 진입하는 세 스코어보드와 F9 점수 페이크를 보완했습니다. 이미 쿼리가 있는 페이크는 유지했습니다. 패배 전용 소비자는 defeat resolver에서 반환하고, 표시·스냅샷·점수 이벤트·스테이지 페이크는 해당 승리 게이트를 호출하지 않습니다. 표시 소비자의 기존 `get_last_scoring_side`/점수 폴백도 확인했습니다.

| 파일:줄 / 클래스 | 점수 쿼리 | 판정 |
|---|---|---|
| [battle_defeat_flow_resolver_owner_smoke.gd:19](../../../godot/tests/battle_defeat_flow_resolver_owner_smoke.gd#L19) / `FakeScoreboard` | get_win_goal | 기존 쿼리 유지 |
| [battle_pre_intro_stage_input_router_owner_smoke.gd:20](../../../godot/tests/battle_pre_intro_stage_input_router_owner_smoke.gd#L20) / `FakeScoreState` | get_win_goal | rev1 보완 |
| [battle_pre_intro_stage_input_router_owner_smoke.gd:33](../../../godot/tests/battle_pre_intro_stage_input_router_owner_smoke.gd#L33) / `FakeScoreboardState` | 없음 | 전용 소비 경로, 승리 쿼리 불필요 |
| [battle_result_prewarm_frame_coordinator_owner_smoke.gd:14](../../../godot/tests/battle_result_prewarm_frame_coordinator_owner_smoke.gd#L14) / `FakeScoreboardState` | get_win_goal | 기존 쿼리 유지 |
| [battle_scene_frame_controller_draw_order_smoke.gd:142](../../../godot/tests/battle_scene_frame_controller_draw_order_smoke.gd#L142) / `FakeScoreboardState` | get_win_goal | 기존 쿼리 유지 |
| [battle_scene_stage_transition_loading_smoke.gd:29](../../../godot/tests/battle_scene_stage_transition_loading_smoke.gd#L29) / `FakeScoreboardState` | 없음 | 전용 소비 경로, 승리 쿼리 불필요 |
| [battle_scene_update_driver_scoreboard_defer_smoke.gd:36](../../../godot/tests/battle_scene_update_driver_scoreboard_defer_smoke.gd#L36) / `FakeScoreboardDriver` | 없음 | 전용 소비 경로, 승리 쿼리 불필요 |
| [blacksmith_player_sprite_port_smoke.gd:358](../../../godot/tests/blacksmith_player_sprite_port_smoke.gd#L358) / `FakeScoreboardState` | 없음 | 전용 소비 경로, 승리 쿼리 불필요 |
| [commando_resource_sprite_smoke.gd:159](../../../godot/tests/commando_resource_sprite_smoke.gd#L159) / `FakeScoreboardState` | 없음 | 전용 소비 경로, 승리 쿼리 불필요 |
| [defeat_settlement_screen_smoke.gd:43](../../../godot/tests/defeat_settlement_screen_smoke.gd#L43) / `FakeScoreState` | 없음 | 전용 소비 경로, 승리 쿼리 불필요 |
| [demo_stage_progression_smoke.gd:50](../../../godot/tests/demo_stage_progression_smoke.gd#L50) / `FakeScoreboardState` | 없음 | 전용 소비 경로, 승리 쿼리 불필요 |
| [effects_audio_round_boundary_smoke.gd:8](../../../godot/tests/effects_audio_round_boundary_smoke.gd#L8) / `FakeScoreboardState` | 없음 | 전용 소비 경로, 승리 쿼리 불필요 |
| [horn_strawberry_round_boundary_smoke.gd:104](../../../godot/tests/horn_strawberry_round_boundary_smoke.gd#L104) / `FakeScoreState` | 없음 | 전용 소비 경로, 승리 쿼리 불필요 |
| [horn_strawberry_round_boundary_smoke.gd:150](../../../godot/tests/horn_strawberry_round_boundary_smoke.gd#L150) / `FakeScoreboardState` | 없음 | 전용 소비 경로, 승리 쿼리 불필요 |
| [lingpet_duration_round_transition_smoke.gd:11](../../../godot/tests/lingpet_duration_round_transition_smoke.gd#L11) / `FakeScoreState` | 없음 | 전용 소비 경로, 승리 쿼리 불필요 |
| [lingpet_duration_round_transition_smoke.gd:42](../../../godot/tests/lingpet_duration_round_transition_smoke.gd#L42) / `FakeScoreboardState` | 없음 | 전용 소비 경로, 승리 쿼리 불필요 |
| [match_flow_controller_deps_smoke.gd:8](../../../godot/tests/match_flow_controller_deps_smoke.gd#L8) / `FakeScoreEventController` | 없음 | 전용 소비 경로, 승리 쿼리 불필요 |
| [match_flow_controller_deps_smoke.gd:30](../../../godot/tests/match_flow_controller_deps_smoke.gd#L30) / `FakeScoreboardFlowController` | 없음 | 전용 소비 경로, 승리 쿼리 불필요 |
| [match_flow_driver_smoke.gd:184](../../../godot/tests/match_flow_driver_smoke.gd#L184) / `FakeScoreboardState` | get_win_goal, is_match_won | 기존 쿼리 유지 |
| [match_flow_driver_smoke.gd:409](../../../godot/tests/match_flow_driver_smoke.gd#L409) / `FakeTowerScoreboardState` | is_match_won | 기존 쿼리 유지 |
| [match_score_event_controller_smoke.gd:10](../../../godot/tests/match_score_event_controller_smoke.gd#L10) / `FakeScoreState` | 없음 | 전용 소비 경로, 승리 쿼리 불필요 |
| [match_score_event_controller_smoke.gd:28](../../../godot/tests/match_score_event_controller_smoke.gd#L28) / `FakeCancelableScoreState` | 없음 | 전용 소비 경로, 승리 쿼리 불필요 |
| [match_score_event_controller_smoke.gd:64](../../../godot/tests/match_score_event_controller_smoke.gd#L64) / `FakeScoreboardState` | 없음 | 전용 소비 경로, 승리 쿼리 불필요 |
| [match_scoreboard_flow_controller_smoke.gd:12](../../../godot/tests/match_scoreboard_flow_controller_smoke.gd#L12) / `FakeScoreboardState` | 없음 | 전용 소비 경로, 승리 쿼리 불필요 |
| [odins_eye_actor_context_merge_smoke.gd:82](../../../godot/tests/odins_eye_actor_context_merge_smoke.gd#L82) / `FakeScoreboardState` | 없음 | 전용 소비 경로, 승리 쿼리 불필요 |
| [odins_eye_audio_smoke.gd:23](../../../godot/tests/odins_eye_audio_smoke.gd#L23) / `FakeScoreState` | 없음 | 전용 소비 경로, 승리 쿼리 불필요 |
| [odins_eye_audio_smoke.gd:30](../../../godot/tests/odins_eye_audio_smoke.gd#L30) / `FakeScoreOwner` | 없음 | 전용 소비 경로, 승리 쿼리 불필요 |
| [odins_eye_audio_smoke.gd:58](../../../godot/tests/odins_eye_audio_smoke.gd#L58) / `FakeScoreRegistry` | 없음 | 전용 소비 경로, 승리 쿼리 불필요 |
| [odins_eye_chance_gem_floor_smoke.gd:29](../../../godot/tests/odins_eye_chance_gem_floor_smoke.gd#L29) / `FakeScoreState` | 없음 | 전용 소비 경로, 승리 쿼리 불필요 |
| [odins_eye_chance_gem_floor_smoke.gd:57](../../../godot/tests/odins_eye_chance_gem_floor_smoke.gd#L57) / `FakeScoreboardState` | get_win_goal | 기존 쿼리 유지 |
| [odins_eye_revival_penalty_smoke.gd:75](../../../godot/tests/odins_eye_revival_penalty_smoke.gd#L75) / `FakeScoreboardState` | 없음 | 전용 소비 경로, 승리 쿼리 불필요 |
| [pandora_legacy_port_smoke.gd:52](../../../godot/tests/pandora_legacy_port_smoke.gd#L52) / `FakeScoreboard` | 없음 | 전용 소비 경로, 승리 쿼리 불필요 |
| [scoreboard_top_mini_retained_host_smoke.gd:72](../../../godot/tests/scoreboard_top_mini_retained_host_smoke.gd#L72) / `FakeTransitionScoreboardRenderer` | 없음 | 전용 소비 경로, 승리 쿼리 불필요 |
| [scoreboard_top_mini_retained_host_smoke.gd:111](../../../godot/tests/scoreboard_top_mini_retained_host_smoke.gd#L111) / `FakeScoreState` | 없음 | 전용 소비 경로, 승리 쿼리 불필요 |
| [scoreboard_top_mini_stakes_director_smoke.gd:14](../../../godot/tests/scoreboard_top_mini_stakes_director_smoke.gd#L14) / `FakeScoreState` | 없음 | 전용 소비 경로, 승리 쿼리 불필요 |
| [scoreboard_top_mini_stakes_director_smoke.gd:45](../../../godot/tests/scoreboard_top_mini_stakes_director_smoke.gd#L45) / `FakeScoreboardRenderer` | 없음 | 전용 소비 경로, 승리 쿼리 불필요 |
| [scoreboard_update_driver_smoke.gd:23](../../../godot/tests/scoreboard_update_driver_smoke.gd#L23) / `FakeScoreboardState` | 없음 | 전용 소비 경로, 승리 쿼리 불필요 |
| [scoreboard_update_driver_smoke.gd:51](../../../godot/tests/scoreboard_update_driver_smoke.gd#L51) / `FakeMatchScoreState` | 없음 | 전용 소비 경로, 승리 쿼리 불필요 |
| [stage1_dalji_result_sprite_smoke.gd:40](../../../godot/tests/stage1_dalji_result_sprite_smoke.gd#L40) / `FakeScoreboardState` | 없음 | 전용 소비 경로, 승리 쿼리 불필요 |
| [stage1_pododaejang_sprite_smoke.gd:10](../../../godot/tests/stage1_pododaejang_sprite_smoke.gd#L10) / `FakeScoreboardState` | 없음 | 전용 소비 경로, 승리 쿼리 불필요 |
| [stage6_tetriser_state_smoke.gd:100](../../../godot/tests/stage6_tetriser_state_smoke.gd#L100) / `FakeScoreState` | 없음 | 전용 소비 경로, 승리 쿼리 불필요 |
| [stage6_tetriser_wiring_smoke.gd:100](../../../godot/tests/stage6_tetriser_wiring_smoke.gd#L100) / `FakeScoreState` | 없음 | 전용 소비 경로, 승리 쿼리 불필요 |
| [stage7_akamu_slice1_smoke.gd:111](../../../godot/tests/stage7_akamu_slice1_smoke.gd#L111) / `FakeScoreState` | 없음 | 전용 소비 경로, 승리 쿼리 불필요 |
| [stage7_akamu_slice5_smoke.gd:20](../../../godot/tests/stage7_akamu_slice5_smoke.gd#L20) / `FakeScoreState` | 없음 | 전용 소비 경로, 승리 쿼리 불필요 |
| [stage7_akamu_slice5_smoke.gd:40](../../../godot/tests/stage7_akamu_slice5_smoke.gd#L40) / `FakeScoreboard` | 없음 | 전용 소비 경로, 승리 쿼리 불필요 |
| [stage_clear_result_runtime_context_handler_smoke.gd:31](../../../godot/tests/stage_clear_result_runtime_context_handler_smoke.gd#L31) / `FakeMatchScoreState` | 없음 | 전용 소비 경로, 승리 쿼리 불필요 |
| [stage_clear_result_runtime_context_handler_smoke.gd:40](../../../godot/tests/stage_clear_result_runtime_context_handler_smoke.gd#L40) / `FakeScoreboardState` | 없음 | 전용 소비 경로, 승리 쿼리 불필요 |
| [stage_clear_result_screen_smoke.gd:27](../../../godot/tests/stage_clear_result_screen_smoke.gd#L27) / `FakeScoreState` | 없음 | 전용 소비 경로, 승리 쿼리 불필요 |
| [stage_clear_result_screen_smoke.gd:225](../../../godot/tests/stage_clear_result_screen_smoke.gd#L225) / `FakeScoreboard` | 없음 | 전용 소비 경로, 승리 쿼리 불필요 |
| [stutter_l_live_gate_smoke.gd:40](../../../godot/tests/stutter_l_live_gate_smoke.gd#L40) / `FakeScoreState` | 없음 | 전용 소비 경로, 승리 쿼리 불필요 |
| [tower_ascent_chance_gem_defeat_smoke.gd:28](../../../godot/tests/tower_ascent_chance_gem_defeat_smoke.gd#L28) / `FakeScoreboard` | get_win_goal | 기존 쿼리 유지 |
| [tower_ascent_run_settlement_smoke.gd:22](../../../godot/tests/tower_ascent_run_settlement_smoke.gd#L22) / `FakeScoreboard` | get_win_goal | 기존 쿼리 유지 |
| [tower_ascent_snapshot_recovery_smoke.gd:36](../../../godot/tests/tower_ascent_snapshot_recovery_smoke.gd#L36) / `FakeScoreboard` | get_win_goal | 기존 쿼리 유지 |
| [tower_ascent_true_ending_smoke.gd:19](../../../godot/tests/tower_ascent_true_ending_smoke.gd#L19) / `FakeScoreboard` | get_win_goal | 기존 쿼리 유지 |
| [tower_ascent_vertical_slice_smoke.gd:118](../../../godot/tests/tower_ascent_vertical_slice_smoke.gd#L118) / `FakeScoreboard` | get_win_goal, is_match_won | rev1 보완 |
| [tower_reward_pick_smoke.gd:554](../../../godot/tests/tower_reward_pick_smoke.gd#L554) / `FakeScoreboard` | is_match_won | 기존 쿼리 유지 |
| [tower_victory_margin_muhon_reward_smoke.gd:59](../../../godot/tests/tower_victory_margin_muhon_reward_smoke.gd#L59) / `MutableScoreboard` | get_win_goal, is_match_won | 기존 쿼리 유지 |
| [victory_highlight_frame_product_smoke.gd:151](../../../godot/tests/victory_highlight_frame_product_smoke.gd#L151) / `FakeScoreboard` | get_win_goal, is_match_won | rev1 보완 |
| [victory_highlight_replay_smoke.gd:71](../../../godot/tests/victory_highlight_replay_smoke.gd#L71) / `FakeScoreboard` | get_win_goal, is_match_won | rev1 보완 |
| [victory_highlight_replay_smoke.gd:96](../../../godot/tests/victory_highlight_replay_smoke.gd#L96) / `FakeScoreState` | get_win_goal | 기존 쿼리 유지 |
| [victory_loot_phase_state_smoke.gd:808](../../../godot/tests/victory_loot_phase_state_smoke.gd#L808) / `FakeScoreboardStateForResultContext` | 없음 | 전용 소비 경로, 승리 쿼리 불필요 |
| [viper_player_sprite_port_smoke.gd:42](../../../godot/tests/viper_player_sprite_port_smoke.gd#L42) / `FakeScoreboardState` | 없음 | 전용 소비 경로, 승리 쿼리 불필요 |
| [yangui_hoechun_wave_contract_smoke.gd:62](../../../godot/tests/yangui_hoechun_wave_contract_smoke.gd#L62) / `FakeScoreState` | 없음 | 전용 소비 경로, 승리 쿼리 불필요 |
