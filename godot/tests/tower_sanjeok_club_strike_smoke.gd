extends SceneTree

const State := preload("res://scripts/tower_ascent/tower_sanjeok_combat_state.gd")
const Identity := preload("res://scripts/tower_ascent/tower_sanjeok_combat_identity.gd")
const BallDeps := preload("res://scripts/ball/ball_dependency_context.gd")
const EffectsDeps := preload("res://scripts/core/battle_update_effects_deps_builder.gd")
const Effects := preload("res://scripts/effects/battle_effects_update_controller.gd")
const DrawDeps := preload("res://scripts/core/battle_draw_scene_context.gd")
const Bounce := preload("res://scripts/ball/paddle_bounce_controller.gd")
const BounceState := preload("res://scripts/ball/paddle_bounce_state.gd")
const Physics := preload("res://scripts/ball/ball_physics.gd")
const Motion := preload("res://scripts/ball/ball_frame_motion_controller.gd")
const MotionEvents := preload("res://scripts/ball/ball_motion_event_processor.gd")
const Hud := preload("res://scripts/tower_ascent/tower_sanjeok_skill_hud_renderer.gd")
const BallUpdate := preload("res://scripts/ball/ball_update_controller.gd")
const BossAi := preload("res://scripts/ai/boss_ai_state.gd")
const AiContext := preload("res://scripts/core/battle_update_boss_ai_context_builder.gd")
const Stepper := preload("res://scripts/ball/ball_motion_stepper.gd")

var failures: Array[String] = []
var assertions := 0

class IncomingBaselineState:
	extends State
	func register_boss_hit(velocity: Vector2, context: Dictionary, deps: Dictionary = {}, incoming_effective_speed: float = 0.0, _ordinary_return_speed: float = 0.0) -> Vector2:
		return super.register_boss_hit(velocity, context, deps, incoming_effective_speed, incoming_effective_speed)

class BarrierStepper:
	extends RefCounted
	var event := "none"
	func step(position: Vector2, _displacement: Vector2, _velocity: Vector2, _context: Dictionary) -> Dictionary:
		return {"event": event, "ball_pos": position}

class Flow:
	extends RefCounted
	var encounter_id := ""
	func get_event_combat_encounter() -> Dictionary:
		return {"encounter_id": encounter_id} if not encounter_id.is_empty() else {}

