extends SceneTree

const CharacterInfoOverlayPerkPresenter := preload(
	"res://scripts/hud/character_info_overlay_perk_presenter.gd"
)
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const UpgradeFixture := preload(
	"res://tests/support/feedback13_upgrade_modal_production_fixture.gd"
)

const TARGET_PERK_ID := "star_detector"
const CROWN_PERK_ID := "transcendent_crown"
const VIEW_SIZE := Vector2i(1400, 1050)
const VISUAL_QA_ENV := "BACKLOG_EG_REWARD_RAW_RANK_VISUAL_QA"
const VISUAL_QA_OUTPUT := (
	"res://.godot/codex_captures/backlog_eg/reward_raw_rank_crown.png"
)

var _failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	LanguageSettings.set_test_locale_override(LanguageSettings.LANGUAGE_KOREAN)
	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(viewport)
	var fixture := UpgradeFixture.new()
	_expect(
		fixture.build(viewport, Vector2(VIEW_SIZE)),
		"production reward-pick fixture must start"
	)
	if fixture.reward_state != null:
		_configure_crown_raw_rank_fixture(fixture)
		await _verify_reward_surface_draw_uses_raw_rank(fixture)
		if OS.get_environment(VISUAL_QA_ENV) == "1":
			await _capture_reward_surface_visual(viewport, fixture)
		_verify_upgrade_surface_uses_raw_rank(fixture)
		_verify_upgrade_commit_and_battle_projection(fixture)
	fixture.dispose()
	viewport.queue_free()
	LanguageSettings.set_test_locale_override("")
	await process_frame
	if _failures.is_empty():
		print(
			"feedback18_bd1_raw_projection_seal: crown=1 raw_before=1 raw_after=2 "
			+ "upgrade_cost=3 battle_effective_before=3 owner_raw_projection=1"
		)
		print("feedback18_bd1_reward_upgrade_raw_projection_smoke: ok")
		quit(0)
		return
	for failure: String in _failures:
		push_error(failure)
	quit(1)


func _configure_crown_raw_rank_fixture(fixture: Object) -> void:
	fixture.runtime_state.runtime_skill_levels = {
		TARGET_PERK_ID: 1,
		CROWN_PERK_ID: 1,
	}
	_expect(
		bool(fixture.runtime_state.set_item_perk_level_bonus(2)),
		"Crown fixture must install its +2 effective-level source"
	)
	fixture.reward_state.set("_perk_slot_status_dirty", true)
	fixture.reward_state.call("_refresh_perk_slot_status_if_needed")
	_expect(
		int(fixture.runtime_state.get_runtime_skill_level(TARGET_PERK_ID)) == 3,
		"Crown fixture must make raw rank one diverge to effective peak rank three"
	)


func _verify_reward_surface_draw_uses_raw_rank(fixture: Object) -> void:
	fixture.owner.request_battle_redraw()
	await process_frame
	await process_frame
	var receipt: Dictionary = (
		fixture.renderer_proxy.renderer.get_last_tower_reward_status_badge_draw_receipt()
	)
	var crown_badge := _find_entry(
		receipt.get("badges", []) as Array,
		"canonical_id",
		TARGET_PERK_ID
	)
	_expect(
		fixture.owner.production_draw_count > 0
		and bool(receipt.get("used_fallback", false))
		and bool(receipt.get("owner_raw_projection", false)),
		"the production reward draw must reach the raw-projection status fallback"
	)
	_expect(
		str(crown_badge.get("badge_text", "")) == "1성"
		and int(crown_badge.get("base_level", 0)) == 1
		and int(crown_badge.get("effective_level", 0)) == 1,
		"the actually drawn Crown fixture badge must remain raw 1성 instead of 극성"
	)
	_expect(
		bool(fixture.runtime_state.runtime_skill_levels.erase(CROWN_PERK_ID))
		and bool(fixture.runtime_state.set_item_perk_level_bonus(0)),
		"the no-Crown control must remove both Crown ownership and its level bonus"
	)
	fixture.reward_state.set("_perk_slot_status_dirty", true)
	fixture.reward_state.call("_refresh_perk_slot_status_if_needed")
	fixture.owner.request_battle_redraw()
	await process_frame
	await process_frame
	var control_receipt: Dictionary = (
		fixture.renderer_proxy.renderer.get_last_tower_reward_status_badge_draw_receipt()
	)
	var control_badge := _find_entry(
		control_receipt.get("badges", []) as Array,
		"canonical_id",
		TARGET_PERK_ID
	)
	_expect(
		str(control_badge.get("badge_text", "")) == "1성"
		and int(control_badge.get("effective_level", 0)) == 1,
		"without Crown, the production reward draw must keep the existing 1성 badge"
	)
	fixture.runtime_state.runtime_skill_levels[CROWN_PERK_ID] = 1
	_expect(
		bool(fixture.runtime_state.set_item_perk_level_bonus(2))
		and int(fixture.runtime_state.get_runtime_skill_level(TARGET_PERK_ID)) == 3,
		"restoring Crown must still project raw rank one to effective rank three in gameplay"
	)
	fixture.reward_state.set("_perk_slot_status_dirty", true)
	fixture.reward_state.call("_refresh_perk_slot_status_if_needed")


