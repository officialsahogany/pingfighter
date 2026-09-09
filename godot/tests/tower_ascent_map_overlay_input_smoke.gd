extends "res://tests/tower_floor_entry_title_production_smoke.gd"

const BattleSceneInputController := preload(
	"res://scripts/core/battle_scene_input_controller.gd"
)
const BattleSceneOverlayInputController := preload(
	"res://scripts/core/battle_scene_overlay_input_controller.gd"
)
const TowerAscentFeatureFlags := preload(
	"res://scripts/tower_ascent/tower_ascent_feature_flags.gd"
)
const TowerAscentFlowOwner := preload(
	"res://scripts/tower_ascent/tower_ascent_flow_owner.gd"
)
const ProjectResourceLoader := preload(
	"res://scripts/resources/project_resource_loader.gd"
)

var _pending_reward_previews := 0


class ObservedRewardPick:
	extends "res://scripts/tower_ascent/tower_reward_pick_state.gd"

	var purchases: Array[int] = []
	var finishes := 0

	func _purchase(index: int, _view_size: Vector2 = VIEW_SIZE) -> void:
		purchases.append(index)

	func _finish() -> void:
		finishes += 1


class ObservedVictoryLoot:
	extends "res://scripts/core/victory_loot_phase_state.gd"

	var input_calls := 0
	var external_modal := false

	func handle_input(event: InputEvent, view_size: Vector2 = Vector2(760, 750)) -> bool:
		input_calls += 1
		return super.handle_input(event, view_size)

	func is_reward_pick_external_modal_active() -> bool:
		return external_modal

	func update(_delta: float) -> void:
		pass


class ObservedResultScreen:
	extends "res://scripts/core/stage_clear_result_screen.gd"

	var keys: Array[int] = []
	var scroll_position := 137.0
	var update_calls := 0

	func update(_delta: float) -> void:
		update_calls += 1

	func handle_input(event: InputEvent, _owner: Object, _registry: Object, _view_size: Vector2) -> bool:
		if event is InputEventKey:
			keys.append(event.keycode)
		return true


class CombatTickProbe:
	extends RefCounted

	var ticks := 0

	func update(_delta: float) -> void:
		ticks += 1



class ObservedFloorReveal:
	extends "res://scripts/tower_ascent/tower_ascent_floor_reveal_state.gd"

	var mutation_calls := Vector3i.ZERO

	func begin_visible_animation() -> bool:
		mutation_calls.x += 1
		return super.begin_visible_animation()

	func update(delta: float) -> bool:
		mutation_calls.y += 1
		return super.update(delta)

	func cancel() -> void:
		mutation_calls.z += 1
		super.cancel()


class FakeSelectionState:
	extends RefCounted

	func get_selection() -> Dictionary:
		return {
			"tower_map_seed": 83521,
			"tower_map_seed_available": true,
		}


class FakeOwner:
	extends RefCounted

	var current_stage := 4
	var ball_vel := Vector2(170.0, -280.0)
	var perk_resume_score_blocking := false
	var redraw_requests := 0
	var selection_state := FakeSelectionState.new()

	func request_battle_redraw() -> void:
		redraw_requests += 1

	func get_node_or_null(path: NodePath) -> Object:
		if path == NodePath("/root/GameSelectionState"):
			return selection_state
		return null


class FakeRuntimePerkState:
	extends RefCounted

	var choice_active := false
	var selected_index := 1
	var choice_input_calls := 0
	var capture_calls := 0
	var pause_calls := 0
	var resume_calls := 0
	var arm_calls := 0
	var captured_velocity := Vector2.ZERO

	func is_choice_active() -> bool:
		return choice_active

	func handle_input(
		_event: InputEvent,
		_owner: Object,
		_registry: Object,
		_view_size: Vector2
	) -> bool:
		choice_input_calls += 1
		return true

	func _capture_resume_pre_choice_velocity(owner: Object) -> void:
		capture_calls += 1
		captured_velocity = owner.ball_vel

	func _pause_skill_cooldowns_for_choice(_owner: Object, _registry: Object) -> void:
		pause_calls += 1

	func _resume_skill_cooldowns_for_choice() -> void:
		resume_calls += 1

	func _try_arm_resume_safety(owner: Object, _registry: Object) -> void:
		arm_calls += 1
		owner.ball_vel = Vector2.ZERO
		owner.perk_resume_score_blocking = true


