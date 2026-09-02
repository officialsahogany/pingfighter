extends SceneTree

const PerkConversionFlags := preload(
	"res://scripts/characters/perk_conversion_flags.gd"
)
const LanguageSettings := preload(
	"res://scripts/core/language_settings.gd"
)
const RuntimePerkState := preload(
	"res://scripts/characters/runtime_perk_state.gd"
)
const TowerAscentFeatureFlags := preload(
	"res://scripts/tower_ascent/tower_ascent_feature_flags.gd"
)
const TowerAscentFlowOwner := preload(
	"res://scripts/tower_ascent/tower_ascent_flow_owner.gd"
)
const TowerAscentFlowRenderer := preload(
	"res://scripts/tower_ascent/tower_ascent_flow_renderer.gd"
)
const RuntimePerkOverlayRenderer := preload(
	"res://scripts/hud/runtime_perk_overlay_renderer.gd"
)
const TowerAscentNodeModalState := preload(
	"res://scripts/tower_ascent/tower_ascent_node_modal_state.gd"
)
const TowerRpgDialogueChromeAssetCatalog := preload(
	"res://scripts/tower_ascent/tower_rpg_dialogue_chrome_asset_catalog.gd"
)
const TowerRpgDialogueRenderer := preload(
	"res://scripts/tower_ascent/tower_rpg_dialogue_renderer.gd"
)
const TowerRpgDialogueState := preload(
	"res://scripts/tower_ascent/tower_rpg_dialogue_state.gd"
)
const BattleResources := preload(
	"res://scripts/resources/battle_resources.gd"
)

const VIEW_SIZE := Vector2i(2020, 1246)
const OUTPUT_DIR := "res://.godot/codex_captures/tower_training_relayout"
const ALLOWED_TRAINING_IDS: Array[String] = [
	"physique_move_speed",
	"physique_dash_distance",
	"physique_paddle_size",
	"physique_max_gauge",
]
const STORAGE_TRAINING_IDS: Array[String] = [
	"physique_storage",
	"physique_move_speed",
	"physique_dash_distance",
	"physique_paddle_size",
]

# Independent acceptance geometry. Keep this fixed-reference board separate
# from the production layout constants so a production drift cannot move both
# halves of the visual comparison together.
const ACCEPTED_MODAL_RECT := Rect2(24.0, 28.0, 712.0, 694.0)
const ACCEPTED_TITLE_RECT := Rect2(126.0, 52.0, 508.0, 80.0)
const ACCEPTED_TRAINING_CARD_GRID_RECT := Rect2(52.0, 150.0, 245.0, 476.0)
const ACCEPTED_TRAINING_CARD_ROWS := 4
const ACCEPTED_TRAINING_CARD_ROW_GAP := 6.0
const ACCEPTED_TRAINING_STAGE_RECT := Rect2(312.0, 150.0, 405.0, 210.0)
const ACCEPTED_TRAINING_STATS_RECT := Rect2(312.0, 372.0, 405.0, 254.0)
const ACCEPTED_TRAINING_END_WORK_RECT := Rect2(246.0, 638.0, 268.0, 40.0)


class CaptureOwner:
	extends Node2D
	var current_stage := 4
	var selected_character_type := "smasher"
	var special_gauge_max := 500.0
	var runtime_paddle_base_width := 155.0
	var runtime_paddle_base_height := 50.0
	var runtime_paddle_scale := 1.0
	var player_paddle_width := 155.0
	var player_paddle_height := 50.0
	var player_paddle_scale := 1.0
	var player_pos := Vector2(302.5, 700.0)
	var runtime_perk_effective_levels: Dictionary = {}
	var runtime_accessory_slot_bonus := 0
	var runtime_laurel_leaf_count := 0
	var redraw_requests := 0

	func request_battle_redraw() -> void:
		redraw_requests += 1


class CaptureUnlockStore:
	extends RefCounted
	var allowed_ids: Array[String] = []

	func _init(source_ids: Array[String] = ALLOWED_TRAINING_IDS) -> void:
		allowed_ids.assign(source_ids)

	func is_unlocked(_content_type: String, content_id: String) -> bool:
		return allowed_ids.has(content_id)


class CaptureMythicItemRuntime:
	extends RefCounted
	var runtime_state: Object = null

	func _init(runtime_state_value: Object) -> void:
		runtime_state = runtime_state_value

	func refresh_runtime_perk_scaling(owner: Object, _registry: Object) -> void:
		var bonus := 0.0
		if runtime_state != null and runtime_state.has_method("get_physique_training_bonus"):
			bonus = float(runtime_state.get_physique_training_bonus("max_gauge_flat"))
		owner.set("special_gauge_max", 500.0 + bonus)

	func calculate_bluetooth_ring_gauge_charge(base_charge: float) -> float:
		if runtime_state == null or not runtime_state.has_method("get_physique_training_bonus"):
			return base_charge
		var bonus_pct := float(runtime_state.get_physique_training_bonus("hit_gauge_bonus_pct"))
		return base_charge * (1.0 + bonus_pct / 100.0)

	func get_player_paddle_scale() -> float:
		return 1.0


