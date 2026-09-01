extends SceneTree

const BattleSceneConfig := preload("res://scripts/core/battle_scene_config.gd")
const BattleSceneOwnerReader := preload(
	"res://scripts/core/battle_scene_owner_reader.gd"
)
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const PerkConversionFlags := preload(
	"res://scripts/characters/perk_conversion_flags.gd"
)
const TowerAscentFeatureFlags := preload(
	"res://scripts/tower_ascent/tower_ascent_feature_flags.gd"
)
const TowerAscentTuning := preload(
	"res://scripts/tower_ascent/tower_ascent_tuning.gd"
)
const TowerAscentNodeArrivalTestFixture := preload(
	"res://tests/tower_ascent_node_arrival_test_fixture.gd"
)

const CAPTURE_SIZE := Vector2i(2020, 1246)
const DEFAULT_OUTPUT_DIR := (
	"res://.godot/codex_artifacts/feedback13_question_node_live"
)
const BLACK_CONTROL_FILE := "node_modal_arrival_black_control_live_2020x1246.png"
const TAIJI_BITMAP_PATH := (
	"res://assets/sprites/tower/noncombat/taiji_elder_dialogue_scene_imagegen_v1.png"
)
const TAIJI_BITMAP_SIZE := Vector2i(1696, 954)
const STEP_SECONDS := 1.0 / 60.0
const MAX_ROUTE_FLIGHT_STEPS := 360
const MAX_TRANSITION_STEPS := 600
const NODE_MODAL_SETTLE_STEPS := 17
const MAX_DIALOGUE_POINTER_PAIRS := 24
const BLACK_CONTROL_NON_DARK_MAX := 64
const BLACK_CONTROL_GOLD_MAX := 8
const BLACK_CONTROL_LIGHT_MAX := 8
const INITIAL_PLAYER_POS := Vector2(230.0, 680.0)
const PIXEL_THRESHOLDS_BY_STATE := {
	"dialogue_typing": {
		"sampled_non_dark": 64000,
		"sampled_gold": 820,
		"sampled_light_text": 1100,
	},
	"dialogue_revealed": {
		"sampled_non_dark": 64000,
		"sampled_gold": 820,
		"sampled_light_text": 1250,
	},
	"exchange_decision": {
		"sampled_non_dark": 77000,
		"sampled_gold": 800,
		# MainScene's 2020-wide capture crops the wider live root; the dedicated
		# fullscreen visual lane retains the stronger 25k whole-frame floor.
		"sampled_light_text": 11500,
	},
	"dialogue_result_revealed": {
		"sampled_non_dark": 64000,
		"sampled_gold": 820,
		"sampled_light_text": 1100,
	},
}
const DIALOGUE_NAMEPLATE_CHROME_ROI := Rect2i(500, 810, 325, 70)
const DIALOGUE_PANEL_TOP_CHROME_ROI := Rect2i(465, 870, 1090, 30)
const DIALOGUE_ADVANCE_MARKER_ROI := Rect2i(1425, 1068, 60, 57)
const DIALOGUE_NAMEPLATE_GOLD_MIN := 1200
const DIALOGUE_PANEL_TOP_GOLD_MIN := 2800
const DIALOGUE_TYPING_MARKER_GOLD_MAX := 60
const DIALOGUE_REVEALED_MARKER_GOLD_MIN := 180
const CAPTURE_FILE_BY_STATE := {
	"dialogue_typing": "dialogue_typing_live_2020x1246.png",
	"dialogue_revealed": "dialogue_revealed_live_2020x1246.png",
	"exchange_decision": "exchange_decision_live_2020x1246.png",
	"dialogue_result_revealed": "selection_result_revealed_live_2020x1246.png",
}

