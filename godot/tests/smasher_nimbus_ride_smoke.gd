extends SceneTree

const Nimbus := preload("res://scripts/characters/smasher_nimbus_ride_state.gd")
const Config := preload("res://scripts/characters/smasher_skill_config.gd")
const SkillState := preload("res://scripts/characters/smasher_skill_state.gd")
const Controller := preload("res://scripts/characters/smasher_player_controller.gd")
const Movement := preload("res://scripts/characters/player_movement_state.gd")
const Dash := preload("res://scripts/characters/smasher_dash_state.gd")
const Plasma := preload("res://scripts/characters/smasher_plasma_state.gd")
const Warp := preload("res://scripts/characters/smasher_warp_gate_state.gd")
const Detector := preload("res://scripts/ball/ball_motion_collision_detector.gd")
const Processor := preload("res://scripts/ball/ball_motion_event_processor.gd")
const FrameMotion := preload("res://scripts/ball/ball_frame_motion_controller.gd")
const BallUpdate := preload("res://scripts/ball/ball_update_controller.gd")
const Void := preload("res://scripts/characters/smasher_void_phantom_state.gd")
const Cleanse := preload("res://scripts/characters/smasher_cleanse_state.gd")
const Tooltip := preload("res://scripts/hud/smasher_skill_orb_tooltip_renderer.gd")
const RoundCleanup := preload("res://scripts/ball/ball_round_cleanup.gd")
const PaddleBounce := preload("res://scripts/ball/paddle_bounce_controller.gd")
const BounceState := preload("res://scripts/ball/paddle_bounce_state.gd")
const StatusState := preload("res://scripts/status/status_effect_state.gd")
const Wheel := preload("res://scripts/characters/smasher_wheel_state.gd")
const PowerState := preload("res://scripts/characters/smasher_power_smash_state.gd")
const Locale := preload("res://scripts/core/language_settings.gd")
const Catalog := preload("res://scripts/characters/runtime_perk_catalog.gd")
const IconRenderer := preload("res://scripts/hud/runtime_perk_icon_renderer.gd")
const Resources := preload("res://scripts/resources/battle_resources.gd")
const PillarContext := preload("res://scripts/core/battle_draw_pillar_context.gd")
const PillarLayout := preload("res://scripts/hud/stage1_pillar_ui_layout.gd")
const SlotRenderer := preload("res://scripts/hud/smasher_skill_orb_slot_renderer.gd")
const BootPlan := preload("res://scripts/core/battle_boot_warmup_plan.gd")
const UpdatePlan := preload("res://scripts/core/battle_scene_update_prewarm_plan.gd")
const UpdateKeys := preload("res://scripts/core/battle_scene_update_prewarm_key_sets.gd")
const Entry := preload("res://scripts/core/battle_entry_script_prewarm.gd")
const ActorContext := preload("res://scripts/core/battle_draw_actor_context.gd")
const ActorRenderer := preload("res://scripts/stages/stage1/stage1_player_actor_renderer.gd")
const ItemRuntime := preload("res://scripts/items/active_item_runtime.gd")
const ThrowController := preload("res://scripts/items/active_item_throw_controller.gd")
const Combo := preload("res://scripts/characters/smasher_combo_state.gd")
const BounceRouter := preload("res://scripts/ball/paddle_bounce_event_router.gd")

class DashBlock:
	extends RefCounted
	var recovering := false
	func is_active() -> bool:
		return not recovering
	func is_recovering() -> bool:
		return recovering

class WallLock:
	extends RefCounted
	func is_wall_installing() -> bool:
		return true

class WaveGold:
	extends RefCounted
	var calls := 0
	func award_rally_gold(_velocity: Vector2, _context: Dictionary, _deps: Dictionary) -> int:
		calls += 1
		return 17

class AipillControl:
	extends RefCounted
	func is_player_control_locked() -> bool:
		return false
	func is_aipill_active() -> bool:
		return true
	func apply_aipill_player_control(player_pos: Vector2, _speed: float, _config: Dictionary, _delta: float) -> Dictionary:
		return {"handled": true, "player_pos": player_pos, "player_speed": 0.0}
	func apply_aipill_guard_drain(gauge_before: float, _context: Dictionary, _deps: Dictionary) -> float:
		return gauge_before - 3.0

class RecordingCanvas:
	extends Node2D
	var shadows: Array[Dictionary] = []
	var actor_context: Dictionary
	var renderer := ActorRenderer.new()
	func _draw() -> void:
		shadows.clear()
		renderer.draw(self, actor_context, Vector2.ZERO)

class ShadowDrawer:
	extends RefCounted
	func draw_soft_shadow_ellipse(canvas: CanvasItem, rect: Rect2, color: Color) -> void:
		canvas.shadows.append({"rect": rect, "color": color})

class Registry:
	extends RefCounted
	var modules: Dictionary = {}
	func get_instance(key: String) -> Object:
		return modules.get(key)
	func get_cached_instance(key: String) -> Object:
		return modules.get(key)

class Owner:
	extends RefCounted
	var gameplay_modules: Object
	var selected_character_type := "smasher"

class Reader:
	extends RefCounted
	var snapshot: Dictionary = {}
	func get_snapshot() -> Dictionary:
		return snapshot

var failures := 0
var state: RefCounted
var config: RefCounted
var skills: RefCounted
var deps: Dictionary
var pos := Vector2(300.0, 700.0)
var gauge := 500.0
var now := 1000
var controls := {"paddle_width": 155.0, "paddle_height": 50.0, "ball_active": true, "fps_scale": 1.0, "play_left": 0.0, "play_right": 760.0, "paddle_max_speed": 6.0, "paddle_max_speed_multiplier": 1.0, "paddle_accel": 0.5, "paddle_turn_decel": 1.0, "paddle_decel": 0.3}


func _initialize() -> void:
	call_deferred("_run")


func _fresh() -> void:
	state = Nimbus.new()
	config = Config.new()
	config.equipped_skills = ["nimbus_ride", "plasma", "warp_gate", "cleanse", "void_phantom"]
	skills = SkillState.new()
	deps = {"skill_config": config, "skill_state": skills, "smasher_nimbus_ride_state": state}
	pos = Vector2(300.0, 700.0)
	gauge = 500.0
	now = 1000


func _step(input: Dictionary = {}, frames: int = 1) -> void:
	for frame in range(frames):
		now += 17
		var result: Dictionary = state.update_input(input, now, gauge, pos, controls, deps)
		pos = result["player_pos"]
		gauge = result["special_gauge"]
		state.finalize_position(now, pos)


# 피드백28 A3: 더블탭 창 180ms — 150 은 통과, 200·300 은 미발동.
func _tap_pair(gap: int = 150, held_mouse: bool = false) -> void:
	_step({"down_pressed": true, "mouse_left_pressed": held_mouse})
	_step({"mouse_left_pressed": held_mouse})
	now += gap - 34
	_step({"down_pressed": true, "mouse_left_pressed": held_mouse})


func _fly() -> void:
	_tap_pair()
	_step({}, 47)


func _check(ok: bool, leg: int, values: String) -> void:
	print("NR-%02d %s %s" % [leg, "GREEN" if ok else "RED", values])
	if not ok:
		failures += 1


