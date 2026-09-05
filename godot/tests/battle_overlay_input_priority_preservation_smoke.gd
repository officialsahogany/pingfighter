extends SceneTree

# expect-zero-object-leaks
const BattleLingpetPriorityInputRouter := preload(
	"res://scripts/core/battle_lingpet_priority_input_router.gd"
)
const BattleSceneInputController := preload(
	"res://scripts/core/battle_scene_input_controller.gd"
)
const BattleSceneModalGateController := preload(
	"res://scripts/core/battle_scene_modal_gate_controller.gd"
)
const BattleSceneOverlayInputController := preload(
	"res://scripts/core/battle_scene_overlay_input_controller.gd"
)
const TowerAscentRouteServeRuntime := preload(
	"res://scripts/tower_ascent/tower_ascent_route_serve_runtime.gd"
)

const PRE_DECOMPOSITION_OWNER_COMMIT := "55ca58260"

var _failures: Array[String] = []


class FakeOwner:
	extends RefCounted

	var redraw_count := 0

	func get_viewport_rect() -> Rect2:
		return Rect2(Vector2.ZERO, Vector2(1280.0, 720.0))

	func queue_redraw() -> void:
		redraw_count += 1


class FakeModalGate:
	extends RefCounted

	var acquire_active := false
	var guardian_spring_swap_active := false
	var guardian_spring_confirmation_active := false
	var overflow_active := false
	var guardian_enhance_active := false
	var companion_click_reaction_active := false
	var grip_active := false
	var tutorial_active := false
	var character_debug_open := false
	var weather_debug_open := false
	var stage_debug_open := false
	var lingpet_debug_open := false
	var mythic_debug_open := false
	var perk_debug_open := false
	var runtime_perk_active := false
	var pause_active := false
	var elixir_active := false
	var character_info_active := false

	func is_lingpet_acquire_cutin_active(_module_getter: Callable) -> bool:
		return acquire_active

	func is_guardian_spring_chosik_swap_active(_module_getter: Callable) -> bool:
		return guardian_spring_swap_active

	func is_guardian_spring_confirmation_active(_module_getter: Callable) -> bool:
		return guardian_spring_confirmation_active

	func is_lingpet_overflow_choice_active(_module_getter: Callable) -> bool:
		return overflow_active

	func is_lingpet_guardian_enhance_cutin_active(_module_getter: Callable) -> bool:
		return guardian_enhance_active

	func is_lingpet_companion_click_reaction_active(_module_getter: Callable) -> bool:
		return companion_click_reaction_active

	func is_grip_style_selection_active(_module_getter: Callable) -> bool:
		return grip_active

	func is_skill_orb_tooltip_tutorial_active(_module_getter: Callable) -> bool:
		return tutorial_active

	func is_character_debug_picker_open(_module_getter: Callable) -> bool:
		return character_debug_open

	func is_weather_debug_picker_open(_module_getter: Callable) -> bool:
		return weather_debug_open

	func is_stage_debug_picker_open(_module_getter: Callable) -> bool:
		return stage_debug_open

	func is_lingpet_debug_picker_open(_module_getter: Callable) -> bool:
		return lingpet_debug_open

	func is_mythic_management_menu_open(_module_getter: Callable) -> bool:
		return mythic_debug_open

	func is_perk_debug_picker_open(_module_getter: Callable) -> bool:
		return perk_debug_open

	func is_runtime_perk_choice_active(_module_getter: Callable) -> bool:
		return runtime_perk_active

	func is_pause_menu_active(_module_getter: Callable) -> bool:
		return pause_active

	func is_elixir_cinematic_active(_module_getter: Callable) -> bool:
		return elixir_active

	func is_character_info_active(_module_getter: Callable) -> bool:
		return character_info_active


class FakeInputSurface:
	extends RefCounted

	var handle_count := 0
	var handled_result := false

	func handle_input(
		_event: InputEvent,
		_owner: Object,
		_registry: Object,
		_view_size: Vector2
	) -> bool:
		handle_count += 1
		return handled_result


class FakePauseMenu:
	extends RefCounted

	var handle_count := 0

	func handle_input(
		_event: InputEvent,
		_owner: Object,
		_registry: Object,
		_view_size: Vector2
	) -> bool:
		handle_count += 1
		return false


class FakeRuntimePerkState:
	extends RefCounted

	var handle_count := 0

	func handle_input(
		_event: InputEvent,
		_owner: Object,
		_registry: Object,
		_view_size: Vector2
	) -> bool:
		handle_count += 1
		return false


class FakeLingpetRuntime:
	extends RefCounted

	var guardian_enhance_cancel_count := 0
	var guardian_enhance_skip_count := 0
	var companion_click_reaction_active := false
	var companion_click_reaction_skip_count := 0
	var companion_click_begin_count := 0
	var companion_click_accept := false
	var companion_click_positions: Array[Vector2] = []

	func is_acquire_cutin_awaiting_dismiss() -> bool:
		return false

	func cancel_guardian_enhance_cutin(_registry: Object = null) -> bool:
		guardian_enhance_cancel_count += 1
		return true

	func skip_guardian_enhance_cutin_roll(_registry: Object = null) -> bool:
		guardian_enhance_skip_count += 1
		return true

	func is_companion_click_reaction_active() -> bool:
		return companion_click_reaction_active

	func skip_companion_click_reaction(_registry: Object = null) -> bool:
		companion_click_reaction_skip_count += 1
		companion_click_reaction_active = false
		return true

	func try_begin_companion_click_reaction(
		playfield_pos: Vector2,
		_registry: Object = null
	) -> bool:
		companion_click_begin_count += 1
		companion_click_positions.append(playfield_pos)
		if not companion_click_accept:
			return false
		companion_click_reaction_active = true
		return true