class CaptureBattleResources:
	extends RefCounted
	var cache: Dictionary = {}

	func get_resource_cache() -> Dictionary:
		return cache


class CaptureRegistry:
	extends RefCounted
	var instances: Dictionary = {}

	func get_instance(key: String) -> Variant:
		return instances.get(key, null)

	func get_cached_instance(key: String) -> Variant:
		return instances.get(key, null)


class CaptureCanvas:
	extends Node2D
	var flow: Object = null
	var renderer := TowerAscentFlowRenderer.new()

	func _draw() -> void:
		renderer.draw_fullscreen_node_modal(
			self,
			flow,
			Rect2(Vector2.ZERO, Vector2(VIEW_SIZE))
		)


class DialogueCaptureCanvas:
	extends Node2D
	var model: Dictionary = {}
	var bundle: Dictionary = {}
	var receipt: Dictionary = {}

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), Color("10141b"), true)
		receipt = TowerRpgDialogueRenderer.draw(
			self,
			model,
			false,
			false,
			bundle
		)


var _capture_count := 0
var _failed := false


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		_fail("requires a real window")
		quit(1)
		return
	if RenderingServer.get_rendering_device() == null:
		_fail("requires Vulkan")
		quit(1)
		return
	var output_dir := ProjectSettings.globalize_path(OUTPUT_DIR)
	if DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		_fail("capture directory creation failed")
		quit(1)
		return

	var original_conversion_flag := PerkConversionFlags.is_enabled()
	LanguageSettings.set_test_locale_override(LanguageSettings.LANGUAGE_KOREAN)
	PerkConversionFlags.debug_set_enabled(true)
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)

	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(viewport)
	var owner := CaptureOwner.new()
	viewport.add_child(owner)
	var runtime_state := RuntimePerkState.new()
	var card_renderer := RuntimePerkOverlayRenderer.new()
	card_renderer.prewarm_tower_training_ui_dependencies()
	var registry := CaptureRegistry.new()
	var battle_resources := CaptureBattleResources.new()
	battle_resources.cache = _load_training_texture_cache()
	if battle_resources.cache.size() != 2:
		_fail("production Smasher idle/attack textures did not load")
		_finish_flags(original_conversion_flag)
		quit(1)
		return
	registry.instances = {
		"runtime_perk_state": runtime_state,
		"tower_ascent_unlock_store": CaptureUnlockStore.new(),
		"runtime_perk_overlay_renderer": card_renderer,
		"mythic_item_runtime": CaptureMythicItemRuntime.new(runtime_state),
		"battle_resources": battle_resources,
	}
	var flow := TowerAscentFlowOwner.new()
	flow.set("_active", true)
	flow.set("_phase", 1)
	flow.set("_node_modal_kind", "training")
	flow.set("_current_node_id", "training-relayout-visual")
	flow.set("_map_seed", 689)
	flow.set("_active_owner", owner)
	flow.set("_active_registry", registry)
	var run_state: Object = flow.get("_run_state")
	if not bool(run_state.begin("training-relayout-visual-run", {"muhon": 30})):
		_fail("training visual run state did not begin")
		_finish_flags(original_conversion_flag)
		quit(1)
		return
	flow.call("_prewarm_noncombat_node_background", "training")
	flow.call("_retain_noncombat_node_background", "training")
	flow.call("_open_node_modal")

	var canvas := CaptureCanvas.new()
	canvas.flow = flow
	viewport.add_child(canvas)
	var frames: Array[Image] = []
	var idle := await _capture_frame(
		viewport,
		canvas,
		output_dir.path_join("training_relayout_00_idle.png")
	)
	if idle == null:
		_fail("idle capture failed")
		_finish_flags(original_conversion_flag)
		quit(1)
		return
	frames.append(idle)
	var c01_bundle: Dictionary = canvas.renderer.get_training_ui_art_debug_state()
	var c01_receipt: Dictionary = canvas.renderer.get_training_ui_c01_last_draw_receipt()
	var background_receipt: Dictionary = canvas.renderer.get_noncombat_background_draw_debug_state()
	var background_counts: Dictionary = background_receipt.get(
		"bitmap_draw_count_by_kind",
		{}
	)
	var button_receipt: Dictionary = c01_receipt.get("button_receipt", {})
	if (
		not bool(c01_bundle.get("bundle_ready", false))
		or int(c01_bundle.get("loaded_count", -1)) != 4
		or int(background_counts.get("training", 0)) < 1
		or int(c01_receipt.get("card_chrome_draw_count", -1)) != 4
		or int(c01_receipt.get("stage_panel_draw_count", -1)) != 1
		or int(c01_receipt.get("stats_panel_draw_count", -1)) != 1
		or bool(c01_receipt.get("transparent_margin_flat_backing", true))
		or str(button_receipt.get("route", "")) != "unified_nine_patch"
		or not bool(button_receipt.get("live_text", false))
	):
		_fail("C01 production draw seal failed: %s / %s" % [c01_bundle, c01_receipt])
	if not _failed:
		var hover_model: Dictionary = flow.get_node_modal_view_model(Vector2(VIEW_SIZE))
		var hover_rects: Array = hover_model.get("action_rects", [])
		if hover_rects.size() < 1:
			_fail("training hover capture has no production card rect")
		else:
			flow.set_node_modal_clock_msec_for_tests(5000)
			flow.handle_input(_mouse_motion((hover_rects[0] as Rect2).get_center()))
			flow.set_node_modal_clock_msec_for_tests(5120)
			var hovered_actions: Array = hover_model.get("actions", [])
			var hovered_action: Dictionary = (
				hovered_actions[0] as Dictionary
				if not hovered_actions.is_empty() and hovered_actions[0] is Dictionary
				else {}
			)
			var hovered_choice: Dictionary = hovered_action.get("payload", {}).get(
				"choice",
				{}
			)
			var body_layout := card_renderer.build_tower_node_card_text_layout(
				hovered_action,
				hover_rects[0] as Rect2
			)
			var hover_detail_layout := card_renderer.build_tower_node_hover_detail_layout(
				hovered_action,
				hover_rects[0] as Rect2
			)
			var accumulated_tooltip := str(hovered_choice.get(
				"training_accumulated_tooltip",
				""
			))
			if (
				str(hovered_choice.get("description", "")).contains("(누적")
				or int(body_layout.get("appended_description_row_count", -1)) != 1
				or accumulated_tooltip.is_empty()
				or not " ".join(hover_detail_layout.get("rows", [])).contains(
					accumulated_tooltip
				)
			):
				_fail(
					"DA-2 card/hover cumulative layout seal failed: %s / %s / %s"
					% [hovered_choice, body_layout, hover_detail_layout]
				)
			var hover_frame := await _capture_frame(
				viewport,
				canvas,
				output_dir.path_join("feedback20_da_training_hover.png")
			)
			var hover_receipt: Dictionary = (
				card_renderer.get_tower_training_stats_snapshot_for_tests().get(
					"last_draw_receipt",
					{}
				)
			)
			if (
				hover_frame == null
				or int(hover_receipt.get("highlight_row_index", -1)) < 0
				or int(hover_receipt.get("highlight_drawn_row_index", -1))
					!= int(hover_receipt.get("highlight_row_index", -2))
				or int(hover_receipt.get("highlight_text_draw_count", 0)) != 1
				or not bool(hover_receipt.get("highlight_text_and_gauge_drawn", false))
				or int(hover_receipt.get("highlight_rect_draw_count", -1)) != 0
			):
				_fail(
					"BC-4 production hover did not draw linked text/gauge without a box: %s"
					% hover_receipt
				)
			# UI-008 픽셀 판정: 수령(구조)만으로는 "박스를 안 그렸다"를 증명하지
			# 못한다. 유휴 대비 실제 변경 픽셀로 내부 밝기 상승과 사각 외곽선
			# 부재를 함께 단언한다.
			if hover_frame != null and not _failed:
				_assert_hover_pixel_contract(
					idle,
					hover_frame,
					flow.get_node_modal_view_model(Vector2(VIEW_SIZE)).get(
						"training_stats_rect",
						Rect2()
					),
					hover_receipt
				)
			flow.handle_input(_mouse_motion(Vector2.ZERO))
			flow.set_node_modal_clock_msec_for_tests(5210)

	for card_index in range(4):
		var model: Dictionary = flow.get_node_modal_view_model(Vector2(VIEW_SIZE))
		var actions: Array = model.get("actions", [])
		var rects: Array = model.get("action_rects", [])
		if actions.size() != 5 or rects.size() != 5:
			_fail("training rail lost its four-card action contract")
			break
		var before_values: Array = card_renderer.get_tower_training_stats_snapshot_for_tests().get(
			"values",
			[]
		)
		var clock_base := 10000 + card_index * 3000
		flow.set_training_stage_clock_msec_for_tests(clock_base)
		var top_corner := (rects[card_index] as Rect2).position + Vector2(2.0, 2.0)
		flow.handle_input(_mouse_button(true, top_corner))
		flow.handle_input(_mouse_button(false, top_corner))
		var timing_debug: Dictionary = flow.get_training_timing_debug_state()
		var target_position := float(timing_debug.get("target_position", 0.5))
		var stop_position := 0.0 if target_position >= 0.5 else 1.0
		var stop_elapsed := int(roundf(stop_position * 800.0))
		flow.set_training_stage_clock_msec_for_tests(
			int(timing_debug.get("started_msec", clock_base)) + stop_elapsed
		)
		flow.handle_input(_mouse_button(true, Vector2(8.0, 8.0)))
		flow.handle_input(_mouse_button(false, Vector2(8.0, 8.0)))
		var strike_debug: Dictionary = flow.get_training_stage_presentation_debug_state()
		flow.set_training_stage_clock_msec_for_tests(
			int(strike_debug.get("started_msec", clock_base)) + 360
		)
		flow.update_selective(0.016, null)
		var after_values: Array = card_renderer.get_tower_training_stats_snapshot_for_tests().get(
			"values",
			[]
		)
		if var_to_bytes(after_values) == var_to_bytes(before_values):
			_fail(
				"card %d (%s) did not update a canonical stat row; history=%d"
				% [
					card_index + 1,
					str((actions[card_index] as Dictionary).get("id", "")),
					flow.get_training_history().size(),
				]
			)
			break
		var frame := await _capture_frame(
			viewport,
			canvas,
			output_dir.path_join("training_relayout_%02d_card_%d_hit.png" % [
				card_index + 1,
				card_index + 1,
			])
		)
		if frame == null:
			_fail("card %d capture failed" % (card_index + 1))
			break
		frames.append(frame)
		flow.set_training_stage_clock_msec_for_tests(
			int(strike_debug.get("started_msec", clock_base)) + 2000
		)
		flow.update_selective(0.016, null)

	if not _failed:
		var returned := await _capture_frame(
			viewport,
			canvas,
			output_dir.path_join("training_relayout_05_returned.png")
		)
		if returned == null:
			_fail("returned capture failed")
		else:
			frames.append(returned)
	if not _failed and flow.get_training_history().size() != 4:
		_fail("four top-corner clicks did not produce four training commits")
	if not _failed and not _verify_region_contract(flow):
		_fail("three-region layout contract failed")
	if not _failed and not _save_frame_strip(
		frames,
		output_dir.path_join("training_relayout_four_click_sequence_3x2.png")
	):
		_fail("four-click frame strip save failed")
	if not _failed and not _save_direction_comparison(
		idle,
		output_dir.path_join("training_relayout_mockup_direction_comparison.png")
	):
		_fail("mockup-direction comparison save failed")
	if not _failed:
		var storage_capture_ok := await _capture_storage_run_limit(
			viewport,
			canvas,
			owner,
			registry,
			output_dir
		)
		if not storage_capture_ok:
			_fail("storage badge and completed-visit capture failed")
	if not _failed:
		canvas.visible = false
		var dialogue_catalog := TowerRpgDialogueChromeAssetCatalog.new()
		var dialogue_bundle: Dictionary = dialogue_catalog.prewarm_all()
		var dialogue_state := TowerRpgDialogueState.new()
		dialogue_state.configure(
			"천하제일장백산태극무극진인",
			["내부 이름표 창 안에서 긴 이름과 대사가 함께 흐른다."]
		)
		var dialogue_canvas := DialogueCaptureCanvas.new()
		dialogue_canvas.model = dialogue_state.build_visual_model(Vector2(VIEW_SIZE))
		dialogue_canvas.bundle = dialogue_bundle
		viewport.add_child(dialogue_canvas)
		var dialogue_layout := TowerRpgDialogueRenderer.build_nameplate_text_layout(
			dialogue_canvas.model
		)
		var dialogue_content: Rect2 = dialogue_canvas.model.get(
			"nameplate_content_rect",
			Rect2()
		)
		var dialogue_frame := await _capture_frame(
			viewport,
			dialogue_canvas,
			output_dir.path_join("feedback18_bc_09_dialogue_long_name.png")
		)
		if (
			dialogue_frame == null
			or not bool(dialogue_bundle.get("ready", false))
			or not bool(dialogue_layout.get("fits", false))
			or not dialogue_content.encloses(
				dialogue_layout.get("available_rect", Rect2())
			)
			or int(dialogue_canvas.receipt.get("nameplate_bitmap_draw_count", 0)) != 1
		):
			_fail("BC-5 real-window long nameplate containment seal failed")

	_finish_flags(original_conversion_flag)
	if _failed:
		quit(1)
		return
	print("tower_training_relayout_visual_qa: evidence=%s" % output_dir)
	print("tower_training_relayout_visual_qa: captures=%d" % _capture_count)
	print("tower_training_relayout_visual_qa: four_clicks=ok")
	print("tower_training_relayout_visual_qa: stats_same_frame=ok")
	print("tower_training_relayout_visual_qa: storage_run_limit=ok")
	print("tower_training_relayout_visual_qa: comparison=ok")
	print(
		"feedback18_bc_visual_seal: "
		+ "card_windows=measured stats_inner=measured linked_hover=text_gauge_no_box "
		+ "nameplate_inner=measured long_name=contained vulkan=1"
	)
	print(
		"feedback17_ab1_visual_seal: "
		+ "bundle=4 background=1 cards=4 stage=1 stats=1 grt057=no_flat_backing "
		+ "ui007=unified_nine_patch live_text=1 vulkan=1"
	)
	print(
		"feedback20_da_visual_seal: card_body=one_effect_row "
		+ "cumulative=hover_tooltip owned_fill=pulse full_fill_pixels=0 vulkan=1"
	)
	print("tower_training_relayout_visual_qa: ok")
	quit(0)


