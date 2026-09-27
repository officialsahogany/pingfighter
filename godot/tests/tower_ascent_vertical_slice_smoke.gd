extends SceneTree
# expect-zero-object-leaks -- fixture registry cycles must be broken before quit.

const BattleSceneFrameController := preload(
	"res://scripts/core/battle_scene_frame_controller.gd"
)
const BattleSceneInputController := preload(
	"res://scripts/core/battle_scene_input_controller.gd"
)
const BattleSceneMatchFlowDriver := preload(
	"res://scripts/core/battle_scene_match_flow_driver.gd"
)
const BattleSceneShell := preload(
	"res://scripts/core/battle_scene_shell.gd"
)
const StageIntroFlow := preload("res://scripts/core/battle_scene_stage_intro_flow_lifecycle.gd")
const ModalGate := preload("res://scripts/core/battle_scene_modal_gate_controller.gd")
const TowerAscentFeatureFlags := preload(
	"res://scripts/tower_ascent/tower_ascent_feature_flags.gd"
)
const TowerAscentFlowOwner := preload(
	"res://scripts/tower_ascent/tower_ascent_flow_owner.gd"
)
const TowerAscentUnlockFilter := preload(
	"res://scripts/tower_ascent/tower_ascent_unlock_filter.gd"
)
const TowerAscentTuning := preload(
	"res://scripts/tower_ascent/tower_ascent_tuning.gd"
)
const TowerAscentNodeArrivalTestFixture := preload(
	"res://tests/tower_ascent_node_arrival_test_fixture.gd"
)
const TowerAscentRouteArrivalFlashState := preload(
	"res://scripts/tower_ascent/tower_ascent_route_arrival_flash_state.gd"
)

# GRT-054 형제(bc5890dd1 수리의 누락 소비자): 고정 1.5초 비행 예산은
# 구 522px/s 발사 속도 기준이라 274px/s 재감속 후 표적/천장/바닥에 못
# 미친다. 도달 픽스처 기준 상수에서 파생한다.
var _flight_budget_seconds := (
	TowerAscentNodeArrivalTestFixture.REFERENCE_FLIGHT_SECONDS
	* TowerAscentNodeArrivalTestFixture.REFERENCE_SERVE_SPEED_PER_SECOND
	/ maxf(1.0, TowerAscentTuning.TEMP_ROUTE_AIM_SERVE_SPEED_PER_SECOND)
)

var _failures: Array[String] = []
var _fixture_registries: Array[FakeRegistry] = []
var _fixture_registry_refs: Array[WeakRef] = []
var _reset_calls := 0
var _shell_finish_calls := 0


class FakeSelectionState:
	extends RefCounted

	var tower_map_seed := 0

	func get_selection() -> Dictionary:
		return {"tower_map_seed": tower_map_seed}


class FakeOwner:
	extends RefCounted

	var current_stage := 4
	var ball_position := Vector2(310.0, 420.0)
	var player_score := 7
	var boss_score := 3
	var cooldown_seconds := 2.5
	var redraw_requests := 0
	var selection_state: Object = null

	func request_battle_redraw() -> void:
		redraw_requests += 1

	func get_node_or_null(path: NodePath) -> Object:
		if path == NodePath("/root/GameSelectionState"):
			return selection_state
		return null


class NewRunIntroState:
	extends RefCounted
	var _stage_landing_intro_started := false
	@warning_ignore("unused_private_class_variable")
	var _battle_initialized := true
	@warning_ignore("unused_private_class_variable")
	var _battle_bgm_started := false
	var ball_spawn_calls := 0
	func begin_ball_spawn_intro(_owner: Object, _registry: Object, _getter: Callable) -> void:
		ball_spawn_calls += 1


class NewRunPrologue:
	extends RefCounted
	var active := true
	func begin(_owner: Object, _registry: Object) -> bool:
		return active
	func blocks_battle_physics() -> bool:
		return active


class FakeResultScreen:
	extends RefCounted

	var show_calls := 0

	func show_from_scoreboard(
		_owner: Object,
		_registry: Object,
		_reset_callback: Callable,
		_exit_callback: Callable
	) -> bool:
		show_calls += 1
		return true


class FakeScoreboard:
	extends RefCounted

	func get_win_goal() -> int:
		return 7

	func is_match_won() -> bool:
		return get_player_points() >= get_win_goal() and get_player_points() > get_boss_points()

	func get_player_points() -> int:
		return 7

	func get_boss_points() -> int:
		return 3


class FakeVictoryLootPhase:
	extends RefCounted

	var start_calls := 0
	var finish_callback := Callable()

	func is_active() -> bool:
		return false

	func start(
		_owner: Object,
		_registry: Object,
		_player_points: int,
		_boss_points: int,
		new_finish_callback: Callable
	) -> bool:
		start_calls += 1
		finish_callback = new_finish_callback
		return true

	func finish() -> void:
		var callback := finish_callback
		finish_callback = Callable()
		if callback.is_valid():
			callback.call()


class FakeScreen:
	extends RefCounted

	var active := false

	func is_active() -> bool:
		return active

	func blocks_battle_physics() -> bool:
		return active


class FakeReadiness:
	extends RefCounted

	func is_logo_intro_active(_module_getter: Callable) -> bool:
		return false

	func is_boot_warmup_finished(_module_getter: Callable) -> bool:
		return true

	func is_stage_landing_intro_active(_module_getter: Callable) -> bool:
		return false

	func is_ball_spawn_intro_active(_module_getter: Callable) -> bool:
		return false


class FakeTransition:
	extends RefCounted
	var tower_begin_calls := 0
	var last_encounter: Dictionary = {}

	func is_stage_transition_loading_active() -> bool:
		return false

	func begin_tower_boss_transition(_owner: Object, _registry: Object, encounter: Dictionary) -> bool:
		tower_begin_calls += 1
		last_encounter = encounter.duplicate(true)
		return true