class Registry:
	extends RefCounted
	var flow := Flow.new()
	var sanjeok := State.new()
	var podo := preload("res://scripts/stages/stage1/stage1_pododaejang_boss_skill_cooldown_state.gd").new()
	var instances := {}
	func _init() -> void:
		instances = {"tower_ascent_flow_owner": flow, "tower_sanjeok_combat_state": sanjeok,
			"stage1_pododaejang_boss_skill_cooldown_state": podo,
			"stage1_pododaejang_arrest_rope_skill_state": preload("res://scripts/stages/stage1/stage1_pododaejang_arrest_rope_skill_state.gd").new(),
			"stage1_pododaejang_patrol_guards_skill_state": preload("res://scripts/stages/stage1/stage1_pododaejang_patrol_guards_skill_state.gd").new()}
	func get_instance(key: String) -> Object: return instances.get(key)
	func get_cached_instance(key: String) -> Object: return instances.get(key)

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var registry := Registry.new()
	var ball_builder := BallDeps.new()
	var effects_builder := EffectsDeps.new()
	var context := {"current_stage": 1, "stage1_boss_variant": "podo", "selected_character_type": "smasher",
		"ball_active": true, "ball_pos": Vector2(380, 300), "ball_vel": Vector2(0, -20),
		"boss_pos": Vector2(330, 25), "boss_hitbox_height": 20.0, "ball_size": 10.0,
		"max_ball_speed": 26.0, "impact_boost_max_ball_speed": 26.0, "min_ball_speed": 3.0,
		"ball_impact_boost": 1.0, "max_bounce_angle": 60.0, "boss_paddle_width": 100.0}
	_expect(ball_builder.build_update_deps(registry, context).has("stage1_pododaejang_boss_skill_cooldown_state"), "ordinary Podo ball route")
	_expect(effects_builder.build_deps(registry, 1, "smasher", "podo").has("stage1_pododaejang_boss_skill_cooldown_state"), "ordinary Podo effects route")
	registry.flow.encounter_id = "sanjeok"
	var ball_deps := ball_builder.build_update_deps(registry, context)
	var effect_deps := effects_builder.build_deps(registry, 1, "smasher", "podo")
	for routed: Dictionary in [ball_deps, effect_deps, ball_builder.build_round_deps(registry, context), DrawDeps.new().build_scene_deps(registry, null, null, context), ball_builder.build_update_deps(registry), ball_builder.build_round_deps(registry), DrawDeps.new().build_scene_deps(registry, null, null)]:
		_expect(routed.get("tower_sanjeok_combat_state") == registry.sanjeok, "Sanjeok owner selected")
		for key in ["stage1_pododaejang_patrol_guards_skill_state", "stage1_pododaejang_arrest_rope_skill_state", "stage1_pododaejang_boss_skill_cooldown_state"]:
			_expect(not routed.has(key), "Podo skill disconnected: " + key)
	var sanjeok := registry.sanjeok
	var effects := Effects.new()
	effects.update(29.0, context, effect_deps)
	_expect(is_equal_approx(sanjeok.cooldown_remaining_frames, 60.0), "29 seconds is not ready")
	_expect(not sanjeok.preparing, "no early windup while charging")
	context["active_item_boss_skill_cooldown_paused"] = true
	effects.update(5.0, context, effect_deps)
	_expect(is_equal_approx(sanjeok.cooldown_remaining_frames, 60.0), "cooldown pause")
	context["active_item_boss_skill_cooldown_paused"] = false
	effects.update(1.0, context, effect_deps)
	_expect(sanjeok.cooldown_remaining_frames == 0.0 and sanjeok.preparing, "30 seconds arms upcoming hit and windup")
	_expect(sanjeok.get_draw_context().get("boss_hit_frame") == 0, "early raised club pose")
	context["ball_pos"] = Vector2(380, 155)
	effects.update(0.01, context, effect_deps)
	_expect(sanjeok.get_draw_context().get("boss_hit_frame") == 0, "no downswing before contact charge")
	_expect(registry.podo.get_progress("patrol_guards") == 0.0 and registry.podo.get_progress("arrest_rope") == 0.0, "Podo cooldowns never advance in Sanjeok")
	ball_deps["paddle_bounce_state"] = BounceState.new()
	ball_deps["ball_physics"] = Physics.new()
	if OS.get_environment("SANJEOK_SKILL_REVERSE") == "1": ball_deps.erase("tower_sanjeok_combat_state")
	var bounce := Bounce.new()
	context["ball_pos"] = Vector2(400, 55)
	context["ball_vel"] = Vector2(12, -16)
	context["ball_impact_boost"] = 1.2
	var shot := bounce.bounce(330, 100, false, context, ball_deps)
	var velocity: Vector2 = shot.get("ball_vel", Vector2.ZERO)
	_expect(velocity == Vector2.ZERO and sanjeok.is_holding_ball(), "production bounce captures ball instead of instant launch")
	if not sanjeok.is_holding_ball():
		for failure in failures: push_error(failure)
		quit(1)
		return
	_expect(is_equal_approx(float(shot.get("ball_impact_boost", 0)), 1.0), "no double impact acceleration")
	_expect(sanjeok.cooldown_remaining_frames == 1800.0, "hit starts 30 second cooldown")
	var frame := context.duplicate()
	frame.merge(shot, true)
	Motion.new().apply_ball_speed_limits(frame, ball_deps)
	_expect(frame["ball_vel"] == Vector2.ZERO, "minimum speed cannot eject captured ball")
	var held_position: Vector2 = frame["ball_pos"]
	var ball_update := BallUpdate.new()
	var ai := BossAi.new()
	ai.boss_dash_active = true
	ai.boss_dash_timer_frames = 15.0
	var ai_context := context.duplicate()
	AiContext.new()._merge_stage_context(ai_context, registry, 1)
	var ai_result := ai.update(1.0 / 60.0, Vector2(500, 25), 20.0, ai_context)
	_expect(ai_result["boss_pos"] == context["boss_pos"] and ai_result["boss_vel"] == 0.0 and not ai.boss_dash_active, "production AI routing pins boss and cancels dash")
	effects.update(0.5, frame, effect_deps)
	_expect(sanjeok.charge_remaining_frames == 60.0, "effects cannot advance ball-owned charge clock")
	frame["stopwatch_freeze_active"] = true
	ball_update.update(0.5, frame, ball_deps)
	_expect(sanjeok.charge_remaining_frames == 60.0, "global ball freeze pauses charge")
	frame["stopwatch_freeze_active"] = false
	for tick in 59:
		frame["ball_pos"] = Vector2(500, 400)
		frame["ball_vel"] = Vector2(30, 30)
		frame.merge(ball_update.update(1.0 / 60.0, frame, ball_deps)["snapshot"], true)
		_expect(frame["ball_pos"] == held_position and frame["ball_vel"] == Vector2.ZERO, "ball remains pinned before one second: %d" % tick)
	_expect(sanjeok.get_draw_context()["boss_hit_frame"] == 1 and sanjeok.restore_speed == 0.0, "raised pose and no boost until release")
	frame.merge(ball_update.update(1.0 / 60.0, frame, ball_deps)["snapshot"], true)
	_expect(frame["ball_pos"] == held_position and (frame["ball_vel"] as Vector2).is_equal_approx(Vector2(0, 39.75)), "one-second boundary releases ordinary 26.5 -> vertical 39.75")
	_expect(not sanjeok.is_holding_ball() and sanjeok.get_draw_context()["boss_hit_frame"] == 3, "impact frame starts on release tick")
	Motion.new().apply_ball_speed_limits(frame, ball_deps)
	_expect(is_equal_approx((frame["ball_vel"] as Vector2).length(), 39.75), "overspeed survives production flight cap")
	frame["ball_pos"] = Vector2(400, 650)
	frame["player_y"] = 680.0
	var guarded := bounce.bounce(330, 100, true, frame, ball_deps)
	_expect(is_equal_approx((guarded["ball_vel"] as Vector2).length(), 24.0), "player guard restores original effective speed exactly")
	_expect(sanjeok.get_ball_speed_cap() == 0.0, "guard consumes boost cap")
	_expect(sanjeok.register_player_hit(Vector2(3, -4)) == Vector2(3, -4), "restore is single-use")
	for defense in State.DEFENSIVE_RETURNS:
		sanjeok.cooldown_remaining_frames = 0.0
		sanjeok.register_boss_hit(Vector2(0, 20), context)
		_release_charge(sanjeok, context)
		var defense_scene := {"ball_vel": Vector2(0, -30), "ball_impact_boost": 1.0}
		sanjeok.restore_defensive_return("wall", defense_scene)
		_expect(sanjeok.get_ball_speed_cap() > 0.0, "ordinary wall cannot consume strike")
		sanjeok.restore_defensive_return(defense, defense_scene)
		_expect(defense_scene["ball_vel"] == Vector2(0, -20) and sanjeok.get_ball_speed_cap() == 0.0, "defensive return clears strike: " + defense)
	sanjeok.cooldown_remaining_frames = 0.0
	sanjeok.register_boss_hit(Vector2(0, 20), context)
	var barrier_stepper := BarrierStepper.new()
	_release_charge(sanjeok, context)
	var barrier_scene := {"ball_pos": Vector2(380, 620), "ball_vel": Vector2(0, 30), "ball_impact_boost": 1.0}
	var barrier_deps := {"motion_stepper": barrier_stepper, "tower_sanjeok_combat_state": sanjeok}
	var motion_events := MotionEvents.new()
	motion_events.step_motion(barrier_scene, 1.0, context, barrier_deps, {})
	_expect(barrier_scene["ball_vel"] == Vector2(0, 30) and sanjeok.get_ball_speed_cap() == 30.0, "production no-collision flight retains boost")
	barrier_stepper.event = "holy_barrier"
	motion_events.step_motion(barrier_scene, 1.0, context, barrier_deps, {})
	_expect(barrier_scene["ball_vel"] == Vector2(0, -20) and sanjeok.get_ball_speed_cap() == 0.0, "production barrier dispatch reflects and restores speed")
	sanjeok.cooldown_remaining_frames = 0.0
	context["active_item_boss_stun_active"] = true
	_expect(sanjeok.register_boss_hit(Vector2(4, 10), context) == Vector2(4, 10), "stun blocks strike")
	context["active_item_boss_stun_active"] = false
	sanjeok.register_boss_hit(Vector2(0, 20), context)
	var interrupted := context.duplicate()
	interrupted["active_item_boss_stun_active"] = true
	var cancelled: Dictionary = ball_update.update(1.0 / 60.0, interrupted, {"tower_sanjeok_combat_state": sanjeok})["snapshot"]
	_expect(cancelled["ball_vel"] == Vector2(0, 20) and not sanjeok.is_holding_ball() and sanjeok.get_ball_speed_cap() == 0.0, "stun cancels charge into normal return without dead ball")
	sanjeok.cooldown_remaining_frames = 0.0
	sanjeok.register_boss_hit(Vector2(0, 20), context)
	sanjeok.reset_round()
	_expect(sanjeok.get_ball_speed_cap() == 0.0 and not sanjeok.preparing and sanjeok.recovery_remaining_frames == 0.0 and not sanjeok.is_holding_ball() and sanjeok.pending_restore_speed == 0.0 and not sanjeok.get_draw_context()["sanjeok_club_holding"], "round clears capture, energy and transient strike")
	_expect(sanjeok.cooldown_remaining_frames == 1800.0, "round retains cooldown")
	sanjeok.cooldown_remaining_frames = 123.0
	sanjeok.reset()
	_expect(sanjeok.cooldown_remaining_frames == 1800.0, "match reset starts fresh cooldown")
	for tick_rate in [30, 72, 120]:
		sanjeok.cooldown_remaining_frames = 0.0
		sanjeok.register_boss_hit(Vector2(0, 20), context)
		for tick in tick_rate - 1:
			ball_update.update(1.0 / float(tick_rate), context, {"tower_sanjeok_combat_state": sanjeok})
		_expect(sanjeok.is_holding_ball(), "no early release at %d Hz" % tick_rate)
		ball_update.update(1.0 / float(tick_rate), context, {"tower_sanjeok_combat_state": sanjeok})
		_expect(not sanjeok.is_holding_ball() and sanjeok.boosted_speed == 30.0, "one second release at %d Hz" % tick_rate)
		sanjeok.reset_round()
	for boundary in ["serve", "stage_exit"]:
		sanjeok.cooldown_remaining_frames = 0.0
		sanjeok.register_boss_hit(Vector2(0, 20), context)
		var cleanup_context := context.duplicate()
		if boundary == "serve": cleanup_context["ball_active"] = false
		else: cleanup_context["current_stage"] = 2
		sanjeok.update(1.0, cleanup_context)
		_expect(not sanjeok.is_holding_ball() and sanjeok.pending_restore_speed == 0.0, "capture cleared at " + boundary)
	var hud := Hud.new()
	hud.prewarm_assets()
	var hud_context := sanjeok.get_hud_context()
	var skill: Dictionary = hud_context["sanjeok_boss_skill_hud_skills"][0]
	_expect(skill["id"] == State.SKILL_ID and skill["cooldown_total"] == 30.0 and skill["trigger_type"] == "on_boss_hit", "one dedicated hit skill HUD")
	_expect(hud.call("_get_tooltip_info", skill).get("name") == "방망이강타", "dedicated tooltip")
	registry.flow.encounter_id = ""
	_expect(not ball_builder.build_update_deps(registry, context).has("tower_sanjeok_combat_state"), "same-stage cache reverses to Podo")
	_expect(not effects_builder.build_deps(registry, 1, "smasher", "podo").has("tower_sanjeok_combat_state"), "effects cache reverses to Podo")
	_expect(Identity.skill_variant(registry, 2, "podo") == "podo", "other stage unchanged")
	_verify_normal_return_baseline(context)
	var save_probe := OS.get_environment("SANJEOK_SAVE_COMPAT_PROBE_PATH")
	var invalid_owner_image := {"version": 1, "stage": 1, "character": "unknown", "guardian": {"fixture": true},
		"state": {"tower_sanjeok_combat_state": {"cooldown_remaining_frames": 1234.0}}}
	_expect(not preload("res://scripts/tower_ascent/tower_combat_owner_checkpoint.gd").validate(invalid_owner_image), "retired field cannot admit unsupported character")
	if not save_probe.is_empty():
		var codec := preload("res://scripts/tower_ascent/tower_ascent_run_save_codec.gd").new()
		var decoded: Dictionary = codec.decode(FileAccess.get_file_as_bytes(save_probe))
		_expect(bool(decoded.get("ok", false)), "read-only live-session save compatibility: " + str(decoded.get("reason", "ok")))
		print("sanjeok_save_compat_probe: ok=%s read_only=1" % decoded.get("ok", false))
	if failures.is_empty():
		print("tower_sanjeok_club_strike_smoke: ok assertions=%d disconnected=3 cooldown=30 vertical=1 boost=1.5 guard_restore=1 cache_reverse=2 charge_seconds=1 pinned_ball=1 pinned_boss=1 release_frame=3 cancel=1 baseline=ordinary_return" % assertions)
		quit(0)
	else:
		for failure in failures: push_error(failure)
		quit(1)