class FakeOverflowHost:
	extends RefCounted

	var handle_count := 0

	func handle_input(
		_event: InputEvent,
		_runtime: Object,
		_owner: Object,
		_registry: Object,
		_view_size: Vector2
	) -> bool:
		handle_count += 1
		return false


class FakeGuardianSpringSwapHost:
	extends RefCounted

	var handle_count := 0
	var handled_result := false

	func handle_input(
		_event: InputEvent,
		_flow_owner: Object,
		_runtime_perk_state: Object,
		_owner: Object,
		_registry: Object,
		_view_size: Vector2
	) -> bool:
		handle_count += 1
		return handled_result


class FakeTowerFlowOwner:
	extends RefCounted

	var handle_count := 0
	var node_select_count := 0
	var ball_launch_count := 0
	var route_pointer_suppress_count := 0
	var confirmation_handle_count := 0
	var confirmation_active := false

	func is_active() -> bool:
		return true

	func handle_input(event: InputEvent) -> void:
		handle_count += 1
		if event is InputEventMouseButton:
			var mouse := event as InputEventMouseButton
			if mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT:
				node_select_count += 1
				ball_launch_count += 1

	func suppress_route_primary_pointer_until_release() -> bool:
		route_pointer_suppress_count += 1
		return true

	func has_pending_guardian_spring_confirmation() -> bool:
		return confirmation_active

	func handle_guardian_spring_confirmation_input(
		_event: InputEvent,
		_view_size: Vector2
	) -> bool:
		confirmation_handle_count += 1
		return true


class FakePreOverflowModalRouter:
	extends RefCounted

	var active := false
	var handle_count := 0

	func is_active(_module_getter: Callable) -> bool:
		return active

	func handle_input(
		_event: InputEvent,
		_owner: Object,
		_registry: Object,
		_module_getter: Callable,
		_view_size: Vector2
	) -> bool:
		handle_count += 1
		return false


class FakeBallSpeedDebug:
	extends RefCounted

	var toggle_count := 0

	func is_active() -> bool:
		return false

	func toggle() -> void:
		toggle_count += 1


class FakeRegistry:
	extends RefCounted

	var instances: Dictionary = {}

	func get_cached_instance(key: String) -> Object:
		return _as_object(instances.get(key, null))

	func get_instance(key: String) -> Object:
		return _as_object(instances.get(key, null))

	func _as_object(value: Variant) -> Object:
		if typeof(value) == TYPE_OBJECT and is_instance_valid(value):
			return value as Object
		return null


class RouteOwner:
	extends Node

	var selected_character_type := "smasher"
	var player_pos := Vector2(250.0, 700.0)
	var player_speed := 0.0
	var player_paddle_width := 155.0
	var player_paddle_height := 50.0
	var gameplay_frame_counter := 0
	var ball_pos := Vector2(380.0, 665.0)
	var ball_vel := Vector2.ZERO
	var ball_active := false
	var ball_size := 28.6
	var redraw_count := 0

	func get_viewport_rect() -> Rect2:
		return Rect2(Vector2.ZERO, Vector2(1280.0, 720.0))

	func request_battle_redraw() -> void:
		redraw_count += 1


class RouteRoundState:
	extends RefCounted

	var waiting := true

	func is_waiting_for_serve() -> bool:
		return waiting

	func set_player_serves(_value: bool) -> void:
		pass

	func reset_round_wait() -> void:
		waiting = true


class RouteBallDriver:
	extends RefCounted

	var round_state: RouteRoundState
	var reset_count := 0
	var serve_count := 0

	func _init(state: RouteRoundState) -> void:
		round_state = state

	func reset_ball(owner: Object, _registry: Object) -> void:
		reset_count += 1
		owner.ball_active = false
		owner.ball_vel = Vector2.ZERO

	func serve_ball(owner: Object, _registry: Object) -> void:
		serve_count += 1
		round_state.waiting = false
		owner.ball_active = true
		owner.ball_vel = Vector2(0.0, -8.7)


class RouteInputReader:
	extends RefCounted

	var snapshot := {
		"left_pressed": false,
		"right_pressed": false,
		"direction": 0.0,
		"mouse_left_pressed": false,
		"mouse_left_just_pressed": false,
	}
	var _suppress_primary_pointer_until_release := false
	var _cached_snapshot: Dictionary = {}
	var _cache_valid := false

	func get_snapshot() -> Dictionary:
		if _cache_valid:
			return _cached_snapshot.duplicate(true)
		var raw_pressed := bool(snapshot.get("mouse_left_pressed", false))
		if _suppress_primary_pointer_until_release and not raw_pressed:
			_suppress_primary_pointer_until_release = false
		_cached_snapshot = snapshot.duplicate(true)
		if _suppress_primary_pointer_until_release:
			_cached_snapshot["mouse_left_pressed"] = false
			_cached_snapshot["mouse_left_just_pressed"] = false
		_cache_valid = true
		return _cached_snapshot.duplicate(true)

	func suppress_primary_pointer_until_release() -> void:
		_suppress_primary_pointer_until_release = true
		_cache_valid = false

	func advance_frame() -> void:
		_cache_valid = false