var _main_node: Node = null
var _capture_viewport: SubViewport = null
var _viewport_container: SubViewportContainer = null
var _registry: Object = null
var _flow: Object = null
var _input_controller: Object = null
var _scene_drawer: Object = null
var _output_dir := ""
var _record_path := ""
var _shell_dispatch_count := 0
var _capture_hashes: Dictionary = {}
var _contract_active := false
var _conversion_enabled_before := false
var _max_fps_before := 0
var _shutting_down := false


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		_fail("the Feedback13 question-node live QA requires a real window")
		return
	if RenderingServer.get_rendering_device() == null:
		_fail("the Feedback13 question-node live QA requires Vulkan")
		return
	if RenderingServer.get_current_rendering_method() != "mobile":
		_fail("the Feedback13 question-node live QA requires the mobile renderer")
		return

	_begin_contract()
	_release_test_input(Vector2(40.0, 40.0))
	await _configure_capture_window()
	DisplayServer.window_set_title("Feedback13 question-node MainScene live QA")
	_output_dir = _resolve_output_dir()
	if DirAccess.make_dir_recursive_absolute(_output_dir) != OK:
		_fail("could not create live QA output directory: %s" % _output_dir)
		return
	if not ResourceLoader.exists(TAIJI_BITMAP_PATH, "Texture2D"):
		_fail("required imported Taiji bitmap is unavailable: %s" % TAIJI_BITMAP_PATH)
		return
	var taiji_texture := ResourceLoader.load(TAIJI_BITMAP_PATH, "Texture2D") as Texture2D
	if taiji_texture == null or Vector2i(taiji_texture.get_size()) != TAIJI_BITMAP_SIZE:
		_fail(
			"approved Taiji C01 texture geometry mismatch: expected=%s actual=%s"
			% [
				TAIJI_BITMAP_SIZE,
				Vector2i(taiji_texture.get_size()) if taiji_texture != null else Vector2i.ZERO,
			]
		)
		return
	if not _prepare_selection_state():
		_fail("GameSelectionState was unavailable")
		return

	# Load dynamically so shutdown can release the full MainScene resource graph.
	var main_scene_resource: PackedScene = load("res://scenes/main.tscn")
	if main_scene_resource == null:
		_fail("MainScene resource was unavailable: res://scenes/main.tscn")
		return
	_main_node = main_scene_resource.instantiate()
	main_scene_resource = null
	# _ready establishes the production shell and registry. Keep automatic frame
	# and input ownership disabled so the explicit 60 Hz driver cannot double-tick
	# or double-route an event.
	_main_node.set_process(false)
	_main_node.set_physics_process(false)
	_main_node.set_process_unhandled_input(false)
	_main_node.set("visible", false)
	_capture_viewport = SubViewport.new()
	_capture_viewport.size = CAPTURE_SIZE
	_capture_viewport.transparent_bg = false
	_capture_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_viewport_container = SubViewportContainer.new()
	_viewport_container.name = "Feedback13QuestionNodeLiveSurface"
	_viewport_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_viewport_container.stretch = true
	_viewport_container.size = Vector2(CAPTURE_SIZE)
	_viewport_container.visible = false
	get_root().add_child(_viewport_container)
	_viewport_container.add_child(_capture_viewport)
	_capture_viewport.add_child(_main_node)
	_main_node.set_process(false)
	_main_node.set_physics_process(false)
	_main_node.set_process_unhandled_input(false)
	_prepare_battle_scene(_main_node)
	await _frames(2)

	_registry = _main_node.get("gameplay_modules")
	if _registry == null or not _registry.has_method("get_instance"):
		_fail("MainScene did not expose the production gameplay registry")
		return
	_flow = _registry.get_instance("tower_ascent_flow_owner")
	_input_controller = _registry.get_instance("battle_scene_input_controller")
	_scene_drawer = _registry.get_instance("battle_scene_drawer")
	var view_layout: Object = _registry.get_instance("battle_view_layout")
	if (
		_flow == null
		or _input_controller == null
		or _scene_drawer == null
		or view_layout == null
	):
		_fail("MainScene production flow/input/drawer/layout modules were unavailable")
		return
	if (
		_registry.get_cached_instance("tower_ascent_flow_owner") != _flow
		or _registry.get_cached_instance("battle_scene_input_controller")
			!= _input_controller
		or _registry.get_cached_instance("battle_scene_drawer") != _scene_drawer
	):
		_fail("MainScene did not retain the production flow/input/drawer instances")
		return

	var runtime_state: Object = _registry.get_instance("runtime_perk_state")
	var runtime_catalog: Object = _registry.get_instance("runtime_perk_catalog")
	var unlock_store: Object = _registry.get_instance("tower_ascent_unlock_store")
	if runtime_state == null or runtime_catalog == null or unlock_store == null:
		_fail("Taiji exchange production dependencies were unavailable")
		return
	for render_key in [
		"runtime_perk_overlay_renderer",
		"runtime_perk_icon_renderer",
		"active_item_hud_visuals",
	]:
		if _registry.get_instance(render_key) == null:
			_fail("Taiji production draw dependency was unavailable: %s" % render_key)
			return
	# This is the same deterministic build boundary as the focused fixture. The
	# flow, MainScene owner, registry, input controller, and draw path remain the
	# actual cached production instances.
	runtime_state.set("runtime_skill_levels", {
		"common_swiftness": 3,
		"common_bulk_up": 2,
		"item_luck": 2,
	})
	if unlock_store.has_method("set_save_path"):
		unlock_store.set_save_path(
			"user://feedback13_question_node_live_unlocks_%d.cfg"
			% Time.get_ticks_usec()
		)
	if unlock_store.has_method("clear") and not bool(unlock_store.clear()):
		_fail("isolated Tower unlock store could not enter default-unlocked state")
		return
	_record_path = (
		"user://feedback13_question_node_live_record_%d.cfg"
		% Time.get_ticks_usec()
	)
	if _flow.has_method("set_record_store_path_for_tests"):
		_flow.set_record_store_path_for_tests(_record_path)

	var map_seed := TowerAscentNodeArrivalTestFixture.find_initial_question_route_seed(
		"taiji_elder"
	)
	if map_seed <= 0:
		_fail("no initial question route resolved to the Taiji elder")
		return
	if not bool(_flow.begin_vertical_slice(
		_main_node,
		Callable(),
		{
			"registry": _registry,
			"run_id": "feedback13-question-node-live-%d" % Time.get_ticks_usec(),
			"current_stage": 4,
			"map_seed": map_seed,
		}
	)):
		_fail("cached production flow could not enter ROUTE_AIM")
		return
	if str(_flow.get_phase_name()) != "ROUTE_AIM":
		_fail("production flow did not remain in ROUTE_AIM")
		return
	if _flow.get("_active_owner") != _main_node:
		_fail("production flow was not bound to the visible MainScene owner")
		return

	var arrival: Dictionary = await _drive_question_route()
	if not bool(arrival.get("ok", false)):
		_fail("production question route arrival failed: %s" % str(arrival))
		return
	_main_node.set("visible", true)
	_viewport_container.position = (
		get_root().get_visible_rect().size - Vector2(CAPTURE_SIZE)
	) * 0.5
	_viewport_container.visible = true
	print(
		"tower_feedback13_question_node_live_qa: render_sizes window=%s root=%s capture=%s"
		% [
			str(DisplayServer.window_get_size()),
			str(get_root().get_visible_rect().size),
			str(_capture_viewport.size),
		]
	)
	var arrival_alpha := float(_flow.get_fullscreen_fade_alpha())
	if arrival_alpha < 0.99:
		_fail("fresh NODE_MODAL arrival did not begin opaque: %.4f" % arrival_alpha)
		return
	var black_control_image: Image = await _render_root_image()
	if not _image_has_capture_size(black_control_image):
		_fail(
			"opaque arrival control did not render at 2020x1246: actual=%s"
			% str(black_control_image.get_size() if black_control_image != null else Vector2i.ZERO)
		)
		return
	var black_report := _analyze_pixels(black_control_image)
	if (
		int(black_report.get("sampled_non_dark", 0)) > BLACK_CONTROL_NON_DARK_MAX
		or int(black_report.get("sampled_gold", 0)) > BLACK_CONTROL_GOLD_MAX
		or int(black_report.get("sampled_light_text", 0)) > BLACK_CONTROL_LIGHT_MAX
	):
		_fail("opaque arrival control was not black: %s" % str(black_report))
		return
	var black_control_path := _output_dir.path_join(BLACK_CONTROL_FILE)
	if black_control_image.save_png(black_control_path) != OK:
		_fail("could not save opaque arrival control: %s" % black_control_path)
		return
	print(
		"tower_feedback13_question_node_live_qa: control state=node_modal_arrival_black file=%s"
		% black_control_path
	)

	var previous_alpha := arrival_alpha
	for _step in range(NODE_MODAL_SETTLE_STEPS):
		await _tick_flow()
		var current_alpha := float(_flow.get_fullscreen_fade_alpha())
		if current_alpha > previous_alpha + 0.001:
			_fail(
				"NODE_MODAL fade was not monotone: %.4f -> %.4f"
				% [previous_alpha, current_alpha]
			)
			return
		previous_alpha = current_alpha
	var stable_alpha := float(_flow.get_fullscreen_fade_alpha())
	if stable_alpha > 0.01:
		_fail("NODE_MODAL fade did not settle through 60 Hz updates: %.4f" % stable_alpha)
		return

	var background: Dictionary = _flow.get_retained_noncombat_node_background_resolution()
	if (
		str(background.get("source", "")) != "bitmap"
		or not (background.get("texture", null) is Texture2D)
	):
		_fail("production Taiji retained background did not resolve its bitmap: %s" % str(background))
		return
	var presentation := _presentation()
	if not _state_matches("dialogue_typing", presentation):
		_fail("settled production presentation was not typing: %s" % str(presentation))
		return
	if not await _capture_state("dialogue_typing"):
		return

	var dialogue_rect_value: Variant = presentation.get("dialogue_rect", Rect2())
	if not (dialogue_rect_value is Rect2) or (dialogue_rect_value as Rect2).size == Vector2.ZERO:
		_fail("production Taiji dialogue exposed no screen-space input rect")
		return
	var dialogue_point := (dialogue_rect_value as Rect2).get_center()
	var dispatch_before := _shell_dispatch_count
	var fade_before := float(_flow.get_fullscreen_fade_alpha())
	await _send_pointer_pair(dialogue_point)
	if _shell_dispatch_count - dispatch_before != 2:
		_fail("dialogue reveal pair was not dispatched once per edge")
		return
	if absf(float(_flow.get_fullscreen_fade_alpha()) - fade_before) > 0.001:
		_fail("dialogue reveal pair restarted or changed the fullscreen fade")
		return
	presentation = _presentation()
	if not _state_matches("dialogue_revealed", presentation):
		_fail("production reveal pair did not reveal the current line: %s" % str(presentation))
		return
	if not await _capture_state("dialogue_revealed"):
		return

	var dialogue_pairs := 1
	while dialogue_pairs < MAX_DIALOGUE_POINTER_PAIRS:
		presentation = _presentation()
		if str(presentation.get("phase", "")) == "decision":
			break
		if str(presentation.get("phase", "")) != "dialogue":
			_fail("Taiji sequence left dialogue before decision: %s" % str(presentation))
			return
		var current_rect_value: Variant = presentation.get("dialogue_rect", Rect2())
		if not (current_rect_value is Rect2):
			_fail("Taiji dialogue lost its screen-space input rect")
			return
		dispatch_before = _shell_dispatch_count
		await _send_pointer_pair((current_rect_value as Rect2).get_center())
		if _shell_dispatch_count - dispatch_before != 2:
			_fail("dialogue advance pair was not dispatched once per edge")
			return
		dialogue_pairs += 1
		await _tick_flow()
	presentation = _presentation()
	if not _state_matches("exchange_decision", presentation):
		_fail("production dialogue did not reach exchange decision: %s" % str(presentation))
		return
	if str(presentation.get("question", "")).strip_edges().is_empty():
		_fail("production exchange decision exposed no question")
		return
	if float(_flow.get_fullscreen_fade_alpha()) > 0.01:
		_fail("exchange decision leaked the fullscreen fade")
		return
	if not await _capture_state("exchange_decision"):
		return
	var accept_rect_value: Variant = presentation.get("accept_rect", Rect2())
	if not (accept_rect_value is Rect2) or not (accept_rect_value as Rect2).has_area():
		_fail("production exchange decision exposed no accept input rect")
		return
	dispatch_before = _shell_dispatch_count
	await _send_pointer_pair((accept_rect_value as Rect2).get_center())
	if _shell_dispatch_count - dispatch_before != 2:
		_fail("exchange accept pair was not dispatched once per edge")
		return
	await _tick_flow()
	presentation = _presentation()
	var result_dialogue_value: Variant = presentation.get("rpg_dialogue", {})
	var result_dialogue := (
		result_dialogue_value as Dictionary
		if result_dialogue_value is Dictionary
		else {}
	)
	var result_rect_value: Variant = result_dialogue.get("dialogue_box_rect", Rect2())
	if (
		str(presentation.get("phase", "")) != "result"
		or not (result_rect_value is Rect2)
		or not (result_rect_value as Rect2).has_area()
	):
		_fail("accepted exchange did not enter shared result dialogue: %s" % str(presentation))
		return
	dispatch_before = _shell_dispatch_count
	await _send_pointer_pair((result_rect_value as Rect2).get_center())
	if _shell_dispatch_count - dispatch_before != 2:
		_fail("result reveal pair was not dispatched once per edge")
		return
	if not await _capture_state("dialogue_result_revealed"):
		return

	var renderer: Object = _flow.get("_renderer")
	var background_debug: Dictionary = (
		renderer.get_noncombat_background_draw_debug_state()
		if renderer != null
		and renderer.has_method("get_noncombat_background_draw_debug_state")
		else {}
	)
	var bitmap_counts: Dictionary = background_debug.get("bitmap_draw_count_by_kind", {})
	if int(bitmap_counts.get("taiji_elder", 0)) <= 0:
		_fail("MainScene production drawer did not draw the Taiji bitmap")
		return
	print(
		"tower_feedback13_question_node_live_qa: taiji_asset_geometry=%s bitmap_draw_count=%d"
		% [TAIJI_BITMAP_SIZE, int(bitmap_counts.get("taiji_elder", 0))]
	)

	print(
		"tower_feedback13_question_node_live_qa: evidence_class=visible_main_scene_cached_production_flow"
	)
	print(
		"tower_feedback13_question_node_live_qa: production_path=MainScene._draw>battle_scene_frame_controller>battle_scene_drawer>tower_ascent_flow_owner"
	)
	print(
		"tower_feedback13_question_node_live_qa: input_dispatch=Input.parse_input_event+MainScene._unhandled_input>battle_scene_input_controller edges=%d pairs=%d"
		% [_shell_dispatch_count, dialogue_pairs + 3]
	)
	print(
		"tower_feedback13_question_node_live_qa: black_control_alpha=%.4f stable_alpha=%.4f settle_steps=%d"
		% [arrival_alpha, stable_alpha, NODE_MODAL_SETTLE_STEPS]
	)
	print(
		"tower_feedback13_question_node_live_qa: black_control_pixels non_dark=%d gold=%d light_text=%d"
		% [
			int(black_report.get("sampled_non_dark", 0)),
			int(black_report.get("sampled_gold", 0)),
			int(black_report.get("sampled_light_text", 0)),
		]
	)
	print(
		"tower_feedback13_question_node_live_qa: phase_route=ROUTE_AIM phase_arrival=NODE_MODAL modal=taiji_elder phase_final=result"
	)
	print(
		"tower_feedback13_question_node_live_qa: fixture_boundary=map_seed_and_runtime_build_only"
	)
	print("tower_feedback13_question_node_live_qa: captures=4")
	print("tower_feedback13_question_node_live_qa: ok")
	print(_output_dir)
	await _shutdown(0)