class FakeAudio:
	extends RefCounted

	var stop_calls := 0

	func stop_dash_delay() -> void:
		stop_calls += 1


class FakeRegistry:
	extends RefCounted

	var instances: Dictionary = {}
	var instance_reads: Array[String] = []

	func get_instance(key: String) -> Variant:
		instance_reads.append(key)
		return instances.get(key, null)

	func get_cached_instance(key: String) -> Variant:
		return instances.get(key, null)


class FakeReadiness:
	extends RefCounted

	func is_intro_or_warmup_blocking(
		_module_getter: Callable,
		_battle_initialized: bool,
		_stage_landing_intro_started: bool
	) -> bool:
		return false


class FakeModalGate:
	extends RefCounted

	var pause_active := false
	var runtime_choice_active := false

	func is_pause_menu_active(_module_getter: Callable) -> bool:
		return pause_active

	func is_runtime_perk_choice_active(_module_getter: Callable) -> bool:
		return runtime_choice_active


class FakePauseMenu:
	extends RefCounted

	func handle_input(
		_event: InputEvent,
		_owner: Object,
		_registry: Object,
		_view_size: Vector2
	) -> bool:
		return false


class ModuleHolder:
	extends RefCounted

	var modules: Dictionary = {}

	func get_module(key: String) -> Variant:
		return modules.get(key, null)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_verify_combat_open_close_owns_modal_lifecycle()
	_verify_existing_modal_priority_blocks_open()
	_verify_flag_off_is_inert_and_does_not_instantiate()
	_verify_active_route_flow_borrows_modal_lifecycle()
	_verify_reward_choice_read_only_map_borrows_modal_lifecycle()
	_verify_terminal_preview_routing(false)
	_verify_terminal_preview_routing(true)
	if not _failures.is_empty():
		for failure in _failures:
			push_error(failure)
		quit(1)
		return
	TowerAscentFeatureFlags.debug_clear_vertical_slice_override()
	ProjectResourceLoader.clear_caches()
	await super._run()


func _prepare_main_scene() -> void:
	await super._prepare_main_scene()
	# This fixture disables _process, so explicitly drain the same production
	# preparation pump that materializes the frame owner before input/drawing.
	var preparation: Object = _main.get("_boot_frame_preparation")
	for _prepare_step in range(1200):
		if preparation.step(_registry):
			break
		await process_frame
	_expect(bool(preparation.get("finished")), "production boot frame preparation must finish")
	_flow.set("_floor_reveal_state", ObservedFloorReveal.new())