func _run() -> void:
	_fresh()
	_tap_pair()
	_check(state.state == Nimbus.Phase.LAUNCH, 1, "phase=%s gauge=%.6f" % [state.state, gauge])
	_step({}, 47)
	_check(gauge == 350.0, 1, "launch_48_frames gauge=%.6f y=%.6f" % [gauge, pos.y])
	_fresh()
	_tap_pair(300)
	_check(state.state == Nimbus.Phase.IDLE and gauge == 500.0, 1, "300ms phase=%s gauge=%s" % [state.state, gauge])
	_fresh()
	_tap_pair(200)
	_check(state.state == Nimbus.Phase.IDLE and gauge == 500.0, 1, "200ms (old window) phase=%s gauge=%s" % [state.state, gauge])
	_check(Nimbus.DOUBLE_TAP_MSEC == 180, 1, "double tap window is 180ms (%d)" % Nimbus.DOUBLE_TAP_MSEC)
	_fresh()
	_tap_pair(150, true)
	_check(state.state == Nimbus.Phase.IDLE and gauge == 500.0, 2, "claimed phase=%s gauge=%s" % [state.state, gauge])
	var void_state := Void.new()
	_check(void_state.is_command_armable(now, gauge, controls, deps), 2, "void_armable=%s gauge=%s" % [void_state.is_command_armable(now, gauge, controls, deps), gauge])
	var void_reader := Reader.new()
	void_reader.snapshot = {"down_pressed": true, "action_pressed": true, "mouse_left_pressed": true}
	deps["input_reader"] = void_reader
	var void_context := controls.duplicate()
	void_context["special_gauge"] = gauge
	void_context["current_msec"] = now
	_check(void_state.is_contact_claimed(void_context, deps), 2, "void_contact_claim=%s down=1 action=1 gauge=%s" % [void_state.is_contact_claimed(void_context, deps), gauge])
	for initial in [0.0, 149.0, 150.0]:
		_fresh()
		gauge = initial
		_tap_pair()
		_check(state.is_airborne() == (initial == 150.0), 3, "initial=%s phase=%s gauge=%s" % [initial, state.state, gauge])
	_fresh()
	_tap_pair()
	var controller := Controller.new()
	var reader := Reader.new()
	reader.snapshot = {"right_pressed": true, "direction": 1.0}
	deps["input_reader"] = reader
	deps["movement_state"] = Movement.new()
	var previous_y := pos.y
	for frame in range(47):
		var tick_config := controls.duplicate()
		tick_config["special_gauge"] = gauge
		var result: Dictionary = controller.update(1.0 / 60.0, frame, pos, 6.0, tick_config, deps)
		pos = result["player_pos"]
		gauge = result["special_gauge"]
		_check(pos.x == 300.0 and pos.y <= previous_y, 4, "frame=%d x=%.3f physical_y=%.3f" % [frame, pos.x, pos.y])
		previous_y = pos.y
	_check(is_equal_approx(pos.y, 540.0) and not state.is_player_control_locked(), 4, "final_y=%s phase=%s" % [pos.y, state.state])
	var physical_context := {"player_pos": pos, "player_paddle_size": Vector2(155.0, 50.0), "player_collision_cooldown": 0.0}
	var physical_hit: Dictionary = Detector.new().check_paddles(Vector2(pos.x + 77.5, 540.0), Vector2(0.0, 12.0), 28.0, physical_context)
	_check(physical_hit.get("event", "") == "player_paddle", 4, "collision_y=%s contact=%s" % [physical_context["player_pos"].y, physical_hit.get("event", "none")])
	_fresh()
	_fly()
	_step({"up_pressed": true}, 300)
	_check(state.offset_y == 350.0 and pos.y == 350.0, 5, "offset=%s y=%s" % [state.offset_y, pos.y])
	gauge = 500.0
	_step({"down_pressed": true}, 100)
	_check(state.offset_y == 0.0 and state.is_flying(), 5, "hold_down offset=%s phase=%s" % [state.offset_y, state.state])
	var opposite: Dictionary = state.apply_movement_config(controls, 6.0, -1.0)
	var forward: Dictionary = state.apply_movement_config(controls, 6.0, 1.0)
	_check(is_equal_approx(opposite["paddle_max_speed_multiplier"], 1.8) and is_equal_approx(opposite["paddle_accel"], 0.5 / 1.15) and is_equal_approx(opposite["paddle_turn_decel"], 1.0 / 1.15) and forward["paddle_accel"] == 0.5 and forward["paddle_decel"] == 0.3, 6, "reverse=%s forward=%s" % [opposite, forward])
	_test_localized_speed()
	_fresh()
	_fly()
	var before := gauge
	var idle_state := Nimbus.new()
	_check(idle_state.apply_movement_config(controls, 6.0, -1.0) == controls, 6, "IDLE movement config unchanged")
	_step({}, 120)
	_check(before == gauge, 7, "120_frames drain=%.8f" % [before - gauge])
	gauge = 3.0
	_step({}, 5)
	_check(gauge == 3.0 and state.state == Nimbus.Phase.FLY, 7, "depletion frame5 gauge=%.8f phase=%s" % [gauge, state.state])
	_step()
	_check(gauge == 3.0 and state.state == Nimbus.Phase.FLY, 7, "depletion frame6 gauge=%.8f phase=%s" % [gauge, state.state])
	_fresh()
	_fly()
	state.offset_y = 350.0
	pos.y = 350.0
	state._begin_land()
	_check(state.state == Nimbus.Phase.LAND, 8, "phase=%s" % state.state)
	deps["input_reader"] = reader
	deps["movement_state"] = Movement.new()
	reader.snapshot = {"direction": 1.0, "right_pressed": true}
	var land_start_x := pos.x
	var land_speed := 0.0
	for frame in range(35):
		var land_config := controls.duplicate()
		land_config["special_gauge"] = gauge
		var land_result: Dictionary = controller.update(1.0 / 60.0, frame, pos, land_speed, land_config, deps)
		pos = land_result["player_pos"]
		land_speed = land_result["player_speed"]
	_check(pos.x > land_start_x, 8, "LAND x=%s -> %s speed=%s" % [land_start_x, pos.x, land_speed])
	now = Time.get_ticks_msec()
	var remaining: float = skills.get_cooldown_total_seconds("nimbus_ride")
	_check(state.state == Nimbus.Phase.IDLE and pos.y == 700.0 and is_equal_approx(remaining, 30.0), 8, "y=%s cooldown=%s" % [pos.y, remaining])
	skills.cooldowns.clear() # Isolate the separate 300ms rearm gate from the thirty-second cooldown.
	_tap_pair(100)
	_check(state.state == Nimbus.Phase.IDLE, 8, "rearm_100ms phase=%s" % state.state)
	now += 301
	_step()
	_tap_pair()
	_check(state.state == Nimbus.Phase.LAUNCH, 8, "rearm_after300ms phase=%s" % state.state)
	_test_airborne_seals()
	await _test_double_tap_hold()
	_test_live_seal_context()
	_test_assetless_boot_plan()
	_fresh()
	_fly()
	_step({}, 5)
	_check(state.afterimage.get_sample_count() == 0, 10, "stationary fresh FLY samples=%s" % state.afterimage.get_sample_count())
	for frame in range(40):
		pos.x += 1.5
		_step()
	var entries: Array = state.get_ball_collision_context()["warp_gate_afterimage_rects"]
	_check(entries.size() >= 2 and entries.size() <= 4 and absf(entries[0]["rect"].size.x - 93.0) < 1.0, 10, "samples=%s width=%s" % [entries.size(), entries[0]["rect"].size.x if not entries.is_empty() else -1])
	_step({}, 42)
	_check(state.afterimage.get_sample_count() == 0, 10, "700ms samples=%s" % state.afterimage.get_sample_count())
	for frame in range(40):
		pos.x -= 2.0
		_step()
	entries = state.get_ball_collision_context()["warp_gate_afterimage_rects"]
	var before_hit_ids: Array[int] = []
	for entry in entries:
		before_hit_ids.append(int(entry["id"]))
	var ball_center: Vector2 = entries.back()["rect"].get_center()
	var collision_context: Dictionary = state.get_ball_collision_context().duplicate()
	collision_context.merge({"player_pos": Vector2(500.0, pos.y), "player_paddle_size": Vector2(155.0, 50.0), "player_collision_cooldown": 0.0, "hitbox_padding": 0.0}, true)
	var collision: Dictionary = Detector.new().check_paddles(ball_center, Vector2(0.0, 12.0), 28.0, collision_context)
	_check(collision.get("warp_gate_afterimage_hit", false) and collision.get("warp_gate_afterimage_source", "") == "nimbus_ride", 10, "collision_source=%s sample_id=%s" % [collision.get("warp_gate_afterimage_source"), collision.get("warp_gate_afterimage_id")])
	var processor := Processor.new()
	var bounce_scene := {"ball_pos": ball_center, "ball_vel": Vector2(0.0, 12.0), "special_gauge": 100.0, "ball_impact_boost": 1.0}
	var bounce_context := collision_context.duplicate()
	bounce_context.merge({"gauge_charge_per_hit": 50.0, "gauge_max": 500.0, "selected_character_type": "smasher", "ball_size": 28.0}, true)
	deps["paddle_bounce_controller"] = PaddleBounce.new()
	deps["paddle_bounce_state"] = BounceState.new()
	deps["combo_state"] = Combo.new()
	collision["is_player"] = true
	processor._process_paddle(collision, bounce_scene, bounce_context, deps, {})
	# 피드백29-8: 궤적 구름 반사도 패들 타격과 같이 기력을 준다(50 → 150). 콤보도 그대로 1.
	_check(bounce_scene["ball_vel"].y < 0.0 and bounce_scene["special_gauge"] == 150.0, 10, "actual bounce vy=%s gauge=%s" % [bounce_scene["ball_vel"].y, bounce_scene["special_gauge"]])
	_check(bounce_scene["special_gauge"] == 150.0 and deps["combo_state"].get_combo_count() == 1, 21,
		"gauge afterimage before=100 after=%s combo=%s" % [bounce_scene["special_gauge"], deps["combo_state"].get_combo_count()])
	# 사용자 2026-09-25: 궤적 구름은 맞은 1개만 흩어진다(예전: 한 번 맞으면 궤적 전체가 연기로 사라지고 1초 뒤 재생성).
	var hit_sample_id := int(collision.get("warp_gate_afterimage_id", -1))
	var survivor_ids := before_hit_ids.duplicate()
	survivor_ids.erase(hit_sample_id)
	var after_hit_ids: Array[int] = []
	for entry in state.get_ball_collision_context()["warp_gate_afterimage_rects"]:
		after_hit_ids.append(int(entry["id"]))
	_check(before_hit_ids.size() >= 2 and before_hit_ids.has(hit_sample_id) and after_hit_ids == survivor_ids and state.afterimage.get_sample_count() == before_hit_ids.size() - 1
		and state.afterimage.is_hit_available() and state.afterimage.get_smoke_puffs().size() > 0, 10,
		"after_hit only the struck cloud scatters before=%s hit=%s after=%s smoke=%s" % [before_hit_ids, hit_sample_id, after_hit_ids, state.afterimage.get_smoke_puffs().size()])
	# The collision context carries the trail's authoritative sample clock. No regen wait: the trail keeps laying clouds.
	var reflected_at := now
	for frame in range(20):
		pos.x -= 2.0
		_step()
	var newest_id := -1
	for entry in state.get_ball_collision_context()["warp_gate_afterimage_rects"]:
		newest_id = maxi(newest_id, int(entry["id"]))
	_check(state.is_flying() and state.afterimage.is_hit_available() and newest_id > before_hit_ids.max(), 10,
		"trail keeps laying clouds right after the hit elapsed=%s newest=%s before_max=%s" % [now - reflected_at, newest_id, before_hit_ids.max()])
	_check(Nimbus.AfterimageState.ACTIVE_DURATION_MSEC == 2000 and Nimbus.AfterimageState.MAX_SAMPLES == 12 and Nimbus.AfterimageState.COLLISION_WIDTH_SCALE == 0.92, 10, "warp defaults=2000/12/0.92")
	var phase_probe := Nimbus.new()
	phase_probe.state = Nimbus.Phase.LAUNCH
	phase_probe.finalize_position(now, pos)
	phase_probe.finalize_position(now + 200, pos + Vector2(60.0, 0.0))
	_check(phase_probe.afterimage.get_sample_count() == 0, 10, "LAUNCH samples=%s" % phase_probe.afterimage.get_sample_count())
	phase_probe.state = Nimbus.Phase.LAND
	phase_probe.finalize_position(now + 400, pos + Vector2(120.0, 0.0))
	_check(phase_probe.afterimage.get_sample_count() == 0, 10, "LAND samples=%s" % phase_probe.afterimage.get_sample_count())
	RoundCleanup.new().reset_for_ball_reset(deps)
	_step()
	_check(state.state == Nimbus.Phase.IDLE and pos.y == 700.0 and state.offset_y == 0.0 and state.afterimage.get_sample_count() == 0 and not skills.cooldowns.has("nimbus_ride"), 11, "reset phase=%s y=%s offset=%s samples=%s" % [state.state, pos.y, state.offset_y, state.afterimage.get_sample_count()])
	_fresh()
	_fly()
	var dash := Dash.new()
	dash.reset_full(1)
	deps["dash_state"] = dash
	deps["input_reader"] = reader
	deps["movement_state"] = Movement.new()
	reader.snapshot = {"down_pressed": true, "right_pressed": true, "direction": 1.0}
	var dash_before: Dictionary = dash.get_snapshot()
	var dash_config := controls.duplicate()
	dash_config["special_gauge"] = gauge
	controller.update(1.0 / 60.0, 1, pos, 0.0, dash_config, deps)
	_check(not dash.is_active() and dash.get_snapshot()["tokens"] == dash_before["tokens"], 12, "dash=%s tokens=%s" % [dash.is_active(), dash.get_snapshot()["tokens"]])
	var old_offset: float = state.offset_y
	var cleanse := Cleanse.new()
	deps["smasher_cleanse_state"] = cleanse
	var status := StatusState.new()
	status.apply_status("player", "slow", 120.0, {"speed_multiplier": 0.5}, "nimbus_probe")
	deps["status_effect_state"] = status
	reader.snapshot = {"up_pressed": true}
	dash_config["player_status_effect_active"] = status.has_status_effect("player")
	var cleanse_result: Dictionary = controller.update(1.0 / 60.0, 2, pos, 0.0, dash_config, deps)
	# 피드백26-2(실플레이 9차): 비행 중엔 정화(W)도 봉인 — W 는 고도만 올리고 기력·상태이상은 그대로.
	_check(not cleanse.active and state.offset_y > old_offset and is_equal_approx(float(cleanse_result["special_gauge"]), gauge), 13, "cleanse_sealed=%s W offset=%s -> %s gauge=%s" % [not cleanse.active, old_offset, state.offset_y, cleanse_result["special_gauge"]])
	_check(status.has_status("player", "slow"), 13, "slow_sources_kept_in_flight=%s" % status.has_status("player", "slow"))
	var tooltip := Tooltip.new()
	var data: Dictionary = config.get_skill_data("nimbus_ride")
	var lines: Array = tooltip._wrap_text(data["description"], ThemeDB.fallback_font, 12, 276.0, 100)
	_check(lines.size() <= data["description_max_lines"], 14, "300px wrapped=%s budget=%s" % [lines.size(), data["description_max_lines"]])
	seed(20260914)
	var expected := randi()
	seed(20260914)
	_fresh()
	_fly()
	for frame in range(90):
		pos.x += 1.0
		_step({"up_pressed": true})
	_tap_pair()
	_step({}, 35)
	var actual := randi()
	_check(actual == expected, 15, "rng=%s expected=%s" % [actual, expected])
	_test_flight_speed_and_walls()
	_test_localized_names()
	_test_airborne_wheel()
	_test_fast_land()
	_test_approved_orb()
	await _test_ground_shadow()
	await _test_item_hold_lock()
	_test_airborne_gauge_gain()
	_test_void_hold_lock()
	_test_mystic_landing()
	_test_wave_lifetime_and_hit()
	_test_glide_dash()
	_test_landing_cooldown_and_locale()
	_test_nr8_duration_and_cost()
	_test_launch_from_dash_recovery()
	_test_wave_multi_hit_until_scattered()
	_test_glide_dense_trail()
	print("smasher_nimbus_ride_smoke: %s failures=%d" % ["ok" if failures == 0 else "FAIL", failures])
	quit(0 if failures == 0 else 1)