func _drive_question_route() -> Dictionary:
	var targets_value: Variant = _flow.get_route_aim_targets()
	if not (targets_value is Array):
		return {"ok": false, "reason": "route_targets_missing"}
	var target: Dictionary = {}
	for target_value: Variant in targets_value as Array:
		if target_value is Dictionary and str((target_value as Dictionary).get("kind", "")) == "question":
			target = (target_value as Dictionary).duplicate(true)
			break
	if target.is_empty():
		return {"ok": false, "reason": "question_target_missing"}
	var route_runtime_value: Variant = _flow.get("_route_serve_runtime")
	if not (typeof(route_runtime_value) == TYPE_OBJECT and is_instance_valid(route_runtime_value)):
		return {"ok": false, "reason": "route_runtime_missing"}
	var route_runtime := route_runtime_value as Object

	var arm_steps := ceili(
		TowerAscentTuning.TEMP_ROUTE_AIM_ENTRY_ARM_SECONDS / STEP_SECONDS
	) + 1
	for _step in range(arm_steps):
		await _tick_flow()
	var setup_point := Vector2(CAPTURE_SIZE) * 0.5
	var dispatch_before := _shell_dispatch_count
	await _publish_mouse_button(true, setup_point)
	await _tick_flow()
	await _publish_mouse_button(false, setup_point)
	if _shell_dispatch_count - dispatch_before != 2:
		return {"ok": false, "reason": "setup_pointer_pair_dispatch_count"}
	if (
		int(route_runtime.get_serve_attempt_count()) != 1
		or not bool(BattleSceneOwnerReader.get_value(_main_node, "ball_active", false))
	):
		return {"ok": false, "reason": "production_route_serve_failed"}

	var ball_pos := BattleSceneOwnerReader.get_vector2(
		_main_node,
		"ball_pos",
		Vector2.ZERO
	)
	var target_position_value: Variant = target.get("position", Vector2.ZERO)
	var target_position := (
		target_position_value as Vector2
		if target_position_value is Vector2
		else Vector2.ZERO
	)
	var direction := (target_position - ball_pos).normalized()
	if direction == Vector2.ZERO:
		return {"ok": false, "reason": "question_target_direction_zero"}
	_main_node.set(
		"ball_vel",
		direction * (
			TowerAscentNodeArrivalTestFixture.REFERENCE_SERVE_SPEED_PER_SECOND
			/ 60.0
		)
	)
	_main_node.set("ball_pos_prev", ball_pos)
	var flight_steps := 0
	while flight_steps < MAX_ROUTE_FLIGHT_STEPS:
		await _tick_flow()
		flight_steps += 1
		if str(_flow.get_phase_name()) == "MAP_TRANSITION":
			break
	if str(_flow.get_phase_name()) != "MAP_TRANSITION":
		return {
			"ok": false,
			"reason": "question_target_not_reached",
			"flight_steps": flight_steps,
			"ball_pos": BattleSceneOwnerReader.get_vector2(
				_main_node,
				"ball_pos",
				Vector2.ZERO
			),
		}

	var transition_steps := 0
	while transition_steps < MAX_TRANSITION_STEPS:
		await _tick_flow()
		transition_steps += 1
		if str(_flow.get_phase_name()) == "NODE_MODAL":
			break
	return {
		"ok": (
			str(_flow.get_phase_name()) == "NODE_MODAL"
			and str(_flow.get_node_modal_kind()) == "taiji_elder"
		),
		"phase": str(_flow.get_phase_name()),
		"kind": str(_flow.get_node_modal_kind()),
		"flight_steps": flight_steps,
		"transition_steps": transition_steps,
	}