class RouteMotionStepper:
	extends RefCounted

	func step(
		ball_pos: Vector2,
		_movement: Vector2,
		ball_vel: Vector2,
		_context: Dictionary
	) -> Dictionary:
		return {"ball_pos": ball_pos, "ball_vel": ball_vel}


class RoutePaddleBounceState:
	extends RefCounted

	func get_initial_speed(ball_velocity: Vector2) -> float:
		return ball_velocity.length()

	func resolve_velocity(
		ball_velocity: Vector2,
		_hit_pos: float,
		_is_player: bool,
		_incoming_dx: float,
		_outgoing_direction: float,
		_speed: float,
		_angle_rad: float,
		_drive_activated: bool,
		_accel_scale: float,
		_vertical_bounce_count: int,
		_ball_physics: Object,
		_drive_bounce_state: Object,
		_current_drive_speed_increase: float,
		_current_spin_strength: float,
		_min_ball_speed: float,
		_max_ball_speed: float
	) -> Dictionary:
		return {"ball_vel": ball_velocity}


class RouteMovementState:
	extends RefCounted

	func update_horizontal(
		_delta: float,
		player_pos: Vector2,
		player_speed: float,
		_direction: float,
		_play_left: float,
		_play_right: float,
		_paddle_width: float,
		_config: Dictionary = {}
	) -> Dictionary:
		return {"player_pos": player_pos, "player_speed": player_speed}


class RoutePlayerControlContext:
	extends RefCounted

	func build_player_control_config(_character_type: String = "smasher") -> Dictionary:
		return {}


class RoutePlayerControlConfigBuilder:
	extends RefCounted

	func build_config(
		_owner: Object,
		_registry: Object,
		_character_type: String,
		_context: Object
	) -> Dictionary:
		return {
			"play_left": 0.0,
			"play_right": 760.0,
			"paddle_width": 155.0,
		}


class RouteFlowOwner:
	extends RefCounted

	var route_runtime: Object
	var targets: Array[Dictionary] = []
	var handle_count := 0

	func _init(runtime: Object) -> void:
		route_runtime = runtime

	func is_active() -> bool:
		return true

	func get_phase_name() -> String:
		return "ROUTE_AIM"

	func handle_input(_event: InputEvent) -> bool:
		handle_count += 1
		return true

	func suppress_route_primary_pointer_until_release() -> bool:
		return bool(route_runtime.suppress_primary_pointer_until_release())

	func update_selective(delta: float, _owner: Object = null) -> void:
		route_runtime.update(delta, targets)


func _init() -> void:
	_verify_production_wiring_and_canonical_order()
	_verify_pause_beats_character_info()
	_verify_debug_menu_beats_perk_picker()
	_verify_lingpet_priority_beats_guided_overlay()
	_verify_f9_remains_after_open_picker_input()
	_verify_missing_shortcut_targets_fall_through()
	_verify_pre_overflow_insertion_swallow_contract()
	_verify_guardian_spring_priority_routes()
	_verify_guardian_enhance_cutin_blocks_tower_flow()
	_verify_companion_click_reaction_excludes_tower_flow()
	_verify_companion_click_suppresses_live_route_poll()
	call_deferred("_finish")