func _test_localized_speed() -> void:
	for language in Locale.SUPPORTED_LANGUAGES:
		Locale.set_test_locale_override(language)
		var description := str(Config.new().get_skill_data("nimbus_ride")["description"])
		_check(description.contains("80%") and not description.contains("10%"), 6,
			"locale=%s speed80=%s stale10=%s" % [language, description.contains("80%"), description.contains("10%")])
	Locale.set_test_locale_override("")


func _test_flight_speed_and_walls() -> void:
	_fresh()
	_fly()
	var controller := Controller.new()
	var reader := Reader.new()
	deps["input_reader"] = reader
	deps["movement_state"] = Movement.new()
	pos.x = 0.0
	var speed := 0.0
	var max_step := 0.0
	var bounded := true
	var right_wall := -1.0
	for direction in [1.0, -1.0]:
		reader.snapshot = {"direction": direction, "right_pressed": direction > 0.0, "left_pressed": direction < 0.0}
		for frame in range(100):
			var tick_config := controls.duplicate()
			tick_config["special_gauge"] = gauge
			var result: Dictionary = controller.update(1.0 / 60.0, frame, pos, speed, tick_config, deps)
			var next_pos: Vector2 = result["player_pos"]
			max_step = maxf(max_step, absf(next_pos.x - pos.x))
			bounded = bounded and next_pos.x >= 0.0 and next_pos.x <= 605.0
			pos = next_pos
			speed = result["player_speed"]
			gauge = result["special_gauge"]
		if direction > 0.0:
			right_wall = pos.x
	_check(is_equal_approx(max_step, 10.8) and bounded and right_wall == 605.0 and pos.x == 0.0 and state.is_flying(), 10,
		"controller max_step=%.6f right_wall=%s left_wall=%s bounded=%s phase=%s" % [max_step, right_wall, pos.x, bounded, state.state])
	# Drive the same movement/finalize owners on an explicit 60Hz clock so the
	# 120ms sampling assertion is independent of headless execution speed.
	_fresh()
	_fly()
	pos.x = 0.0
	speed = 10.8
	state.finalize_position(now, pos)
	var movement := Movement.new()
	for frame in range(48):
		var movement_config: Dictionary = state.apply_movement_config(controls, speed, 1.0)
		var result: Dictionary = movement.update_horizontal(1.0 / 60.0, pos, speed, 1.0, 0.0, 760.0, 155.0, movement_config)
		pos = result["player_pos"]
		speed = result["player_speed"]
		now += 17
		state.finalize_position(now, pos)
	var entries: Array = state.get_ball_collision_context()["warp_gate_afterimage_rects"]
	var width := -1.0 if entries.is_empty() else float(entries[0]["rect"].size.x)
	var samples: Array = state.get_actor_draw_context()["trail_samples"]
	var intervals: Array[int] = []
	for index in range(1, samples.size()):
		intervals.append(int(samples[index]["spawn_msec"]) - int(samples[index - 1]["spawn_msec"]))
	_check(is_equal_approx(pos.x, 518.4) and entries.size() == 4 and is_equal_approx(width, 93.0) and intervals == [136, 136, 136], 10,
		"10.8px/frame frames=48 x=%.6f samples=%s width=%s sample_intervals_ms=%s (17ms ticks; profile120ms/min5px)" % [pos.x, entries.size(), width, intervals])


func _test_localized_names() -> void:
	var gain := {"ko": "공을 받아치면 기력을 얻습니다", "en": "Returns grant energy",
		"zh": "击球可获得气力", "ja": "球を打ち返すと気力を得ます",
		"es": "Rebotar da energía", "pt-BR": "Rebater gera energia", "ru": "Отбивание даёт энергию"}
	var wording := {
		"ko": ["비행 중", "장착"], "en": ["while airborne", "equipp"],
		"zh": ["飞行时", "装备"], "ja": ["飛行中は", "装備"],
		"es": ["vuelo", "equiparla"], "pt-BR": ["durante o voo", "equipar"],
		"ru": ["полёте", "при экипировке"],
	}
	for language in Locale.SUPPORTED_LANGUAGES:
		Locale.set_test_locale_override(language)
		var localized_config := Config.new()
		var data: Dictionary = localized_config.get_skill_data("nimbus_ride")
		var description := str(data["description"])
		var tooltip := Tooltip.new()
		var lines: Array[String] = tooltip._wrap_text(description, ThemeDB.fallback_font, 12, 276.0, 100)
		var metrics: Dictionary = tooltip._build_tooltip_metrics({"selected_character_type": "smasher", "scale_factor": 1.0}, data)
		var visible: Array = metrics["desc_lines"]
		_check(description.contains("150") and description.contains("12") and description.contains("15%") and not description.contains("30%") and description.contains(gain[language])
			and data["description_max_lines"] == 8 and lines.size() <= 8 and "".join(visible) == description, 16,
			"locale=%s cost150=%s duration12=%s gain=%s wrap300_padding24_lines=%s budget=%s untruncated=%s" %
			[language, description.contains("150"), description.contains("12"), description.contains(gain[language]), lines.size(), data["description_max_lines"], "".join(visible) == description])
		var detail := str(Catalog.new().get_perk_data("unlock_nimbus_ride")["detail"])
		_check(not description.contains("—") and not detail.contains("—") and not description.contains(";")
			and (description.ends_with(".") or description.ends_with("。")) and (detail.ends_with(".") or detail.ends_with("。")), 16,
			"locale=%s sentence copy and no em dash" % language)
		if language == "ko":
			for sentence in (description + " " + detail).split(".", false):
				_check(sentence.strip_edges().ends_with("니다"), 16, "Korean polite sentence=%s" % sentence.strip_edges())
			_check(not description.contains("금지") and not description.contains("전환 30% 지연") and description.contains("도술 착지"), 16,
				"Korean full sentences replace telegraphic copy")
		var terms: Array = wording[language]
		var description_ok := description.to_lower().contains(terms[0]) and not description.to_lower().contains(terms[1])
		var detail_ok := detail.to_lower().contains(terms[0]) and not detail.to_lower().contains(terms[1])
		_check(description_ok and detail_ok, 16, "locale=%s airborne_description=%s airborne_detail=%s" % [language, description_ok, detail_ok])
		for sealed_id in ["plasma", "warp_gate"]:
			var name := str(localized_config.get_skill_data(sealed_id)["korean"])
			_check(description.contains(name) and detail.contains(name), 16,
				"locale=%s name=%s description_contains=%s detail_contains=%s" % [language, name, description.contains(name), detail.contains(name)])
	Locale.set_test_locale_override("")
	_check(str(Tooltip.CONTROL_ROWS["nimbus_ride"]).contains("12초 · 기력 150") and not str(Tooltip.CONTROL_ROWS["nimbus_ride"]).contains("40"), 16, "tooltip duration/cost=12초 · 기력 150")


func _test_airborne_seals() -> void:
	for phase in [Nimbus.Phase.IDLE, Nimbus.Phase.LAUNCH, Nimbus.Phase.FLY, Nimbus.Phase.LAND]:
		_fresh()
		if phase != Nimbus.Phase.IDLE:
			_tap_pair()
			if phase != Nimbus.Phase.LAUNCH:
				_step({}, 47)
				state.offset_y = 350.0
				pos.y = 350.0
				if phase == Nimbus.Phase.LAND:
					state._begin_land()
		gauge = 500.0
		var plasma := Plasma.new()
		var warp := Warp.new()
		for frame in range(61):
			gauge = plasma.update_input({"up_pressed": true}, now + frame * 17, gauge, pos, controls, deps)["special_gauge"]
		var warp_gauge := 500.0
		for frame in range(37):
			warp_gauge = warp.update_input({"down_pressed": true}, now + frame * 17, warp_gauge, pos, controls, deps)["special_gauge"]
		var sealed: bool = phase != Nimbus.Phase.IDLE
		_check(plasma.is_charging() == not sealed and warp.is_active() == not sealed and (gauge == 500.0 if sealed else gauge < 500.0) and (warp_gauge == 500.0 if sealed else warp_gauge == 400.0), 9,
			"phase=%s equipped=true plasma=%s charge_frames=%s gauge=%s warp=%s warp_gauge=%s" % [state.state, plasma.is_charging(), plasma.charge_time_frames, gauge, warp.is_active(), warp_gauge])
		# 피드백26-2(2026-09-16): 비행 중에는 기존 초식 전부 봉인(cleanse·wheel 포함), 지상은 봉인 없음.
		_check(state.is_sealing_skill("plasma") == sealed and state.is_sealing_skill("warp_gate") == sealed and state.is_sealing_skill("cleanse") == sealed and state.is_sealing_skill("smasher_wheel") == sealed, 9, "phase=%s seals_all_skills=%s" % [phase, sealed])
	_fresh()
	_fly()
	state.offset_y = 10.0
	pos.y = 690.0
	state._begin_land()
	_controller_tick()
	var plasma := Plasma.new()
	var warp := Warp.new()
	_check(state.state == Nimbus.Phase.IDLE and pos.y == 700.0 and plasma._can_start_charge(500.0, now, deps) and warp._can_activate(now, 500.0, controls, deps), 9, "landed next_frame phase=%s y=%s plasma_ready=%s warp_ready=%s" % [state.state, pos.y, plasma._can_start_charge(500.0, now, deps), warp._can_activate(now, 500.0, controls, deps)])
	for frame in range(61):
		gauge = plasma.update_input({"up_pressed": true}, now + frame * 17, gauge, pos, controls, deps)["special_gauge"]
	for frame in range(37):
		warp.update_input({"down_pressed": true}, now + frame * 17, 500.0, pos, controls, deps)
	_check(plasma.is_charging() and warp.is_active(), 9, "after landing held plasma=%s warp=%s" % [plasma.is_charging(), warp.is_active()])
	_fresh()
	deps.erase("smasher_nimbus_ride_state")
	_check(Plasma.new()._can_start_charge(500.0, now, deps) and Warp.new()._can_activate(now, 500.0, controls, deps), 9, "missing nimbus dependency permits ground skills")