func _tick_flow() -> void:
	_flow.update_selective(STEP_SECONDS, _main_node)
	_main_node.queue_redraw()
	await process_frame


func _presentation() -> Dictionary:
	if _flow == null:
		return {}
	var model: Dictionary = _flow.get_node_modal_view_model(Vector2(CAPTURE_SIZE))
	var value: Variant = model.get("taiji_elder_presentation", {})
	return (value as Dictionary).duplicate(true) if value is Dictionary else {}


func _state_matches(state_name: String, presentation: Dictionary) -> bool:
	var phase := str(presentation.get("phase", ""))
	var dialogue_value: Variant = presentation.get("rpg_dialogue", {})
	var dialogue := dialogue_value as Dictionary if dialogue_value is Dictionary else {}
	match state_name:
		"dialogue_typing":
			return (
				phase == "dialogue"
				and bool(dialogue.get("typing", false))
				and str(dialogue.get("visible_text", "")).length() > 0
			)
		"dialogue_revealed":
			return (
				phase == "dialogue"
				and not bool(dialogue.get("typing", true))
				and str(dialogue.get("visible_text", ""))
					== str(dialogue.get("full_text", ""))
			)
		"exchange_decision":
			return phase == "decision"
		"dialogue_result_revealed":
			return (
				phase == "result"
				and not bool(dialogue.get("typing", true))
				and str(dialogue.get("visible_text", ""))
					== str(dialogue.get("full_text", ""))
			)
	return false


