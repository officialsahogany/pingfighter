extends RefCounted

const InputController := preload("res://scripts/core/battle_scene_input_controller.gd")
const Readiness := preload("res://scripts/core/battle_scene_readiness_controller.gd")
const IntroInput := preload("res://scripts/core/battle_scene_intro_input_controller.gd")
const OverlayInput := preload("res://scripts/core/battle_scene_overlay_input_controller.gd")
const ModalGate := preload("res://scripts/core/battle_scene_modal_gate_controller.gd")
const Frame := preload("res://scripts/core/battle_scene_frame_controller.gd")

# This restores the rejected behavior at the real child input surface. The
# positive assertions below still drive Viewport -> parent -> real controller.
class AlwaysBlockingOverlay:
	extends "res://scripts/tower_ascent/tower_combat_save_overlay.gd"
	func _sync() -> void:
		super._sync()
		mouse_filter = Control.MOUSE_FILTER_STOP
		focus_mode = Control.FOCUS_ALL
		if visible: grab_focus()
	func _unhandled_input(_event: InputEvent) -> void:
		if visible: get_viewport().set_input_as_handled()

class Intro:
	extends RefCounted
	var active := false
	var inputs := 0
	func is_active() -> bool: return active
	func handle_input(event: InputEvent, _registry: Object) -> bool:
		if event is InputEventMouseButton and event.pressed:
			inputs += 1
			active = false
			return true
		return false

class Modules:
	extends RefCounted
	var instances := {}
	func get_instance(key: String) -> Object: return instances.get(key)
	func get_cached_instance(key: String) -> Object: return instances.get(key)

class Update:
	extends RefCounted
	var calls := 0
	func update(_owner: Object, _registry: Object, _delta: float) -> void: calls += 1

class Audio:
	extends RefCounted
	var stops := 0
	var playing := true
	func stop_dash_delay() -> void:
		stops += 1
		playing = false

var h: Object
var w: Object
var controller := InputController.new()
var modules := Modules.new()
var intro := Intro.new()
var stars := 0
var spawn_starts := 0
var dispatches := 0


func prepare(harness: Object, wait_fixture: Object) -> void:
	h = harness
	w = wait_fixture
	modules.instances = {
		"battle_scene_readiness_controller": Readiness.new(),
		"battle_scene_intro_input_controller": IntroInput.new(),
		"battle_scene_overlay_input_controller": OverlayInput.new(),
		"battle_scene_modal_gate_controller": ModalGate.new(),
		"stage_landing_intro": intro,
		"tower_ascent_flow_owner": h._flow,
	}
	h._owner.input_dispatch = _dispatch
	if w.reverse == "waiting_input":
		w.ui.free()
		w.ui = AlwaysBlockingOverlay.new()
		w.ui.name = "TowerCombatSaveOverlay"
		h._owner.add_child(w.ui)
		w.ui.bind_gate(w.gate)


func normal_input() -> void:
	var before_stars := stars
	var before_spawn := spawn_starts
	await _key()
	intro.active = true
	await _click()
	intro.active = false
	h._expect(stars == before_stars + 1, "waiting input reaches production controller and star-point callback")
	h._expect(spawn_starts == before_spawn + 1, "waiting mouse reaches production controller and spawn-intro callback")
	h._expect(w.ui.mouse_filter == Control.MOUSE_FILTER_IGNORE and w.ui.focus_mode == Control.FOCUS_NONE and not w.ui.has_focus(), "waiting has no mouse or keyboard focus interception")
	print("S5_WAIT_INPUT stars=%d spawn_starts=%d dispatches=%d" % [stars - before_stars, spawn_starts - before_spawn, dispatches])