class FakeGrip:
	extends RefCounted

	func update(
		_delta: float,
		_owner: Object,
		_registry: Object,
		_module_getter: Callable
	) -> bool:
		return false

	func is_active() -> bool:
		return false


class FakeModalGate:
	extends RefCounted

	func should_block_battle_physics_with_perf(
		_module_getter: Callable,
		_perf_logger: Object = null
	) -> bool:
		return false


class FakeModalPause:
	extends RefCounted

	var enter_calls := 0
	var leave_calls := 0

	func enter_modal_block(
		_owner: Object,
		_registry: Object,
		_module_getter: Callable
	) -> void:
		enter_calls += 1

	func leave_modal_block(
		_owner: Object,
		_registry: Object,
		_module_getter: Callable
	) -> void:
		leave_calls += 1


class FakeTowerModalRuntime:
	extends RefCounted
	var current_choice_context: Dictionary = {}
	var runtime_skill_levels: Dictionary = {}

	func _capture_resume_pre_choice_velocity(_owner: Object) -> void:
		pass

	func _pause_skill_cooldowns_for_choice(_owner: Object, _registry: Object) -> void:
		pass

	func _resume_skill_cooldowns_for_choice() -> void:
		pass

	func _try_arm_resume_safety(_owner: Object, _registry: Object) -> void:
		pass

	func apply_choice_at_target_level(
		choice: Dictionary,
		target_level: int,
		_owner: Object,
		_registry: Object
	) -> bool:
		var perk_id := str(choice.get("id", "")).strip_edges()
		if perk_id.is_empty():
			return false
		runtime_skill_levels[perk_id] = target_level
		return true


class FakeRoundFlowState:
	extends RefCounted

	var waiting_for_serve := true

	func is_waiting_for_serve() -> bool:
		return waiting_for_serve

	func set_player_serves(_value: bool) -> void:
		pass

	func reset_round_wait() -> void:
		waiting_for_serve = false


class FakeBallUpdateDriver:
	extends RefCounted

	func reset_ball(owner: Object, _registry: Object) -> void:
		owner.set("ball_pos", Vector2(380.0, 665.0))
		owner.set("ball_vel", Vector2.ZERO)
		owner.set("ball_active", false)

	func serve_ball(owner: Object, _registry: Object) -> void:
		owner.set("ball_active", true)


class FakeBallMotionStepper:
	extends RefCounted

	func step(
		ball_position: Vector2,
		movement: Vector2,
		_ball_velocity: Vector2,
		_context: Dictionary
	) -> Dictionary:
		return {"event": "none", "ball_pos": ball_position + movement}


class FakePaddleBounceState:
	extends RefCounted

	func get_initial_speed(ball_velocity: Vector2) -> float:
		return ball_velocity.length()

	func resolve_velocity(
		ball_velocity: Vector2,
		_hit_position: float,
		_is_player: bool,
		_previous_x: float,
		_vertical_direction: float,
		_initial_speed: float,
		_target_angle: float,
		_is_dash: bool,
		_accel_scale: float,
		_combo: int,
		_ball_physics: Object,
		_extra: Variant,
		_spin: float,
		_curve: float,
		_minimum_speed: float,
		_maximum_speed: float
	) -> Dictionary:
		return {"ball_vel": ball_velocity}


class FakeBallPhysics:
	extends RefCounted


class FakeInputReader:
	extends RefCounted

	func get_snapshot() -> Dictionary:
		return {}


class FakeMovementState:
	extends RefCounted

	func update_horizontal(
		_delta: float,
		player_position: Vector2,
		player_speed: float,
		_direction: float,
		_play_left: float,
		_play_right: float,
		_paddle_width: float,
		_config: Dictionary
	) -> Dictionary:
		return {"player_pos": player_position, "player_speed": player_speed}


class FakeBattleUpdateContext:
	extends RefCounted

	func build_player_control_config() -> Dictionary:
		return {}


class FakePlayerControlConfigBuilder:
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


class FakeRegistry:
	extends RefCounted

	var instances: Dictionary = {}
	var instance_reads: Array[String] = []
	var cached_reads: Array[String] = []

	func get_instance(key: String) -> Variant:
		instance_reads.append(key)
		return instances.get(key, null)

	func get_cached_instance(key: String) -> Variant:
		cached_reads.append(key)
		return instances.get(key, null)


class FakeUnlockStore:
	extends RefCounted

	func is_unlocked(_content_type: String, _content_id: String) -> bool:
		return true


class ModuleHolder:
	extends RefCounted

	var modules: Dictionary = {}

	func get_module(key: String) -> Variant:
		return modules.get(key, null)