func _before_combat_return() -> void:
	if _combat_returns == 0 and not _flow.is_floor_reveal_pending():
		# Baseline 93350c065 finishes/cancels reveal before combat arrival.
		# Explicit condition fixture: retain the first undisclosed floor across
		# a real combat reward boundary, without changing production timing.
		var fixture_run: Object = _flow.get("_run_state")
		var fixture_reveal: Object = _flow.get("_floor_reveal_state")
		var disclosed := int(fixture_run.get_revealed_floor())
		_expect(fixture_reveal.begin_if_needed(disclosed + 1, disclosed), "pending reward condition fixture must arm an undisclosed floor")
		print("[PendingRewardFixture] injected=true natural_baseline_pending=false target_floor=%d" % (disclosed + 1))
	if not _flow.is_floor_reveal_pending():
		return
	var reveal: ObservedFloorReveal = _flow.get("_floor_reveal_state")
	var run_state: Object = _flow.get("_run_state")
	var before: Dictionary = reveal.get_visual_model(run_state.get_revealed_floor())
	_expect(not bool(before.active), "combat must preserve an unstarted floor reveal")
	_expect(not _flow.open_map_overlay(_main, _registry), "pending reveal must still reject the interactive map")
	var runtime: Object = _registry.get_instance("runtime_perk_state")
	var catalog: Object = _registry.get_instance("runtime_perk_catalog")
	runtime.set("pending_skill_choices", 1)
	runtime.open_next_choice("smasher", catalog, true, _main, _registry)
	_expect(runtime.is_choice_active(), "combat victory reward must open the production perk choice")
	var selected_before := int(runtime.get("selected_index"))
	var run_before: Dictionary = _flow.export_snapshot()
	var calls_before := reveal.mutation_calls
	var flash_active: bool = _flow.get("_route_arrival_flash_state").is_active()
	_expect(not flash_active, "arrival flash must have completed before combat victory reward")
	_send_production_key(KEY_M)
	var opened: bool = _flow.is_map_overlay_active()
	print("[PendingRewardPreview] pending=%s flash=%s choice=%s opened=%s" % [reveal.is_pending(), flash_active, runtime.is_choice_active(), opened])
	_expect(opened and _flow.is_map_overlay_read_only(), "pending reward M must open read-only map through BattleSceneInputController")
	if opened:
		# Longer than the entire reveal: preview update/draw must consume none of it.
		for _preview_frame in range(150):
			_flow.update_selective(STEP, _main)
		if _live:
			_main.visible = true
			_main.request_battle_redraw()
			await process_frame
			await RenderingServer.frame_post_draw
			var capture := _viewport.get_texture().get_image()
			var path := _output_dir.path_join("pending_reward_map_preview.png")
			_expect(capture != null and capture.get_size() == CAPTURE_SIZE, "pending reward capture must use acceptance resolution")
			if capture != null:
				_expect(capture.save_png(path) == OK, "pending reward map capture must save")
				print("[PendingRewardCapture] path=%s" % path)
			_main.visible = false
		_send_production_key(KEY_M)
		for _close_frame in range(60):
			_flow.update_selective(STEP, _main)
	_expect(not _flow.is_map_overlay_active(), "reward M must close the pending preview")
	_expect(reveal.get_visual_model(run_state.get_revealed_floor()) == before, "preview open/update/draw/close must preserve the complete reveal state")
	_expect(reveal.mutation_calls == calls_before, "preview must call begin_visible_animation/update/cancel zero times")
	_expect(_flow.export_snapshot() == run_before, "preview must preserve graph disclosure, route and gameplay RNG")
	_expect(runtime.is_choice_active() and int(runtime.get("selected_index")) == selected_before, "closing preview must retain the reward selection")
	_pending_reward_previews += 1
	print("[PendingRewardPreserved] pending=%s progress=%s mutation_delta=%s" % [reveal.is_pending(), before.progress, reveal.mutation_calls - calls_before])
	# Resume through the production reward completion boundary, then the parent
	# route driver proves the pending floor receives exactly one full title.
	var reward_choice: Dictionary = (runtime.get("current_choices") as Array)[selected_before]
	runtime.call("_finish_successful_choice", str(reward_choice.get("id", "fb2-9-preview")), _main, _registry, null, reward_choice)
	_expect(not runtime.is_choice_active(), "reward completion must release the choice before map return")


func _send_production_key(keycode: Key) -> void:
	BattleSceneInputController.new().handle_unhandled_input(
		_key_event(keycode), _main, _registry, Callable(_main, "_get_module"),
		{"battle_initialized": true, "stage_landing_intro_started": true}
	)


func _finish() -> void:
	_expect(_pending_reward_previews > 0, "generated upper-floor combat must exercise the pending reward preview")
	if _failures.is_empty():
		print("tower_ascent_map_overlay_input_smoke: ok pending_reward_previews=%d" % _pending_reward_previews)
	await super._finish()