func _test_double_tap_hold() -> void:
	_fresh()
	var warp := Warp.new()
	deps["smasher_warp_gate_state"] = warp
	_controller_tick({"down_pressed": true})
	_controller_tick()
	await create_timer(0.12).timeout
	_controller_tick({"down_pressed": true})
	var launch_first: bool = state.state == Nimbus.Phase.LAUNCH and not warp.is_active()
	var simultaneous := 0
	var held_since := Time.get_ticks_msec()
	for frame in range(37):
		await create_timer(1.0 / 60.0).timeout
		_controller_tick({"down_pressed": true})
		if warp.is_active() and state.is_airborne():
			simultaneous += 1
	_check(launch_first and state.state == Nimbus.Phase.LAUNCH and not warp.is_active() and simultaneous == 0 and Time.get_ticks_msec() - held_since >= 600, 9,
		"NR-09b launch_first=%s held_ms=%s phase=%s warp=%s simultaneous=%s" % [launch_first, Time.get_ticks_msec() - held_since, state.state, warp.is_active(), simultaneous])


func _test_live_seal_context() -> void:
	_fresh()
	var registry := Registry.new()
	registry.modules = {"smasher_nimbus_ride_state": state, "smasher_skill_config": config, "smasher_skill_state": skills}
	var owner := Owner.new()
	owner.gameplay_modules = registry
	var canvas := Node2D.new()
	get_root().add_child(canvas)
	var tooltip := Tooltip.new()
	var slot := SlotRenderer.new()
	var cached_snapshot: Dictionary = config.get_snapshot()
	_check(not cached_snapshot.has("nimbus_sealed_skills") and not config.has_method("is_skill_sealed_by_nimbus"), 9, "equipment snapshot has no seal cache or predicate")
	for phase_name in ["ground", "launch", "fly", "land", "landed"]:
		match phase_name:
			"launch": _tap_pair()
			"fly": _step({}, 47)
			"land": state._begin_land()
			"landed": _step({}, 16)
		var scene_context: Dictionary = PillarContext.new().build_scene_context(owner, Vector2(760, 750), {}, 0.0)
		var hover: Dictionary = tooltip._build_hover_context(canvas, registry, Vector2(760, 750), {}, scene_context)
		var actual_context: Dictionary = scene_context["nimbus_ride"]
		var keys: Array = actual_context.keys()
		keys.sort()
		_check(keys == ["airborne", "card_flip_progress", "card_mode", "cloud_anchor", "launch_t", "offset_y", "smoke_puffs", "state", "trail_samples"], 20, "phase=%s actor_keys=%s" % [phase_name, keys])
		var sealed: bool = phase_name in ["launch", "fly", "land"]
		_check(actual_context["airborne"] == sealed and is_same(cached_snapshot, config.get_snapshot()), 9, "phase=%s live_airborne=%s cached_snapshot_same=%s" % [phase_name, actual_context["airborne"], is_same(cached_snapshot, config.get_snapshot())])
		for skill_name in ["plasma", "warp_gate"]:
			var metrics: Dictionary = tooltip._build_tooltip_metrics(hover, config.get_skill_data(skill_name))
			var locked := str(metrics["control_rows"][0]).contains("잠금 · 근두운비행 비행 중 사용 불가")
			var ready: bool = slot._is_activation_condition_met(skill_name, hover["skill_context"])
			_check(locked == sealed and ready == not sealed, 9, "tooltip phase=%s skill=%s locked=%s slot_ready=%s" % [phase_name, skill_name, locked, ready])
			# A stale equipment cache must have no influence on either live consumer.
			hover["skill_config_snapshot"] = cached_snapshot.duplicate()
			hover["skill_config_snapshot"]["nimbus_sealed_skills"] = {skill_name: not sealed}
			metrics = tooltip._build_tooltip_metrics(hover, config.get_skill_data(skill_name))
			_check(str(metrics["control_rows"][0]).contains("잠금 · 근두운비행 비행 중 사용 불가") == sealed, 9, "tooltip ignores poisoned snapshot phase=%s skill=%s" % [phase_name, skill_name])
		var ui_source := scene_context.duplicate()
		ui_source["skill_config_snapshot"] = cached_snapshot
		var ui: Dictionary = PillarLayout.new().build_skill_orb_context(ui_source, null)
		_check(slot._is_activation_condition_met("plasma", ui) == not sealed, 9, "pillar slot phase=%s ready=%s" % [phase_name, slot._is_activation_condition_met("plasma", ui)])
	canvas.free()
	owner.gameplay_modules = null
	registry.modules.clear()


func _test_assetless_boot_plan() -> void:
	var key := "smasher_nimbus_ride_state"
	var groups := [BootPlan.get_selected_character_runtime_module_keys("smasher"), UpdatePlan.new().get_player_control_context_keys("smasher"), UpdateKeys.EFFECTS_SMASHER_PREWARM_KEYS, UpdateKeys.MATCH_SMASHER_SKILL_PREWARM_KEYS]
	for index in range(groups.size()):
		_check(not groups[index].has(key), 20, "boot_group=%s nimbus_registered=%s" % [index, groups[index].has(key)])
	var legacy_source := FileAccess.get_file_as_string("res://scripts/core/battle_boot_resource_prewarm_controller.gd")
	_check(not legacy_source.contains('"smasher_nimbus_ride_state"'), 20, "legacy asset prewarm nimbus_registered=%s" % legacy_source.contains('"smasher_nimbus_ride_state"'))
	var scripts: Dictionary = {}
	for request in Entry.collect_script_requests("smasher", 1):
		scripts[request["path"]] = true
	# NR8 baseline 73defdafd has 361 requests; test the Nimbus-owned exclusion
	# independently of unrelated catalog additions.
	_check(not scripts.has("res://scripts/characters/smasher_nimbus_ride_state.gd"), 20, "boot scripts=%s nimbus_requested=%s" % [scripts.size(), scripts.has("res://scripts/characters/smasher_nimbus_ride_state.gd")])
	_check(scripts.has("res://scripts/characters/smasher_nimbus_launch_fx_presentation.gd") and scripts.has("res://scripts/characters/smasher_nimbus_launch_fx_host.gd"), 20, "launch fx boot scripts requested=%s/%s" % [scripts.has("res://scripts/characters/smasher_nimbus_launch_fx_presentation.gd"), scripts.has("res://scripts/characters/smasher_nimbus_launch_fx_host.gd")])


func _controller_tick(input: Dictionary = {}, player_speed: float = 0.0) -> Dictionary:
	var reader := Reader.new()
	reader.snapshot = input
	deps["input_reader"] = reader
	var tick_config := controls.duplicate()
	tick_config["special_gauge"] = gauge
	var result: Dictionary = Controller.new().update(1.0 / 60.0, 0, pos, player_speed, tick_config, deps)
	pos = result["player_pos"]
	gauge = result["special_gauge"]
	return result


# 피드백26-2(실플레이 9차, 2026-09-16): 비행 중 풍운천선무(A→W→D) 는 봉인 — 방향/상승키가 초식 스냅샷에서 지워져
# 발동하지 않고, 컷인 정지도 없이 비행이 그대로 이어진다. 착지 뒤에는 정상 발동.
func _test_airborne_wheel() -> void:
	_fresh()
	_fly()
	_step({"up_pressed": true}, 10)
	var wheel := Wheel.new()
	var power := PowerState.new()
	deps["power_state"] = power
	deps["smasher_wheel_state"] = wheel
	deps["movement_state"] = Movement.new()
	config.equipped_skills.append("smasher_wheel")
	var before := gauge
	_controller_tick({"left_pressed": true, "direction": -1.0})
	_controller_tick({"up_pressed": true})
	_controller_tick({"right_pressed": true, "direction": 1.0})
	_check(not wheel.is_active() and not power.is_freeze_active() and state.is_flying() and gauge == before, 17,
		"A-W-D in flight sealed wheel_active=%s freeze=%s phase=%s gauge=%s" % [wheel.is_active(), power.is_freeze_active(), state.state, gauge])
	var altitude: float = state.offset_y
	_controller_tick({"up_pressed": true})
	_check(state.is_flying() and state.offset_y >= altitude, 17, "flight altitude control keeps working after the sealed command offset=%s" % state.offset_y)
	state.force_land()
	skills.cooldowns.clear()
	gauge = 500.0
	_controller_tick({"left_pressed": true, "direction": -1.0})
	_controller_tick({"up_pressed": true})
	_controller_tick({"right_pressed": true, "direction": 1.0})
	_check(wheel.is_active() and state.state == Nimbus.Phase.IDLE, 17, "A-W-D on the ground still activates the wheel active=%s" % wheel.is_active())
	_tap_pair()
	_check(state.state == Nimbus.Phase.IDLE, 17, "active wheel blocks takeoff phase=%s" % state.state)


func _test_fast_land() -> void:
	_fresh()
	_fly()
	state.offset_y = 350.0
	pos.y = 350.0
	var status := StatusState.new()
	status.apply_status("player", "stun", 120.0, {}, "nimbus_rev1")
	deps["status_effect_state"] = status
	deps["movement_state"] = Movement.new()
	_controller_tick()
	_check(state.state == Nimbus.Phase.LAND and pos.y == 374.0, 18,
		"stun next_frame phase=%s y=%s speed=24" % [state.state, pos.y])
	var last_y := pos.y
	var land_frames := 1
	while state.is_airborne() and land_frames < 16:
		_controller_tick()
		land_frames += 1
		_check(pos.y > last_y and pos.y - last_y <= 24.0, 18, "locked frame=%s y=%s -> %s" % [land_frames, last_y, pos.y])
		last_y = pos.y
	_check(state.state == Nimbus.Phase.IDLE and pos.y == 700.0 and land_frames <= 16 and skills.get_cooldown_total_seconds("nimbus_ride") == 30.0, 18,
		"landed frames=%s y=%s phase=%s cooldown=%s" % [land_frames, pos.y, state.state, skills.get_cooldown_total_seconds("nimbus_ride")])
	deps.erase("status_effect_state")
	skills.cooldowns.clear()
	now = Time.get_ticks_msec()
	_tap_pair(100)
	_check(state.state == Nimbus.Phase.IDLE, 18, "fast land rearm100 phase=%s" % state.state)
	now += 301
	_step()
	_tap_pair()
	_check(state.state == Nimbus.Phase.LAUNCH, 18, "fast land rearm301 phase=%s" % state.state)
	for boundary in ["ball_active", "unequipped"]:
		_fresh()
		_fly()
		if boundary == "ball_active":
			controls["ball_active"] = false
		else:
			config.equipped_skills.erase("nimbus_ride")
		_step()
		_check(state.state == Nimbus.Phase.IDLE and pos.y == 700.0 and not skills.cooldowns.has("nimbus_ride"), 11, "%s immediate y=%s cooldown=%s" % [boundary, pos.y, skills.cooldowns])
		_tap_pair()
		_check(state.state == Nimbus.Phase.IDLE, 11, "%s takeoff blocked phase=%s" % [boundary, state.state])
		controls["ball_active"] = true


