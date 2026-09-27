# G1 푸시 준비 착지와 본 트리 미커밋 작업의 겹침 (관제탑 기록, 2026-09-27)

Codex G1(`codex/push-readiness-20260926`, 끝 `e0cfab206`, 기준 `8d21e065a`)의 파일 103개를 관제탑이 HEAD 에 착지했다.
A 15·B 61 수정, pre-push 스캔·러너 fixture 복원, 보고서 `docs/push_readiness_report_2026_09_26.md` 와 증거 8개를 포함한다.
기준 이후 HEAD 에 들어온 커밋과 겹치는 파일은 0개라 커밋은 G1 블롭 그대로다.

## 본 트리 반영 범위

- 쓴 것: 새 파일과 본 트리에서 깨끗했던 파일 16개(보고서·증거 9, `menu_shader_prewarmer.gd`, `verify_pre_push_full_dispatch.ps1`,
  `tower_node_arrival_cloud_reveal.gd`, 테스트·fixture 3, `prepare_ember_scoreboard_flame_panel_qa.py`).
- 쓰지 않은 것: 아래 87개. 다른 레인의 미커밋 수정이 있는 86개와, 본 트리에 같은 경로의 미추적 파일(내용 다름)이 있는
  `stage5_inferno_geometry.gd` 1개다. 본 트리는 그 레인들의 작업 상태를 그대로 유지한다.

## 이 파일들의 미커밋 수정을 착지하는 세션에게

- **작업 트리 파일을 통째로 올리지 말 것.** 이 87개는 HEAD 에 G1 수정이 들어갔지만 작업 트리에는 없다. 통째로 올리면 G1 의 수정이
  되돌아간다. 현재 HEAD 를 기준으로 3-way 로 합치고, 착지 뒤 `git diff <부모> <착지> -- <경로>` 에 G1 줄을 지우는 변경이 없는지 확인한다.
- G1 의 테스트 수정(B)은 HEAD 생산 코드 기준 기대값이다. 생산 코드를 함께 바꾸는 레인은 자기 기대값으로 바꾸되, 그 근거를 커밋에 적는다.
- `godot/scripts/stages/stage5/stage5_inferno_geometry.gd`: G1 은 홍련 종료 누수(RID 12개) 수리를 위해 이 경로에 새 파일을 만들었다.
  본 트리의 같은 이름 미추적 파일(9/19)과 내용이 다르다. 그 레인은 HEAD 판과 합쳐서 착지한다.

## 남은 항목

- C(다른 레인 착지 필요): CI 등록·HEAD 부재 테스트 3개(battle_fx_scope_contract, mika_hanmiryang 2개, 허용 목록 등재),
  `.import` 없는 PNG 27개, 정산 보스 아이콘 4개, Void Phantom `VOID_PHANTOM_REVEAL_DASH_MAX_DISTANCE`, 지도 경계 FX 의존.
- E(사용자 결정 2026-09-27, 후속 커밋): 로딩 예열 상한을 스크립트 364·텍스처 71 로 갱신, 1층 지도 그리기 예산은 1536 이하면 허용,
  광장 R1 준비 테스트는 CI·pre-push 목록에서 제외(파일 유지), 기둥 활주 그림은 크기 유지·기둥 안으로 잘라내기.

## 겹친 파일 87개