func _verify_combat_open_close_owns_modal_lifecycle() -> void:
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	var owner := FakeOwner.new()
	var flow := TowerAscentFlowOwner.new()
	var runtime := FakeRuntimePerkState.new()
	var audio := FakeAudio.new()
	var registry := FakeRegistry.new()
	registry.instances = {
		"tower_ascent_flow_owner": flow,
		"runtime_perk_state": runtime,
		"game_audio": audio,
	}
	var holder := _combat_holder()
	_send_key(KEY_M, owner, registry, holder)
	_expect(flow.is_map_overlay_active(), "M must open the map overlay during live combat; prepare=%s" % flow.get_last_prepare_status())
	_expect(flow.is_active() and flow.blocks_battle_physics(), "an open map must enter the tower physics-block gate")
	_expect(runtime.capture_calls == 1 and runtime.pause_calls == 1, "combat map open must inherit the GRT-058 capture and pause fanout")
	_expect(audio.stop_calls == 1, "combat map open must stop centralized gameplay loop audio")
	var first_snapshot := flow.export_snapshot()
	_send_key(KEY_M, owner, registry, holder)
	_expect(not flow.is_map_overlay_active(), "a second M press must close the map overlay")
	_expect(runtime.resume_calls == 1 and runtime.arm_calls == 1, "combat map close must resume cooldowns and arm resume safety once")
	_expect(owner.ball_vel == Vector2.ZERO and owner.perk_resume_score_blocking, "map close must freeze the ball and block immediate scoring")
	_expect(flow.export_snapshot() == first_snapshot, "opening and closing the read-only map must not mutate run state")
	_send_key(KEY_M, owner, registry, holder)
	_send_key(KEY_ESCAPE, owner, registry, holder)
	_expect(not flow.is_map_overlay_active(), "ESC must close an open map")
	_expect(runtime.resume_calls == 2 and runtime.arm_calls == 2, "ESC close must use the same resume-safety fanout")
	flow.call("_reset_runtime_state")


func _verify_existing_modal_priority_blocks_open() -> void:
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	var owner := FakeOwner.new()
	var flow := TowerAscentFlowOwner.new()
	var registry := FakeRegistry.new()
	registry.instances = {
		"tower_ascent_flow_owner": flow,
		"runtime_perk_state": FakeRuntimePerkState.new(),
		"game_audio": FakeAudio.new(),
	}
	var holder := _combat_holder()
	var modal_gate := FakeModalGate.new()
	modal_gate.pause_active = true
	holder.modules["battle_scene_modal_gate_controller"] = modal_gate
	holder.modules["pause_menu_overlay"] = FakePauseMenu.new()
	_send_key(KEY_M, owner, registry, holder)
	_expect(not flow.is_map_overlay_active(), "an existing pause modal must outrank the map shortcut")
	flow.call("_reset_runtime_state")


func _verify_flag_off_is_inert_and_does_not_instantiate() -> void:
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(false)
	var owner := FakeOwner.new()
	var flow := TowerAscentFlowOwner.new()
	var registry := FakeRegistry.new()
	registry.instances["tower_ascent_flow_owner"] = flow
	_send_key(KEY_M, owner, registry, _combat_holder())
	_expect(not flow.is_active(), "flag OFF M input must remain inert")
	_expect(not registry.instance_reads.has("tower_ascent_flow_owner"), "flag OFF M input must not instantiate the tower owner")
	_expect(owner.redraw_requests == 0, "flag OFF M input must not redraw the battle")
	flow.call("_reset_runtime_state")


func _verify_active_route_flow_borrows_modal_lifecycle() -> void:
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	var owner := FakeOwner.new()
	var flow := TowerAscentFlowOwner.new()
	var runtime := FakeRuntimePerkState.new()
	var registry := FakeRegistry.new()
	registry.instances = {
		"tower_ascent_flow_owner": flow,
		"runtime_perk_state": runtime,
		"game_audio": FakeAudio.new(),
	}
	_expect(flow.begin_vertical_slice(owner, Callable(), {"registry": registry, "run_id": "map-borrow"}), "route fixture must begin; prepare=%s" % flow.get_last_prepare_status())
	_expect(runtime.pause_calls == 1, "route flow must own one modal pause")
	flow.handle_input(_key_event(KEY_M))
	_expect(flow.get_phase_name() == "MAP_OVERLAY", "M must open the map over route serving")
	flow.handle_input(_key_event(KEY_ESCAPE))
	_expect(flow.get_phase_name() == "ROUTE_AIM", "closing the map must restore the exact route phase")
	_expect(runtime.resume_calls == 0 and runtime.arm_calls == 0, "borrowed route lifecycle must not resume combat when the map closes")
	flow.call("_finish_vertical_slice")
	_expect(runtime.resume_calls == 1 and runtime.arm_calls == 1, "route owner must retain the one final resume-safety close")
	flow.call("_reset_runtime_state")