func _capture_frame(
	viewport: SubViewport,
	canvas: CanvasItem,
	path: String
) -> Image:
	canvas.queue_redraw()
	for _frame_index in range(3):
		await process_frame
	var image := viewport.get_texture().get_image()
	if image == null or image.is_empty() or image.save_png(path) != OK:
		return null
	_capture_count += 1
	return image


func _capture_storage_run_limit(
	viewport: SubViewport,
	canvas: CaptureCanvas,
	owner: CaptureOwner,
	registry: CaptureRegistry,
	output_dir: String
) -> bool:
	var runtime_state := RuntimePerkState.new()
	registry.instances["runtime_perk_state"] = runtime_state
	registry.instances["tower_ascent_unlock_store"] = CaptureUnlockStore.new(
		STORAGE_TRAINING_IDS
	)
	registry.instances["mythic_item_runtime"] = CaptureMythicItemRuntime.new(
		runtime_state
	)
	var flow := TowerAscentFlowOwner.new()
	flow.set("_active", true)
	flow.set("_phase", 1)
	flow.set("_node_modal_kind", "training")
	flow.set("_current_node_id", "training-storage-visual")
	flow.set("_map_seed", 1207)
	flow.set("_active_owner", owner)
	flow.set("_active_registry", registry)
	var run_state: Object = flow.get("_run_state")
	if not bool(run_state.begin("training-storage-visual-run", {"muhon": 10})):
		return false
	flow.call("_open_node_modal")
	canvas.flow = flow
	var opening_model: Dictionary = flow.get_node_modal_view_model(Vector2(VIEW_SIZE))
	var opening_actions: Array = opening_model.get("actions", [])
	var storage_seen := false
	var storage_action_id := ""
	var non_storage_action_id := ""
	for action_value: Variant in opening_actions:
		if not (action_value is Dictionary):
			continue
		var action: Dictionary = action_value
		var action_id := str(action.get("id", ""))
		if action_id == "training_stat:physique_storage":
			storage_action_id = action_id
			storage_seen = (
				str(action.get("payload", {}).get("choice", {}).get(
					"bonus_badge_text",
					""
				)) == "회심 +2칸, 그 외 +1칸"
			)
		elif action_id.begins_with("training_stat:") and non_storage_action_id.is_empty():
			non_storage_action_id = action_id
	if not storage_seen or non_storage_action_id.is_empty():
		return false
	if await _capture_frame(
		viewport,
		canvas,
		output_dir.path_join("training_relayout_06_storage_badge.png")
	) == null:
		return false
	var result: Dictionary = flow.execute_node_action(
		non_storage_action_id,
		"training-storage-visual:first"
	)
	if not bool(result.get("applied", false)):
		return false
	var repeated_model: Dictionary = flow.get_node_modal_view_model(Vector2(VIEW_SIZE))
	var repeated_actions: Array = repeated_model.get("actions", [])
	var enabled_count := 0
	for action_value: Variant in repeated_actions:
		if not (action_value is Dictionary):
			continue
		var action: Dictionary = action_value
		if not str(action.get("id", "")).begins_with("training_stat:"):
			continue
		enabled_count += int(bool(action.get("enabled", false)))
	if enabled_count != 4:
		return false
	var storage_result: Dictionary = flow.execute_node_action(
		storage_action_id,
		"training-storage-visual:storage"
	)
	if not bool(storage_result.get("applied", false)):
		return false
	var limited_model: Dictionary = flow.get_node_modal_view_model(Vector2(VIEW_SIZE))
	var limited_actions: Array = limited_model.get("actions", [])
	var storage_limited_count := 0
	var nonstorage_enabled_count := 0
	for action_value: Variant in limited_actions:
		if not (action_value is Dictionary):
			continue
		var action: Dictionary = action_value
		var action_id := str(action.get("id", ""))
		if not action_id.begins_with("training_stat:"):
			continue
		if action_id == storage_action_id:
			storage_limited_count += int(
				not bool(action.get("enabled", true))
				and str(action.get("disabled_reason", ""))
				== "training_storage_run_limit"
				and not str(action.get("unavailable_reason", "")).is_empty()
			)
		else:
			nonstorage_enabled_count += int(bool(action.get("enabled", false)))
	if storage_limited_count != 1 or nonstorage_enabled_count != 3:
		return false
	return await _capture_frame(
		viewport,
		canvas,
		output_dir.path_join("training_relayout_07_storage_run_limit.png")
	) != null