func _capture_state(state_name: String) -> bool:
	var presentation := _presentation()
	if not _state_matches(state_name, presentation):
		_fail("capture phase mismatch for %s: %s" % [state_name, str(presentation)])
		return false
	if float(_flow.get_fullscreen_fade_alpha()) > 0.01:
		_fail("capture state retained a fullscreen fade for %s" % state_name)
		return false
	var image: Image = await _render_root_image()
	if not _image_has_capture_size(image):
		_fail("capture was not a 2020x1246 root frame for %s" % state_name)
		return false
	var report := _analyze_pixels(image)
	var thresholds_value: Variant = PIXEL_THRESHOLDS_BY_STATE.get(state_name, {})
	var thresholds := (
		thresholds_value as Dictionary
		if thresholds_value is Dictionary
		else {}
	)
	if not _pixels_meet_thresholds(report, thresholds):
		_fail(
			"live state missed pixel gate for %s: actual=%s thresholds=%s"
			% [state_name, str(report), str(thresholds)]
		)
		return false
	var chrome_report: Dictionary = {}
	if state_name.begins_with("dialogue_"):
		chrome_report = _analyze_dialogue_chrome_pixels(image)
		if not _dialogue_chrome_pixels_are_valid(state_name, chrome_report):
			_fail(
				"live UI-006 chrome ROI gate failed for %s: %s"
				% [state_name, str(chrome_report)]
			)
			return false
		var receipt: Dictionary = _flow.get_last_rpg_dialogue_draw_receipt()
		var expected_marker_count := 1 if state_name.ends_with("revealed") else 0
		if (
			str(receipt.get("render_mode", "")) != "bitmap"
			or not bool(receipt.get("bundle_ready", false))
			or int(receipt.get("panel_bitmap_draw_count", 0)) != 1
			or int(receipt.get("nameplate_bitmap_draw_count", 0)) != 1
			or int(receipt.get("advance_marker_bitmap_draw_count", 0))
			!= expected_marker_count
			or int(receipt.get("procedural_chrome_draw_count", 0)) != 0
			or int(receipt.get("procedural_prompt_draw_count", 0)) != 0
		):
			_fail("live UI-006 production receipt mismatch for %s: %s" % [state_name, str(receipt)])
			return false
	var image_hash := hash(image.get_data())
	if _capture_hashes.values().has(image_hash):
		_fail("distinct live states produced duplicate pixels for %s" % state_name)
		return false
	_capture_hashes[state_name] = image_hash
	var file_name := str(CAPTURE_FILE_BY_STATE.get(state_name, "%s.png" % state_name))
	var output_path := _output_dir.path_join(file_name)
	if image.save_png(output_path) != OK:
		_fail("could not save live capture: %s" % output_path)
		return false
	print(
		"tower_feedback13_question_node_live_qa: capture state=%s non_dark=%d gold=%d light_text=%d chrome_panel_gold=%d chrome_nameplate_gold=%d chrome_marker_gold=%d file=%s"
		% [
			state_name,
			int(report.get("sampled_non_dark", 0)),
			int(report.get("sampled_gold", 0)),
			int(report.get("sampled_light_text", 0)),
			int(chrome_report.get("panel_top_gold", -1)),
			int(chrome_report.get("nameplate_gold", -1)),
			int(chrome_report.get("marker_gold", -1)),
			output_path,
		]
	)
	return true