func modal_lifecycle() -> void:
	var audio := Audio.new()
	h._registry.overrides["game_audio"] = audio
	# These are the real registered skill, item and activation-clock owners.
	var skill: Object = h._registry.get_instance("smasher_skill_state")
	var wheel: Object = h._registry.get_instance("smasher_wheel_state")
	var item: Object = h._registry.get_instance("active_item_runtime")
	var runtime: Object = h._registry.get_instance("runtime_perk_state")
	var saved_slots: Array = h._owner.active_item_slots.duplicate(true)
	var updater := Update.new()
	modules.instances["battle_scene_update_driver"] = updater
	var frame := Frame.new()
	for exit_kind: String in ["retry", "continue", "durable", "underlying_first", "failure_first", "teardown", "reset"]:
		var latch: RefCounted = w.hold_new_score()
		var now := Time.get_ticks_msec()
		skill.trigger_cooldown("s5_pause", now, 30.0)
		wheel.active = true
		wheel.start_msec = now
		wheel.end_msec = now + 1200
		wheel.command_buffer.clear()
		wheel.command_buffer.append({"key": "a", "msec": now})
		h._owner.active_item_slots = [{"name": "long_boost", "last_use_msec": now, "cooldown_msec": 7000}]
		audio.playing = true
		var stops_before := audio.stops
		_physics(frame)
		var updates_before := updater.calls
		h._expect(skill.cooldown_pause_started_msec == -1 and audio.playing, "normal waiting does not pause clocks or stop audio " + exit_kind)
		var nested := exit_kind in ["underlying_first", "failure_first"]
		if nested: runtime.call("_pause_skill_cooldowns_for_choice", h._owner, h._registry)
		var round_state: Object = h._registry.get_instance("round_flow_state")
		var was_waiting: bool = round_state.waiting_for_serve
		var old_velocity: Vector2 = h._owner.ball_vel
		if exit_kind == "retry":
			round_state.waiting_for_serve = false
			h._owner.ball_vel = Vector2(1, 9)
		w.gate.set_clock_for_tests(int(w.gate.get("_deadline_usec")) + 1)
		w.gate.poll_wait()
		if w.reverse == "failure_lifecycle": w.gate.release_failure_modal()
		var paused_at: int = skill.cooldown_pause_started_msec
		var item_paused_at: int = item.get_active_item_cooldown_time_msec(now + 60000)
		h._expect(paused_at >= now and skill.get_cooldown_remaining("s5_pause", now + 60000, 30.0) > 0.9, "failure freezes real skill cooldown against wall clock " + exit_kind)
		h._expect(item.get_active_item_cooldown_time_msec(now + 60000) < now + 1000, "failure freezes real active-item cooldown " + exit_kind)
		h._expect(wheel.get("_runtime_perk_modal_pause_started_msec") >= now, "failure pauses live activation and command clocks " + exit_kind)
		_physics(frame)
		_physics(frame)
		h._expect(updater.calls == updates_before and not audio.playing and audio.stops == stops_before + 1, "failure blocks production physics and stops loop once " + exit_kind)
		h._expect(modules.instances.battle_scene_modal_gate_controller.should_block_mobile_controls(Callable(modules, "get_instance")), "failure blocks mobile controls " + exit_kind)
		var before_dispatch := dispatches
		await _key()
		await _click()
		h._expect(dispatches == before_dispatch and w.ui.mouse_filter == Control.MOUSE_FILTER_STOP and w.ui.focus_mode == Control.FOCUS_ALL, "failure consumes keyboard and outside-panel click " + exit_kind)
		await h.create_timer(0.12).timeout
		var leaving_at := Time.get_ticks_msec()
		if exit_kind == "underlying_first":
			runtime.call("_resume_skill_cooldowns_for_choice")
			h._expect(skill.cooldown_pause_started_msec >= now, "underlying modal close cannot release save failure's clock lease")
		match exit_kind:
			"retry": w.gate.retry_wait()
			"continue": w.gate.continue_without_save()
			"underlying_first", "failure_first": w.gate.continue_without_save()
			"durable":
				latch.release()
				await w._drain()
				w.gate.poll_wait()
			"teardown": w.ui.free()
			"reset": h._flow.call("_reset_runtime_state")
		if exit_kind == "failure_first":
			h._expect(skill.cooldown_pause_started_msec >= now and wheel.get("_runtime_perk_modal_pause_started_msec") >= now, "save failure close preserves underlying modal's cooldown and activation pause")
			runtime.call("_resume_skill_cooldowns_for_choice")
		if exit_kind == "retry":
			var safety: Object = runtime.get("_resume_safety")
			h._expect(h._owner.ball_vel == Vector2.ZERO and safety.get_context().perk_resume_score_blocking and safety.original_ball_vel == Vector2(1, 9), "failure retry arms real resume safety before descending ball resumes")
			safety.reset()
			round_state.waiting_for_serve = was_waiting
			h._owner.ball_vel = old_velocity
		h._expect(skill.cooldown_pause_started_msec == -1 and wheel.get("_runtime_perk_modal_pause_started_msec") == -1, "failure exit clears real pause markers " + exit_kind)
		var elapsed := maxi(0, leaving_at - paused_at)
		h._expect(int(skill.cooldowns.s5_pause.start_msec) >= now + elapsed and int(wheel.end_msec) >= now + 1200 + elapsed and int(wheel.command_buffer[0].msec) >= now + elapsed, "failure exit shifts cooldown activation and command anchors " + exit_kind)
		# Item pause samples its own clock after the skill pause. Crossing a
		# millisecond boundary must not require the item to shift by the skill's duration.
		var item_elapsed := maxi(0, leaving_at - item_paused_at)
		h._expect(int(h._owner.active_item_slots[0].last_use_msec) >= now + item_elapsed, "failure exit restores item cooldown anchor " + exit_kind)
		var anchor: int = skill.cooldowns.s5_pause.start_msec
		w.gate.release_failure_modal()
		h._expect(int(skill.cooldowns.s5_pause.start_msec) == anchor, "repeated failure cleanup is idempotent " + exit_kind)
		wheel.reset()
		if exit_kind != "durable":
			latch.release()
			await w._drain()
		h._service.latch = null
		w.gate.set_clock_for_tests(-1)
		if exit_kind == "teardown":
			w.gate.begin_entry({"stage": h._owner.current_stage})
			w.ui = load("res://scripts/tower_ascent/tower_combat_save_overlay.gd").prepare(h._owner, w.gate)
		if exit_kind != "reset":
			w.gate.poll_wait()
			_physics(frame)
			h._expect(updater.calls > updates_before, "physics resumes after failure closes " + exit_kind)
		print("S5_FAILURE_LIFECYCLE exit=%s paused_msec=%d audio_stops=%d" % [exit_kind, elapsed, audio.stops - stops_before])
	h._owner.active_item_slots = saved_slots
	h._registry.overrides.erase("game_audio")
	h._owner.input_dispatch = Callable()
	modules.instances.clear()
	h = null
	w = null


func _dispatch(event: InputEvent) -> void:
	dispatches += 1
	controller.handle_unhandled_input(event, h._owner, modules, Callable(modules, "get_instance"), {
		"battle_initialized": true, "stage_landing_intro_started": true,
		"collect_star_point": func() -> void: stars += 1,
		"begin_ball_spawn_intro": func() -> void: spawn_starts += 1,
	})


func _physics(frame: RefCounted) -> void:
	frame.process_physics(1.0 / 60.0, h._owner, modules, Callable(modules, "get_instance"), {
		"is_battle_initialized": func() -> bool: return true,
		"is_stage_landing_intro_started": func() -> bool: return true,
	})


func _key() -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_F8
		event.pressed = down
		h.root.push_input(event, true)
		await h.process_frame


func _click() -> void:
	await w._motion(Vector2(30, 30))
	await w._mouse(true)
	await w._mouse(false)