func _capture_reward_surface_visual(viewport: SubViewport, fixture: Object) -> void:
	_expect(
		not DisplayServer.get_name().to_lower().contains("headless"),
		"raw-rank visual QA requires a real window"
	)
	_expect(
		RenderingServer.get_rendering_device() != null,
		"raw-rank visual QA requires Vulkan"
	)
	fixture.owner.request_battle_redraw()
	for _frame_index in range(4):
		await process_frame
	var receipt: Dictionary = (
		fixture.renderer_proxy.renderer.get_last_tower_reward_status_badge_draw_receipt()
	)
	var crown_badge := _find_entry(
		receipt.get("badges", []) as Array,
		"canonical_id",
		TARGET_PERK_ID
	)
	_expect(
		str(crown_badge.get("badge_text", "")) == "1성"
		and int(fixture.runtime_state.get_runtime_skill_level(TARGET_PERK_ID)) == 3,
		"Crown visual capture must pair a raw 1성 badge with effective gameplay level three"
	)
	var output_path := ProjectSettings.globalize_path(VISUAL_QA_OUTPUT)
	var output_dir := output_path.get_base_dir()
	_expect(
		DirAccess.make_dir_recursive_absolute(output_dir) == OK,
		"raw-rank visual capture directory must be writable"
	)
	var image := viewport.get_texture().get_image()
	_expect(
		image != null
		and not image.is_empty()
		and image.get_size() == VIEW_SIZE
		and image.save_png(output_path) == OK,
		"raw-rank visual capture must save the production reward surface"
	)
	if _failures.is_empty():
		print(
			"backlog_eg_reward_raw_rank_visual_qa: badge_raw=1 effective=3 "
			+ "production_draw=1 vulkan=1 evidence=%s" % output_path
		)


func _verify_upgrade_surface_uses_raw_rank(fixture: Object) -> void:
	var status_model_value: Variant = fixture.reward_state.call(
		"_get_status_interaction_model",
		Vector2(VIEW_SIZE)
	)
	var status_model: Dictionary = (
		status_model_value as Dictionary
		if status_model_value is Dictionary
		else {}
	)
	var status_cell := _find_entry(
		status_model.get("cells", []) as Array,
		"canonical_id",
		TARGET_PERK_ID
	)
	var status_entry: Dictionary = status_cell.get("entry", {}) as Dictionary
	_expect(
		int(status_cell.get("base_level", 0)) == 1
		and int(status_cell.get("effective_level", 0)) == 1
		and int(status_entry.get("level", 0)) == 1,
		"owned-upgrade ledger must paint raw rank one despite Crown projection"
	)
	_expect(
		str(status_entry.get("_level_text", "")) == "1성"
		and fixture.renderer_proxy.renderer.get_status_badge_text(status_entry) == "1성",
		"owned-upgrade card badge must remain 1성 instead of projected 극성"
	)
	_expect(
		fixture.open_upgrade_via_production_input(TARGET_PERK_ID),
		"production BattleSceneInputController must open the raw-rank upgrade modal"
	)
	var modal: Dictionary = fixture.get_modal()
	var cards: Array = modal.get("cards", []) as Array
	_expect(
		int(modal.get("base_level", 0)) == 1
		and int(modal.get("effective_level", 0)) == 1
		and int(modal.get("target_level", 0)) == 2
		and int(modal.get("cost", 0)) == 3
		and bool(modal.get("confirm_enabled", false)),
		"upgrade eligibility, target, and price must all follow raw rank one"
	)
	_expect(
		cards.size() == 2
		and int((cards[0] as Dictionary).get("display_level", 0)) == 1
		and int((cards[1] as Dictionary).get("display_level", 0)) == 2,
		"upgrade comparison cards must show raw rank one to raw rank two"
	)


func _verify_upgrade_commit_and_battle_projection(fixture: Object) -> void:
	var before_snapshot: Dictionary = fixture.runtime_state.get_snapshot()
	var before_battle_entries := CharacterInfoOverlayPerkPresenter.build_acquired_perks(
		fixture.runtime_state.runtime_skill_levels,
		fixture.catalog,
		fixture.runtime_state,
		before_snapshot
	)
	var before_battle_entry := _find_entry(
		before_battle_entries,
		"id",
		TARGET_PERK_ID
	)
	_expect(
		int(before_battle_entry.get("base_level", 0)) == 1
		and int(before_battle_entry.get("level", 0)) == 3
		and str(before_battle_entry.get("_level_text", "")) == "극성",
		"battle/TAB presenter must retain Crown-projected 극성 (GRT-041)"
	)

	var confirm_center: Vector2 = fixture.get_action_center("confirm")
	fixture.route_mouse_button(confirm_center, true)
	fixture.route_mouse_button(confirm_center, false)
	_expect(
		fixture.flow.upgrade_calls == 1
		and fixture.flow.upgrade_costs == [3]
		and fixture.flow.upgrade_targets == [2]
		and int(fixture.flow.balances.get("muhon", 0)) == 27
		and int(fixture.runtime_state.runtime_skill_levels.get(TARGET_PERK_ID, 0)) == 2,
		"production upgrade must debit three Muhon and commit raw rank two exactly once"
	)
	var after_battle_entries := CharacterInfoOverlayPerkPresenter.build_acquired_perks(
		fixture.runtime_state.runtime_skill_levels,
		fixture.catalog,
		fixture.runtime_state,
		fixture.runtime_state.get_snapshot()
	)
	var after_battle_entry := _find_entry(
		after_battle_entries,
		"id",
		TARGET_PERK_ID
	)
	_expect(
		int(after_battle_entry.get("base_level", 0)) == 2
		and int(after_battle_entry.get("level", 0)) == 4
		and str(after_battle_entry.get("_level_text", "")) == "극성 +1",
		"battle/TAB presenter must keep effective projection after raw upgrade commit"
	)


func _find_entry(entries: Array, key: String, expected: String) -> Dictionary:
	for entry_value: Variant in entries:
		if entry_value is Dictionary and str((entry_value as Dictionary).get(key, "")) == expected:
			return (entry_value as Dictionary).duplicate(true)
	return {}


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