func _render_root_image() -> Image:
	for _frame in range(5):
		_main_node.queue_redraw()
		await process_frame
	await RenderingServer.frame_post_draw
	return _capture_viewport.get_texture().get_image()


func _image_has_capture_size(image: Image) -> bool:
	return image != null and not image.is_empty() and image.get_size() == CAPTURE_SIZE


func _analyze_pixels(image: Image) -> Dictionary:
	var non_dark := 0
	var gold := 0
	var light_text := 0
	for y in range(0, image.get_height(), 4):
		for x in range(0, image.get_width(), 4):
			var color := image.get_pixel(x, y)
			if color.r + color.g + color.b > 0.30:
				non_dark += 1
			if color.r > 0.45 and color.g > 0.32 and color.b < 0.34:
				gold += 1
			if color.r > 0.72 and color.g > 0.70 and color.b > 0.58:
				light_text += 1
	return {
		"sampled_non_dark": non_dark,
		"sampled_gold": gold,
		"sampled_light_text": light_text,
	}


func _pixels_meet_thresholds(report: Dictionary, thresholds: Dictionary) -> bool:
	for key_value: Variant in thresholds.keys():
		var key := str(key_value)
		if int(report.get(key, 0)) < int(thresholds.get(key, 0)):
			return false
	return true


