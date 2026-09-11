# 팔자윷 1단계 회수 — 참조 전수 분류

기준: `ed6d56923`, 명령: `git grep -l mystic_dice ed6d56923 -- 'godot/**/*.gd'`.
실측 80파일. 인계문의 78파일과 차이가 있으며 아래 목록을 기준으로 검토했다.
주 역할별 집계: 런타임·호환 28, 표시·캡처 16, 획득·오퍼 정책 8, 씰 28.

획득 경계는 ActiveItemCatalog의 비활성 목록과 FIELD_SPAWN_ORDER다.
필드·귀문(Pandora)·광장 뽑기·크레인 후보는 이 카탈로그/필드 목록을 공유한다.
상점 가격과 디버그 목록을 제거했고, 복원된 일반·캡슐 재고도 정화한다.
보물지도는 보상 배율 소비자이며 별도 팔자윷 지급 풀은 없다.
기존 무공 오퍼의 팔자윷 제외 정책, 태극노인의 출처 거부 정책은 유지한다.

저장 복원은 active_item_runtime.restore_tower_inventory_snapshot에서 기존 슬롯을 빈 사전으로 바꾼다.
전투 체크포인트의 버전-1 팔자윷 필드는 검증한 뒤 복원하지 않고 런타임을 초기화한다.
현재 액티브 진입과 과거 무공 선택 진입 모두 모달을 열 수 없다.
CATALOG_ORDER·아이콘·번역·저수준 상태/렌더러·파일은 호환 및 2단계 정리를 위해 남긴다.

CI 항목은 삭제하지 않았다. mystic_dice_active_item_smoke와 mystic_dice_modal_commit_smoke는
공유 retirement contract를 실행한다. 나머지 8개 mystic_dice_* 스모크는 잔존 저수준 모듈의 계약을 유지한다.
상점 가격 및 아이콘 컬렉션 씰은 획득 불가와 원본 자산 보존을 함께 검사한다.