func _test_approved_orb() -> void:
	var path := "res://assets/sprites/skills/smasher_nimbus_ride_skill_orb.png"
	var texture: Texture2D = load(path)
	var icons: Dictionary = Resources.new()._load_skill_icon_map({"nimbus_ride": path})
	var renderer := IconRenderer.new()
	var skill_source: Dictionary = renderer._get_icon_source("nimbus_ride")
	var unlock_source: Dictionary = renderer._get_icon_source("unlock_nimbus_ride")
	var pixels := texture.get_image()
	# 피드백28 C6(e1752ad9a): 해금 쇼케이스는 전용 수동 아이콘(코덱스 비트맵)을 쓰고, 전투 구슬·미니 아이콘은 승인 구슬을 공유한다.
	var unlock_texture: Texture2D = unlock_source.get("texture")
	var unlock_path := str(IconRenderer.MANUAL_ICON_PATHS.get("unlock_nimbus_ride", ""))
	_check(texture is CompressedTexture2D and texture.get_size() == Vector2(512, 512) and icons["nimbus_ride"] == texture and skill_source.get("texture") == texture, 19,
		"approved orb size=%s imported=%s battle/mini_same=%s/%s" % [texture.get_size(), texture is CompressedTexture2D, icons["nimbus_ride"] == texture, skill_source.get("texture") == texture])
	_check(unlock_texture is Texture2D and unlock_texture != texture and unlock_path.ends_with("smasher_nimbus_ride_manual_icon.png") and unlock_texture.resource_path == unlock_path and unlock_texture.get_size() == Vector2(256, 256), 19,
		"unlock showcase uses the dedicated manual icon path=%s texture=%s" % [unlock_path, unlock_texture])
	_check(pixels.get_pixel(0, 0).a == 0.0 and pixels.get_pixel(511, 511).a == 0.0, 19,
		"orb alpha corners=%s/%s" % [pixels.get_pixel(0, 0).a, pixels.get_pixel(511, 511).a])


func _shadow_context(phase: int, altitude: float) -> Dictionary:
	state.apply_snapshot({"state": phase, "offset_y": altitude}, Vector2(300.0, 700.0 - altitude), Vector2(155.0, 50.0))
	return ActorContext.new().build({"selected_character_type": "smasher",
		"player_pos": Vector2(300.0, 700.0 - altitude), "player_paddle_size": Vector2(155.0, 50.0)},
		{"smasher_nimbus_ride_state": state})


func _record_ground_shadow(context: Dictionary) -> Dictionary:
	var canvas := RecordingCanvas.new()
	context["pillar_drawer"] = ShadowDrawer.new()
	# Hold the idle hover clock equal across both full production renderer calls.
	context["player_anim_clock"] = 0.0
	canvas.actor_context = context
	get_root().add_child(canvas)
	canvas.queue_redraw()
	await process_frame
	await process_frame
	_check(canvas.shadows.size() == 1, 21, "renderer shadow calls=%s" % canvas.shadows.size())
	var recorded: Dictionary = canvas.shadows[0] if canvas.shadows.size() == 1 else {"rect": Rect2(), "color": Color.TRANSPARENT}
	canvas.free()
	return recorded


func _test_ground_shadow() -> void:
	_fresh()
	var idle := _shadow_context(Nimbus.Phase.IDLE, 0.0)
	_check(not idle.has("viper_jetpack_floor_y") and not idle.has("viper_jetpack_altitude_ratio"), 21,
		"IDLE floor_key=%s ratio_key=%s" % [idle.has("viper_jetpack_floor_y"), idle.has("viper_jetpack_altitude_ratio")])
	var idle_shadow := await _record_ground_shadow(idle)
	var fly := _shadow_context(Nimbus.Phase.FLY, 350.0)
	_check(fly.get("viper_jetpack_floor_y") == 700.0 and fly.get("viper_jetpack_altitude_ratio") == 1.0, 21,
		"FLY350 floor=%s ratio=%s" % [fly.get("viper_jetpack_floor_y"), fly.get("viper_jetpack_altitude_ratio")])
	var fly_shadow := await _record_ground_shadow(fly)
	var idle_rect: Rect2 = idle_shadow["rect"]
	var fly_rect: Rect2 = fly_shadow["rect"]
	_check(is_equal_approx(fly_rect.position.y, 744.0) and is_equal_approx(idle_rect.position.y, 744.0)
		and absf(fly_rect.size.x - idle_rect.size.x * 0.58) <= 1.0, 21,
		"renderer IDLE y=%.3f width=%.3f FLY350 y=%.3f width=%.3f width_ratio=%.6f alpha=%.6f" %
		[idle_rect.position.y, idle_rect.size.x, fly_rect.position.y, fly_rect.size.x,
		fly_rect.size.x / maxf(idle_rect.size.x, 0.001), fly_shadow["color"].a])
	var half := _shadow_context(Nimbus.Phase.FLY, 175.0)
	_check(half.get("viper_jetpack_altitude_ratio") == 0.5, 21, "FLY175 ratio=%s" % half.get("viper_jetpack_altitude_ratio"))
	state._begin_land()
	pos = Vector2(300.0, 525.0)
	_step()
	var land := ActorContext.new().build({"selected_character_type": "smasher", "player_pos": pos,
		"player_paddle_size": Vector2(155.0, 50.0)}, {"smasher_nimbus_ride_state": state})
	var land_ratio := float(land.get("viper_jetpack_altitude_ratio", -1.0))
	_check(state.state == Nimbus.Phase.LAND and land.get("viper_jetpack_floor_y") == 700.0 and land_ratio > 0.0 and land_ratio < 1.0, 21,
		"LAND offset=%s floor=%s ratio=%.6f" % [state.offset_y, land.get("viper_jetpack_floor_y"), land_ratio])
	var launch := _shadow_context(Nimbus.Phase.LAUNCH, 40.0)
	_check(launch.get("viper_jetpack_floor_y") == 700.0 and is_equal_approx(float(launch.get("viper_jetpack_altitude_ratio", -1.0)), 40.0 / 350.0), 21,
		"LAUNCH40 floor=%s ratio=%s" % [launch.get("viper_jetpack_floor_y"), launch.get("viper_jetpack_altitude_ratio")])
	var expected_keys := ["state", "offset_y", "launch_t", "trail_samples", "smoke_puffs", "cloud_anchor", "airborne", "card_mode", "card_flip_progress"]
	_check(fly["nimbus_ride"].size() == 9 and fly["nimbus_ride"].has_all(expected_keys), 21,
		"nested keys=%s" % [fly["nimbus_ride"].keys()])


func _test_item_hold_lock() -> void:
	_fresh()
	state.apply_snapshot({"state": Nimbus.Phase.FLY, "offset_y": 350.0}, Vector2(300, 350), Vector2(155, 50))
	pos.y = 350.0
	_controller_tick({"down_pressed": true})
	state.offset_y = 350.0
	pos.y = 350.0
	var runtime := ItemRuntime.new()
	runtime._ensure_helpers_ready()
	runtime.throw_controller = ThrowController.new()
	runtime.throw_controller.pending_throws.append({"item_name": "grenade", "start_msec": Time.get_ticks_msec(), "release_msec": Time.get_ticks_msec() + 10000})
	deps["active_item_runtime"] = runtime
	var sample_clock := Time.get_ticks_msec()
	state.afterimage.reset()
	state.afterimage.update_trail(sample_clock - 700, Vector2(240, 350), Vector2(155, 50))
	state.afterimage.update_trail(sample_clock - 500, Vector2(270, 350), Vector2(155, 50))
	state.afterimage.update_trail(sample_clock - 200, pos, Vector2(155, 50))
	var initial_samples: int = state.afterimage.get_sample_count()
	var before := gauge
	for frame in range(12):
		_controller_tick({"up_pressed": true})
		_check(runtime.is_player_control_locked() and state.state == Nimbus.Phase.FLY and state.offset_y == 350.0 and pos.y == 350.0 and state._first_tap_msec == -1
			and (frame > 0 or state.afterimage.get_sample_count() == initial_samples), 20,
			"item_hold frame=%s phase=%s offset=%s y=%s buffer=%s gauge=%s samples=%s" % [frame + 1, state.state, state.offset_y, pos.y, state._first_tap_msec, gauge, state.afterimage.get_sample_count()])
		await create_timer(0.017).timeout
	# Samples may all expire on a slow host; the lock must preserve them initially and keep aging them.
	_check(before == gauge and initial_samples > state.afterimage.get_sample_count(), 20,
		"item_hold 12_frames drain=%s trail_samples=%s -> %s" % [before - gauge, initial_samples, state.afterimage.get_sample_count()])
	for input in [{"down_pressed": true}, {"up_pressed": true}]:
		state.offset_y = 175.0
		pos.y = 525.0
		_controller_tick(input)
		_check(state.offset_y == 175.0 and state.state == Nimbus.Phase.FLY, 20, "item_hold midair W/S ignored input=%s offset=%s" % [input, state.offset_y])
	runtime.throw_controller.pending_throws.clear()
	_controller_tick({"up_pressed": true})
	_check(state.offset_y == 179.0 and state.state == Nimbus.Phase.FLY, 20, "item_hold released W offset=%s" % state.offset_y)
	runtime.effect_controller = WallLock.new()
	_controller_tick({"down_pressed": true})
	_check(state.offset_y == 179.0 and state.state == Nimbus.Phase.FLY and state._first_tap_msec == -1, 20, "wall_install hold offset=%s" % state.offset_y)
	deps["active_item_runtime"] = AipillControl.new()
	_controller_tick({"up_pressed": true})
	_check(state.offset_y == 179.0 and state.state == Nimbus.Phase.FLY, 20, "aipill item control hold offset=%s" % state.offset_y)
	controls["player_skill_input_locked"] = true
	_controller_tick()
	_check(state.state == Nimbus.Phase.LAND and state.offset_y == 155.0, 20, "skill lock overrides item hold phase=%s offset=%s" % [state.state, state.offset_y])
	controls.erase("player_skill_input_locked")


func _nr7_fly(altitude: float = 175.0, x: float = 100.0) -> void:
	_fresh()
	pos = Vector2(x, 700.0 - altitude)
	state.apply_snapshot({"state": Nimbus.Phase.FLY, "offset_y": altitude}, pos, Vector2(155, 50))
	deps["dash_state"] = Dash.new()
	deps["dash_state"].reset_full()
	deps["movement_state"] = Movement.new()


# 피드백28 A3: 비행 중 대시(A A / D D)도 같은 180ms 창 — 150 통과, 181 미발동, 180 경계 통과.
func _nr7_direction_pair(key: String, gap: int = 150) -> void:
	_step({key: true})
	_step()
	now += gap - 34
	_step({key: true})


func _nr7_land() -> int:
	_nr7_fly(350.0)
	_tap_pair()
	return now