func _analyze_dialogue_chrome_pixels(image: Image) -> Dictionary:
	return {
		"panel_top_gold": _count_gold_pixels(image, DIALOGUE_PANEL_TOP_CHROME_ROI),
		"nameplate_gold": _count_gold_pixels(image, DIALOGUE_NAMEPLATE_CHROME_ROI),
		"marker_gold": _count_gold_pixels(image, DIALOGUE_ADVANCE_MARKER_ROI),
	}


func _dialogue_chrome_pixels_are_valid(state_name: String, report: Dictionary) -> bool:
	if int(report.get("panel_top_gold", 0)) < DIALOGUE_PANEL_TOP_GOLD_MIN:
		return false
	if int(report.get("nameplate_gold", 0)) < DIALOGUE_NAMEPLATE_GOLD_MIN:
		return false
	var marker_gold := int(report.get("marker_gold", 0))
	return (
		marker_gold >= DIALOGUE_REVEALED_MARKER_GOLD_MIN
		if state_name.ends_with("revealed")
		else marker_gold <= DIALOGUE_TYPING_MARKER_GOLD_MAX
	)


func _count_gold_pixels(image: Image, rect: Rect2i) -> int:
	var bounds := rect.intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	var result := 0
	for y in range(bounds.position.y, bounds.end.y):
		for x in range(bounds.position.x, bounds.end.x):
			var color := image.get_pixel(x, y)
			if color.r > 0.45 and color.g > 0.32 and color.b < 0.34:
				result += 1
	return result


func _send_pointer_pair(position: Vector2) -> void:
	await _publish_mouse_button(true, position)
	await _publish_mouse_button(false, position)


