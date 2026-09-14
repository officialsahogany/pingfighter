extends SceneTree

const ActiveItemRuntime := preload(
	"res://scripts/items/active_item_runtime.gd"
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
const TowerAscentNodeArrivalTestFixture := preload(
	"res://tests/tower_ascent_node_arrival_test_fixture.gd"
)

const VIEW_SIZE := Vector2i(760, 750)
const OUTPUT_DIR := "res://.godot/codex_captures/feedback15_l_campfire_npc"
const FRAME_NAMES: Array[String] = [
	"campfire_dormant",
	"campfire_ignition_gather",
	"campfire_loop",
	"monologue_partial",
	"monologue_revealed",
	"menu_idle",
	"menu_hover",
	"menu_pressed",
]
const MIN_NONBLANK_PIXELS := 100000
const PIXEL_DELTA_THRESHOLD := 8
const MAX_STABLE_OUTSIDE_CHANGED_PIXELS := 16
const DIALOGUE_EXCLUSION_MARGIN := 18.0
const MENU_EXCLUSION_MARGIN := 16.0
const CHROME_PANEL_TOP_ROI := Rect2(180.0, 533.0, 220.0, 18.0)
const CHROME_NAMEPLATE_ROI := Rect2(190.0, 499.0, 138.0, 20.0)
const CHROME_MARKER_ROI := Rect2(679.0, 648.0, 16.0, 21.0)
# C01's 220px rail ROI measures 360 gold pixels; removed chrome has none.
const CHROME_PANEL_TOP_GOLD_MIN := 300
const CHROME_NAMEPLATE_GOLD_MAX := 6
const CHROME_TYPING_MARKER_GOLD_MAX := 6
# 24px canvas: revealed ROI has 21 gold pixels; typing has zero.
const CHROME_REVEALED_MARKER_GOLD_MIN := 18
const CHROME_MARKER_CHANGED_MIN := 70
const CAMPFIRE_ART_ROI := Rect2(180.0, 130.0, 400.0, 310.0)
const CAMPFIRE_STATE_CHANGED_MIN := 500
const BACKGROUND_ANCHOR_MAX_DELTA := 32
const CAMPFIRE_BACKGROUND_PATH := (
	"res://assets/sprites/tower/noncombat/campfire_presentation/"
	+ "campfire_scene_background_imagegen_v1.png"
)


class QaOwner:
	extends RefCounted

	var current_stage := 4
	var active_item_slots: Array = [{"name": "banana"}]
	var runtime_perk_levels: Dictionary = {}
	var special_gauge := 0.0
	var special_gauge_max := 640.0
	var chance_gems_count := 0
	var chance_gems_max := 0
	var redraw_requests := 0

	func request_battle_redraw() -> void:
		redraw_requests += 1


class QaRegistry:
	extends RefCounted

	var instances: Dictionary = {
		"runtime_perk_state": RuntimePerkState.new(),
		"active_item_runtime": ActiveItemRuntime.new(),
	}

	func get_instance(key: String) -> Variant:
		return instances.get(key, null)

	func get_cached_instance(key: String) -> Variant:
		return get_instance(key)


class CaptureCanvas:
	extends Node2D

	var flow: Object

	func _init(flow_value: Object) -> void:
		flow = flow_value

	func _draw() -> void:
		flow.draw_fullscreen_surface(
			self,
			Rect2(Vector2.ZERO, Vector2(VIEW_SIZE))
		)


var _flow: Object
var _owner: Object
var _registry: Object
var _viewport: SubViewport
var _canvas: CaptureCanvas
var _frames: Dictionary = {}
var _dialogue_roi := Rect2()
var _menu_target_roi := Rect2()
var _menu_exclusion_rects: Array = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		_fail("feedback15_l_campfire_npc_visual_qa requires a real window")
		return
	if RenderingServer.get_rendering_device() == null:
		_fail("feedback15_l_campfire_npc_visual_qa requires Vulkan")
		return
	var output_dir := ProjectSettings.globalize_path(OUTPUT_DIR)
	if DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		_fail("Feedback15 L capture directory creation failed")
		return

	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	LanguageSettings.set_test_locale_override(LanguageSettings.LANGUAGE_KOREAN)
	_owner = QaOwner.new()
	_registry = QaRegistry.new()
	_flow = TowerAscentFlowOwner.new()
	var initial_route_seed := (
		TowerAscentNodeArrivalTestFixture.find_initial_question_route_seed("rest")
	)
	if initial_route_seed < 0:
		_fail("Feedback15 L could not resolve a production rest-node route seed")
		return
	if not _flow.begin_vertical_slice(_owner, Callable(), {
		"run_id": "feedback15-l-campfire-visual",
		"map_seed": initial_route_seed,
		"node_modal_kind": "rest",
		"registry": _registry,
	}):
		_fail("Feedback15 L production Tower flow did not start")
		return
	if not TowerAscentNodeArrivalTestFixture.advance_to_node_modal(
		_flow,
		"question",
		_owner,
		"rest"
	):
		_fail("Feedback15 L production Tower flow did not arrive at the rest node")
		return

	_viewport = SubViewport.new()
	_viewport.size = VIEW_SIZE
	_viewport.transparent_bg = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(_viewport)
	_canvas = CaptureCanvas.new(_flow)
	_viewport.add_child(_canvas)

	var dormant_model := _view_model()
	var dormant_presentation := _campfire_presentation(dormant_model)
	if str(dormant_presentation.get("phase", "")) != "dormant":
		_fail("Feedback15 L production campfire did not start dormant")
		return
	var fire_rect: Rect2 = dormant_presentation.get("fire_rect", Rect2())
	if not await _capture("campfire_dormant"):
		return
	if not _assert_campfire_art_receipt("campfire_dormant", "dormant", 0, 0):
		return
	if not _assert_campfire_background_route():
		return
	if not fire_rect.has_area() or not _click(fire_rect.get_center()):
		_fail("Feedback15 L production input did not ignite the campfire")
		return

	_flow.update_selective(0.36, _owner)
	if not await _capture("campfire_ignition_gather"):
		return
	if not _assert_campfire_art_receipt(
		"campfire_ignition_gather",
		"gather",
		3,
		0
	):
		return
	_flow.update_selective(0.42, _owner)
	_flow.update_selective(0.42, _owner)
	if not await _capture("campfire_loop"):
		return
	if not _assert_campfire_art_receipt("campfire_loop", "loop", 0, 1):
		return

	# All retained copy uses the shared RPG typewriter. Elapsed time may reveal
	# line one, but only production input may advance to line two.
	for _step in range(3):
		_flow.update_selective(0.5, _owner)
	var held_first_presentation := _campfire_presentation(_view_model())
	var held_first_dialogue := _rpg_dialogue(held_first_presentation)
	var held_first_rect: Rect2 = held_first_dialogue.get("dialogue_box_rect", Rect2())
	if (
		str(held_first_presentation.get("phase", "")) != "intro"
		or bool(held_first_dialogue.get("typing", true))
		or str(held_first_dialogue.get("visible_text", ""))
			!= str(held_first_dialogue.get("full_text", ""))
		or not held_first_rect.has_area()
	):
		_fail("Feedback15 L elapsed time did not hold the revealed first line")
		return
	if not _click(held_first_rect.get_center()):
		_fail("Feedback15 L production input did not advance to the second line")
		return
	_flow.update_selective(0.1, _owner)
	var partial_model := _view_model()
	var partial_presentation := _campfire_presentation(partial_model)
	var partial_dialogue := _rpg_dialogue(partial_presentation)
	var visible_text := str(partial_dialogue.get("visible_text", ""))
	var full_text := str(partial_dialogue.get("full_text", ""))
	if (
		str(partial_presentation.get("phase", "")) != "intro"
		or not bool(partial_dialogue.get("typing", false))
		or visible_text.is_empty()
		or visible_text.length() >= full_text.length()
	):
		_fail(
			"Feedback15 L production monologue did not expose a strict typed prefix"
		)
		return
	_dialogue_roi = partial_dialogue.get("dialogue_box_rect", Rect2())
	if not _dialogue_roi.has_area():
		_fail("Feedback15 L production RPG dialogue box ROI is missing")
		return
	if not await _capture("monologue_partial"):
		return
	if not _assert_dialogue_draw_receipt("monologue_partial", false):
		return

	var dialogue_center := _dialogue_roi.get_center()
	if not _click(dialogue_center):
		_fail("Feedback15 L production dialogue click was not consumed")
		return
	var revealed_model := _view_model()
	var revealed_presentation := _campfire_presentation(revealed_model)
	var revealed_dialogue := _rpg_dialogue(revealed_presentation)
	if (
		str(revealed_presentation.get("phase", "")) != "intro"
		or bool(revealed_dialogue.get("typing", true))
		or str(revealed_dialogue.get("visible_text", "")) != full_text
	):
		_fail("Feedback15 L first dialogue click did not reveal the current line")
		return
	if not await _capture("monologue_revealed"):
		return
	if not _assert_dialogue_draw_receipt("monologue_revealed", true):
		return

	if not _click(dialogue_center):
		_fail("Feedback15 L second production dialogue click was not consumed")
		return
	var menu_model := _view_model()
	var menu_presentation := _campfire_presentation(menu_model)
	if str(menu_presentation.get("phase", "")) != "menu":
		_fail("Feedback15 L second dialogue click did not advance to the menu")
		return
	var actions: Array = menu_model.get("actions", [])
	var action_rects: Array = menu_presentation.get("action_rects", [])
	var visible_row_count := 0
	var target_index := -1
	var target_rect := Rect2()
	for action_index in range(mini(actions.size(), action_rects.size())):
		if not (actions[action_index] is Dictionary):
			continue
		var action := actions[action_index] as Dictionary
		var rect_value: Variant = action_rects[action_index]
		if not (rect_value is Rect2) or not (rect_value as Rect2).has_area():
			continue
		var action_rect := rect_value as Rect2
		visible_row_count += 1
		_menu_exclusion_rects.append(action_rect.grow(MENU_EXCLUSION_MARGIN))
		if str(action.get("id", "")) == "rest:cook_banana":
			target_index = action_index
			target_rect = action_rect
	if visible_row_count != 3 or target_index < 0 or not target_rect.has_area():
		_fail(
			"Feedback15 L menu did not expose its three production rows and banana target"
		)
		return

	_flow.set_node_modal_clock_msec_for_tests(1000)
	_mouse_motion(Vector2(40.0, 40.0))
	_flow.set_node_modal_clock_msec_for_tests(1090)
	_menu_target_roi = target_rect.grow(MENU_EXCLUSION_MARGIN)
	if not await _capture("menu_idle"):
		return
	if not _assert_campfire_button_receipts("menu_idle", target_index, "idle"):
		return

	var target_center := target_rect.get_center()
	_flow.set_node_modal_clock_msec_for_tests(2000)
	_mouse_motion(target_center)
	_flow.set_node_modal_clock_msec_for_tests(2120)
	var hover_model := _view_model()
	var hover_visuals: Array = hover_model.get("interaction_visuals", [])
	var hover_visual: Dictionary = (
		hover_visuals[target_index] as Dictionary
		if target_index < hover_visuals.size()
		and hover_visuals[target_index] is Dictionary
		else {}
	)
	if (
		int(hover_model.get("hovered_index", -1)) != target_index
		or float(hover_visual.get("hover_blend", 0.0)) <= 0.0
		or not bool(hover_model.get("has_pointer_visuals", false))
	):
		_fail("Feedback15 L production menu hover state did not reach the renderer")
		return
	if not await _capture("menu_hover"):
		return
	if not _assert_campfire_button_receipts("menu_hover", target_index, "hover"):
		return

	if not _mouse_button(target_center, true):
		_fail("Feedback15 L production menu press was not consumed")
		return
	var pressed_model := _view_model()
	var pressed_visuals: Array = pressed_model.get("interaction_visuals", [])
	var pressed_visual: Dictionary = (
		pressed_visuals[target_index] as Dictionary
		if target_index < pressed_visuals.size()
		and pressed_visuals[target_index] is Dictionary
		else {}
	)
	if not bool(pressed_visual.get("pressed", false)):
		_fail("Feedback15 L production pressed state did not reach the renderer")
		return
	if not await _capture("menu_pressed"):
		return
	if not _assert_campfire_button_receipts("menu_pressed", target_index, "pressed"):
		return
	_mouse_button(Vector2(40.0, 40.0), false)
	if str(_flow.get_campfire_presentation_debug_state().get("phase", "")) != "menu":
		_fail("Feedback15 L release-outside unexpectedly executed the menu action")
		return

	var metrics := _assert_pixel_seals()
	if metrics.is_empty():
		return
	print("feedback15_l_campfire_npc_visual_qa: evidence=%s" % output_dir)
	print("feedback15_l_campfire_npc_visual_qa: production_flow=1 production_renderer=1")
	print(
		"feedback15_l_campfire_npc_visual_qa: campfire_buttons=unified_nine_patch "
		+ "states=idle_hover_pressed labels=live"
	)
	print(
		"feedback15_l_campfire_npc_visual_qa: frames=8 size=760x750 min_nonblank_pixels=%d"
		% int(metrics.get("min_nonblank_pixels", 0))
	)
	print(
		"feedback15_l_campfire_npc_visual_qa: campfire_art=bitmap background=bitmap stages=dormant_gather_loop dormant_gather_changed_pixels=%d gather_loop_changed_pixels=%d background_anchor_max_delta=%d"
		% [
			int(metrics.get("campfire_dormant_gather_changed_pixels", 0)),
			int(metrics.get("campfire_gather_loop_changed_pixels", 0)),
			int(metrics.get("background_anchor_max_delta", 0)),
		]
	)
	print(
		"feedback15_l_campfire_npc_visual_qa: monologue_roi_changed_pixels=%d monologue_outside_changed_pixels=%d"
		% [
			int(metrics.get("monologue_roi_changed_pixels", 0)),
			int(metrics.get("monologue_outside_changed_pixels", 0)),
		]
	)
	print(
		"feedback15_l_campfire_npc_visual_qa: menu_target_changed_pixels=%d menu_outside_changed_pixels=%d menu_press_changed_pixels=%d"
		% [
			int(metrics.get("menu_target_changed_pixels", 0)),
			int(metrics.get("menu_outside_changed_pixels", 0)),
			int(metrics.get("menu_press_changed_pixels", 0)),
		]
	)
	print(
		"feedback15_l_campfire_npc_visual_qa: chrome_panel_gold=%d nameplate_gold=%d marker_typing_gold=%d marker_revealed_gold=%d marker_changed=%d"
		% [
			int(metrics.get("chrome_panel_gold", 0)),
			int(metrics.get("chrome_nameplate_gold", 0)),
			int(metrics.get("chrome_typing_marker_gold", 0)),
			int(metrics.get("chrome_revealed_marker_gold", 0)),
			int(metrics.get("chrome_marker_changed_pixels", 0)),
		]
	)
	print(
		"feedback15_l_campfire_npc_visual_qa: captures=campfire_dormant.png,campfire_ignition_gather.png,campfire_loop.png,monologue_partial.png,monologue_revealed.png,menu_idle.png,menu_hover.png,menu_pressed.png"
	)
	print("feedback15_l_campfire_npc_visual_qa: ok")
	_cleanup()
	quit(0)


func _view_model() -> Dictionary:
	return _flow.get_node_modal_view_model(Vector2(VIEW_SIZE))


func _campfire_presentation(model: Dictionary) -> Dictionary:
	var value: Variant = model.get("campfire_presentation", {})
	return value as Dictionary if value is Dictionary else {}


func _rpg_dialogue(presentation: Dictionary) -> Dictionary:
	var value: Variant = presentation.get("rpg_dialogue", {})
	return value as Dictionary if value is Dictionary else {}


func _rect_equal(a: Rect2, b: Rect2) -> bool:
	return a.position.is_equal_approx(b.position) and a.size.is_equal_approx(b.size)


func _assert_campfire_button_receipts(
	frame_name: String,
	target_index: int,
	expected_target_state: String
) -> bool:
	var receipts: Array[Dictionary] = _flow.get_last_campfire_button_draw_receipts()
	if receipts.size() != 3:
		_fail(
			"Feedback15 L %s did not draw exactly three unified campfire rows"
			% frame_name
		)
		return false
	for receipt: Dictionary in receipts:
		if (
			str(receipt.get("route", "")) != "unified_nine_patch"
			or not bool(receipt.get("nine_patch", false))
			or not bool(receipt.get("live_text", false))
		):
			_fail(
				"Feedback15 L %s bypassed unified nine-patch/live-label campfire chrome"
				% frame_name
			)
			return false
	if target_index < 0 or target_index >= receipts.size():
		_fail("Feedback15 L %s target receipt index is invalid" % frame_name)
		return false
	var target_receipt: Dictionary = receipts[target_index]
	if (
		str(target_receipt.get("action_id", "")) != "rest:cook_banana"
		or str(target_receipt.get("state", "")) != expected_target_state
		or not _rect_equal(
			target_receipt.get("hit_rect", Rect2()),
			_menu_target_roi.grow(-MENU_EXCLUSION_MARGIN)
		)
	):
		_fail(
			"Feedback15 L %s target receipt did not preserve action/state/hit rect"
			% frame_name
		)
		return false
	return true


func _assert_campfire_art_receipt(
	frame_name: String,
	expected_stage: String,
	expected_wisp_count: int,
	expected_flame_count: int
) -> bool:
	var receipt: Dictionary = _flow.get_last_campfire_art_draw_receipt()
	if (
		str(receipt.get("render_mode", "")) != "bitmap"
		or not bool(receipt.get("bundle_ready", false))
		or str(receipt.get("ignition_stage", "")) != expected_stage
		or int(receipt.get("body_bitmap_draw_count", 0)) != 1
		or int(receipt.get("wisp_bitmap_draw_count", -1)) != expected_wisp_count
		or int(receipt.get("flame_bitmap_draw_count", -1)) != expected_flame_count
		or int(receipt.get("procedural_fire_draw_count", -1)) != 0
	):
		_fail(
			"Feedback17 W campfire art receipt mismatch for %s: %s"
			% [frame_name, str(receipt)]
		)
		return false
	if (
		expected_stage == "loop"
		and (
			receipt.get("flame_grid", Vector2i.ZERO) != Vector2i(4, 4)
			or int(receipt.get("flame_frame_count", 0)) != 16
			or receipt.get("flame_cell_size", Vector2i.ZERO) != Vector2i(256, 256)
		)
	):
		_fail("Feedback17 W loop receipt lost its fixed AutoSprite grid")
		return false
	return true


func _assert_campfire_background_route() -> bool:
	var resolution: Dictionary = (
		_flow.get_retained_noncombat_node_background_resolution()
	)
	var texture := resolution.get("texture", null) as Texture2D
	if (
		str(resolution.get("kind", "")) != "rest"
		or str(resolution.get("source", "")) != "bitmap"
		or str(resolution.get("background_path", "")) != CAMPFIRE_BACKGROUND_PATH
		or not bool(resolution.get("ready", false))
		or bool(resolution.get("fallback_to_stage_background", true))
		or texture == null
		or texture.get_class() != "CompressedTexture2D"
	):
		_fail(
			"Feedback17 W production retained background did not consume the approved VRAM bitmap: %s"
			% str(resolution)
		)
		return false
	return true


func _assert_dialogue_draw_receipt(frame_name: String, revealed: bool) -> bool:
	var receipt: Dictionary = _flow.get_last_rpg_dialogue_draw_receipt()
	if (
		str(receipt.get("render_mode", "")) != "bitmap"
		or not bool(receipt.get("bundle_ready", false))
		or int(receipt.get("panel_bitmap_draw_count", 0)) != 3
		or int(receipt.get("nameplate_bitmap_draw_count", 0)) != 0
		or int(receipt.get("advance_marker_bitmap_draw_count", 0))
		!= (1 if revealed else 0)
		or int(receipt.get("procedural_chrome_draw_count", 0)) != 0
		or int(receipt.get("procedural_prompt_draw_count", 0)) != 0
	):
		_fail("Feedback15 L UI-006 receipt mismatch for %s: %s" % [frame_name, str(receipt)])
		return false
	return true


func _click(position: Vector2) -> bool:
	var press_handled := _mouse_button(position, true)
	var release_handled := _mouse_button(position, false)
	return press_handled and release_handled


func _mouse_motion(position: Vector2) -> bool:
	var event := InputEventMouseMotion.new()
	event.position = position
	return bool(_flow.handle_input(event))


func _mouse_button(position: Vector2, pressed: bool) -> bool:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = position
	event.pressed = pressed
	return bool(_flow.handle_input(event))


func _capture(frame_name: String) -> bool:
	_canvas.queue_redraw()
	for _frame_index in range(4):
		await process_frame
	var image := _viewport.get_texture().get_image()
	if image == null or image.is_empty():
		_fail("Feedback15 L captured an empty frame: %s" % frame_name)
		return false
	image.convert(Image.FORMAT_RGBA8)
	if image.get_size() != VIEW_SIZE:
		_fail(
			"Feedback15 L frame has the wrong size: %s %s"
			% [frame_name, str(image.get_size())]
		)
		return false
	var output_path := ProjectSettings.globalize_path(
		"%s/%s.png" % [OUTPUT_DIR, frame_name]
	)
	if image.save_png(output_path) != OK:
		_fail("Feedback15 L failed to save frame: %s" % output_path)
		return false
	_frames[frame_name] = image.duplicate()
	print("[Feedback15LCampfireNpcVisualQA] %s" % output_path)
	return true


func _assert_pixel_seals() -> Dictionary:
	var min_nonblank_pixels := VIEW_SIZE.x * VIEW_SIZE.y
	for frame_name in FRAME_NAMES:
		var frame: Image = _frames.get(frame_name, null)
		if frame == null or frame.get_size() != VIEW_SIZE:
			_fail("Feedback15 L pixel seal is missing frame: %s" % frame_name)
			return {}
		var nonblank_pixels := _count_nonblank_pixels(frame)
		min_nonblank_pixels = mini(min_nonblank_pixels, nonblank_pixels)
		if nonblank_pixels < MIN_NONBLANK_PIXELS:
			_fail(
				"Feedback15 L frame is visually blank: %s nonblank=%d"
				% [frame_name, nonblank_pixels]
			)
			return {}

	var campfire_dormant: Image = _frames.get("campfire_dormant", null)
	var campfire_gather: Image = _frames.get("campfire_ignition_gather", null)
	var campfire_loop: Image = _frames.get("campfire_loop", null)
	var campfire_dormant_gather_changed_pixels := _count_changed_pixels_in_rect(
		campfire_dormant,
		campfire_gather,
		CAMPFIRE_ART_ROI
	)
	var campfire_gather_loop_changed_pixels := _count_changed_pixels_in_rect(
		campfire_gather,
		campfire_loop,
		CAMPFIRE_ART_ROI
	)
	if campfire_dormant_gather_changed_pixels < CAMPFIRE_STATE_CHANGED_MIN:
		_fail(
			"Feedback17 W dormant/gather art delta is too weak: %d"
			% campfire_dormant_gather_changed_pixels
		)
		return {}
	if campfire_gather_loop_changed_pixels < CAMPFIRE_STATE_CHANGED_MIN:
		_fail(
			"Feedback17 W gather/loop art delta is too weak: %d"
			% campfire_gather_loop_changed_pixels
		)
		return {}
	var background_anchor_max_delta := _background_anchor_max_delta(
		campfire_dormant
	)
	if background_anchor_max_delta < 0:
		return {}
	if background_anchor_max_delta > BACKGROUND_ANCHOR_MAX_DELTA:
		_fail(
			"Feedback17 W painted background margins were replaced or covered: delta=%d"
			% background_anchor_max_delta
		)
		return {}

	var partial: Image = _frames.get("monologue_partial", null)
	var revealed: Image = _frames.get("monologue_revealed", null)
	var menu_idle: Image = _frames.get("menu_idle", null)
	var menu_hover: Image = _frames.get("menu_hover", null)
	var menu_pressed: Image = _frames.get("menu_pressed", null)
	var monologue_roi_changed_pixels := _count_changed_pixels_in_rect(
		partial,
		revealed,
		_dialogue_roi.grow(DIALOGUE_EXCLUSION_MARGIN)
	)
	var monologue_outside_changed_pixels := _count_changed_pixels_excluding(
		partial,
		revealed,
		[_dialogue_roi.grow(DIALOGUE_EXCLUSION_MARGIN)]
	)
	var menu_target_changed_pixels := _count_changed_pixels_in_rect(
		menu_idle,
		menu_hover,
		_menu_target_roi
	)
	var menu_outside_changed_pixels := _count_changed_pixels_excluding(
		menu_idle,
		menu_hover,
		_menu_exclusion_rects
	)
	var menu_press_changed_pixels := _count_changed_pixels_in_rect(
		menu_hover,
		menu_pressed,
		_menu_target_roi
	)
	var chrome_panel_gold := _count_gold_pixels_in_rect(revealed, CHROME_PANEL_TOP_ROI)
	var partial_nameplate_gold := _count_gold_pixels_in_rect(partial, CHROME_NAMEPLATE_ROI)
	var revealed_nameplate_gold := _count_gold_pixels_in_rect(revealed, CHROME_NAMEPLATE_ROI)
	var partial_marker_gold := _count_gold_pixels_in_rect(partial, CHROME_MARKER_ROI)
	var revealed_marker_gold := _count_gold_pixels_in_rect(revealed, CHROME_MARKER_ROI)
	var marker_changed_pixels := _count_changed_pixels_in_rect(
		partial,
		revealed,
		CHROME_MARKER_ROI
	)
	print(
		"[Feedback15LCampfireNpcVisualQA] monologue_roi=%s changed_pixels=%d outside_changed_pixels=%d"
		% [
			str(_dialogue_roi),
			monologue_roi_changed_pixels,
			monologue_outside_changed_pixels,
		]
	)
	print(
		"[Feedback15LCampfireNpcVisualQA] menu_target_roi=%s changed_pixels=%d outside_changed_pixels=%d press_changed_pixels=%d"
		% [
			str(_menu_target_roi),
			menu_target_changed_pixels,
			menu_outside_changed_pixels,
			menu_press_changed_pixels,
		]
	)
	if monologue_roi_changed_pixels <= 0:
		_fail("Feedback15 L partial/revealed dialogue ROI did not change")
		return {}
	if monologue_outside_changed_pixels > MAX_STABLE_OUTSIDE_CHANGED_PIXELS:
		_fail(
			"Feedback15 L dialogue changed outside its stable ROI: %d"
			% monologue_outside_changed_pixels
		)
		return {}
	if menu_target_changed_pixels <= 0:
		_fail("Feedback15 L idle/hover target row did not change")
		return {}
	if menu_outside_changed_pixels > MAX_STABLE_OUTSIDE_CHANGED_PIXELS:
		_fail(
			"Feedback15 L hover changed outside the stable menu rows: %d"
			% menu_outside_changed_pixels
		)
		return {}
	if menu_press_changed_pixels <= 0:
		_fail("Feedback15 L hover/press target row did not change")
		return {}
	if chrome_panel_gold < CHROME_PANEL_TOP_GOLD_MIN:
		_fail("Feedback15 L UI-006 panel chrome ROI missed: %d" % chrome_panel_gold)
		return {}
	if (
		partial_nameplate_gold > CHROME_NAMEPLATE_GOLD_MAX
		or revealed_nameplate_gold > CHROME_NAMEPLATE_GOLD_MAX
	):
		_fail(
			"Feedback15 L campfire leaked UI-006 nameplate chrome: partial=%d revealed=%d"
			% [partial_nameplate_gold, revealed_nameplate_gold]
		)
		return {}
	if partial_marker_gold > CHROME_TYPING_MARKER_GOLD_MAX:
		_fail("Feedback15 L typing frame leaked its advance marker: %d" % partial_marker_gold)
		return {}
	if revealed_marker_gold < CHROME_REVEALED_MARKER_GOLD_MIN:
		_fail("Feedback15 L revealed frame missed its advance marker: %d" % revealed_marker_gold)
		return {}
	if marker_changed_pixels < CHROME_MARKER_CHANGED_MIN:
		_fail("Feedback15 L advance-marker delta was too weak: %d" % marker_changed_pixels)
		return {}
	return {
		"min_nonblank_pixels": min_nonblank_pixels,
		"campfire_dormant_gather_changed_pixels": (
			campfire_dormant_gather_changed_pixels
		),
		"campfire_gather_loop_changed_pixels": (
			campfire_gather_loop_changed_pixels
		),
		"background_anchor_max_delta": background_anchor_max_delta,
		"monologue_roi_changed_pixels": monologue_roi_changed_pixels,
		"monologue_outside_changed_pixels": monologue_outside_changed_pixels,
		"menu_target_changed_pixels": menu_target_changed_pixels,
		"menu_outside_changed_pixels": menu_outside_changed_pixels,
		"menu_press_changed_pixels": menu_press_changed_pixels,
		"chrome_panel_gold": chrome_panel_gold,
		"chrome_nameplate_gold": maxi(partial_nameplate_gold, revealed_nameplate_gold),
		"chrome_typing_marker_gold": partial_marker_gold,
		"chrome_revealed_marker_gold": revealed_marker_gold,
		"chrome_marker_changed_pixels": marker_changed_pixels,
	}


func _background_anchor_max_delta(captured: Image) -> int:
	if captured == null or captured.get_size() != VIEW_SIZE:
		_fail("Feedback17 W dormant capture is unavailable for the GRT-057 seal")
		return -1
	var source := Image.load_from_file(
		ProjectSettings.globalize_path(CAMPFIRE_BACKGROUND_PATH)
	)
	if source == null or source.is_empty() or source.get_size() != VIEW_SIZE:
		_fail("Feedback17 W approved background source is unavailable for pixel seal")
		return -1
	source.convert(Image.FORMAT_RGBA8)
	var anchors: Array[Vector2i] = [
		Vector2i(8, 8),
		Vector2i(751, 8),
		Vector2i(8, 741),
		Vector2i(751, 741),
		Vector2i(20, 375),
		Vector2i(739, 375),
	]
	var max_delta := 0
	for anchor: Vector2i in anchors:
		var source_color := source.get_pixelv(anchor)
		var captured_color := captured.get_pixelv(anchor)
		var delta := int(round(maxf(
			absf(source_color.r - captured_color.r),
			maxf(
				absf(source_color.g - captured_color.g),
				absf(source_color.b - captured_color.b)
			)
		) * 255.0))
		max_delta = maxi(max_delta, delta)
	return max_delta


func _count_nonblank_pixels(image: Image) -> int:
	var result := 0
	for y in range(image.get_height()):
		for x in range(image.get_width()):
			var color := image.get_pixel(x, y)
			if maxf(color.r, maxf(color.g, color.b)) > (4.0 / 255.0):
				result += 1
	return result


func _count_gold_pixels_in_rect(image: Image, rect: Rect2) -> int:
	var bounds := _pixel_bounds(rect)
	var result := 0
	for y in range(bounds.position.y, bounds.end.y):
		for x in range(bounds.position.x, bounds.end.x):
			var color := image.get_pixel(x, y)
			if color.r > 0.45 and color.g > 0.32 and color.b < 0.34:
				result += 1
	return result


func _count_changed_pixels_in_rect(first: Image, second: Image, rect: Rect2) -> int:
	if not _images_match(first, second) or not rect.has_area():
		return 0
	var bounds := _pixel_bounds(rect)
	var result := 0
	for y in range(bounds.position.y, bounds.end.y):
		for x in range(bounds.position.x, bounds.end.x):
			if _pixel_changed(first, second, x, y):
				result += 1
	return result


func _count_changed_pixels_excluding(
	first: Image,
	second: Image,
	excluded_rects: Array
) -> int:
	if not _images_match(first, second):
		return 0
	var result := 0
	for y in range(VIEW_SIZE.y):
		for x in range(VIEW_SIZE.x):
			var point := Vector2(float(x) + 0.5, float(y) + 0.5)
			var excluded := false
			for rect_value in excluded_rects:
				if rect_value is Rect2 and (rect_value as Rect2).has_point(point):
					excluded = true
					break
			if not excluded and _pixel_changed(first, second, x, y):
				result += 1
	return result


func _images_match(first: Image, second: Image) -> bool:
	return (
		first != null
		and second != null
		and first.get_size() == VIEW_SIZE
		and second.get_size() == VIEW_SIZE
	)


func _pixel_changed(first: Image, second: Image, x: int, y: int) -> bool:
	var first_color := first.get_pixel(x, y)
	var second_color := second.get_pixel(x, y)
	var delta := int(round(maxf(
		absf(first_color.r - second_color.r),
		maxf(
			absf(first_color.g - second_color.g),
			absf(first_color.b - second_color.b)
		)
	) * 255.0))
	return delta >= PIXEL_DELTA_THRESHOLD


func _pixel_bounds(rect: Rect2) -> Rect2i:
	var start := Vector2i(
		clampi(int(floor(rect.position.x)), 0, VIEW_SIZE.x),
		clampi(int(floor(rect.position.y)), 0, VIEW_SIZE.y)
	)
	var finish := Vector2i(
		clampi(int(ceil(rect.end.x)), 0, VIEW_SIZE.x),
		clampi(int(ceil(rect.end.y)), 0, VIEW_SIZE.y)
	)
	return Rect2i(start, Vector2i(maxi(0, finish.x - start.x), maxi(0, finish.y - start.y)))


func _cleanup() -> void:
	LanguageSettings.set_test_locale_override("")
	TowerAscentFeatureFlags.debug_clear_vertical_slice_override()


func _fail(message: String) -> void:
	push_error(message)
	_cleanup()
	quit(1)