func _expect(ok: bool, message: String) -> void:
	assertions += 1
	if not ok: failures.append(message)


func _release_charge(state: Object, context: Dictionary) -> void:
	BallUpdate.new().update(1.0, context, {"tower_sanjeok_combat_state": state})


func _verify_normal_return_baseline(base_context: Dictionary) -> void:
	var comparisons: Array[Dictionary] = []
	for settings: Dictionary in [
		{"speed": 9.67657}, {"speed": 12.0}, {"speed": 20.0, "boost": 1.2},
		{"speed": 26.0, "cap": 36.0}, {"speed": 12.0, "unlimited": true},
	]:
		for hit_offset in [0.0, 0.88]:
			var context := base_context.duplicate()
			var incoming := float(settings["speed"]) * float(settings.get("boost", 1.0))
			context.merge({"ball_vel": Vector2(0, -float(settings["speed"])), "ball_pos": Vector2(380 + hit_offset * 50, 55),
				"ball_impact_boost": float(settings.get("boost", 1.0)), "max_ball_speed": float(settings.get("cap", 26.0)),
				"impact_boost_max_ball_speed": float(settings.get("cap", 26.0)), "speed_limit_disabled": bool(settings.get("unlimited", false)),
				"boss_collision_cooldown": 0.0, "player_collision_cooldown": 0.0}, true)
			var normal_deps := {"ball_physics": Physics.new(), "paddle_bounce_state": BounceState.new()}
			var ordinary := context.duplicate()
			seed(20260913)
			ordinary.merge(Bounce.new().bounce(330, 100, false, context, normal_deps), true)
			var normal_rng_next := randf()
			Motion.new().apply_ball_speed_limits(ordinary, normal_deps)
			var ordinary_speed := (ordinary["ball_vel"] as Vector2).length() * float(ordinary["ball_impact_boost"])
			var state: Object = IncomingBaselineState.new() if OS.get_environment("SANJEOK_BASELINE_REVERSE") == "1" else State.new()
			state.cooldown_remaining_frames = 0.0
			var deps := {"ball_physics": Physics.new(), "paddle_bounce_state": BounceState.new(), "motion_stepper": Stepper.new(), "tower_sanjeok_combat_state": state}
			var strong := context.duplicate()
			seed(20260913)
			strong.merge(Bounce.new().bounce(330, 100, false, context, deps), true)
			_expect(randf() == normal_rng_next, "measuring ordinary return must not consume RNG")
			_expect(is_equal_approx(state.normal_return_speed, ordinary_speed), "same input: capture capped ordinary return as baseline")
			var update := BallUpdate.new()
			strong.merge(update.update(1.0, strong, deps)["snapshot"], true)
			var launch_speed := (strong["ball_vel"] as Vector2).length() * float(strong["ball_impact_boost"])
			_expect(is_equal_approx(launch_speed, ordinary_speed * 1.5), "same input: skill must be exactly 50% faster than ordinary return")
			_expect(is_equal_approx(state.restore_speed, incoming), "defense restore keeps independent incoming speed")
			for tick in 3:
				var before: Vector2 = strong["ball_pos"]
				strong.merge(update.update(1.0 / 60.0, strong, deps)["snapshot"], true)
				var displacement: Vector2 = strong["ball_pos"] - before
				_expect(is_zero_approx(displacement.x) and is_equal_approx(displacement.y, ordinary_speed * 1.5), "production flight keeps ordinary-return boost through caps/decay")
			strong["ball_pos"] = Vector2(380, 650)
			strong["player_y"] = 680.0
			var guarded := Bounce.new().bounce(330, 100, true, strong, deps)
			_expect(is_equal_approx((guarded["ball_vel"] as Vector2).length(), incoming) and state.normal_return_speed == 0.0, "production guard restores incoming speed and clears baseline")
			state.reset_round()
			_expect(state.normal_return_speed == 0.0, "round boundary clears ordinary-return baseline")
			comparisons.append({"incoming": incoming, "hit_offset": hit_offset, "ordinary": ordinary_speed, "strike": launch_speed})
	print("sanjeok_ordinary_return_comparison: " + JSON.stringify(comparisons))