| 경로 | 본 트리 상태(착지 시점) |
|---|---|
| `.github/workflows/godot-ci.yml` | 본 트리 수정 +56-2 |
| `docs/godot_module_ownership_ledger.md` | 본 트리 수정 +1602-253 |
| `docs/godot_port_architecture.md` | 본 트리 수정 +1084-180 |
| `godot/scripts/characters/runtime_perk_overflow_descriptions.gd` | 본 트리 수정 +43-11 |
| `godot/scripts/core/battle_playfield_effects_drawer.gd` | 본 트리 수정 +5-2 |
| `godot/scripts/core/battle_pso_prewarmer.gd` | 본 트리 수정 +75-75 |
| `godot/scripts/core/boot_flow_scene.gd` | 본 트리 수정 +16-0 |
| `godot/scripts/hud/character_info_overlay_prewarm_text_utils.gd` | 본 트리 수정 +7-14 |
| `godot/scripts/items/mythic_item_catalog_icon_metadata.gd` | 본 트리 수정 +1-1 |
| `godot/scripts/items/mythic_item_hermes_field_renderer.gd` | 본 트리 수정 +5-4 |
| `godot/scripts/resources/project_resource_loader.gd` | 본 트리 수정 +583-331 |
| `godot/scripts/stages/stage1/stage1_pillar_hud_scene_drawer.gd` | 본 트리 수정 +28-10 |
| `godot/scripts/stages/stage5/stage5_hongryun_playfield_renderer.gd` | 본 트리 수정 +18-43 |
| `godot/scripts/stages/stage5/stage5_inferno_geometry.gd` | 본 트리 미추적(내용 다름) |
| `godot/scripts/stages/stage5/stage5_inferno_playfield_clip.gd` | 본 트리 수정 +4-9 |
| `godot/scripts/tower_ascent/tower_ascent_flow_runtime.gd` | 본 트리 수정 +4-24 |
| `godot/scripts/ui/character_live_preview.gd` | 본 트리 수정 +124-152 |
| `godot/tests/active_item_effect_controller_reset_smoke.gd` | 본 트리 수정 +22-98 |
| `godot/tests/battle_boot_resource_prewarm_smoke.gd` | 본 트리 수정 +42-15 |
| `godot/tests/battle_fx_map_boundary_smoke.gd` | 본 트리 수정 +13-2 |
| `godot/tests/battle_shader_pso_coverage_seal_smoke.gd` | 본 트리 수정 +6-39 |
| `godot/tests/boss_card_collider_all_stages_smoke.gd` | 본 트리 수정 +103-8 |
| `godot/tests/boss_card_per_slot_bumper_smoke.gd` | 본 트리 수정 +8-2 |
| `godot/tests/boss_skill_card_cooldown_contract_smoke.gd` | 본 트리 수정 +165-8 |
| `godot/tests/boss_skill_card_trigger_marker_contract_smoke.gd` | 본 트리 수정 +16-1 |
| `godot/tests/character_info_lingpet_duration_bar_smoke.gd` | 본 트리 수정 +21-3 |
| `godot/tests/character_info_stat_source_attribution_smoke.gd` | 본 트리 수정 +60-15 |
| `godot/tests/character_selection_viper_start_smoke.gd` | 본 트리 수정 +9-8 |
| `godot/tests/ember_round_presentation_smoke.gd` | 본 트리 수정 +61-24 |
| `godot/tests/ember_top_mini_row_visual_qa.gd` | 본 트리 수정 +115-36 |
| `godot/tests/feedback12_r6_laurel_leaf_projection_smoke.gd` | 본 트리 수정 +18-10 |
| `godot/tests/feedback13_v4_upgrade_success_flame_smoke.gd` | 본 트리 수정 +5-3 |
| `godot/tests/feedback14_upgrade_card_ui_smoke.gd` | 본 트리 수정 +13-10 |
| `godot/tests/feedback15_n5_guardian_duration_icon_fill_smoke.gd` | 본 트리 수정 +5-5 |
| `godot/tests/feedback16_t5_active_item_duration_gauge_smoke.gd` | 본 트리 수정 +14-11 |
| `godot/tests/feedback17_y_approved_icon_wiring_smoke.gd` | 본 트리 수정 +6-4 |
| `godot/tests/feedback19_cd2_rare_ascension_icon_wiring_smoke.gd` | 본 트리 수정 +30-6 |
| `godot/tests/feedback23_r1_static_cache_smoke.gd` | 본 트리 수정 +15-8 |
| `godot/tests/fixtures/mugong_card_copy_20260912.json` | 본 트리 수정 +5-4 |
| `godot/tests/frame_cost_p1_context_smoke.gd` | 본 트리 수정 +11-2 |
| `godot/tests/hud_obstacle_ball_bounce_smoke.gd` | 본 트리 수정 +25-12 |
| `godot/tests/lingpet_egg_runtime_smoke.gd` | 본 트리 수정 +88-135 |
| `godot/tests/mugong_card_copy_style_smoke.gd` | 본 트리 수정 +21-5 |
| `godot/tests/mystic_dice_overlay_renderer_smoke.gd` | 본 트리 수정 +4-2 |
| `godot/tests/mythic_perk_offer_chance_smoke.gd` | 본 트리 수정 +20-1 |
| `godot/tests/perk_fusion_confirm_readability_smoke.gd` | 본 트리 수정 +18-10 |
| `godot/tests/perk_fusion_display_consumer_smoke.gd` | 본 트리 수정 +45-14 |
| `godot/tests/perk_fusion_spellbreaker_ward_fx_smoke.gd` | 본 트리 수정 +33-24 |
| `godot/tests/perk_fusion_triumph_kindle_smoke.gd` | 본 트리 수정 +52-4 |
| `godot/tests/perk_offer_owned_upgrade_priority_smoke.gd` | 본 트리 수정 +61-20 |
| `godot/tests/perk_polish_amplify_smoke.gd` | 본 트리 수정 +18-2 |
| `godot/tests/perk_slot_limit_smoke.gd` | 본 트리 수정 +3-3 |
| `godot/tests/route_aim_bumper_payload_gate_smoke.gd` | 본 트리 수정 +25-2 |
| `godot/tests/route_aim_full_bleed_vulkan_qa.gd` | 본 트리 수정 +46-14 |
| `godot/tests/runtime_perk_progression_equivalence_smoke.gd` | 본 트리 수정 +27-8 |
| `godot/tests/skill_orb_spring_launch_smoke.gd` | 본 트리 수정 +12-5 |
| `godot/tests/stage6_wide_mobile_parity_smoke.gd` | 본 트리 수정 +3-1 |
| `godot/tests/stage7_akamu_golden_clone_starpoint_smoke.gd` | 본 트리 수정 +13-0 |
| `godot/tests/stutter_b_boot_warmup_smoke.gd` | 본 트리 수정 +48-18 |
| `godot/tests/stutter_f_boot_split_smoke.gd` | 본 트리 수정 +26-4 |
| `godot/tests/stutter_h_loading_frame_count_smoke.gd` | 본 트리 수정 +46-19 |
| `godot/tests/support/tower_ascent_run_save_fanout_fixture.gd` | 본 트리 수정 +6-2 |
| `godot/tests/tower_ascent_flow_owner_refactor_smoke.gd` | 본 트리 수정 +20-6 |
| `godot/tests/tower_ascent_rest_node_smoke.gd` | 본 트리 수정 +4-3 |
| `godot/tests/tower_ascent_route_serve_smoke.gd` | 본 트리 수정 +71-16 |
| `godot/tests/tower_ascent_route_wrap_escape_smoke.gd` | 본 트리 수정 +24-3 |
| `godot/tests/tower_ascent_run_settlement_smoke.gd` | 본 트리 수정 +41-33 |
| `godot/tests/tower_ascent_run_stats_smoke.gd` | 본 트리 수정 +27-7 |
| `godot/tests/tower_ascent_settlement_renderer_smoke.gd` | 본 트리 수정 +8-2 |
| `godot/tests/tower_ascent_vertical_slice_smoke.gd` | 본 트리 수정 +21-5 |
| `godot/tests/tower_event_combat_lifecycle_smoke.gd` | 본 트리 수정 +15-7 |
| `godot/tests/tower_feedback13_question_node_integration_smoke.gd` | 본 트리 수정 +2-2 |
| `godot/tests/tower_floor_entry_title_production_smoke.gd` | 본 트리 수정 +8-0 |
| `godot/tests/tower_guardian_spring_stage2_smoke.gd` | 본 트리 수정 +3-3 |
| `godot/tests/tower_noncombat_node_background_contract_smoke.gd` | 본 트리 수정 +87-5 |
| `godot/tests/tower_noncombat_node_background_retention_smoke.gd` | 본 트리 수정 +29-5 |
| `godot/tests/tower_reward_pick_smoke.gd` | 본 트리 수정 +35-14 |
| `godot/tests/tower_reward_pick_upgrade_rework_smoke.gd` | 본 트리 수정 +16-7 |
| `godot/tests/tower_training_timing_judgment_smoke.gd` | 본 트리 수정 +42-2 |
| `godot/tests/training_card_accumulated_copy_smoke.gd` | 본 트리 수정 +30-5 |
| `godot/tests/training_card_stat_preview_smoke.gd` | 본 트리 수정 +50-17 |
| `godot/tests/treasure_map_perk_port_smoke.gd` | 본 트리 수정 +7-4 |
| `godot/tests/wide_letterbox_band_grade_smoke.gd` | 본 트리 수정 +7-4 |
| `godot/tools/ember_scoreboard_flame_panel_visual_qa.gd` | 본 트리 수정 +11-3 |
| `godot/tools/run_pre_push_checks.ps1` | 본 트리 수정 +96-14 |
| `godot/tools/tests/stutter_f_native_io_guard.ps1` | 본 트리 수정 +17-3 |
| `godot/tools/verify_nightly_export_stage.ps1` | 본 트리 수정 +50-8 |