func _save_frame_strip(frames: Array[Image], path: String) -> bool:
	if frames.size() != 6:
		return false
	var cell_size := Vector2i(VIEW_SIZE.x / 3, VIEW_SIZE.y / 3)
	var strip := Image.create(cell_size.x * 3, cell_size.y * 2, false, Image.FORMAT_RGBA8)
	strip.fill(Color(0.025, 0.02, 0.016, 1.0))
	for index in range(frames.size()):
		var thumbnail := frames[index].duplicate()
		thumbnail.resize(cell_size.x, cell_size.y, Image.INTERPOLATE_LANCZOS)
		thumbnail.convert(Image.FORMAT_RGBA8)
		strip.blit_rect(
			thumbnail,
			Rect2i(Vector2i.ZERO, thumbnail.get_size()),
			Vector2i(index % 3, index / 3) * cell_size
		)
	return strip.save_png(path) == OK


func _save_direction_comparison(actual: Image, path: String) -> bool:
	var half_size := Vector2i(VIEW_SIZE.x / 2, VIEW_SIZE.y / 2)
	var board := Image.create(half_size.x * 2, half_size.y, false, Image.FORMAT_RGBA8)
	board.fill(Color(0.035, 0.025, 0.018, 1.0))
	var reference := Image.create(half_size.x, half_size.y, false, Image.FORMAT_RGBA8)
	reference.fill(Color(0.82, 0.76, 0.62, 1.0))
	var base_scale := minf(float(half_size.x) / 760.0, float(half_size.y) / 750.0)
	var base_offset := (Vector2(half_size) - Vector2(760.0, 750.0) * base_scale) * 0.5
	_fill_reference_rect(reference, ACCEPTED_MODAL_RECT, base_scale, base_offset, Color(0.91, 0.85, 0.70, 1.0))
	_fill_reference_rect(reference, ACCEPTED_TITLE_RECT, base_scale, base_offset, Color(0.69, 0.50, 0.26, 0.42))
	for row in range(ACCEPTED_TRAINING_CARD_ROWS):
		var card_height := (
			ACCEPTED_TRAINING_CARD_GRID_RECT.size.y
			- ACCEPTED_TRAINING_CARD_ROW_GAP
			* float(ACCEPTED_TRAINING_CARD_ROWS - 1)
		) / float(ACCEPTED_TRAINING_CARD_ROWS)
		_fill_reference_rect(
			reference,
			Rect2(
				ACCEPTED_TRAINING_CARD_GRID_RECT.position
					+ Vector2(0.0, float(row) * (card_height + ACCEPTED_TRAINING_CARD_ROW_GAP)),
				Vector2(ACCEPTED_TRAINING_CARD_GRID_RECT.size.x, card_height)
			),
			base_scale,
			base_offset,
			Color(0.40, 0.22 + 0.025 * float(row), 0.10, 0.92)
		)
	_fill_reference_rect(reference, ACCEPTED_TRAINING_STAGE_RECT, base_scale, base_offset, Color(0.16, 0.09, 0.055, 0.96))
	_fill_reference_rect(reference, ACCEPTED_TRAINING_STATS_RECT, base_scale, base_offset, Color(0.70, 0.62, 0.45, 0.98))
	_fill_reference_rect(reference, ACCEPTED_TRAINING_END_WORK_RECT, base_scale, base_offset, Color(0.49, 0.30, 0.12, 0.96))
	var actual_half := actual.duplicate()
	actual_half.resize(half_size.x, half_size.y, Image.INTERPOLATE_LANCZOS)
	actual_half.convert(Image.FORMAT_RGBA8)
	board.blit_rect(reference, Rect2i(Vector2i.ZERO, reference.get_size()), Vector2i.ZERO)
	board.blit_rect(actual_half, Rect2i(Vector2i.ZERO, actual_half.get_size()), Vector2i(half_size.x, 0))
	return board.save_png(path) == OK