func _verify_reward_choice_read_only_map_borrows_modal_lifecycle() -> void:
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	var owner := FakeOwner.new()
	var flow := TowerAscentFlowOwner.new()
	var runtime := FakeRuntimePerkState.new()
	runtime.choice_active = true
	var registry := FakeRegistry.new()
	registry.instances = {
		"tower_ascent_flow_owner": flow,
		"runtime_perk_state": runtime,
		"game_audio": FakeAudio.new(),
	}
	var holder := _combat_holder()
	var modal_gate := FakeModalGate.new()
	modal_gate.runtime_choice_active = true
	holder.modules["battle_scene_modal_gate_controller"] = modal_gate
	holder.modules["runtime_perk_state"] = runtime
	var selected_before := runtime.selected_index
	_send_key(KEY_M, owner, registry, holder)
	_expect(flow.is_map_overlay_active(), "reward-choice M must open the existing Tower map renderer; prepare=%s" % flow.get_last_prepare_status())
	_expect(flow.is_map_overlay_read_only(), "reward-choice map must publish read-only mode")
	_expect(runtime.capture_calls == 0 and runtime.pause_calls == 0, "reward-choice map must not enter a second GRT-058 modal lifecycle")
	_expect(runtime.selected_index == selected_before, "opening the reward-choice map must preserve perk selection")
	var drag_state: Object = flow.get("_map_drag_state")
	drag_state.select_node("reward-choice-sentinel")
	_send_left_mouse(Vector2(320.0, 260.0), true, owner, registry, holder)
	_send_left_mouse(Vector2(320.0, 260.0), false, owner, registry, holder)
	_expect(flow.get_map_pointer_selected_node_id() == "reward-choice-sentinel", "read-only reward map must ignore node focus selection")
	_send_key(KEY_M, owner, registry, holder)
	_expect(not flow.is_map_overlay_active(), "reward-choice M must close the map")
	_expect(runtime.resume_calls == 0 and runtime.arm_calls == 0, "closing a borrowed reward map must not resume the underlying choice")
	_expect(runtime.choice_active and runtime.selected_index == selected_before, "map close must leave the reward choice active and unchanged")
	flow.call("_finish_map_overlay_close")
	_send_key(KEY_RIGHT, owner, registry, holder)
	_expect(runtime.choice_input_calls == 1, "reward-choice input must resume normally after the map fade closes")
	_send_key(KEY_M, owner, registry, holder)
	_expect(flow.is_map_overlay_active(), "reward-choice map must reopen after normal choice input")
	_send_key(KEY_ESCAPE, owner, registry, holder)
	_expect(not flow.is_map_overlay_active(), "reward-choice ESC must close the map")
	_expect(runtime.resume_calls == 0 and runtime.arm_calls == 0, "ESC close must also retain reward modal lifecycle ownership")
	flow.call("_finish_map_overlay_close")
	flow.get("_route_arrival_flash_state").begin("reward-flash-guard")
	_expect(not flow.open_runtime_perk_choice_map_preview(owner, registry), "read-only preview must retain the active route-arrival flash guard")
	flow.call("_reset_runtime_state")


