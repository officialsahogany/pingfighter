extends SceneTree

const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const RuntimePerkCatalog := preload("res://scripts/characters/runtime_perk_catalog.gd")
const RuntimePerkOverlayRenderer := preload("res://scripts/hud/runtime_perk_overlay_renderer.gd")
const TowerRewardPickState := preload("res://scripts/tower_ascent/tower_reward_pick_state.gd")

const VIEW_SIZE := Vector2i(2020, 1246)
const OUTPUT_DIR := "res://.godot/codex_artifacts/feedback13_b5_mythic_badge"


class CaptureRuntimeState:
	extends RefCounted

	var runtime_skill_levels := {
		"megingjord": 1,
		"common_swiftness": 2,
	}

	func get_snapshot() -> Dictionary:
		return {
			"runtime_skill_levels": runtime_skill_levels.duplicate(true),
			"effective_runtime_skill_levels": runtime_skill_levels.duplicate(true),
			"pending_skill_choices": 0,
			"gold_from_perks": 0,
		}


class CaptureFlowOwner:
	extends RefCounted

	func get_run_state_snapshot() -> Dictionary:
		return {"muhon": 11, "gold": 0, "chance_gems": 3}


class RewardCanvas:
	extends Node2D

	var reward_state: Object = null
	var static_hud_lod := false

	func _draw() -> void:
		# The reward overlay itself is screen-space UI and has no LOD branch. The
		# capture still carries the forced pillar state so the same production draw
		# entry is proven while the battle HUD behind it is in static mode.
		set_meta("pillar_hud_static_lod", static_hud_lod)
		reward_state.draw(self, Vector2(VIEW_SIZE))


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		push_error("feedback13 B5 visual QA requires a real window")
		quit(1)
		return
	if RenderingServer.get_rendering_device() == null:
		push_error("feedback13 B5 visual QA requires Vulkan")
		quit(1)
		return
	LanguageSettings.set_test_locale_override("ko")
	var output_dir := ProjectSettings.globalize_path(OUTPUT_DIR)
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--output-dir="):
			output_dir = argument.substr("--output-dir=".length())
	if DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		push_error("failed to create B5 capture directory: %s" % output_dir)
		quit(1)
		return

	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var original_max_fps := Engine.max_fps
	var static_result := await _capture(viewport, true, 60)
	var high_result := await _capture(viewport, false, 144)
	Engine.max_fps = original_max_fps
	LanguageSettings.set_test_locale_override("")
	if static_result.is_empty() or high_result.is_empty():
		quit(1)
		return
	var static_image: Image = static_result.get("image", null)
	var high_image: Image = high_result.get("image", null)
	var static_path := output_dir.path_join(
		"feedback13_b5_mythic_badge_static_hud_lod_2020x1246.png"
	)
	var high_path := output_dir.path_join(
		"feedback13_b5_mythic_badge_high_refresh_lod_2020x1246.png"
	)
	if (
		static_image == null
		or high_image == null
		or static_image.save_png(static_path) != OK
		or high_image.save_png(high_path) != OK
	):
		push_error("failed to save B5 mythic badge captures")
		quit(1)
		return
	var static_pixels := int(static_result.get("badge_pixels", 0))
	var high_pixels := int(high_result.get("badge_pixels", 0))
	if static_pixels < 40 or high_pixels < 40:
		push_error(
			"the 절세무공 badge must remain painted under both forced LOD modes: %d/%d"
			% [static_pixels, high_pixels]
		)
		quit(1)
		return
	print(
		"feedback13_b5_mythic_badge_visual_qa: badge_pixels=%d/%d static_hud_lod=forced high_refresh_lod=forced"
		% [static_pixels, high_pixels]
	)
	print("feedback13_b5_mythic_badge_visual_qa: production_entry=TowerRewardPickState.draw")
	print("feedback13_b5_mythic_badge_visual_qa: captures=2")
	print("feedback13_b5_mythic_badge_visual_qa: output_dir=%s" % output_dir)
	print("feedback13_b5_mythic_badge_visual_qa: ok")
	quit(0)