func _fill_reference_rect(
	image: Image,
	rect: Rect2,
	scale_value: float,
	offset: Vector2,
	color: Color
) -> void:
	var scaled := Rect2(offset + rect.position * scale_value, rect.size * scale_value)
	image.fill_rect(Rect2i(scaled), color)


func _verify_region_contract(flow: Object) -> bool:
	var model: Dictionary = flow.get_node_modal_view_model(Vector2(VIEW_SIZE))
	var card_rect: Rect2 = model.get("card_grid_rect", Rect2())
	var stage_rect: Rect2 = model.get("training_stage_rect", Rect2())
	var stats_rect: Rect2 = model.get("training_stats_rect", Rect2())
	return (
		card_rect.has_area()
		and stage_rect.has_area()
		and stats_rect.has_area()
		and not card_rect.intersects(stage_rect)
		and not card_rect.intersects(stats_rect)
		and not stage_rect.intersects(stats_rect)
		and stage_rect.end.y < stats_rect.position.y
	)


func _load_training_texture_cache() -> Dictionary:
	var idle := _load_source_texture(BattleResources.SMASHER_IDLE_SHEET_PATH)
	var attack := _load_source_texture(BattleResources.SMASHER_ATTACK_RIGHT_SHEET_PATH)
	if idle == null or attack == null:
		return {}
	return {
		"player_idle_back_sheet": idle,
		"player_attack_right_sheet": attack,
	}