func _test_mystic_landing() -> void:
	_nr7_fly(350.0)
	_controller_tick({"down_pressed": true})
	_controller_tick()
	var before := gauge
	var result := _controller_tick({"down_pressed": true, "right_pressed": true, "direction": 1.0}, 6.0)
	var collision_context := {"player_pos": pos, "player_paddle_size": Vector2(155, 50), "player_collision_cooldown": 0.0}
	var hit: Dictionary = Detector.new().check_paddles(Vector2(380, 700), Vector2(0, 12), 28.0, collision_context)
	var draw: Dictionary = ActorContext.new().build({"selected_character_type": "smasher", "player_pos": pos, "player_paddle_size": Vector2(155, 50)}, {"smasher_nimbus_ride_state": state})
	_check(draw["player_pos"] == pos and not draw.has("viper_jetpack_floor_y") and not draw.has("viper_jetpack_altitude_ratio"), 23,
		"mystic actor/physics pos=%s/%s floor_shadow_override=%s" % [draw["player_pos"], pos, draw.has("viper_jetpack_floor_y")])
	_check(state.state == Nimbus.Phase.IDLE and pos == Vector2(302.5, 700) and result["player_speed"] == 0.0 and hit.get("event") == "player_paddle" and collision_context["player_pos"] == pos, 23,
		"mystic same_frame phase=%s pos=%s speed=%s collision=%s" % [state.state, pos, result["player_speed"], hit.get("event")])
	_check(gauge == before and state.afterimage.get_sample_count() == 0 and skills.get_cooldown_total_seconds("nimbus_ride") == 30.0 and state.get_actor_draw_context().size() == 9, 23,
		"mystic cost=%s trail=%s cooldown=%s keys=%s" % [before - gauge, state.afterimage.get_sample_count(), skills.get_cooldown_total_seconds("nimbus_ride"), state.get_actor_draw_context().size()])
	now = Time.get_ticks_msec()
	skills.cooldowns.clear()
	_step()
	_tap_pair(100)
	_check(state.state == Nimbus.Phase.IDLE, 23, "mystic rearm100 phase=%s" % state.state)
	now += 301
	_step()
	_tap_pair()
	_check(state.state == Nimbus.Phase.LAUNCH, 23, "mystic rearm301 phase=%s" % state.state)
	state.reset_round()
	_check(state.get_ball_collision_context().get("warp_gate_afterimage_rects", []).is_empty() and state.get_actor_draw_context()["smoke_puffs"].is_empty(), 23, "round reset clears wave collision and draw")


func _test_wave_lifetime_and_hit() -> void:
	var landed := _nr7_land()
	# 착지 프레임의 판정은 비어 있어도(아직 보이는 조각이 없다) 장막 자체는 표시 컨텍스트에 있어야 한다.
	if state.get_actor_draw_context()["smoke_puffs"].is_empty():
		_check(false, 24, "wave missing after mystic landing")
		return
	for frames in [0, 3, 7, 15, 90, 102, 114]:
		var age_msec := roundi(float(frames) * 1000.0 / 60.0)
		state.finalize_position(landed + age_msec, pos)
		var rects: Array = state.get_ball_collision_context().get("warp_gate_afterimage_rects", [])
		if frames == 114:
			_check(rects.is_empty() and state.get_actor_draw_context()["smoke_puffs"].is_empty(), 24, "wave frame114 collision/draw absent=%s/%s" % [rects.is_empty(), state.get_actor_draw_context()["smoke_puffs"].is_empty()])
			continue
		if frames == 0:
			# 코덱스 리뷰 P2(2026-09-18): 착지 프레임엔 아직 아무 조각도 안 보이므로 판정도 없다(표시 = 판정).
			_check(rects.is_empty() and not state.get_actor_draw_context()["smoke_puffs"].is_empty(), 24, "wave frame0 no judgment before any puff is visible (rects=%s)" % rects.size())
			continue
		# 피드백29-7: 0.5초(30f) 동안 양쪽 300px(+100) 로 퍼진다. 판정 = 보이는 앞 겹 조각마다의 2D 내접 사각(표현기와 같은 기하),
		# 반사 가상 패들(bounce_rect) = 그 x 합집합 × 바닥 사각(코덱스 리뷰 P2 2026-09-19).
		var alpha := clampf(float(Nimbus.WAVE_HOLD_MSEC + Nimbus.WAVE_FADE_MSEC - age_msec) / float(Nimbus.WAVE_VISUAL_FADE_MSEC), 0.0, 1.0)
		var expected_segments: Array[Rect2] = Nimbus.WaveGeometry.hit_segments(float(age_msec) / 1000.0, 77.5 + Nimbus.WAVE_REACH, float(Nimbus.WAVE_SPREAD_MSEC) / 1000.0, alpha, state._wave_center_x, 700.0, 50.0)
		var bounce: Rect2 = rects[0]["bounce_rect"] if not rects.is_empty() else Rect2()
		var same := not rects.is_empty() and rects.size() == expected_segments.size()
		for index in range(mini(rects.size(), expected_segments.size())):
			same = same and Rect2(rects[index]["rect"]) == expected_segments[index] and Rect2(rects[index]["bounce_rect"]) == bounce and rects[index]["source"] == "nimbus_wave"
		_check(same and bounce.position.y == 700.0 and bounce.size.y == 50.0, 24,
			"wave frame=%s segments=%s expected=%s bounce=%s" % [frames, rects.size(), expected_segments.size(), bounce])
		if frames == 3:
			_check(bounce.size.x > 0.0 and bounce.size.x < 155.0, 24, "wave frame3 judgment is narrower than the paddle while only the centre puff has swelled (%.3f)" % bounce.size.x)
		if frames == 90:
			_check(bounce.size.x >= 155.0 + 2.0 * Nimbus.WAVE_REACH - 0.01, 24, "wave frame90 judgment spans at least the full nominal reach (%.3f)" % bounce.size.x)
		if frames == 102:
			# 피드백29-7: 표시 알파는 마지막 0.9초 동안 서서히 꺼진다(1700ms: 남은 200ms / 900).
			var expected_alpha := float(Nimbus.WAVE_HOLD_MSEC + Nimbus.WAVE_FADE_MSEC - 1700) / float(Nimbus.WAVE_VISUAL_FADE_MSEC)
			_check(is_equal_approx(float(state.get_actor_draw_context()["smoke_puffs"][0]["alpha"]), expected_alpha), 24, "wave fade102 alpha=%s expected=%s" % [state.get_actor_draw_context()["smoke_puffs"][0]["alpha"], expected_alpha])
	landed = _nr7_land()
	state.finalize_position(landed + 250, pos)
	var context := {"selected_character_type": "smasher", "player_pos": pos, "player_paddle_size": Vector2(155, 50),
		"player_collision_cooldown": 0.0, "gauge_charge_per_hit": 50.0, "gauge_max": 500.0, "ball_size": 28.0, "hitbox_padding": 0.0}
	context = BallUpdate.new()._build_frame_context(context, deps)
	var overlap: Dictionary = Detector.new().check_paddles(Vector2(380, 710), Vector2(0, 12), 28.0, context)
	_check(overlap.get("warp_gate_afterimage_source") == "nimbus_wave", 25, "wave owns paddle overlap source=%s" % overlap.get("warp_gate_afterimage_source"))
	var mixed := BallUpdate.new()._build_frame_context({"warp_gate_afterimage_rects": [{"id": 99, "source": "warp_gate", "rect": Rect2(0, 600, 100, 50)}]}, deps)
	var wave_entry_count: int = state.get_ball_collision_context().get("warp_gate_afterimage_rects", []).size()
	var mixed_tail_is_wave := true
	for mixed_index in range(1, mixed["warp_gate_afterimage_rects"].size()):
		mixed_tail_is_wave = mixed_tail_is_wave and mixed["warp_gate_afterimage_rects"][mixed_index]["source"] == "nimbus_wave"
	_check(wave_entry_count >= 1 and mixed["warp_gate_afterimage_rects"].size() == 1 + wave_entry_count and mixed["warp_gate_afterimage_rects"][0]["source"] == "warp_gate" and mixed_tail_is_wave, 25, "IDLE production frame preserves Warp Gate plus wave segment entries=%s (wave=%s)" % [mixed["warp_gate_afterimage_rects"].size(), wave_entry_count])
	# 코덱스 리뷰 P2(2026-09-18/19): 250ms 의 판정은 보이는 구름 끝까지다(앞선 ±314px, 부푼 조각은 그보다 안쪽). ±300px 의 공은 아직 밖.
	for x in [80.0, 680.0]:
		var outside: Dictionary = Detector.new().check_paddles(Vector2(x, 710), Vector2(0, 12), 28.0, context)
		_check(outside.is_empty(), 25, "wave outside center_delta=%s hit=%s" % [x - 380.0, outside])
	var ball := Vector2(480, 710)
	var collision: Dictionary = Detector.new().check_paddles(ball, Vector2(0, 12), 28.0, context)
	collision["is_player"] = true
	deps["paddle_bounce_controller"] = PaddleBounce.new()
	deps["paddle_bounce_state"] = BounceState.new()
	deps["combo_state"] = Combo.new()
	var gold := WaveGold.new()
	deps["runtime_perk_state"] = gold
	var baseline := {"ball_pos": ball, "ball_vel": Vector2(0, 12), "special_gauge": 100.0, "ball_impact_boost": 1.0, "runtime_perk_gold": 123}
	var scene := baseline.duplicate()
	var ordinary := collision.duplicate()
	ordinary["warp_gate_afterimage_source"] = "warp_gate"
	seed(72325)
	Processor.new()._process_paddle(ordinary, baseline, context, deps, {})
	var prior_gold := gold.calls
	deps["paddle_bounce_state"] = BounceState.new()
	deps["combo_state"] = Combo.new()
	seed(72325)
	Processor.new()._process_paddle(collision, scene, context, deps, {})
	_check(bool(collision.get("warp_gate_afterimage_hit", false)) and collision.get("warp_gate_afterimage_source") == "nimbus_wave" and scene["ball_vel"].y < 0.0 and scene["ball_vel"].is_equal_approx(baseline["ball_vel"]), 25,
		"wave reflect source=%s vy=%s speed=%s normal=%s ratio=%.3f" % [collision.get("warp_gate_afterimage_source"), scene["ball_vel"].y, scene["ball_vel"].length(), baseline["ball_vel"].length(), scene["ball_vel"].length() / baseline["ball_vel"].length()])
	_check(scene["special_gauge"] == 100.0 and gold.calls == prior_gold and scene.get("runtime_perk_gold") == 123, 25,
		"wave rewards gauge=%s gold_calls=%s -> %s gold_result=%s" % [scene["special_gauge"], prior_gold, gold.calls, scene.get("runtime_perk_gold")])
	context.erase("warp_gate_afterimage_rects")
	context = BallUpdate.new()._build_frame_context(context, deps)
	var second: Dictionary = Detector.new().check_paddles(ball, Vector2(0, 12), 28.0, context)
	_check(second.is_empty() and not state.consume_wave_hit() and state.get_actor_draw_context()["smoke_puffs"].size() == 1, 25,
		"wave second_hit=%s draw_persists=%s" % [second, state.get_actor_draw_context()["smoke_puffs"].size()])