func _finish() -> void:
	if _failures.is_empty():
		print("battle_overlay_input_priority_preservation_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _verify_production_wiring_and_canonical_order() -> void:
	var shell_source := FileAccess.get_file_as_string(
		"res://scripts/core/battle_scene_shell.gd"
	)
	var scene_input_source := FileAccess.get_file_as_string(
		"res://scripts/core/battle_scene_input_controller.gd"
	)
	var modal_gate_source := FileAccess.get_file_as_string(
		"res://scripts/core/battle_scene_modal_gate_controller.gd"
	)
	var overlay_source := FileAccess.get_file_as_string(
		"res://scripts/core/battle_scene_overlay_input_controller.gd"
	)
	var lingpet_source := FileAccess.get_file_as_string(
		"res://scripts/core/battle_lingpet_priority_input_router.gd"
	)
	var lingpet_interaction_source := FileAccess.get_file_as_string(
		"res://scripts/core/battle_lingpet_interaction_input_router.gd"
	)
	var lingpet_runtime_source := FileAccess.get_file_as_string(
		"res://scripts/lingpet/lingpet_egg_runtime.gd"
	)
	var tower_flow_source := FileAccess.get_file_as_string(
		"res://scripts/tower_ascent/tower_ascent_flow_map_progress.gd"
	)
	var tower_route_source := FileAccess.get_file_as_string(
		"res://scripts/tower_ascent/tower_ascent_route_serve_runtime.gd"
	)
	var smasher_input_source := FileAccess.get_file_as_string(
		"res://scripts/characters/smasher_input_reader.gd"
	)
	var blacksmith_input_source := FileAccess.get_file_as_string(
		"res://scripts/characters/blacksmith_input_reader.gd"
	)
	var guardian_spring_router_source := FileAccess.get_file_as_string(
		"res://scripts/core/guardian_spring_chosik_swap_input_router.gd"
	)
	var guided_source := FileAccess.get_file_as_string(
		"res://scripts/core/battle_guided_overlay_input_router.gd"
	)
	var debug_source := FileAccess.get_file_as_string(
		"res://scripts/core/battle_debug_menu_input_router.gd"
	)
	var catalog_source := FileAccess.get_file_as_string(
		"res://scripts/resources/gameplay_core_module_catalog.gd"
	)

	_expect_tokens_in_order(
		overlay_source,
		[
			"_lingpet_priority_input_router.handle_input(",
			"_guided_overlay_input_router.handle_input(",
			"_debug_menu_shortcut_router.handle_primary_shortcut_input(",
			"_debug_menu_input_router.handle_pre_ball_speed_menu_input(",
			"_debug_menu_shortcut_router.handle_ball_speed_shortcut_input(",
			"_debug_menu_input_router.handle_post_ball_speed_menu_input(",
			"_runtime_perk_input_router.handle_active_choice_input(",
			"_pause_menu_input_router.handle_active_input(",
			"_elixir_cinematic_input_router.handle_input(",
			"_character_info_input_router.handle_active_input(",
			"_pause_menu_input_router.handle_open_shortcut(",
			"_character_info_input_router.handle_open_shortcut(",
			"_runtime_perk_input_router.handle_debug_grant_input(",
			"_active_item_debug_input_router.handle_input(",
		],
		"post-decomposition facade must preserve the full %s route order" % PRE_DECOMPOSITION_OWNER_COMMIT
	)
	_expect_tokens_in_order(
		lingpet_source,
		[
			"is_lingpet_acquire_cutin_active",
			"_handle_pre_overflow_modal_input(",
			"is_lingpet_overflow_choice_active",
			"is_lingpet_guardian_enhance_cutin_active",
			"is_lingpet_companion_click_reaction_active",
		],
		"Lingpet route must keep acquisition, the X1 seam, overflow, enhancement, and field reaction order"
	)
	_expect_tokens_in_order(
		guided_source,
		["is_grip_style_selection_active", "is_skill_orb_tooltip_tutorial_active"],
		"guided overlay router must preserve grip-before-tooltip order"
	)
	_expect_tokens_in_order(
		debug_source,
		[
			"is_character_debug_picker_open",
			"is_weather_debug_picker_open",
			"is_stage_debug_picker_open",
			"is_lingpet_debug_picker_open",
			"is_mythic_management_menu_open",
			"is_perk_debug_picker_open",
		],
		"debug router must preserve the original active-menu order around F9"
	)
	_expect(
		shell_source.contains("input_controller.handle_unhandled_input("),
		"battle_scene_shell must enter the production scene input controller"
	)
	_expect(
		scene_input_source.contains("overlay_input.handle_input("),
		"scene input controller must dispatch into the overlay facade"
	)
	_expect(
		scene_input_source.contains("is_guardian_spring_chosik_swap_active"),
		"Tower flow whitelist must delegate active Spring swap input to the overlay facade"
	)
	_expect(
		modal_gate_source.contains("func is_lingpet_companion_click_reaction_active(")
		and modal_gate_source.contains("\"is_companion_click_reaction_active\""),
		"modal gate must expose the live lingpet companion click-reaction state"
	)
	_expect(
		scene_input_source.contains("is_lingpet_companion_click_reaction_active"),
		"Tower flow whitelist must delegate active companion reaction skip input"
	)
	_expect(
		scene_input_source.find("_lingpet_input_router.handle_companion_click_input(")
		< scene_input_source.find("flow_owner.handle_input(routed_event)"),
		"Tower flow must resolve a companion hit before selecting a node or launching the route ball"
	)
	_expect(
		lingpet_interaction_source.contains("func handle_companion_click_input("),
		"lingpet interaction router must expose the narrow Tower hit-test seam"
	)
	var skip_method_start := lingpet_runtime_source.find(
		"func skip_companion_click_reaction("
	)
	var skip_method_end := lingpet_runtime_source.find("\nfunc ", skip_method_start + 1)
	var skip_method_body := (
		lingpet_runtime_source.substr(skip_method_start, skip_method_end - skip_method_start)
		if skip_method_start >= 0 and skip_method_end > skip_method_start
		else ""
	)
	_expect(
		skip_method_body.contains("_companion_click_reaction_state.reset()"),
		"reaction skip must completely reset playback so the next click has no dead frame"
	)
	_expect(
		scene_input_source.contains("suppress_route_primary_pointer_until_release")
		and tower_flow_source.contains("func suppress_route_primary_pointer_until_release(")
		and tower_route_source.contains("func suppress_primary_pointer_until_release(")
		and smasher_input_source.contains("func suppress_primary_pointer_until_release(")
		and blacksmith_input_source.contains("func suppress_primary_pointer_until_release("),
		"accepted companion clicks must reach the live ROUTE_AIM raw-pointer suppression owner"
	)
	_expect(
		scene_input_source.contains("is_guardian_spring_confirmation_active")
		and guardian_spring_router_source.contains("handle_guardian_spring_confirmation_input"),
		"Tower flow whitelist and X1 adapter must delegate the Spring confirmation"
	)
	_expect(
		overlay_source.contains("guardian_spring_chosik_swap_input_router.gd")
		and overlay_source.contains("_guardian_spring_chosik_swap_input_router"),
		"overlay facade must inject the dedicated Spring swap router at the X1 seam"
	)
	_expect(
		guardian_spring_router_source.contains("func is_active(module_getter: Callable) -> bool:")
		and guardian_spring_router_source.contains("func handle_input("),
		"dedicated Spring swap router must expose the seam adapter contract"
	)
	_expect(
		catalog_source.contains(
			'"path": "res://scripts/core/battle_scene_overlay_input_controller.gd"'
		),
		"module catalog must instantiate the production overlay facade"
	)
	for router_path in [
		"battle_active_item_debug_input_router.gd",
		"battle_character_info_input_router.gd",
		"battle_debug_menu_input_router.gd",
		"battle_elixir_cinematic_input_router.gd",
		"battle_guided_overlay_input_router.gd",
		"battle_pause_menu_input_router.gd",
		"guardian_spring_chosik_swap_input_router.gd",
	]:
		_expect(
			overlay_source.contains(router_path),
			"production facade must preload %s" % router_path
		)


func _verify_pause_beats_character_info() -> void:
	var registry := _base_registry()
	var gate: FakeModalGate = registry.instances["battle_scene_modal_gate_controller"]
	var pause := FakePauseMenu.new()
	var character_info := FakeInputSurface.new()
	gate.pause_active = true
	gate.character_info_active = true
	registry.instances["pause_menu_overlay"] = pause
	registry.instances["character_info_overlay"] = character_info
	var consumed := _route_overlay(InputEventMouseMotion.new(), registry)
	_expect(consumed, "simultaneous pause and character info must consume input")
	_expect(pause.handle_count == 1, "pause must receive simultaneous modal input first")
	_expect(character_info.handle_count == 0, "character info must not see pause-owned input")


func _verify_debug_menu_beats_perk_picker() -> void:
	var registry := _base_registry()
	var gate: FakeModalGate = registry.instances["battle_scene_modal_gate_controller"]
	var character_picker := FakeInputSurface.new()
	var perk_picker := FakeInputSurface.new()
	gate.character_debug_open = true
	gate.perk_debug_open = true
	registry.instances["character_debug_picker"] = character_picker
	registry.instances["runtime_perk_debug_picker"] = perk_picker
	var consumed := _route_overlay(InputEventMouseMotion.new(), registry)
	_expect(consumed, "simultaneous debug menus must consume input")
	_expect(character_picker.handle_count == 1, "character debug menu must outrank perk picker")
	_expect(perk_picker.handle_count == 0, "perk picker must not see earlier debug-menu input")


func _verify_lingpet_priority_beats_guided_overlay() -> void:
	var registry := _base_registry()
	var gate: FakeModalGate = registry.instances["battle_scene_modal_gate_controller"]
	var grip := FakeInputSurface.new()
	gate.acquire_active = true
	gate.grip_active = true
	registry.instances["lingpet_egg_runtime"] = FakeLingpetRuntime.new()
	registry.instances["grip_style_selection_overlay"] = grip
	var consumed := _route_overlay(InputEventMouseMotion.new(), registry)
	_expect(consumed, "simultaneous Lingpet and guided overlays must consume input")
	_expect(grip.handle_count == 0, "Lingpet acquisition must outrank guided overlay input")


func _verify_f9_remains_after_open_picker_input() -> void:
	var registry := _base_registry()
	var gate: FakeModalGate = registry.instances["battle_scene_modal_gate_controller"]
	var character_picker := FakeInputSurface.new()
	var ball_speed := FakeBallSpeedDebug.new()
	gate.character_debug_open = true
	registry.instances["character_debug_picker"] = character_picker
	registry.instances["ball_speed_debug_overlay"] = ball_speed
	var consumed := _route_overlay(_key_press(KEY_F9), registry)
	_expect(consumed, "an open debug picker must swallow F9")
	_expect(character_picker.handle_count == 1, "open picker must receive F9 before the ball-speed shortcut")
	_expect(ball_speed.toggle_count == 0, "F9 must not jump ahead of an open pre-F9 picker")


func _verify_missing_shortcut_targets_fall_through() -> void:
	var registry := _base_registry()
	_expect(
		not _route_overlay(_key_press(KEY_TAB), registry),
		"TAB must fall through when character-info target is unavailable"
	)
	_expect(
		not _route_overlay(_key_press(KEY_ESCAPE), registry),
		"Escape must fall through when pause target is unavailable"
	)


func _verify_pre_overflow_insertion_swallow_contract() -> void:
	var registry := _base_registry()
	var gate: FakeModalGate = registry.instances["battle_scene_modal_gate_controller"]
	var overflow_host := FakeOverflowHost.new()
	var inserted_router := FakePreOverflowModalRouter.new()
	registry.instances["lingpet_egg_runtime"] = FakeLingpetRuntime.new()
	registry.instances["lingpet_overflow_choice_overlay_host"] = overflow_host
	gate.overflow_active = true
	inserted_router.active = true
	var consumed := BattleLingpetPriorityInputRouter.new().handle_input(
		InputEventMouseMotion.new(),
		FakeOwner.new(),
		registry,
		Callable(registry, "get_instance"),
		Vector2(1280.0, 720.0),
		inserted_router
	)
	_expect(consumed, "active pre-overflow modal must swallow locally unhandled input")
	_expect(inserted_router.handle_count == 1, "active inserted modal must receive input once")
	_expect(overflow_host.handle_count == 0, "inserted modal must outrank overflow")

	gate.acquire_active = true
	BattleLingpetPriorityInputRouter.new().handle_input(
		InputEventMouseMotion.new(),
		FakeOwner.new(),
		registry,
		Callable(registry, "get_instance"),
		Vector2(1280.0, 720.0),
		inserted_router
	)
	_expect(inserted_router.handle_count == 1, "acquisition must outrank the inserted modal")

	gate.acquire_active = false
	inserted_router.active = false
	BattleLingpetPriorityInputRouter.new().handle_input(
		InputEventMouseMotion.new(),
		FakeOwner.new(),
		registry,
		Callable(registry, "get_instance"),
		Vector2(1280.0, 720.0),
		inserted_router
	)
	_expect(overflow_host.handle_count == 1, "inactive inserted modal must yield to overflow")


func _verify_guardian_spring_priority_routes() -> void:
	var registry := _base_registry()
	var gate: FakeModalGate = registry.instances["battle_scene_modal_gate_controller"]
	var swap_host := FakeGuardianSpringSwapHost.new()
	var overflow_host := FakeOverflowHost.new()
	var flow_owner := FakeTowerFlowOwner.new()
	registry.instances["guardian_spring_chosik_swap_overlay_host"] = swap_host
	registry.instances["tower_ascent_flow_owner"] = flow_owner
	registry.instances["runtime_perk_state"] = FakeRuntimePerkState.new()
	registry.instances["lingpet_egg_runtime"] = FakeLingpetRuntime.new()
	registry.instances["lingpet_overflow_choice_overlay_host"] = overflow_host
	registry.instances["battle_scene_overlay_input_controller"] = (
		BattleSceneOverlayInputController.new()
	)
	gate.guardian_spring_swap_active = true
	gate.overflow_active = true

	gate.acquire_active = true
	var consumed := _route_overlay(InputEventMouseMotion.new(), registry)
	_expect(consumed, "acquisition and Spring swap together must consume input")
	_expect(swap_host.handle_count == 0, "acquisition must outrank the Spring swap")
	_expect(overflow_host.handle_count == 0, "acquisition must also outrank overflow")

	gate.acquire_active = false
	swap_host.handled_result = true
	consumed = _route_overlay(InputEventMouseMotion.new(), registry)
	_expect(consumed, "Spring swap and overflow together must consume input")
	_expect(swap_host.handle_count == 1, "Spring swap must receive input before overflow")
	_expect(overflow_host.handle_count == 0, "Spring swap must outrank overflow")

	swap_host.handled_result = false
	BattleSceneInputController.new().handle_unhandled_input(
		InputEventMouseMotion.new(),
		FakeOwner.new(),
		registry,
		Callable(registry, "get_instance"),
		{}
	)
	_expect(swap_host.handle_count == 2, "active Spring swap must receive locally ignored input")
	_expect(
		flow_owner.handle_count == 0,
		"active Spring swap must swallow a false handler result before the Tower modal"
	)
	_expect(overflow_host.handle_count == 0, "locally ignored Spring input must not leak to overflow")

	gate.guardian_spring_swap_active = false
	gate.guardian_spring_confirmation_active = true
	flow_owner.confirmation_active = true
	consumed = _route_overlay(InputEventMouseMotion.new(), registry)
	_expect(consumed, "Spring confirmation and overflow together must consume input")
	_expect(flow_owner.confirmation_handle_count == 1, "Spring confirmation must receive input at the injected X1 adapter")
	_expect(swap_host.handle_count == 2, "confirmation must not enter the Chosik swap host")
	_expect(overflow_host.handle_count == 0, "Spring confirmation must outrank overflow")


func _verify_guardian_enhance_cutin_blocks_tower_flow() -> void:
	var registry := _base_registry()
	var gate: FakeModalGate = registry.instances["battle_scene_modal_gate_controller"]
	var flow_owner := FakeTowerFlowOwner.new()
	var lingpet_runtime := FakeLingpetRuntime.new()
	registry.instances["tower_ascent_flow_owner"] = flow_owner
	registry.instances["lingpet_egg_runtime"] = lingpet_runtime
	registry.instances["battle_scene_overlay_input_controller"] = (
		BattleSceneOverlayInputController.new()
	)
	gate.guardian_enhance_active = true

	BattleSceneInputController.new().handle_unhandled_input(
		_left_mouse_press(Vector2(640.0, 360.0)),
		FakeOwner.new(),
		registry,
		Callable(registry, "get_instance"),
		{}
	)
	_expect(
		lingpet_runtime.guardian_enhance_skip_count == 1 and lingpet_runtime.guardian_enhance_cancel_count == 0,
		"active Guardian enhancement click must be consumed by the cut-in skip route"
	)
	_expect(
		flow_owner.handle_count == 0,
		"active Guardian enhancement click must not reach the Tower flow"
	)
	_expect(
		flow_owner.node_select_count == 0,
		"active Guardian enhancement click must not select the backing Tower node"
	)
	_expect(
		flow_owner.ball_launch_count == 0,
		"active Guardian enhancement click must not launch the backing Tower route ball"
	)

	flow_owner.handle_count = 0
	flow_owner.node_select_count = 0
	flow_owner.ball_launch_count = 0
	gate.guardian_enhance_active = false
	BattleSceneInputController.new().handle_unhandled_input(
		_left_mouse_press(Vector2(640.0, 360.0)),
		FakeOwner.new(),
		registry,
		Callable(registry, "get_instance"),
		{}
	)
	_expect(
		flow_owner.handle_count == 1,
		"the first click after Guardian enhancement closes must resume the Tower flow"
	)
	_expect(
		flow_owner.node_select_count == 1,
		"the first click after Guardian enhancement closes must select the Tower node"
	)
	_expect(
		flow_owner.ball_launch_count == 1,
		"the first click after Guardian enhancement closes must launch the Tower route ball"
	)

	var escape_registry := _base_registry()
	var escape_gate: FakeModalGate = escape_registry.instances[
		"battle_scene_modal_gate_controller"
	]
	var escape_flow_owner := FakeTowerFlowOwner.new()
	var escape_lingpet_runtime := FakeLingpetRuntime.new()
	escape_registry.instances["tower_ascent_flow_owner"] = escape_flow_owner
	escape_registry.instances["lingpet_egg_runtime"] = escape_lingpet_runtime
	escape_registry.instances["battle_scene_overlay_input_controller"] = (
		BattleSceneOverlayInputController.new()
	)
	escape_gate.guardian_enhance_active = true
	BattleSceneInputController.new().handle_unhandled_input(
		_key_press(KEY_ESCAPE),
		FakeOwner.new(),
		escape_registry,
		Callable(escape_registry, "get_instance"),
		{}
	)
	_expect(
		escape_lingpet_runtime.guardian_enhance_skip_count == 1 and escape_lingpet_runtime.guardian_enhance_cancel_count == 0,
		"active Guardian enhancement Escape must be consumed by the cut-in skip route"
	)
	_expect(
		escape_flow_owner.handle_count == 0,
		"active Guardian enhancement Escape must not reach the Tower flow"
	)
	_expect(
		escape_flow_owner.node_select_count == 0
		and escape_flow_owner.ball_launch_count == 0,
		"active Guardian enhancement Escape must not select a node or launch a route ball"
	)


func _verify_companion_click_reaction_excludes_tower_flow() -> void:
	var registry := _base_registry()
	var modal_gate := BattleSceneModalGateController.new()
	var flow_owner := FakeTowerFlowOwner.new()
	var lingpet_runtime := FakeLingpetRuntime.new()
	var input_controller := BattleSceneInputController.new()
	var owner := FakeOwner.new()
	registry.instances["battle_scene_modal_gate_controller"] = modal_gate
	registry.instances["tower_ascent_flow_owner"] = flow_owner
	registry.instances["lingpet_egg_runtime"] = lingpet_runtime
	registry.instances["battle_scene_overlay_input_controller"] = (
		BattleSceneOverlayInputController.new()
	)

	# Each event enters with the live reaction active. The real modal wrapper and
	# production input facade must route every skip click away from the Tower.
	for click_index in range(3):
		lingpet_runtime.companion_click_reaction_active = true
		input_controller.handle_unhandled_input(
			_left_mouse_press(Vector2(620.0 + float(click_index), 350.0)),
			owner,
			registry,
			Callable(registry, "get_instance"),
			{}
		)
	_expect(
		lingpet_runtime.companion_click_reaction_skip_count == 3,
		"three active-reaction clicks must each enter the reaction skip owner"
	)
	_expect(
		flow_owner.handle_count == 0,
		"active-reaction clicks must never touch the Tower flow"
	)
	_expect(
		flow_owner.node_select_count == 0 and flow_owner.ball_launch_count == 0,
		"active-reaction clicks must select zero nodes and launch zero route balls"
	)
	_expect(
		lingpet_runtime.companion_click_begin_count == 0,
		"active-reaction skip clicks must not re-enter the start hit test"
	)
	_expect(
		flow_owner.route_pointer_suppress_count == 3,
		"each active-reaction left click must suppress the matching raw Tower edge"
	)

	# An active Tower is a non-combat surface: even a retained guardian hitbox
	# must not start a new battle reaction or steal the Tower click.
	lingpet_runtime.companion_click_accept = true
	input_controller.handle_unhandled_input(
		_left_mouse_press(Vector2(640.0, 360.0)),
		owner,
		registry,
		Callable(registry, "get_instance"),
		{}
	)
	_expect(
		lingpet_runtime.companion_click_begin_count == 0,
		"an active Tower must not probe the retained battle guardian hitbox"
	)
	_expect(
		lingpet_runtime.companion_click_reaction_skip_count == 3,
		"the starting click must not double-consume through the active-reaction skip route"
	)
	_expect(
		flow_owner.handle_count == 1
		and flow_owner.node_select_count == 1
		and flow_owner.ball_launch_count == 1,
		"an inactive battle reaction must leave the Tower click exclusive to Tower"
	)
	_expect(
		flow_owner.route_pointer_suppress_count == 3,
		"a normal Tower click must not suppress its raw pointer edge"
	)

	# Once playback has ended, the first non-guardian click resumes normal Tower
	# selection/launch ownership without a dead click.
	lingpet_runtime.companion_click_reaction_active = false
	lingpet_runtime.companion_click_accept = false
	input_controller.handle_unhandled_input(
		_left_mouse_press(Vector2(640.0, 360.0)),
		owner,
		registry,
		Callable(registry, "get_instance"),
		{}
	)
	_expect(flow_owner.handle_count == 2, "the next post-reaction click must reach the Tower flow")
	_expect(flow_owner.node_select_count == 2, "the next post-reaction click must select a Tower node")
	_expect(flow_owner.ball_launch_count == 2, "the next post-reaction click must launch the route ball")

	# Escape has the same active-reaction skip/consume contract and must not add
	# a Tower dispatch after the successful post-reaction control leg.
	lingpet_runtime.companion_click_reaction_active = true
	input_controller.handle_unhandled_input(
		_key_press(KEY_ESCAPE),
		owner,
		registry,
		Callable(registry, "get_instance"),
		{}
	)
	_expect(
		lingpet_runtime.companion_click_reaction_skip_count == 4,
		"active-reaction Escape must enter the same reaction skip owner"
	)
	_expect(
		flow_owner.handle_count == 2
		and flow_owner.node_select_count == 2
		and flow_owner.ball_launch_count == 2,
		"active-reaction Escape must leave the Tower flow untouched"
	)
	_expect(
		flow_owner.route_pointer_suppress_count == 3,
		"Escape must not create a synthetic primary-pointer suppression"
	)


func _verify_companion_click_suppresses_live_route_poll() -> void:
	var owner := RouteOwner.new()
	var registry := FakeRegistry.new()
	var round_state := RouteRoundState.new()
	var ball_driver := RouteBallDriver.new(round_state)
	var input_reader := RouteInputReader.new()
	var lingpet_runtime := FakeLingpetRuntime.new()
	var route_runtime := TowerAscentRouteServeRuntime.new()
	var flow_owner := RouteFlowOwner.new(route_runtime)
	registry.instances = {
		"round_flow_state": round_state,
		"battle_scene_ball_update_driver": ball_driver,
		"ball_motion_stepper": RouteMotionStepper.new(),
		"paddle_bounce_state": RoutePaddleBounceState.new(),
		"ball_physics": RefCounted.new(),
		"smasher_input_reader": input_reader,
		"player_movement_state": RouteMovementState.new(),
		"battle_update_context": RoutePlayerControlContext.new(),
		"battle_scene_player_control_config_builder": RoutePlayerControlConfigBuilder.new(),
		"battle_scene_modal_gate_controller": BattleSceneModalGateController.new(),
		"battle_scene_overlay_input_controller": BattleSceneOverlayInputController.new(),
		"lingpet_egg_runtime": lingpet_runtime,
		"tower_ascent_flow_owner": flow_owner,
	}
	var begin_result: Dictionary = route_runtime.begin(owner, registry)
	_expect(
		bool(begin_result.get("accepted", false)),
		"live route suppression fixture must acquire the production serve dependencies"
	)
	# Consume the entry arm before publishing a real held-pointer edge.
	flow_owner.update_selective(1.0, owner)

	# Pre-sample false in this simulated physics frame. The active-reaction skip must
	# invalidate that cache before the route runtime reads the held raw pointer.
	input_reader.advance_frame()
	input_reader.get_snapshot()
	input_reader.snapshot["mouse_left_pressed"] = true
	input_reader.snapshot["mouse_left_just_pressed"] = true
	lingpet_runtime.companion_click_accept = true
	lingpet_runtime.companion_click_reaction_active = true
	BattleSceneInputController.new().handle_unhandled_input(
		_left_mouse_press(Vector2(640.0, 360.0)),
		owner,
		registry,
		Callable(registry, "get_instance"),
		{}
	)
	# ROUTE_AIM polls on the following physics tick, after the event has already
	# been marked handled. The until-release latch must survive that frame edge.
	input_reader.advance_frame()
	flow_owner.update_selective(1.0 / 60.0, owner)
	_expect(
		lingpet_runtime.companion_click_begin_count == 0
		and lingpet_runtime.companion_click_reaction_skip_count == 1,
		"production controller must skip the active reaction without probing a Tower-time guardian hit"
	)
	_expect(
		ball_driver.serve_count == 0
		and route_runtime.get_serve_attempt_count() == 0
		and not owner.ball_active,
		"accepted guardian click must leave the actual route update at zero serves"
	)

	# A held pointer remains suppressed; release clears the latch, and the very
	# next rejected guardian click must launch through the production route poll.
	flow_owner.update_selective(1.0 / 60.0, owner)
	_expect(
		ball_driver.serve_count == 0,
		"held accepted pointer must remain suppressed until release"
	)
	input_reader.snapshot["mouse_left_pressed"] = false
	input_reader.snapshot["mouse_left_just_pressed"] = false
	input_reader.advance_frame()
	flow_owner.update_selective(1.0 / 60.0, owner)
	lingpet_runtime.companion_click_reaction_active = false
	lingpet_runtime.companion_click_accept = false
	input_reader.snapshot["mouse_left_pressed"] = true
	input_reader.snapshot["mouse_left_just_pressed"] = true
	input_reader.advance_frame()
	BattleSceneInputController.new().handle_unhandled_input(
		_left_mouse_press(Vector2(640.0, 360.0)),
		owner,
		registry,
		Callable(registry, "get_instance"),
		{}
	)
	flow_owner.update_selective(1.0 / 60.0, owner)
	_expect(
		ball_driver.serve_count == 1
		and route_runtime.get_serve_attempt_count() == 1
		and owner.ball_active,
		"first post-release click must launch through the actual route update"
	)
	route_runtime.cancel()
	owner.free()


func _base_registry() -> FakeRegistry:
	var registry := FakeRegistry.new()
	registry.instances["battle_scene_modal_gate_controller"] = FakeModalGate.new()
	return registry


func _route_overlay(event: InputEvent, registry: FakeRegistry) -> bool:
	return bool(BattleSceneOverlayInputController.new().handle_input(
		event,
		FakeOwner.new(),
		registry,
		Callable(registry, "get_instance"),
		{}
	))


func _key_press(keycode: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.pressed = true
	return event


func _left_mouse_press(position: Vector2) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = position
	event.global_position = position
	event.pressed = true
	return event


func _expect_tokens_in_order(source: String, tokens: Array, message: String) -> void:
	var cursor := -1
	for token_value in tokens:
		var token := str(token_value)
		var next_index := source.find(token, cursor + 1)
		if next_index < 0:
			_failures.append("%s; missing/out-of-order token: %s" % [message, token])
			return
		cursor = next_index


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