func _load_source_texture(resource_path: String) -> Texture2D:
	var image := Image.load_from_file(ProjectSettings.globalize_path(resource_path))
	if image == null or image.is_empty():
		return null
	return ImageTexture.create_from_image(image)


func _mouse_button(pressed: bool, position: Vector2) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.pressed = pressed
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = position
	return event


# UI-008 씰: hover 캡처가 (1) 실루엣 내부에서 실제로 밝아졌고 (2) 사각 외곽선을
# 그리지 않았음을 픽셀로 판정한다. 박스 회귀는 변경 픽셀 바운딩박스의 네 모서리를
# 반드시 점유하지만, 글자·게이지 강조는 성긴 획이라 모서리를 비운다.
func _assert_hover_pixel_contract(
	idle_frame: Image,
	hover_frame: Image,
	stats_rect: Rect2,
	hover_receipt: Dictionary
) -> void:
	if idle_frame == null or hover_frame == null:
		_fail("BC-4 hover pixel seal missing a capture")
		return
	if idle_frame.get_size() != hover_frame.get_size():
		_fail("BC-4 hover pixel seal capture size mismatch")
		return
	var bounds := Rect2i(Vector2i.ZERO, idle_frame.get_size())
	var scan := Rect2i(stats_rect)
	if not stats_rect.has_area():
		_fail("BC-4 hover pixel seal has no stats rect")
		return
	scan = scan.intersection(bounds)
	if scan.size.x <= 8 or scan.size.y <= 8:
		_fail("BC-4 hover pixel seal scan region is degenerate")
		return
	var threshold := 0.02
	var gauge_rect: Rect2 = hover_receipt.get("highlight_gauge_rect", Rect2())
	var gauge_fill := float(hover_receipt.get("highlight_gauge_fill_ratio", -1.0))
	var owned_end_x := float(hover_receipt.get("highlight_gauge_hover_end_x", -1.0))
	if not gauge_rect.has_area() or gauge_fill <= 0.0 or gauge_fill >= 0.99:
		_fail("DA-1 hover pixel seal needs a partially owned production gauge: %s" % hover_receipt)
		return
	var gauge_left_x := gauge_rect.position.x + 5.0
	var gauge_full_end_x := gauge_rect.end.x - 5.0
	var expected_owned_end_x := lerpf(gauge_left_x, gauge_full_end_x, gauge_fill)
	if not is_equal_approx(owned_end_x, expected_owned_end_x):
		_fail(
			"DA-1 hover endpoint diverged from owned fill: %.3f != %.3f"
			% [owned_end_x, expected_owned_end_x]
		)
		return
	var band_top := floori(gauge_rect.get_center().y - 5.0)
	var band_bottom := ceili(gauge_rect.get_center().y + 5.0)
	var owned_scan := Rect2i(
		Vector2i(ceili(gauge_left_x + 2.0), band_top),
		Vector2i(maxi(0, floori(owned_end_x - 2.0) - ceili(gauge_left_x + 2.0)), band_bottom - band_top)
	).intersection(bounds)
	var unowned_scan := Rect2i(
		Vector2i(ceili(owned_end_x + 6.0), band_top),
		Vector2i(maxi(0, floori(gauge_full_end_x - 2.0) - ceili(owned_end_x + 6.0)), band_bottom - band_top)
	).intersection(bounds)
	if owned_scan.size.x <= 0 or unowned_scan.size.x <= 0:
		_fail("DA-1 hover pixel seal produced a degenerate owned/unowned gauge split")
		return
	var changed := 0
	var luminance_delta := 0.0
	var accent_shift := 0.0
	var min_x := scan.end.x
	var min_y := scan.end.y
	var max_x := scan.position.x
	var max_y := scan.position.y
	var changed_points: Array[Vector2i] = []
	var owned_fill_changed := 0
	var owned_fill_accent_shift := 0.0
	var full_fill_pixels := 0
	for y in range(scan.position.y, scan.end.y):
		for x in range(scan.position.x, scan.end.x):
			var before: Color = idle_frame.get_pixel(x, y)
			var after: Color = hover_frame.get_pixel(x, y)
			var delta: float = (
				(after.r + after.g + after.b) - (before.r + before.g + before.b)
			) / 3.0
			var color_delta := maxf(
				absf(after.r - before.r),
				maxf(absf(after.g - before.g), absf(after.b - before.b))
			)
			var point := Vector2i(x, y)
			if color_delta > threshold and owned_scan.has_point(point):
				owned_fill_changed += 1
				owned_fill_accent_shift += (
					(after.b - before.b) - (after.r - before.r)
				)
			if color_delta > threshold and unowned_scan.has_point(point):
				full_fill_pixels += 1
			if absf(delta) <= threshold:
				continue
			changed += 1
			luminance_delta += delta
			# 강조는 먹빛(TEXT_DIM 따뜻한 갈색)에서 청록(ACCENT_BLUE)으로 옮겨간다 —
			# 밝기 부호는 바탕(밝은 한지)에 따라 뒤집히므로 색상 이동으로 판정한다.
			accent_shift += (after.b - before.b) - (after.r - before.r)
			changed_points.append(Vector2i(x, y))
			min_x = mini(min_x, x)
			min_y = mini(min_y, y)
			max_x = maxi(max_x, x)
			max_y = maxi(max_y, y)
	if changed <= 0:
		_fail("BC-4 hover changed no pixels inside the stats panel")
		return
	if accent_shift <= 0.0:
		_fail(
			"BC-4 hover must push the row ink toward the accent hue (shift %.3f)"
			% accent_shift
		)
	if owned_fill_changed <= 0 or owned_fill_accent_shift <= 0.0:
		_fail(
			"DA-1 hover must shift pixels inside the owned fill toward the accent: count=%d shift=%.3f"
			% [owned_fill_changed, owned_fill_accent_shift]
		)
	if full_fill_pixels != 0:
		_fail(
			"DA-1 hover changed %d pixels beyond the owned fill; full-fill pixels must be 0"
			% full_fill_pixels
		)
	var corner_hits := 0
	for point in changed_points:
		var near_left: bool = point.x <= min_x + 1
		var near_right: bool = point.x >= max_x - 1
		var near_top: bool = point.y <= min_y + 1
		var near_bottom: bool = point.y >= max_y - 1
		if (near_left or near_right) and (near_top or near_bottom):
			corner_hits += 1
	if corner_hits > 0:
		_fail(
			"BC-4 hover painted a rectangular outline: %d corner pixels changed in %s"
			% [corner_hits, Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1)]
		)
	print(
		"feedback20_da_hover_pixel_seal: changed=%d accent_shift=%.3f owned_changed=%d owned_shift=%.3f full_fill_pixels=%d luminance_delta=%.3f bbox=%s corner_hits=%d"
		% [
			changed,
			accent_shift,
			owned_fill_changed,
			owned_fill_accent_shift,
			full_fill_pixels,
			luminance_delta,
			Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1),
			corner_hits,
		]
	)


func _mouse_motion(position: Vector2) -> InputEventMouseMotion:
	var event := InputEventMouseMotion.new()
	event.position = position
	return event


func _finish_flags(original_conversion_flag: bool) -> void:
	TowerAscentFeatureFlags.debug_clear_vertical_slice_override()
	PerkConversionFlags.debug_set_enabled(original_conversion_flag)
	LanguageSettings.set_test_locale_override("")


func _fail(message: String) -> void:
	_failed = true
	push_error("tower_training_relayout_visual_qa: %s" % message)