func _test_glide_dash() -> void:
	_nr7_fly()
	_nr7_direction_pair("right_pressed")
	_check(pos.x == 137.5 and deps["dash_state"].token_state.dash_tokens == 0, 27, "glide first_step=%s token=%s speed=%s" % [pos.x - 100.0, deps["dash_state"].token_state.dash_tokens, state._glide_speed])
	for frame in range(9):
		_controller_tick({"left_pressed": true, "direction": -1.0, "up_pressed": true}, 6.0)
	# 피드백27(2026-09-16): 비행 활공 초속 = 얼음 활주 25 × 1.5 = 37.5, 감쇠 동일 → 거리도 1.5배.
	var expected := 37.5 * (1.0 - pow(0.96, 10.0)) / 0.04
	_check(absf(pos.x - 100.0 - expected) < 1.0 and is_equal_approx(state._glide_speed, 37.5 * pow(0.96, 10.0)) and state.offset_y == 211.0, 27,
		"glide curve10 dx=%.6f expected=%.6f speed=%.6f offset=%s opposite_input_ignored" % [pos.x - 100.0, expected, state._glide_speed, state.offset_y])
	state.finalize_position(Time.get_ticks_msec() + 130, pos)
	_check(state.afterimage.get_sample_count() > 0, 27, "glide trail_samples=%s" % state.afterimage.get_sample_count())
	_nr7_fly()
	deps["dash_state"].token_state.dash_tokens = 0
	_nr7_direction_pair("right_pressed")
	_check(pos.x == 100.0 and state._glide_speed == 0.0, 27, "glide empty_token x=%s speed=%s" % [pos.x, state._glide_speed])
	_nr7_fly()
	_step({"left_pressed": true})
	_step()
	now += 166
	_step({"right_pressed": true})
	_check(state._glide_speed == 0.0 and deps["dash_state"].token_state.dash_tokens == 1, 27, "glide A-D rejects token=%s" % deps["dash_state"].token_state.dash_tokens)
	_nr7_fly()
	_nr7_direction_pair("right_pressed", 181)
	_check(state._glide_speed == 0.0, 27, "glide 181ms rejects speed=%s" % state._glide_speed)
	_nr7_fly(175, 595)
	_nr7_direction_pair("right_pressed")
	_check(pos.x == 605.0 and state._glide_speed == 0.0, 27, "glide wall x=%s speed=%s" % [pos.x, state._glide_speed])
	_nr7_fly()
	controls["fps_scale"] = 0.5
	_nr7_direction_pair("right_pressed")
	_check(pos.x == 118.75 and is_equal_approx(state._glide_speed, 37.5 * sqrt(0.96)), 27, "glide half_frame dx=%s speed=%s" % [pos.x - 100.0, state._glide_speed])
	controls["fps_scale"] = 1.0
	controls["play_right"] = 5000.0
	_step({}, 96)
	_check(state._glide_speed == 0.0 and pos.x < 1100.0, 27, "glide natural expiry speed=%s x=%s" % [state._glide_speed, pos.x])
	controls["play_right"] = 760.0
	_nr7_fly()
	state.force_land()
	pos.y = 700.0
	_nr7_direction_pair("right_pressed")
	_check(state.state == Nimbus.Phase.IDLE and pos.x == 100.0 and deps["dash_state"].token_state.dash_tokens == 1 and not deps["dash_state"].is_active(), 27, "glide ground inactive token=%s" % deps["dash_state"].token_state.dash_tokens)
	for lock in ["nimbus_land_lock", "nimbus_hold_lock", "mouse_left_pressed"]:
		_nr7_fly()
		_step({"right_pressed": true})
		if lock == "mouse_left_pressed":
			_step({"mouse_left_pressed": true})
		else:
			controls[lock] = true
			_step()
			controls.erase(lock)
		_step({"right_pressed": true})
		_check(state._glide_speed == 0.0 and deps["dash_state"].token_state.dash_tokens == 1, 27, "glide buffered tap discarded lock=%s" % lock)
	_nr7_fly()
	_nr7_direction_pair("left_pressed", 180)
	_check(pos.x == 62.5 and state._glide_dir == -1.0, 27, "glide left180 x=%s dir=%s" % [pos.x, state._glide_dir])
	_tap_pair()
	_check(state.state == Nimbus.Phase.IDLE and pos == Vector2(302.5, 700) and state._glide_speed == 0.0, 26, "glide mystic phase=%s pos=%s glide=%s" % [state.state, pos, state._glide_speed])
	seed(72728)
	var random_expected := randi()
	seed(72728)
	_nr7_fly()
	_nr7_direction_pair("right_pressed")
	_tap_pair()
	state.get_actor_draw_context()
	state.get_ball_collision_context()
	var random_actual := randi()
	_check(random_actual == random_expected, 28, "glide/wave RNG actual=%s expected=%s" % [random_actual, random_expected])


func _test_landing_cooldown_and_locale() -> void:
	_nr7_fly(350.0)
	gauge = 0.0
	state.flight_remaining_seconds = 1.0 / 60.0
	_step({}, 36)
	_check(state.state == Nimbus.Phase.IDLE and skills.get_cooldown_total_seconds("nimbus_ride") == 30.0, 28, "duration expiry land cooldown=%s phase=%s" % [skills.get_cooldown_total_seconds("nimbus_ride"), state.state])
	for language in Locale.SUPPORTED_LANGUAGES:
		Locale.set_test_locale_override(language)
		var data: Dictionary = Config.new().get_skill_data("nimbus_ride")
		var description := str(data["description"])
		var detail := str(Catalog.new().get_perk_data("unlock_nimbus_ride")["detail"])
		var cooldown_text := "%s: %s%s" % [Locale.translate_text("쿨타임"), Tooltip.new()._format_number(data["cooldown"]), Locale.translate_text("초")]
		_check(description.contains("S") and description.contains("A/D") and detail.contains("30") and data["cooldown"] == 30.0 and cooldown_text.contains("30"), 28,
			"locale=%s landing/glide copy=%s/%s tooltip=%s" % [language, description.contains("A/D"), detail.contains("30"), cooldown_text])
		for label in ["12초 · 기력 150", "더블탭 도술 착지", "더블탭 활공", "활주 1회", "구름 파동 · 흩어질 때까지 반사"]:
			_check(language == "ko" or Locale.translate_text(label) != label, 28, "locale=%s control_row=%s" % [language, Locale.translate_text(label)])
	Locale.set_test_locale_override("")


# 피드백26-2(2026-09-16): 비행 중 기존 초식은 전부 봉인. 옛 "허공환영 차지가 고도를 붙든다(void_hold)" 계약은 폐기 —
# 비행 중 S+좌클릭 패들 접촉은 허공환영을 주장/발동하지 못하고 기력도 그대로, 고도 조작은 계속 된다.
func _test_void_hold_lock() -> void:
	for altitude in [350.0, 175.0]:
		_fresh()
		pos.y = 700.0 - altitude
		state.apply_snapshot({"state": Nimbus.Phase.FLY, "offset_y": altitude}, pos, Vector2(155, 50))
		_controller_tick({"down_pressed": true})
		state.offset_y = altitude
		pos.y = 700.0 - altitude
		var void_state := Void.new()
		deps["smasher_void_phantom_state"] = void_state
		var reader := Reader.new()
		reader.snapshot = {"down_pressed": true, "action_pressed": true, "mouse_left_pressed": true}
		deps["input_reader"] = reader
		var context := {"current_msec": Time.get_ticks_msec(), "special_gauge": gauge,
			"ball_active": true, "waiting_for_serve": false, "selected_character_type": "smasher",
			"player_pos": pos, "player_paddle_size": Vector2(155, 50), "ball_size": 28.0,
			"ball_pos": pos + Vector2(77.5, -28.0)}
		_check(not void_state.is_contact_claimed(context, deps), 22, "airborne S+mouse contact is NOT claimed by void phantom (sealed) altitude=%s" % altitude)
		var before := gauge
		var scene: Dictionary = void_state.try_launch_on_player_hit(Vector2(5, -16), context, deps)
		gauge = float(scene.get("special_gauge", gauge))
		_check(not bool(scene.get("launched", false)) and not void_state.is_charging() and gauge == before, 22,
			"void phantom sealed in flight launched=%s charging=%s gauge=%s" % [scene.get("launched", false), void_state.is_charging(), gauge])
		_controller_tick({"up_pressed": true})
		var expected := minf(350.0, altitude + 4.0)
		_check(state.is_flying() and state.offset_y == expected and pos.y == 700.0 - expected, 22,
			"flight altitude control continues after the sealed contact altitude=%s offset=%s expected=%s" % [altitude, state.offset_y, expected])


func _test_airborne_gauge_gain() -> void:
	for phase in [Nimbus.Phase.IDLE, Nimbus.Phase.LAUNCH, Nimbus.Phase.FLY, Nimbus.Phase.LAND]:
		_fresh()
		var altitude := 0.0 if phase == Nimbus.Phase.IDLE else 350.0
		pos.y = 700.0 - altitude
		state.apply_snapshot({"state": phase, "offset_y": altitude}, pos, Vector2(155, 50))
		var context := {"selected_character_type": "smasher", "player_pos": pos, "player_paddle_size": Vector2(155, 50),
			"player_collision_cooldown": 0.0, "gauge_charge_per_hit": 50.0, "gauge_max": 500.0, "ball_size": 28.0}
		var ball_center := pos + Vector2(77.5, 0.0)
		var collision: Dictionary = Detector.new().check_paddles(ball_center, Vector2(0, 12), 28.0, context)
		var scene := {"ball_pos": ball_center, "ball_vel": Vector2(0, 12), "special_gauge": 100.0, "ball_impact_boost": 1.0}
		deps["paddle_bounce_controller"] = PaddleBounce.new()
		deps["paddle_bounce_state"] = BounceState.new()
		deps["combo_state"] = Combo.new()
		collision["is_player"] = true
		Processor.new()._process_paddle(collision, scene, context, deps, {})
		var expected := 150.0
		_check(collision.get("event") == "player_paddle" and scene["special_gauge"] == expected and deps["combo_state"].get_combo_count() == 1 and scene["ball_vel"].y < 0.0, 21,
			"gauge contact phase=%s event=%s before=100 after=%s combo=%s vy=%s" % [phase, collision.get("event"), scene["special_gauge"], deps["combo_state"].get_combo_count(), scene["ball_vel"].y])
	var router := BounceRouter.new()
	var dash_block := DashBlock.new()
	for recovering in [false, true]:
		dash_block.recovering = recovering
		var blocked := router.register_player_hit(pos, 0.0, false, false, 100.0,
			{"gauge_charge_per_hit": 50.0, "gauge_max": 500.0},
			{"smasher_nimbus_ride_state": state, "dash_state": dash_block})
		_check(blocked == 100.0, 29, "dash/recovery gate retained recovering=%s gauge=%s" % [recovering, blocked])
	_check(router.register_player_hit(pos, 0.0, false, false, 100.0, {"gauge_charge_per_hit": 50.0, "gauge_max": 500.0}, {}) == 150.0, 21, "missing Nimbus owner permits normal gain")
	deps["active_item_runtime"] = AipillControl.new()
	var drained: float = router.register_player_hit(pos, 0.0, false, false, 100.0, {}, deps)
	_check(drained == 97.0 and deps["combo_state"].get_combo_count() == 2, 21, "aipill guard drain=%s combo=%s" % [drained, deps["combo_state"].get_combo_count()])