func _publish_mouse_button(pressed: bool, position: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	event.position = position
	event.global_position = position
	var shell_event := event.duplicate(true) as InputEventMouseButton
	Input.parse_input_event(event)
	_shell_dispatch_count += 1
	_main_node.call("_unhandled_input", shell_event)
	await process_frame


func _prepare_selection_state() -> bool:
	var selection_state := get_root().get_node_or_null("GameSelectionState")
	if selection_state == null or not selection_state.has_method("set_stage"):
		return false
	if selection_state.has_method("set_character"):
		selection_state.set_character({
			"id": "smasher",
			"runtime_id": "smasher",
			"name": "Smasher",
		})
	selection_state.set_stage(4)
	if selection_state.has_method("set_league_mode"):
		selection_state.set_league_mode("champion")
	if selection_state.has_method("request_skip_battle_logo_once"):
		selection_state.request_skip_battle_logo_once()
	return true


func _prepare_battle_scene(main_node: Node) -> void:
	var warmup: Object = _get_module(main_node, "battle_boot_warmup_controller")
	if warmup != null:
		warmup.set("boot_warmup_finished", true)
		warmup.set("boot_warmup_step", 999)
	var logo_intro: Object = _get_module(main_node, "penguin_logo_intro")
	if logo_intro != null:
		logo_intro.set("active", false)
	var battle_flow: Object = _get_module(main_node, "battle_scene_flow_controller")
	if battle_flow != null:
		battle_flow.set("_battle_initialized", true)
		battle_flow.set("_stage_landing_intro_started", true)
		battle_flow.set("_ball_spawn_intro_started", true)
	var landing_intro: Object = _get_module(main_node, "stage_landing_intro")
	if landing_intro != null:
		landing_intro.set("active", false)
	var ball_spawn_intro: Object = _get_module(main_node, "stage_ball_spawn_intro")
	if ball_spawn_intro != null:
		if ball_spawn_intro.has_method("reset"):
			ball_spawn_intro.reset()
		ball_spawn_intro.set("active", false)
		ball_spawn_intro.set("overlay_active", false)
	main_node.set("current_stage", 4)
	main_node.set("selected_character_type", "smasher")
	main_node.set("player_pos", INITIAL_PLAYER_POS)
	main_node.set("player_speed", 0.0)
	main_node.set("ball_pos", Vector2(307.5, 650.0))
	main_node.set("ball_pos_prev", Vector2(307.5, 650.0))
	main_node.set("ball_vel", Vector2.ZERO)
	main_node.set("ball_active", false)
	main_node.set("boss_pos", Vector2(325.0, 25.0))
	main_node.queue_redraw()


func _get_module(main_node: Node, key: String) -> Object:
	if main_node == null or not main_node.has_method("_get_module"):
		return null
	var value: Variant = main_node.call("_get_module", key)
	if typeof(value) == TYPE_OBJECT and is_instance_valid(value):
		return value as Object
	return null


func _resolve_output_dir() -> String:
	var output_dir := ProjectSettings.globalize_path(DEFAULT_OUTPUT_DIR)
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--output-dir="):
			output_dir = argument.substr("--output-dir=".length())
	return output_dir


func _configure_capture_window() -> void:
	var display_scale := maxf(0.1, DisplayServer.screen_get_scale())
	var requested_size := Vector2i(
		roundi(float(CAPTURE_SIZE.x) / display_scale),
		roundi(float(CAPTURE_SIZE.y) / display_scale)
	)
	DisplayServer.window_set_size(requested_size)
	await _frames(3)
	var actual_size := DisplayServer.window_get_size()
	if actual_size != CAPTURE_SIZE:
		requested_size += Vector2i(
			roundi(float(CAPTURE_SIZE.x - actual_size.x) / display_scale),
			roundi(float(CAPTURE_SIZE.y - actual_size.y) / display_scale)
		)
		requested_size.x = maxi(320, requested_size.x)
		requested_size.y = maxi(240, requested_size.y)
		DisplayServer.window_set_size(requested_size)
		await _frames(3)
	print(
		"tower_feedback13_question_node_live_qa: window_config scale=%.3f requested=%s actual=%s"
		% [display_scale, str(requested_size), str(DisplayServer.window_get_size())]
	)


func _begin_contract() -> void:
	_conversion_enabled_before = PerkConversionFlags.is_enabled()
	_max_fps_before = int(Engine.max_fps)
	_contract_active = true
	PerkConversionFlags.debug_set_enabled(true)
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	LanguageSettings.set_test_locale_override(LanguageSettings.LANGUAGE_KOREAN)
	Engine.max_fps = 60


func _end_contract() -> void:
	if not _contract_active:
		return
	_contract_active = false
	Engine.max_fps = _max_fps_before
	LanguageSettings.set_test_locale_override("")
	TowerAscentFeatureFlags.debug_clear_vertical_slice_override()
	PerkConversionFlags.debug_set_enabled(_conversion_enabled_before)


func _release_test_input(position: Vector2) -> void:
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	release.button_mask = 0
	release.position = position
	release.global_position = position
	Input.parse_input_event(release)


func _frames(count: int) -> void:
	for _frame in range(maxi(0, count)):
		await process_frame


func _shutdown(exit_code: int) -> void:
	if _shutting_down:
		return
	_shutting_down = true
	_release_test_input(Vector2(40.0, 40.0))
	_end_contract()
	if not _record_path.is_empty():
		var absolute_record := ProjectSettings.globalize_path(_record_path)
		for path in [absolute_record, "%s.last_good.cfg" % absolute_record]:
			if FileAccess.file_exists(path):
				DirAccess.remove_absolute(path)
	_flow = null
	_input_controller = null
	_scene_drawer = null
	if _registry != null and _registry.has_method("clear_all"):
		_registry.clear_all()
	_registry = null
	if _main_node != null and is_instance_valid(_main_node):
		_main_node.set_script(null)
	_main_node = null
	if _viewport_container != null and is_instance_valid(_viewport_container):
		_viewport_container.queue_free()
	_viewport_container = null
	_capture_viewport = null
	await _frames(3)
	quit(exit_code)


func _fail(message: String) -> void:
	if _shutting_down:
		return
	print("[Feedback13QuestionNodeLiveQA] FAILURE: %s" % message)
	push_error(message)
	call_deferred("_shutdown", 1)