func _init() -> void:
	# This legacy route fixture grants chance gems; ember routes have their own
	# production-path seal in ember_run_life_rules_smoke.
	OS.set_environment("TOWER_ASCENT_EMBER_RULES", "0")
	_verify_flag_off_preserves_legacy_result_flow()
	_verify_new_run_prologue_map_entry()
	_verify_real_shell_boot_prewarm_first_and_second_victory()
	_verify_match_flow_runs_one_fixed_cycle()
	_verify_bottom_wrap_rng_isolation_across_seeds()
	_verify_snapshot_round_trip_and_required_fields()
	_verify_physics_gate_updates_only_selector_flow()
	_verify_input_controller_routes_modal_confirm()
	TowerAscentFeatureFlags.debug_clear_vertical_slice_override()
	_release_fixture_registries()
	_verify_fixture_registries_released()

	if _failures.is_empty():
		print("tower_ascent_vertical_slice_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _verify_new_run_prologue_map_entry() -> void:
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	var tower := TowerAscentFlowOwner.new()
	var owner := FakeOwner.new()
	var registry := _new_fixture_registry()
	var driver := BattleSceneMatchFlowDriver.new()
	var prologue := NewRunPrologue.new()
	var transition := FakeTransition.new()
	registry.instances = {
		"tower_ascent_flow_owner": tower,
		"battle_scene_match_flow_driver": driver,
		"battle_scene_match_event_driver": transition,
		"stage1_han_miryang_prologue_presentation": prologue,
		"runtime_perk_state": FakeTowerModalRuntime.new(),
	}
	var context := {"current_stage": 4, "map_seed": 59001, "registry": registry}
	var direct_state := NewRunIntroState.new()
	prologue.active = false
	StageIntroFlow.new().begin_stage_landing_intro(
		direct_state, owner, registry,
		Callable(registry, "get_instance"), Callable(registry, "get_cached_instance")
	)
	_expect(direct_state.ball_spawn_calls == 1 and not tower.is_active(), "F5 without a new-run request must retain direct battle entry")
	prologue.active = true
	_expect(tower.prepare_new_run_map(owner, context), "FB23-C boot must prepare the first map")
	_expect(not tower.is_active(), "boot-prepared first map must remain hidden during cards/prologue")
	var start_card := {"consumed": true, "picked_perk_id": "start_card_fixture", "picked_kind": "mugong", "offer_ids": PackedStringArray(["start_card_fixture", "second", "third"])}
	_expect(tower.record_start_card_result(start_card), "new-run boot preparation must retain the start-card result owner")
	var intro := StageIntroFlow.new()
	var state := NewRunIntroState.new()
	var getter := Callable(registry, "get_instance")
	var cached := Callable(registry, "get_cached_instance")
	intro.begin_stage_landing_intro(state, owner, registry, getter, cached)
	_expect(not tower.is_active() and not state._stage_landing_intro_started, "prologue must precede first map")
	prologue.active = false
	var rng_before: Dictionary = tower.export_snapshot().get("gameplay_rng_state", {}).duplicate(true)
	intro.begin_stage_landing_intro(state, owner, registry, getter, cached)
	var route_aim_before_first_combat := int(tower.get_phase() == tower.PHASE_ROUTE_AIM)
	_expect(tower.is_map_overlay_active() and tower.get_phase() == tower.PHASE_MAP_TRANSITION, "FB23-C prologue completion must show the first map over deterministic MAP_TRANSITION")
	_expect(state.ball_spawn_calls == 0, "first map must precede ball spawn")
	_expect(ModalGate.new().should_block_battle_physics(getter), "first map must block battle physics")
	_expect(tower.get_start_card_result() == start_card, "map activation must preserve start-card ledger")
	_expect((tower.export_snapshot().get("completed_nodes", []) as Array).is_empty(), "first map must not fabricate a combat victory")
	var entry_id := str((tower.export_snapshot().get("map_graph", {}).get("phases", []) as Array)[0].get("entry_node_id", ""))
	_expect(not entry_id.is_empty() and tower.get_selected_target_id() == entry_id, "first arrival must target the authored entry node")
	_expect(tower.get_route_pickups().is_empty() and tower.get_route_pickup_roll_count() == 0, "first entry must not create or roll route pickups")
	var blocked_key := InputEventKey.new()
	blocked_key.keycode = KEY_M
	blocked_key.pressed = true
	_expect(tower.handle_input(blocked_key) and tower.is_map_overlay_active(), "title must consume map toggle")
	for _index in range(30):
		tower.update_selective(1.0 / 60.0, owner)
	_expect(not bool(tower.get_floor_reveal_visual_model().get("active", true)), "title cannot start before the fullscreen map draw")
	# Headless state leg invokes the same visibility hook used by fullscreen
	# drawing; the windowed production replay proves its actual draw routing.
	tower.call("_mark_new_run_map_visible")
	_verify_first_entry_restore(tower.export_persistable_snapshot(), entry_id, "title")
	var visible_frames := 0
	for _index in range(121):
		if bool(tower.get_floor_reveal_visual_model().get("active", false)):
			visible_frames += 1
		tower.update_selective(1.0 / 60.0, owner)
		route_aim_before_first_combat = maxi(route_aim_before_first_combat, int(tower.get_phase() == tower.PHASE_ROUTE_AIM))
	_expect(visible_frames == 120, "floor 1 must receive exactly two visible seconds")
	_expect(not tower.is_floor_reveal_pending(), "floor 1 title must finish before automatic arrival")
	_expect(tower.is_map_overlay_closing() and tower.get_phase_name() == "MAP_OVERLAY" and tower.should_draw_fullscreen_map(), "closing first map must remain visible until its blackout")
	_verify_first_entry_restore(tower.export_persistable_snapshot(), entry_id, "title_closed")
	for _index in range(30):
		tower.update_selective(1.0 / 60.0, owner)
		route_aim_before_first_combat = maxi(route_aim_before_first_combat, int(tower.get_phase() == tower.PHASE_ROUTE_AIM))
	_expect(route_aim_before_first_combat == 0, "route_aim_before_first_combat=0 required")
	_expect(not tower.is_active() and tower.get_phase_name() == "COMBAT", "first title close must automatically enter combat")
	_expect(transition.tower_begin_calls == 1, "first node must invoke the existing battle transition exactly once")
	var entry_node_is_first_combat := str(transition.last_encounter.get("node_id", "")) == entry_id
	_expect(entry_node_is_first_combat, "entry_node_is_first_combat=true required")
	_expect(tower.export_snapshot().get("gameplay_rng_state", {}) == rng_before, "automatic first entry must not consume gameplay RNG")
	_expect((tower.export_snapshot().get("route_history", []) as Array).is_empty(), "automatic entry must not fabricate a route selection")
	_expect((tower.export_snapshot().get("completed_nodes", []) as Array).is_empty(), "automatic entry must not complete the unfought boss")
	if not tower.is_active():
		_expect(tower.prepare_vertical_slice_combat(owner, context), "first combat victory must prepare the existing reward path")
		_expect(not tower.is_active(), "prepared combat resolution must not activate the map over victory loot")
		_expect(tower.begin_vertical_slice(owner, Callable(self, "_on_shell_route_finish"), context), "first victory must return to the ordinary route")
		_expect(tower.get_phase() == tower.PHASE_ROUTE_AIM and tower.get_route_target_ids().size() == 2, "victory must retain ordinary two-target route aiming")
		_expect(tower.get_run_intro_title_visual_model().is_empty() and not tower.is_floor_reveal_pending(), "first victory must not repeat the floor 1 title")
		_expect(tower.get_start_card_result() == start_card, "combat return must preserve start-card ledger")
	print("[FB23CNewRun] prologue_to_map=%s floor1_visible_frames=%d route_aim_before_first_combat=%d first_combat_transitions=%d ball_spawn_before_map=%d entry_node_is_first_combat=%s" % [state._stage_landing_intro_started, visible_frames, route_aim_before_first_combat, transition.tower_begin_calls, state.ball_spawn_calls, entry_node_is_first_combat])
	tower.call("_reset_runtime_state")


func _verify_first_entry_restore(snapshot: Dictionary, entry_id: String, boundary: String) -> void:
	var restored := TowerAscentFlowOwner.new()
	var owner := FakeOwner.new()
	var registry := _new_fixture_registry()
	registry.instances["runtime_perk_state"] = FakeTowerModalRuntime.new()
	var arrivals: Array[Dictionary] = []
	var callback := func(encounter: Dictionary) -> void: arrivals.append(encounter)
	var accepted := restored.restore_snapshot(snapshot, callback, owner, registry)
	_expect(accepted, "first-entry persistable boundary must restore: " + boundary)
	_expect(restored.get_selected_target_id() == entry_id, "restored target must be authored first combat: " + boundary)
	var title_replayed := restored.is_floor_reveal_pending()
	_expect(restored.is_map_overlay_active() and title_replayed, "23dbaac5d8 initial resume must reopen its authored map and title: " + boundary)
	var route_aim_seen := restored.get_phase() == restored.PHASE_ROUTE_AIM
	for _step in range(600):
		# Headless equivalent of the production fullscreen map draw receipt.
		if restored.is_map_overlay_active():
			restored.call("_mark_new_run_map_visible")
		restored.update_selective(1.0 / 60.0, owner)
		title_replayed = title_replayed or restored.is_floor_reveal_pending()
		route_aim_seen = route_aim_seen or restored.get_phase() == restored.PHASE_ROUTE_AIM
		if not restored.is_active():
			break
	_expect(title_replayed and not restored.is_floor_reveal_pending() and not route_aim_seen, "initial resume must finish its visible title without route aiming: " + boundary)
	_expect(arrivals.size() == 1 and str(arrivals[0].get("node_id", "")) == entry_id, "restore must enter first combat exactly once: " + boundary)
	print("[FB23CNewRunSave] boundary=%s restored=%s title_replayed=%s route_aim=%s arrivals=%d" % [boundary, accepted, title_replayed, route_aim_seen, arrivals.size()])
	restored.call("_reset_runtime_state")


func _new_fixture_registry() -> FakeRegistry:
	var registry := FakeRegistry.new()
	_fixture_registries.append(registry)
	_fixture_registry_refs.append(weakref(registry))
	return registry


func _release_fixture_registries() -> void:
	# The flow/runtime keeps its registry and the fixture registry keeps the same
	# flow/runtime. Release every test-owned registry edge before SceneTree quits.
	for registry in _fixture_registries:
		registry.instances.clear()
	_fixture_registries.clear()


func _verify_fixture_registries_released() -> void:
	for registry_ref in _fixture_registry_refs:
		_expect(registry_ref.get_ref() == null, "vertical-slice fixture registry cycle must release before quit")
	print("tower_ascent_vertical_slice_smoke: fixture_registry_weakrefs=%d" % _fixture_registry_refs.size())
	_fixture_registry_refs.clear()


func _verify_real_shell_boot_prewarm_first_and_second_victory() -> void:
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	_shell_finish_calls = 0
	var flow := TowerAscentFlowOwner.new()
	var registry := _new_fixture_registry()
	var runtime_state := FakeTowerModalRuntime.new()
	registry.instances = {
		TowerAscentUnlockFilter.STORE_KEY: FakeUnlockStore.new(),
		"runtime_perk_state": runtime_state,
		"round_flow_state": FakeRoundFlowState.new(),
		"battle_scene_ball_update_driver": FakeBallUpdateDriver.new(),
		"ball_motion_stepper": FakeBallMotionStepper.new(),
		"paddle_bounce_state": FakePaddleBounceState.new(),
		"ball_physics": FakeBallPhysics.new(),
		"smasher_input_reader": FakeInputReader.new(),
		"player_movement_state": FakeMovementState.new(),
		"battle_update_context": FakeBattleUpdateContext.new(),
		"battle_scene_player_control_config_builder": FakePlayerControlConfigBuilder.new(),
	}
	var owner := BattleSceneShell.new()
	owner.set("current_stage", 1)
	owner.set("selected_character_type", "smasher")
	var prewarm: Dictionary = flow.prewarm_muhon_collection(owner)
	_expect(bool(prewarm.get("accepted", false)), "real BattleSceneShell boot prewarm must start the run-local economy")
	var run_id := str(prewarm.get("run_id", ""))
	_expect(not run_id.is_empty(), "real-shell prewarm must expose its run id")
	var start_choice := {
		"id": "start_card_mugong_fixture",
		"start_card_kind": "mugong",
	}
	_expect(
		runtime_state.apply_choice_at_target_level(
			start_choice,
			TowerAscentTuning.TEMP_START_CARD_MUGONG_START_LEVEL,
			owner,
			registry
		),
		"start-card fixture must apply its Mugong before the first prepare"
	)
	var start_card_result := {
		"consumed": true,
		"picked_perk_id": "start_card_mugong_fixture",
		"picked_kind": "mugong",
		"offer_ids": PackedStringArray([
			"start_card_mugong_fixture",
			"start_card_mugong_second",
			"start_card_mugong_third",
		]),
	}
	_expect(
		flow.record_start_card_result(start_card_result),
		"start-card selection must commit its result to the prewarmed run"
	)

	var first_context := {"current_stage": 1, "map_seed": 59001, "registry": registry}
	_expect(
		flow.prepare_vertical_slice_combat(owner, first_context),
		"real BattleSceneShell first victory must prepare after boot prewarm"
	)
	_expect(
		flow.get_start_card_result() == start_card_result,
		"first prepare must preserve the complete prewarmed start-card ledger"
	)
	_expect(
		int(runtime_state.runtime_skill_levels.get("start_card_mugong_fixture", 0))
		== TowerAscentTuning.TEMP_START_CARD_MUGONG_START_LEVEL,
		"first prepare must preserve the applied runtime Mugong level-two value"
	)
	_expect(
		flow.begin_vertical_slice(
			owner,
			Callable(self, "_on_shell_route_finish"),
			first_context
		),
		"real BattleSceneShell first victory must activate the tower slice"
	)
	_expect(flow.get_phase_name() == "ROUTE_AIM", "real-shell first victory must enter ROUTE_AIM")
	_expect(
		flow.export_snapshot().run_progress.start_card == start_card_result,
		"first victory snapshot must serialize the selected start-card result"
	)

	var targets: Array[Dictionary] = flow.get_route_aim_targets()
	_expect(not targets.is_empty(), "real-shell first route must expose a selectable target")
	if not targets.is_empty():
		flow.debug_launch_at_target(0)
		flow.update_selective(_flight_budget_seconds, owner)
		_expect(
			flow.get_phase_name() == "ROUTE_AIM"
			and flow.is_route_arrival_flash_active(),
			"real-shell target hit must hold ROUTE_AIM for the arrival flash"
		)
		flow.update_selective(TowerAscentRouteArrivalFlashState.DURATION_SEC, owner)
		_expect(flow.get_phase_name() == "MAP_TRANSITION", "real-shell selective serve must commit the chosen target")
		flow.update_selective(1.0, owner)
		if flow.is_active() and flow.get_phase_name() == "NODE_MODAL":
			flow.call("_finish_vertical_slice", {})
	_expect(not flow.is_active(), "real-shell first route completion must close the tower slice")
	_expect(_shell_finish_calls == 1, "real-shell first route must invoke the encounter callback once")

	var second_context := {"current_stage": 2, "map_seed": 59001, "registry": registry}
	_expect(
		flow.prepare_vertical_slice_combat(owner, second_context),
		"same-run real BattleSceneShell second victory must prepare"
	)
	_expect(
		flow.begin_vertical_slice(
			owner,
			Callable(self, "_on_shell_route_finish"),
			second_context
		),
		"same-run real BattleSceneShell second victory must activate the tower slice"
	)
	_expect(flow.get_phase_name() == "ROUTE_AIM", "real-shell second victory must re-enter ROUTE_AIM")
	_expect(str(flow.export_snapshot().get("run_id", "")) == run_id, "second victory must preserve the prewarmed run id")
	flow.call("_finish_vertical_slice", {})
	_expect(_shell_finish_calls == 2, "real-shell second route cleanup must invoke the callback once")
	owner.free()


func _verify_flag_off_preserves_legacy_result_flow() -> void:
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(false)
	_reset_calls = 0
	var flow := TowerAscentFlowOwner.new()
	var result_screen := FakeResultScreen.new()
	var registry := _new_fixture_registry()
	registry.instances = {
		"tower_ascent_flow_owner": flow,
		"stage_clear_result_screen": result_screen,
		"runtime_perk_state": FakeTowerModalRuntime.new(),
	}
	var owner := FakeOwner.new()
	BattleSceneMatchFlowDriver.new().call(
		"_finish_victory_loot_phase",
		registry,
		Callable(self, "_on_reset"),
		owner
	)
	_expect(result_screen.show_calls == 1, "flag OFF must preserve the existing result-screen continuation")
	_expect(_reset_calls == 0, "flag OFF result ownership must remain with the legacy screen")
	_expect(not flow.is_active(), "flag OFF must not activate the tower flow")
	_expect(
		not registry.instance_reads.has("tower_ascent_flow_owner"),
		"flag OFF must not instantiate the tower flow owner"
	)


func _verify_match_flow_runs_one_fixed_cycle() -> void:
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	_reset_calls = 0
	var flow := TowerAscentFlowOwner.new()
	var result_screen := FakeResultScreen.new()
	var loot_phase := FakeVictoryLootPhase.new()
	var transition := FakeTransition.new()
	var registry := _new_fixture_registry()
	registry.instances = {
		"tower_ascent_flow_owner": flow,
		"stage_clear_result_screen": result_screen,
		"runtime_perk_state": FakeTowerModalRuntime.new(),
		"scoreboard_state": FakeScoreboard.new(),
		"victory_loot_phase_state": loot_phase,
		"battle_scene_match_event_driver": transition,
	}
	var owner := FakeOwner.new()
	owner.selection_state = FakeSelectionState.new()
	owner.selection_state.tower_map_seed = 59003
	var driver := BattleSceneMatchFlowDriver.new()
	driver.call(
		"_finish_victory_highlight",
		registry,
		Callable(self, "_on_reset"),
		owner
	)
	_expect(loot_phase.start_calls == 1, "highlight completion must enter the victory chest phase exactly once")
	_expect(not flow.is_active(), "route serving must wait until the victory chest phase completes")
	_expect(result_screen.show_calls == 0, "legacy result screen must stay hidden throughout victory chest presentation")
	loot_phase.finish()
	_expect(flow.is_active(), "flag ON must enter the tower flow after victory loot")
	_expect(flow.get_phase_name() == "ROUTE_AIM", "the first post-combat state must remain in the battle scene as ROUTE_AIM")
	_expect(result_screen.show_calls == 0, "tower mode must not show the legacy result screen before route serving")
	var initial_snapshot: Dictionary = flow.export_snapshot()
	_expect(initial_snapshot.completed_nodes.size() == 1, "combat resolution must commit exactly once on entry")
	_expect(
		not flow.begin_vertical_slice(owner, Callable(), {"run_id": "duplicate"}),
		"a second begin during the active flow must be rejected"
	)
	_expect(flow.export_snapshot().completed_nodes.size() == 1, "rejected re-entry must not duplicate node rewards")

	var gameplay_rng_before_wrap: Dictionary = initial_snapshot.get(
		"gameplay_rng_state",
		{}
	).duplicate(true)
	flow.debug_launch_miss()
	flow.update_selective(_flight_budget_seconds, owner)
	_expect(flow.get_phase_name() == "ROUTE_AIM", "a missed selector shot must remain in ROUTE_AIM")
	_expect(flow.is_selector_launched(), "a missed target must bounce from the top instead of resetting")
	_expect(flow.get_selector_position().y < 40.0, "the top-wall bounce must clamp the route ball inside the field")
	var wrap_count := 0
	var previous_selector_y := flow.get_selector_position().y
	for _frame in range(480):
		flow.update_selective(1.0 / 60.0, owner)
		var selector_y := flow.get_selector_position().y
		if previous_selector_y > 700.0 and selector_y < 40.0:
			wrap_count += 1
		previous_selector_y = selector_y
	_expect(
		flow.get_phase_name() == "ROUTE_AIM"
		and flow.is_selector_launched()
		and not flow.is_route_arrival_flash_active()
		and flow.get_selected_target_id().is_empty()
		and wrap_count >= 3,
		"repeated bottom wraps must remain in ROUTE_AIM without choosing a node"
	)
	_expect(
		flow.export_snapshot().get("gameplay_rng_state", {}) == gameplay_rng_before_wrap,
		"unlimited bottom wraps must not consume the authoritative gameplay RNG"
	)
	var route_targets: Array[Dictionary] = flow.get_route_aim_targets()
	_expect(not route_targets.is_empty(), "the post-wrap route must retain a physical target")
	var expected_target_id := str(route_targets[0].get("id", "")) if not route_targets.is_empty() else ""
	flow.debug_launch_at_target(0)
	flow.update_selective(_flight_budget_seconds, owner)
	_expect(
		flow.get_phase_name() == "ROUTE_AIM"
		and flow.is_route_arrival_flash_active()
		and not flow.is_selector_launched(),
		"only a physical node hit may finish the selector launch and start arrival"
	)
	var selected_target_id := flow.get_selected_target_id()
	_expect(
		selected_target_id == expected_target_id and not selected_target_id.is_empty(),
		"the physically hit node must be the sole route selection result"
	)
	var selected_kind := ""
	for target in flow.get_route_aim_targets():
		if str(target.get("id", "")) == selected_target_id:
			selected_kind = str(target.get("kind", ""))
			break
	flow.update_selective(TowerAscentRouteArrivalFlashState.DURATION_SEC, owner)
	_expect(flow.get_phase_name() == "MAP_TRANSITION", "physical node-hit selection must commit the route and enter MAP_TRANSITION")
	var committed_snapshot: Dictionary = flow.export_snapshot()
	_expect(committed_snapshot.completed_nodes.size() == 2, "route selection must add one idempotent node resolution")
	_expect(committed_snapshot.run_progress.skipped_boss_ids.size() <= 1, "only an unchosen generated boss slot may be recorded as skipped")
	_expect(bool(committed_snapshot.stable_boundary), "post-commit map transition must be a stable snapshot boundary")
	flow.update_selective(1.0, owner)
	if selected_kind in ["shop", "training", "fallen_monk", "guardian_spring", "rest", "taiji_elder"]:
		_expect(flow.is_active() and flow.get_phase_name() == "NODE_MODAL", "noncombat node work must begin only after map movement completes")
		_expect(result_screen.show_calls == 0, "arrival at a noncombat node must not leak to the legacy result flow")
		flow.call("_finish_vertical_slice")
	else:
		_expect(not flow.is_active(), "combat-node map arrival must close the vertical-slice owner")
		_expect(transition.tower_begin_calls == 1, "combat-node arrival must enter the routed boss transition exactly once")
		_expect(not str(transition.last_encounter.get("boss_slot_id", "")).is_empty(), "routed transition must receive the arrived boss identity")
	_expect(result_screen.show_calls == 0, "tower flow completion must never enter the legacy result screen")
	_expect(
		_reset_calls == (1 if selected_kind in ["shop", "training", "fallen_monk", "guardian_spring", "rest", "taiji_elder"] else 0),
		"only noncombat cleanup may use the legacy reset callback; combat arrival must use the routed transition"
	)


func _verify_bottom_wrap_rng_isolation_across_seeds() -> void:
	var before_states: Array[Dictionary] = []
	for map_seed in [69421, 69422]:
		var flow := TowerAscentFlowOwner.new()
		var owner := FakeOwner.new()
		_expect(
			flow.begin_vertical_slice(
				owner,
				Callable(),
				{"run_id": "wrap-rng-%d" % map_seed, "map_seed": map_seed}
			),
			"wrap RNG fixture %d must enter ROUTE_AIM" % map_seed
		)
		flow.set_training_gameplay_rng_state_for_tests({
			"seed": map_seed,
			"state": map_seed,
		})
		var rng_before: Dictionary = flow.export_snapshot().get(
			"gameplay_rng_state",
			{}
		).duplicate(true)
		before_states.append(rng_before)
		flow.debug_launch_miss()
		for _frame in range(360):
			flow.update_selective(1.0 / 60.0, owner)
		_expect(
			flow.get_phase_name() == "ROUTE_AIM"
			and flow.is_selector_launched()
			and not flow.is_route_arrival_flash_active()
			and flow.get_selected_target_id().is_empty(),
			"seed %d bottom-wrap flight must not auto-select a node" % map_seed
		)
		_expect(
			flow.export_snapshot().get("gameplay_rng_state", {}) == rng_before,
			"seed %d bottom-wrap flight must consume zero gameplay RNG" % map_seed
		)
		flow.call("_finish_vertical_slice")
	_expect(
		before_states.size() == 2 and before_states[0] != before_states[1],
		"the wrap RNG seal must exercise distinct authoritative seed states"
	)


func _verify_snapshot_round_trip_and_required_fields() -> void:
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	var source := TowerAscentFlowOwner.new()
	var owner := FakeOwner.new()
	var snapshot_context := {
		"run_id": "snapshot-contract",
		"map_seed": 61731,
		"run_state": {"gold": 17, "muhon": 23, "chance_gems": 2},
		"node_reward_bundle": {"gold": 5, "muhon": 2},
	}
	_expect(source.prepare_vertical_slice_combat(owner, snapshot_context), "combat resolution must prepare before reward completion")
	var pending_snapshot: Dictionary = source.export_snapshot()
	_expect(not source.is_active(), "prepared combat resolution must not activate the map over victory loot")
	_expect(pending_snapshot.completed_nodes.is_empty(), "prepared resolution must not mark the combat node complete early")
	_expect(pending_snapshot.pending_rewards.size() == 1, "prepared resolution must carry one node_resolution_id through reward completion")
	var prepared_resolution_id := str(pending_snapshot.pending_rewards[0].node_resolution_id)
	var recovery_journal: Dictionary = source.export_pending_reward_journal()
	_expect(recovery_journal.pending_rewards.size() == 1, "prepared reward must be exported through the separate crash journal")
	_expect(source.begin_vertical_slice(owner, Callable(), snapshot_context), "snapshot fixture must start")
	_expect(source.export_persistable_snapshot().is_empty(), "route serving must remain an unstable snapshot boundary")
	source.debug_launch_at_target(0)
	source.update_selective(_flight_budget_seconds, owner)
	_expect(
		source.get_phase_name() == "ROUTE_AIM"
		and source.is_route_arrival_flash_active(),
		"snapshot fixture target hit must remain unstable during the arrival flash"
	)
	source.update_selective(TowerAscentRouteArrivalFlashState.DURATION_SEC, owner)
	_expect(source.get_phase_name() == "MAP_TRANSITION", "snapshot fixture must reach the post-selection stable boundary")
	var snapshot: Dictionary = source.export_snapshot()
	_expect(snapshot.pending_rewards.is_empty(), "completed victory loot must clear the pending reward record")
	_expect(str(snapshot.completed_nodes[0].node_resolution_id) == prepared_resolution_id, "prepare and commit must share the same node_resolution_id")
	var required_keys := [
		"schema_version",
		"map_generator_version",
		"run_id",
		"map_graph",
		"current_node_id",
		"completed_nodes",
		"run_progress",
		"pending_rewards",
		"run_state",
		"generated_shop_inventory",
		"purchase_history",
		"reward_pick_history",
		"claimed_decoration_ids",
		"build_state",
		"guardian_state",
		"gameplay_rng_state",
	]
	for key in required_keys:
		_expect(snapshot.has(key), "snapshot must include required field: %s" % key)
	_expect(snapshot.run_progress.has("start_card"), "run_progress must include the start-card ledger")
	# Legacy economy stays exact; schema 11 also exports the inert ember ledger.
	_expect(
		snapshot.run_state == {
			"ember_current": 7, "ember_max": 7,
			"ember_floor_grant_history": [], "ember_card_purchases": 0,
			"ember_card_battles": [], "ember_shop_floors": [], "ember_history": [],
			"ember_gameplay_floor": 1, "ember_intro_seen": false,
			"gold": 22,
			"muhon": 25,
			"gold_gained_total": 5,
			"muhon_gained_total": 2,
			"chance_gems": 2,
			"prayer_count": 0,
			"prayer_locked": false,
		},
		"node transaction must grant the prepared run-local reward exactly once"
	)
	var restored := TowerAscentFlowOwner.new()
	_expect(restored.restore_snapshot(snapshot), "the fixed-graph snapshot must restore")
	var round_trip: Dictionary = restored.export_snapshot()
	_expect(round_trip.run_id == "snapshot-contract", "snapshot restore must preserve run_id")
	_expect(round_trip.map_graph == snapshot.map_graph, "snapshot restore must preserve the serialized full graph")
	_expect(round_trip.map_graph.phases.size() == 2, "serialized graph must preserve the two-realm phases array contract")
	var first_phase: Dictionary = round_trip.map_graph.phases[0]
	var second_phase: Dictionary = round_trip.map_graph.phases[1]
	_expect(first_phase.floors.size() == 9 and second_phase.floors.size() == 3, "serialized phases must include the generated 9 plus 3 floor graph")
	_expect(first_phase.nodes.size() > 4 and first_phase.edges.size() > 3 and not second_phase.nodes.is_empty(), "serialized phases must include generated nodes and edges")
	_expect(round_trip.completed_nodes == snapshot.completed_nodes, "snapshot restore must preserve node_resolution_id records")
	_expect(round_trip.run_state == snapshot.run_state, "snapshot restore must preserve run-local economy")
	_expect(round_trip.run_progress.start_card == snapshot.run_progress.start_card, "snapshot restore must preserve start-card progress")
	_expect(round_trip.reward_pick_history == snapshot.reward_pick_history, "snapshot restore must preserve reward-pick transaction history")
	_expect(not source.export_persistable_snapshot().is_empty(), "post-commit stable boundary must export a persistable snapshot")
	var unstable_snapshot := snapshot.duplicate(true)
	unstable_snapshot["phase"] = TowerAscentFlowOwner.PHASE_ROUTE_AIM
	unstable_snapshot["stable_boundary"] = false
	_expect(
		not TowerAscentFlowOwner.new().restore_snapshot(unstable_snapshot),
		"restore must reject a snapshot taken outside a post-commit stable boundary"
	)
	var pending_source := TowerAscentFlowOwner.new()
	_expect(pending_source.prepare_vertical_slice_combat(owner, {
		"run_id": "unstable-pending",
		"map_seed": 61731,
	}), "pending fixture must prepare")
	_expect(pending_source.export_persistable_snapshot().is_empty(), "pending reward boundary must not be persistable")


func _verify_physics_gate_updates_only_selector_flow() -> void:
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	var flow := TowerAscentFlowOwner.new()
	var owner := FakeOwner.new()
	flow.begin_vertical_slice(owner, Callable(), {
		"run_id": "physics-gate",
		"map_seed": 69411,
	})
	flow.debug_launch_miss()
	var registry := _new_fixture_registry()
	registry.instances["tower_ascent_flow_owner"] = flow
	var holder := ModuleHolder.new()
	holder.modules = {
		"battle_scene_readiness_controller": FakeReadiness.new(),
		"battle_scene_match_event_driver": FakeTransition.new(),
		"stage_clear_result_screen": FakeScreen.new(),
		"defeat_chance_gems_continue_screen": FakeScreen.new(),
		"defeat_settlement_screen": FakeScreen.new(),
		"grip_style_selection_overlay": FakeGrip.new(),
		"battle_scene_modal_gate_controller": FakeModalGate.new(),
	}
	var pause := FakeModalPause.new()
	var before_ball := owner.ball_position
	var before_player_score := owner.player_score
	var before_boss_score := owner.boss_score
	var before_cooldown := owner.cooldown_seconds
	var before_selector := flow.get_selector_position()
	var uses_extracted_gate := ResourceLoader.exists(
		"res://scripts/core/battle_physics_gate_coordinator.gd"
	)
	var blocked := _run_tower_physics_gate(
		0.1,
		owner,
		registry,
		holder,
		pause
	)
	_expect(blocked, "active tower flow must block the normal combat physics ladder")
	if uses_extracted_gate:
		_expect(pause.enter_calls == 1, "tower flow must enter the existing modal pause fanout")
	_expect(not flow.get_selector_position().is_equal_approx(before_selector), "the separate selector ball must still advance")
	_expect(owner.ball_position == before_ball, "the live combat ball must remain untouched")
	_expect(owner.player_score == before_player_score and owner.boss_score == before_boss_score, "scores must remain frozen")
	_expect(is_equal_approx(owner.cooldown_seconds, before_cooldown), "combat cooldowns must remain frozen")

	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(false)
	var unblocked := not _run_tower_physics_gate(
		0.1,
		owner,
		registry,
		holder,
		pause
	)
	_expect(unblocked, "flag OFF must release the tower-specific physics gate even if a fixture is active")


func _run_tower_physics_gate(
	delta: float,
	owner: Object,
	registry: Object,
	holder: ModuleHolder,
	pause: FakeModalPause
) -> bool:
	var extracted_gate_path := "res://scripts/core/battle_physics_gate_coordinator.gd"
	if ResourceLoader.exists(extracted_gate_path):
		var gate_script: Script = load(extracted_gate_path)
		return bool(gate_script.new().should_block(
			delta,
			owner,
			registry,
			Callable(holder, "get_module"),
			_readiness_callbacks(),
			pause
		))
	return bool(BattleSceneFrameController.new().call(
		"_process_tower_ascent_flow",
		delta,
		owner,
		registry
	))


func _verify_input_controller_routes_modal_confirm() -> void:
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	var flow := TowerAscentFlowOwner.new()
	var owner := FakeOwner.new()
	flow.begin_vertical_slice(owner, Callable(), {
		"run_id": "input-route",
		"map_seed": 78431,
	})
	var registry := _new_fixture_registry()
	registry.instances["tower_ascent_flow_owner"] = flow
	var holder := ModuleHolder.new()
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = KEY_SPACE
	BattleSceneInputController.new().handle_unhandled_input(
		event,
		owner,
		registry,
		Callable(holder, "get_module"),
		{}
	)
	_expect(flow.get_phase_name() == "ROUTE_AIM", "battle input router must deliver modal confirm to the tower owner")
	_expect(owner.redraw_requests >= 1, "tower input must request the coalesced battle redraw path")


func _readiness_callbacks() -> Dictionary:
	return {
		"is_battle_initialized": Callable(self, "_true"),
		"is_stage_landing_intro_started": Callable(self, "_true"),
	}


func _true() -> bool:
	return true


func _on_reset() -> void:
	_reset_calls += 1


func _on_shell_route_finish(_encounter: Dictionary) -> void:
	_shell_finish_calls += 1


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