func _test_nr8_duration_and_cost() -> void:
	# Actual controller input and shared result channel must charge exactly once.
	for initial in [149.0, 150.0, 500.0]:
		_fresh()
		gauge = initial
		_controller_tick({"down_pressed": true})
		_controller_tick()
		var result := _controller_tick({"down_pressed": true})
		var accepted: bool = initial >= 150.0
		_check(state.is_airborne() == accepted and gauge == (initial - 150.0 if accepted else initial)
			and bool(result.get("activated", false)) == accepted, 29,
			"controller initial=%s gauge=%s accepted=%s result=%s" % [initial, gauge, accepted, result])
		_controller_tick({"down_pressed": true})
		_check(gauge == (initial - 150.0 if accepted else initial), 29, "held input never double-charges gauge=%s" % gauge)
	_check(Config.new().get_skill_cost("nimbus_ride") == 150.0 and Nimbus.MIN_GAUGE == 150.0, 29, "catalog and minimum cost=150")
	for scale in [0.5, 1.0, 2.0]:
		_fresh()
		gauge = 150.0
		_tap_pair()
		_check(gauge == 0.0 and state.get_flight_remaining_seconds() == 12.0, 30, "launch starts at12 gauge=0")
		var tick_config := controls.duplicate()
		tick_config["fps_scale"] = scale
		var ticks := int(720.0 / scale)
		for frame in range(ticks - 1):
			var result: Dictionary = state.update_input({}, now + frame, gauge, pos, tick_config, deps)
			pos = result["player_pos"]
			gauge = result["special_gauge"]
		_check(state.is_flying() and gauge == 0.0 and is_equal_approx(state.get_flight_remaining_seconds(), scale / 60.0), 30,
			"before12 scale=%s phase=%s remaining=%s gauge=%s" % [scale, state.state, state.get_flight_remaining_seconds(), gauge])
		var saved: Dictionary = state.get_snapshot()
		var restored := Nimbus.new()
		restored.apply_snapshot(saved, pos, Vector2(155, 50))
		_check(restored.get_snapshot() == saved, 30, "snapshot retains remaining duration")
		state.update_input({}, now + ticks, gauge, pos, tick_config, deps)
		_check(state.state == Nimbus.Phase.LAND and state.get_flight_remaining_seconds() == 0.0, 30,
			"at12 autoLAND scale=%s phase=%s remaining=%s" % [scale, state.state, state.get_flight_remaining_seconds()])
	_fresh()
	_fly()
	var remaining: float = state.get_flight_remaining_seconds()
	var paused := controls.duplicate()
	paused["fps_scale"] = 0.0
	state.update_input({}, now + 60000, gauge, pos, paused, deps)
	_check(state.get_flight_remaining_seconds() == remaining, 30, "paused simulation retains timer despite wall clock")
	for lock in ["nimbus_hold_lock", "nimbus_land_lock"]:
		_nr7_fly()
		state.flight_remaining_seconds = 1.0 / 60.0
		var held := controls.duplicate()
		held[lock] = true
		state.update_input({}, now, gauge, pos, held, deps)
		_check(state.state == Nimbus.Phase.LAND and state.get_flight_remaining_seconds() == 0.0, 30, "lock expiry=%s" % lock)
	state.reset_round()
	_check(state.get_snapshot()["flight_remaining_seconds"] == 0.0, 30, "reset clears timer")


# 사용자 2026-09-25 "대쉬 직후 통제불능 상태일 때도 즉시": 실제 컨트롤러로 활주 → 경직(후딜) 중 S S 로 뜨고, 경직은 이륙 프레임에
# 끊겨 비행 내내·착지 뒤에도 되살아나지 않는다. 반례: 활주 도중(active)의 S S 는 여전히 뜨지 않는다(S+방향 연속 활주를 가로채지 않게).
func _ground_dash_to(phase: String) -> RefCounted:
	_fresh()
	var dash := Dash.new()
	dash.reset_full(1)
	deps["dash_state"] = dash
	deps["movement_state"] = Movement.new()
	_controller_tick({"down_pressed": true, "right_pressed": true, "direction": 1.0})
	for frame in range(90):
		if (phase == "active" and dash.is_active()) or (phase == "recovering" and dash.is_recovering()):
			break
		_controller_tick()
	return dash


func _test_launch_from_dash_recovery() -> void:
	var dash := _ground_dash_to("recovering")
	var recovering_before: bool = dash.is_recovering()
	var before := gauge
	_controller_tick({"down_pressed": true})
	_controller_tick()
	_controller_tick({"down_pressed": true})
	_check(recovering_before and state.is_airborne() and not dash.is_recovering() and is_equal_approx(gauge, before - 150.0), 31,
		"S S during dash recovery launches recovering_before=%s phase=%s recovering_after=%s gauge=%s->%s" % [recovering_before, state.state, dash.is_recovering(), before, gauge])
	for frame in range(60):
		_controller_tick()
	_check(state.is_flying() and not dash.is_recovering() and not dash.is_active(), 31, "recovery stays cut through the launch phase=%s recovering=%s" % [state.state, dash.is_recovering()])
	var active_dash := _ground_dash_to("active")
	var active_before: bool = active_dash.is_active()
	var gauge_before := gauge
	_controller_tick({"down_pressed": true})
	_controller_tick()
	_controller_tick({"down_pressed": true})
	_check(active_before and not state.is_airborne() and gauge == gauge_before, 31,
		"S S while the dash itself is moving does not launch active_before=%s phase=%s gauge=%s" % [active_before, state.state, gauge])


# 사용자 2026-09-25 "공이 닿은 곳만 흩어지고, 완전히 사라지지 않는 한 계속 반사": 실제 검출기 → 볼 경로 처리로 장막을 거듭 맞힌다.
# 맞을 때마다 그 둘레 조각만 흩어지고(흩어진 조각은 판정에서 빠진다) 남은 곳은 계속 받아치며, 앞 겹이 다 흩어지면 판정이 끝난다.
func _test_wave_multi_hit_until_scattered() -> void:
	var landed := _nr7_land()
	state.finalize_position(landed + 600, pos)
	deps["paddle_bounce_controller"] = PaddleBounce.new()
	deps["paddle_bounce_state"] = BounceState.new()
	deps["combo_state"] = Combo.new()
	var base_context := {"selected_character_type": "smasher", "player_pos": pos, "player_paddle_size": Vector2(155, 50),
		"player_collision_cooldown": 0.0, "gauge_charge_per_hit": 50.0, "gauge_max": 500.0, "ball_size": 28.0, "hitbox_padding": 0.0}
	var full_count: int = state.get_ball_collision_context().get("warp_gate_afterimage_rects", []).size()
	var hits := 0
	var reflected_all := true
	var shrinking := true
	var consumed_still_judged := false
	var previous_count := full_count
	for attempt in range(80):
		var rects: Array = state.get_ball_collision_context().get("warp_gate_afterimage_rects", [])
		if rects.is_empty():
			break
		var ball: Vector2 = Rect2(rects[rects.size() >> 1]["rect"]).get_center()
		var context: Dictionary = BallUpdate.new()._build_frame_context(base_context.duplicate(), deps)
		var collision: Dictionary = Detector.new().check_paddles(ball, Vector2(0, 12), 28.0, context)
		if collision.get("warp_gate_afterimage_source") != "nimbus_wave":
			break
		collision["is_player"] = true
		var scene := {"ball_pos": ball, "ball_vel": Vector2(0, 12), "special_gauge": 100.0, "ball_impact_boost": 1.0}
		Processor.new()._process_paddle(collision, scene, context, deps, {})
		hits += 1
		reflected_all = reflected_all and scene["ball_vel"].y < 0.0 and scene["special_gauge"] == 100.0
		var count: int = state.get_ball_collision_context().get("warp_gate_afterimage_rects", []).size()
		shrinking = shrinking and count < previous_count
		previous_count = count
		# 표시 = 판정: 흩어진 조각의 키는 판정 항목에 다시 나오지 않는다.
		var marks: Dictionary = state.get_actor_draw_context()["smoke_puffs"][0].get("consumed", {})
		for entry in state.get_ball_collision_context().get("warp_gate_afterimage_rects", []):
			consumed_still_judged = consumed_still_judged or marks.has(int(entry["id"]))
	var draw_puffs: Array = state.get_actor_draw_context()["smoke_puffs"]
	var consumed: Dictionary = draw_puffs[0].get("consumed", {}) if not draw_puffs.is_empty() else {}
	var front_total: int = Nimbus.WaveGeometry.front_puff_count(state._wave_full_half_width())
	_check(full_count > 10 and hits >= 4 and reflected_all and shrinking and not consumed_still_judged, 32,
		"wave keeps returning while pieces remain full_segments=%s hits=%s reflected_no_reward=%s shrinking=%s consumed_still_judged=%s" % [full_count, hits, reflected_all, shrinking, consumed_still_judged])
	_check(not state._wave_hit_available and state.get_ball_collision_context().get("warp_gate_afterimage_rects", []).is_empty()
		and not draw_puffs.is_empty() and consumed.size() == front_total * 2 and hits < front_total, 32,
		"fully scattered wave stops returning but still draws its scatter hits=%s consumed=%s/%s draw=%s" % [hits, consumed.size(), front_total * 2, draw_puffs.size()])
	_check(not state.consume_wave_hit(Nimbus.WaveGeometry.puff_key(0, 1), Vector2(380, 710)), 32, "a scattered piece cannot be consumed twice")
	state.reset_round()
	_check(state.get_wave_consumed_count() == 0, 32, "round reset clears the scattered-piece marks")


# 사용자 2026-09-25 "근두운활주 궤적 구름을 더 촘촘하게": 활주 프레임은 이동 거리 GLIDE_TRAIL_SPACING_PX 마다 샘플을 깐다.
# 반례 기준: 평소 간격(120ms·상한 4)이면 같은 활주에 3~4개뿐이다. 활주가 끝난 뒤 평소 샘플이 촘촘한 꼬리를 잘라내지 않는다.
func _test_glide_dense_trail() -> void:
	_nr7_fly(175.0, 100.0)
	_nr7_direction_pair("right_pressed")
	var frames := 0
	while state._glide_speed > 0.0 and frames < 60:
		_step()
		frames += 1
	var samples: Array = state.get_actor_draw_context()["trail_samples"]
	var max_gap := 0.0
	for index in range(1, samples.size()):
		max_gap = maxf(max_gap, absf(Vector2(samples[index]["player_pos"]).x - Vector2(samples[index - 1]["player_pos"]).x))
	var glide_count := samples.size()
	var glide_last_id := -1
	for sample in samples:
		glide_last_id = maxi(glide_last_id, int(sample["id"]))
	_check(pos.x == 605.0 and glide_count >= 12 and glide_count <= Nimbus.GLIDE_TRAIL_MAX_SAMPLES and max_gap <= Nimbus.GLIDE_TRAIL_SPACING_PX + 0.01, 33,
		"glide trail is dense x=%s frames=%s samples=%s max_gap=%.2f spacing=%s" % [pos.x, frames, glide_count, max_gap, Nimbus.GLIDE_TRAIL_SPACING_PX])
	# 활주가 끝난 뒤 천천히 움직여 평소 간격 샘플이 실제로 하나 깔릴 때까지 진행한다(깔리기 전에 재면 공허하다).
	var normal_appended := false
	for frame in range(20):
		pos.x -= 2.0
		_step()
		for sample in state.get_actor_draw_context()["trail_samples"]:
			normal_appended = normal_appended or int(sample["id"]) > glide_last_id
		if normal_appended:
			break
	var after_count: int = state.get_actor_draw_context()["trail_samples"].size()
	_check(normal_appended and after_count > glide_count and after_count > 4, 33, "a normal-cadence sample after the glide keeps the dense tail appended=%s samples=%s -> %s" % [normal_appended, glide_count, after_count])