func _verify_terminal_preview_routing(result_mode: bool) -> void:
	var failures_before := _failures.size()
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	var label := "result" if result_mode else "victory_reward"
	var owner := FakeOwner.new()
	var flow := TowerAscentFlowOwner.new()
	var runtime := FakeRuntimePerkState.new()
	var loot := ObservedVictoryLoot.new()
	var pick := ObservedRewardPick.new()
	pick.active = true
	pick.choices = [{"id": "one"}, {"id": "two"}, {"id": "three"}]
	pick.spent_flags = [true, false, false]
	pick.selected_index = 1
	loot.set("_reward_pick_state", pick)
	loot.active = not result_mode
	var result_screen := ObservedResultScreen.new()
	result_screen.active = result_mode
	var result_control := Control.new()
	result_screen.set("_scene_node", result_control)
	var registry := FakeRegistry.new()
	registry.instances = {
		"tower_ascent_flow_owner": flow, "runtime_perk_state": runtime,
		"victory_loot_phase_state": loot, "stage_clear_result_screen": result_screen,
	}
	var holder := _combat_holder()
	holder.modules.merge(registry.instances)
	_expect(flow.prepare_vertical_slice_combat(owner, {"registry": registry}), label + " graph must prepare")
	var reveal: Object = flow.get("_floor_reveal_state")
	_expect(reveal.begin_if_needed(2, 1), label + " pending fixture must arm")
	_expect(not flow.open_map_overlay(owner, registry), label + " pending must still reject interactive open")
	var before: Dictionary = flow.export_snapshot()
	var spent_before := pick.spent_flags.duplicate()
	for close_key in [KEY_M, KEY_ESCAPE]:
		_verify_terminal_freeze(result_mode, owner, registry, holder, label + " before")
		_send_key(KEY_M, owner, registry, holder)
		_expect(flow.is_map_overlay_active() and flow.is_map_overlay_read_only(), label + " M must open read-only via production input controller")
		if result_mode:
			var idle := preload("res://scripts/core/battle_terminal_overlay_idle_coordinator.gd").new()
			var draw := preload("res://scripts/core/battle_terminal_overlay_draw_presenter.gd").new()
			_expect(idle.process_idle(STEP, owner, registry, Callable(holder, "get_module")), "result preview idle remains terminal-owned")
			_expect(result_screen.update_calls == 0 and not result_control.visible, "result preview must suspend scene display and scroll updates")
			_expect(not draw.draw_result_if_active(null, owner, registry, Callable(holder, "get_module"), Vector2(760, 750)), "result preview must reach the existing fullscreen map draw path")
			_expect(not preload("res://scripts/ui/stage_clear_result_input_scene_handler.gd").handle_result_input(result_control, _key_event(KEY_M), 0.0), "focused result GUI must let M reach the production controller")
		_expect(loot.input_calls == 0 and result_screen.keys.is_empty(), label + " opening M must not reach the underlying screen")
		_verify_terminal_freeze(result_mode, owner, registry, holder, label + " open")
		_send_key(KEY_RIGHT, owner, registry, holder)
		_send_key(KEY_ENTER, owner, registry, holder)
		_expect(pick.selected_index == 1 and pick.purchases.is_empty() and result_screen.keys.is_empty(), label + " preview must own non-M input while open")
		_send_key(close_key, owner, registry, holder)
		_expect(not flow.is_map_overlay_active(), label + " M/ESC must close preview")
		if result_mode:
			var idle := preload("res://scripts/core/battle_terminal_overlay_idle_coordinator.gd").new()
			for _frame_index in range(90):
				if not flow.is_read_only_map_preview_visible():
					break
				idle.process_idle(STEP, owner, registry, Callable(holder, "get_module"))
			_expect(not flow.is_read_only_map_preview_visible() and result_control.visible, "terminal idle must finish map close and restore the original result Control")
			_expect(result_screen.update_calls == 0, "result updates stay frozen through the final closing frame")
		flow.call("_finish_map_overlay_close")
		_verify_terminal_freeze(result_mode, owner, registry, holder, label + " closed")
		_expect(pick.selected_index == 1 and pick.spent_flags == spent_before and pick.purchases.is_empty(), label + " close must preserve card selection and purchase history")
		_expect(result_screen.active == result_mode and result_screen.scroll_position == 137.0 and result_screen.keys.is_empty(), label + " close must preserve result state")
		_expect(flow.export_snapshot() == before and reveal.is_pending(), label + " preview must preserve run, RNG and pending reveal")
	_expect(runtime.capture_calls == 0 and runtime.pause_calls == 0 and runtime.resume_calls == 0 and runtime.arm_calls == 0, label + " borrowed lifecycle must call all four GRT-058 hooks zero times")
	for key in [KEY_LEFT, KEY_RIGHT, KEY_ENTER, KEY_SPACE]:
		_send_key(key, owner, registry, holder)
		_expect(not flow.is_map_overlay_active(), label + " normal screen keys must not open map")
	if result_mode:
		_expect(result_screen.keys == [KEY_LEFT, KEY_RIGHT, KEY_ENTER, KEY_SPACE], "result must receive all existing normal keys in order")
	else:
		_expect(loot.input_calls == 4 and pick.selected_index == 1 and pick.purchases == [1] and pick.finishes == 1, "reward must retain real left/right/enter/space routing")
	var input_count := result_screen.keys.size() if result_mode else loot.input_calls
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(false)
	_send_key(KEY_M, owner, registry, holder)
	_expect(not flow.is_map_overlay_active(), label + " flag off must decline preview")
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	registry.instances.erase("tower_ascent_flow_owner")
	holder.modules.erase("tower_ascent_flow_owner")
	_send_key(KEY_M, owner, registry, holder)
	_expect(not flow.is_map_overlay_active(), label + " missing flow must decline preview")
	registry.instances["tower_ascent_flow_owner"] = flow
	holder.modules["tower_ascent_flow_owner"] = flow
	var modal_key := "stage_clear_result_screen" if result_mode else "victory_loot_phase_state"
	registry.instances.erase(modal_key)
	_send_key(KEY_M, owner, registry, holder)
	_expect(not flow.is_map_overlay_active(), label + " missing authoritative modal contract must decline preview")
	var after_count := result_screen.keys.size() if result_mode else loot.input_calls
	_expect(after_count == input_count + 3, label + " unavailable M must remain consumed by its original screen")
	if not result_mode:
		registry.instances[modal_key] = loot
		loot.external_modal = true
		_send_key(KEY_M, owner, registry, holder)
		_expect(not flow.is_map_overlay_active() and loot.input_calls == after_count, "external reward modal must retain priority")
	flow.call("_reset_runtime_state")
	loot.set("_reward_pick_state", null)
	result_screen.set("_scene_node", null)
	result_control.free()
	print("[TerminalMapPreview] screen=%s passed=%s production_input=true freeze_checks=6 lifecycle_hooks=%s" % [label, _failures.size() == failures_before, [runtime.capture_calls, runtime.pause_calls, runtime.resume_calls, runtime.arm_calls]])