| 기준 파일 | 주 역할 |
|---|---|
| `godot/scripts/ball/ball_round_actor_cleanup.gd` | 런타임·호환 |
| `godot/scripts/characters/mystic_dice_display_projection.gd` | 표시·캡처 |
| `godot/scripts/characters/mystic_dice_modal_input.gd` | 런타임·호환 |
| `godot/scripts/characters/mystic_dice_modal_layout.gd` | 런타임·호환 |
| `godot/scripts/characters/mystic_dice_offer_planner.gd` | 런타임·호환 |
| `godot/scripts/characters/mystic_dice_paddle_fx_host.gd` | 런타임·호환 |
| `godot/scripts/characters/mystic_dice_state.gd` | 런타임·호환 |
| `godot/scripts/characters/runtime_perk_catalog.gd` | 런타임·호환 |
| `godot/scripts/characters/runtime_perk_choice_apply_flow.gd` | 런타임·호환 |
| `godot/scripts/characters/runtime_perk_choice_finish_flow.gd` | 런타임·호환 |
| `godot/scripts/characters/runtime_perk_debug_grants.gd` | 획득·오퍼 정책 |
| `godot/scripts/characters/runtime_perk_display_projection_state.gd` | 표시·캡처 |
| `godot/scripts/characters/runtime_perk_effective_stat_query_surface.gd` | 런타임·호환 |
| `godot/scripts/characters/runtime_perk_lazy_script_registry.gd` | 런타임·호환 |
| `godot/scripts/characters/runtime_perk_mystic_dice_runtime_state.gd` | 런타임·호환 |
| `godot/scripts/characters/runtime_perk_reset_state.gd` | 런타임·호환 |
| `godot/scripts/characters/runtime_perk_snapshot_builder.gd` | 런타임·호환 |
| `godot/scripts/characters/runtime_perk_state.gd` | 런타임·호환 |
| `godot/scripts/characters/runtime_perk_tower_reward_mutations.gd` | 획득·오퍼 정책 |
| `godot/scripts/characters/smasher_dash_state.gd` | 런타임·호환 |
| `godot/scripts/characters/smasher_plasma_fx_host.gd` | 런타임·호환 |
| `godot/scripts/core/battle_boot_resource_prewarm_controller.gd` | 런타임·호환 |
| `godot/scripts/core/battle_playfield_effects_drawer.gd` | 런타임·호환 |
| `godot/scripts/core/battle_playfield_scene_drawer.gd` | 런타임·호환 |
| `godot/scripts/core/battle_scene_runtime_perk_update_driver.gd` | 런타임·호환 |
| `godot/scripts/core/language_settings_data.gd` | 표시·캡처 |
| `godot/scripts/core/match_reset_controller.gd` | 런타임·호환 |
| `godot/scripts/core/match_score_event_controller.gd` | 런타임·호환 |
| `godot/scripts/hud/character_info_overlay_perk_presenter.gd` | 표시·캡처 |
| `godot/scripts/hud/character_info_overlay_stats_presenter.gd` | 표시·캡처 |
| `godot/scripts/hud/character_info_overlay_support.gd` | 표시·캡처 |
| `godot/scripts/hud/character_info_overlay_tooltip_presenter.gd` | 표시·캡처 |
| `godot/scripts/hud/mystic_dice_overlay_renderer.gd` | 표시·캡처 |
| `godot/scripts/hud/runtime_perk_hud_strip_renderer.gd` | 표시·캡처 |
| `godot/scripts/hud/runtime_perk_icon_renderer.gd` | 표시·캡처 |
| `godot/scripts/hud/runtime_perk_overlay_renderer.gd` | 표시·캡처 |
| `godot/scripts/items/active_item_catalog.gd` | 획득·오퍼 정책 |
| `godot/scripts/items/active_item_debug_spawn_menu.gd` | 획득·오퍼 정책 |
| `godot/scripts/items/active_item_effect_action_facade.gd` | 런타임·호환 |
| `godot/scripts/items/active_item_effect_controller.gd` | 런타임·호환 |
| `godot/scripts/items/active_item_effect_router.gd` | 런타임·호환 |
| `godot/scripts/items/mythic_item_owner_syncer.gd` | 런타임·호환 |
| `godot/scripts/tower_ascent/tower_ascent_perk_candidate_policy.gd` | 획득·오퍼 정책 |
| `godot/scripts/tower_ascent/tower_ascent_taiji_elder_node.gd` | 획득·오퍼 정책 |
| `godot/scripts/tower_ascent/tower_ascent_training_offer_builder.gd` | 획득·오퍼 정책 |
| `godot/scripts/tower_ascent/tower_ascent_tuning.gd` | 획득·오퍼 정책 |
| `godot/scripts/tower_ascent/tower_combat_owner_checkpoint.gd` | 런타임·호환 |
| `godot/tests/active_item_hq_icon_collection_smoke.gd` | 씰 |
| `godot/tests/battle_boot_resource_prewarm_smoke.gd` | 씰 |
| `godot/tests/character_info_live_stats_smoke.gd` | 씰 |
| `godot/tests/feedback17_t3_activation_expansion_smoke.gd` | 씰 |
| `godot/tests/feedback22_eb_numbers_copy_smoke.gd` | 씰 |
| `godot/tests/mystic_dice_active_item_smoke.gd` | 씰 |
| `godot/tests/mystic_dice_display_projection_smoke.gd` | 씰 |
| `godot/tests/mystic_dice_modal_commit_smoke.gd` | 씰 |
| `godot/tests/mystic_dice_modal_flow_smoke.gd` | 씰 |
| `godot/tests/mystic_dice_modal_input_smoke.gd` | 씰 |
| `godot/tests/mystic_dice_offer_rotation_smoke.gd` | 씰 |
| `godot/tests/mystic_dice_overlay_renderer_smoke.gd` | 씰 |
| `godot/tests/mystic_dice_paddle_effect_smoke.gd` | 씰 |
| `godot/tests/mystic_dice_stat_apply_smoke.gd` | 씰 |
| `godot/tests/mystic_dice_state_smoke.gd` | 씰 |
| `godot/tests/perk_fusion_localization_smoke.gd` | 씰 |
| `godot/tests/perk_status_owned_tooltip_smoke.gd` | 씰 |
| `godot/tests/perk_status_panel_render_capture_smoke.gd` | 씰 |
| `godot/tests/physique_training_category_smoke.gd` | 씰 |
| `godot/tests/runtime_perk_choice_finish_flow_smoke.gd` | 씰 |
| `godot/tests/runtime_perk_choice_open_flow_smoke.gd` | 씰 |
| `godot/tests/runtime_perk_display_projection_state_refactor_smoke.gd` | 씰 |
| `godot/tests/runtime_perk_fusion_offer_integration_smoke.gd` | 씰 |
| `godot/tests/runtime_perk_mystic_dice_runtime_state_refactor_smoke.gd` | 씰 |
| `godot/tests/stutter_f_mastery_apply_smoke.gd` | 씰 |
| `godot/tests/support/tower_combat_checkpoint_fixture.gd` | 씰 |
| `godot/tests/tower_ascent_taiji_elder_node_smoke.gd` | 씰 |
| `godot/tests/tower_shop_item_price_table_smoke.gd` | 씰 |
| `godot/tools/mystic_dice_active_item_icon_qa.gd` | 표시·캡처 |
| `godot/tools/mystic_dice_overlay_capture.gd` | 표시·캡처 |
| `godot/tools/mystic_dice_paddle_aura_qa.gd` | 표시·캡처 |
| `godot/tools/runtime_perk_traditional_choice_capture.gd` | 표시·캡처 |
| `godot/tools/tower_shop_screen_redesign_visual_qa.gd` | 표시·캡처 |