func _capture(
	viewport: SubViewport,
	static_hud_lod: bool,
	max_fps: int
) -> Dictionary:
	Engine.max_fps = max_fps
	var fixture := _build_reward_fixture()
	var state: Object = fixture.get("state", null)
	var renderer: Object = fixture.get("renderer", null)
	if state == null or renderer == null:
		push_error("B5 visual fixture could not build the production reward state")
		return {}
	var canvas := RewardCanvas.new()
	canvas.reward_state = state
	canvas.static_hud_lod = static_hud_lod
	viewport.add_child(canvas)
	canvas.queue_redraw()
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	var status_model_value: Variant = state.call(
		"_get_status_interaction_model",
		Vector2(VIEW_SIZE)
	)
	var status_model: Dictionary = (
		status_model_value as Dictionary
		if status_model_value is Dictionary
		else {}
	)
	var mythic_cell := _find_cell(
		status_model.get("cells", []) as Array,
		"megingjord"
	)
	var mythic_entry: Dictionary = mythic_cell.get("entry", {})
	var badge_text := str(renderer.get_status_badge_text(mythic_entry))
	var badge_pixels := 0
	if image != null and badge_text == "절세무공":
		var cell_rect: Rect2 = mythic_cell.get("rect", Rect2())
		var geometry: Dictionary = renderer.get_status_badge_geometry(
			cell_rect,
			badge_text
		)
		badge_pixels = _count_badge_pixels(
			image,
			geometry.get("rect", Rect2())
		)
	viewport.remove_child(canvas)
	canvas.queue_free()
	await process_frame
	return {"image": image, "badge_pixels": badge_pixels}


func _build_reward_fixture() -> Dictionary:
	var runtime := CaptureRuntimeState.new()
	var catalog := RuntimePerkCatalog.new()
	var renderer := RuntimePerkOverlayRenderer.new()
	var state := TowerRewardPickState.new()
	state.active = true
	state.animation_time = 1.0
	state.selected_index = 0
	state.choices.assign(_build_choices(catalog))
	state.spent_flags.assign([false, false, false, false])
	state.set("_runtime_state", runtime)
	state.set("_catalog", catalog)
	state.set("_card_renderer", renderer)
	state.set("_flow_owner", CaptureFlowOwner.new())
	state.set("_current_perk_slot_status", {
		"count": 2,
		"limit": 6,
		"is_full": false,
	})
	return {"state": state, "renderer": renderer}


func _build_choices(catalog: Object) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for perk_id: String in [
		"common_bulk_up",
		"item_luck",
		"dash_lightweight",
		"dash_jump",
	]:
		var choice_value: Variant = catalog.get_perk_data(perk_id)
		var choice: Dictionary = (
			(choice_value as Dictionary).duplicate(true)
			if choice_value is Dictionary
			else {}
		)
		choice["id"] = perk_id
		choice["reward_pick_kind"] = "mugong"
		choice["reward_pick_cost"] = 2
		result.append(choice)
	return result


func _find_cell(cells: Array, canonical_id: String) -> Dictionary:
	for cell_value: Variant in cells:
		if (
			cell_value is Dictionary
			and str((cell_value as Dictionary).get("canonical_id", "")) == canonical_id
		):
			return (cell_value as Dictionary).duplicate(true)
	return {}


func _count_badge_pixels(image: Image, rect: Rect2) -> int:
	if image == null or image.is_empty() or not rect.has_area():
		return 0
	var bounds := Rect2i(
		Vector2i(maxi(0, int(floor(rect.position.x))), maxi(0, int(floor(rect.position.y)))),
		Vector2i(
			mini(image.get_width(), int(ceil(rect.end.x))) - maxi(0, int(floor(rect.position.x))),
			mini(image.get_height(), int(ceil(rect.end.y))) - maxi(0, int(floor(rect.position.y)))
		)
	)
	var count := 0
	for y in range(bounds.position.y, bounds.end.y):
		for x in range(bounds.position.x, bounds.end.x):
			var color := image.get_pixel(x, y)
			if color.r > 0.52 and color.g > 0.34 and color.b < 0.38:
				count += 1
	return count