func _verify_terminal_freeze(result_mode: bool, owner: Object, registry: FakeRegistry, holder: ModuleHolder, label: String) -> void:
	if result_mode:
		var gate := preload("res://scripts/core/battle_physics_gate_coordinator.gd").new()
		var ready := func() -> bool: return true
		var callbacks := {"is_battle_initialized": ready, "is_stage_landing_intro_started": ready}
		_expect(gate.should_block(STEP, owner, registry, Callable(holder, "get_module"), callbacks, null), label + " result physics gate must block")
	else:
		var frame_flow := preload("res://scripts/core/battle_frame_flow_controller.gd").new()
		var probe := CombatTickProbe.new()
		var callbacks: Dictionary = {}
		for key in ["update_player_control", "update_ball", "update_boss_ai", "update_lingpet", "update_active_items", "update_effects"]:
			callbacks[key] = Callable(probe, "update")
		frame_flow.update(STEP, registry.instances, callbacks)
		_expect(probe.ticks == 0, label + " reward freeze must block every combat callback")


func _combat_holder() -> ModuleHolder:
	var holder := ModuleHolder.new()
	holder.modules = {
		"battle_scene_readiness_controller": FakeReadiness.new(),
		"battle_scene_overlay_input_controller": BattleSceneOverlayInputController.new(),
	}
	return holder


func _send_key(
	keycode: Key,
	owner: Object,
	registry: Object,
	holder: ModuleHolder
) -> void:
	BattleSceneInputController.new().handle_unhandled_input(
		_key_event(keycode),
		owner,
		registry,
		Callable(holder, "get_module"),
		{"battle_initialized": true, "stage_landing_intro_started": true}
	)


func _key_event(keycode: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = keycode
	event.physical_keycode = keycode
	return event


func _send_left_mouse(
	position: Vector2,
	pressed: bool,
	owner: Object,
	registry: Object,
	holder: ModuleHolder
) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = position
	event.pressed = pressed
	BattleSceneInputController.new().handle_unhandled_input(
		event,
		owner,
		registry,
		Callable(holder, "get_module"),
		{"battle_initialized": true, "stage_landing_intro_started": true}
	)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
