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
const RoundFlow := preload("res://scripts/core/round_flow_state.gd")
const Feedback := preload("res://scripts/effects/battle_feedback_state.gd")
const BallEffects := preload("res://scripts/ball/ball_effects.gd")
const Stage1Actor := preload("res://scripts/stages/stage1/stage1_actor_renderer.gd")
const ClubTextures := preload("res://scripts/tower_ascent/tower_sanjeok_club_fx_textures.gd")
const ClubHost := preload("res://scripts/tower_ascent/tower_sanjeok_club_fx_host.gd")
const ClubRenderer := preload("res://scripts/tower_ascent/tower_sanjeok_club_renderer.gd")

var failures: Array[String] = []
var assertions := 0

# The real GameAudio surface (the bounce path also plays paddle cues through
# the same dependency) with only the two club cues recorded (GRT-048).
class AudioRecorder:
	extends "res://scripts/audio/game_audio.gd"
	var calls: Array[String] = []
	func play_sanjeok_club_swing() -> void: calls.append("swing")
	func play_sanjeok_club_crack() -> void: calls.append("crack")
	func count(cue: String) -> int: return calls.count(cue)

# RED counterproofs without touching production files: SANJEOK_CLUB_REVERSE
# swaps in these subclasses, each switching off exactly one contract.
const CLUB_REVERSE_ENV := "SANJEOK_CLUB_REVERSE"

class ReverseState:
	extends "res://scripts/tower_ascent/tower_sanjeok_combat_state.gd"
	var mode := ""
	func roll_charge_frames() -> float:
		if mode == "fixed_charge":
			return 60.0
		if mode == "global_rng":
			return randf_range(CHARGE_MIN_FRAMES, CHARGE_MAX_FRAMES)
		return super.roll_charge_frames()
	func _play_audio(deps: Dictionary, method: String) -> void:
		if mode == "no_swing_cue" and method == "play_sanjeok_club_swing":
			return
		super._play_audio(deps, method)
	func _publish_impact(velocity: Vector2, deps: Dictionary) -> void:
		if mode != "no_impact":
			super._publish_impact(velocity, deps)
	func is_swinging() -> bool:
		return false if mode == "no_swing_frame" else super.is_swinging()

class ReverseHost:
	extends "res://scripts/tower_ascent/tower_sanjeok_club_fx_host.gd"
	var mode := ""
	func _observe_impact(context: Dictionary, now: int) -> void:
		if mode == "no_adoption" and _seen_serial < 0:
			_seen_serial = 0
		if mode == "no_stale_guard" and _seen_serial >= 0:
			var serial := int(context.get("sanjeok_club_impact_serial", 0))
			if serial != _seen_serial:
				_seen_serial = serial
				_start_impact(context, serial, mini(int(context.get("sanjeok_club_impact_usec", now)), now))
				return
		super._observe_impact(context, now)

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
	if not _club_reverse().is_empty():
		registry.set("sanjeok", _new_state())
		registry.instances["tower_sanjeok_combat_state"] = registry.sanjeok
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
	# Release-impact owners on the production ball path (builder keys round_state/feedback/audio/ball_effects).
	var recorder := AudioRecorder.new()
	var round_state := RoundFlow.new()
	var feedback := Feedback.new()
	var ball_effects := BallEffects.new()
	ball_deps["audio"] = recorder
	ball_deps["round_state"] = round_state
	ball_deps["feedback"] = feedback
	ball_deps["ball_effects"] = ball_effects
	sanjeok.seed_charge_rng(20260927)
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
	var total := sanjeok.charge_total_frames
	_expect(total >= State.CHARGE_MIN_FRAMES and total <= State.CHARGE_MAX_FRAMES and sanjeok.charge_remaining_frames == total, "contact rolls a 0.7..2 s charge (%.2f frames)" % total)
	_expect(sanjeok.get_charge_progress() == 0.0 and is_equal_approx(float(sanjeok.get_draw_context()["sanjeok_club_charge_seconds"]), total / 60.0), "gauge starts empty with the rolled length")
	effects.update(0.5, frame, effect_deps)
	_expect(sanjeok.charge_remaining_frames == total, "effects cannot advance ball-owned charge clock")
	frame["stopwatch_freeze_active"] = true
	ball_update.update(0.5, frame, ball_deps)
	_expect(sanjeok.charge_remaining_frames == total, "global ball freeze pauses charge")
	frame["stopwatch_freeze_active"] = false
	var release_tick := int(ceil(total - 0.0001))
	var swing_seen_at := -1
	for tick in release_tick - 1:
		frame["ball_pos"] = Vector2(500, 400)
		frame["ball_vel"] = Vector2(30, 30)
		frame.merge(ball_update.update(1.0 / 60.0, frame, ball_deps)["snapshot"], true)
		_expect(frame["ball_pos"] == held_position and frame["ball_vel"] == Vector2.ZERO, "ball remains pinned through the rolled charge: %d" % tick)
		var hold_draw: Dictionary = sanjeok.get_draw_context()
		var swinging := sanjeok.charge_remaining_frames <= State.SWING_LEAD_FRAMES
		_expect(hold_draw["boss_hit_frame"] == (2 if swinging else 1), "raised pose, then swing frame in the last 0.1 s: %d" % tick)
		_expect(is_equal_approx(float(hold_draw["sanjeok_club_charge_progress"]), float(tick + 1) / total), "gauge fill tracks elapsed/total: %d" % tick)
		if swinging and swing_seen_at < 0:
			swing_seen_at = tick
		_expect(recorder.count("swing") == (1 if swinging else 0), "swing cue exactly once when the swing starts: %d" % tick)
	_expect(swing_seen_at >= 0 and recorder.count("crack") == 0 and sanjeok.restore_speed == 0.0, "swing seen, no crack and no boost before release")
	_expect(not round_state.get_hitstop_state().is_active(), "no hitstop during the charge")
	var serial_before := sanjeok.impact_serial
	frame.merge(ball_update.update(1.0 / 60.0, frame, ball_deps)["snapshot"], true)
	_expect(frame["ball_pos"] == held_position and (frame["ball_vel"] as Vector2).is_equal_approx(Vector2(0, 39.75)), "rolled boundary releases ordinary 26.5 -> vertical 39.75")
	_expect(not sanjeok.is_holding_ball() and sanjeok.get_draw_context()["boss_hit_frame"] == 3, "impact frame starts on release tick")
	_verify_release_impact(sanjeok, recorder, round_state, feedback, ball_effects, held_position, serial_before)
	_verify_gauge_burst(sanjeok, effects, frame, effect_deps)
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
	var cancel_audio := AudioRecorder.new()
	var cancel_round := RoundFlow.new()
	var cancel_serial := sanjeok.impact_serial
	var cancelled: Dictionary = ball_update.update(1.0 / 60.0, interrupted, {"tower_sanjeok_combat_state": sanjeok, "audio": cancel_audio, "round_state": cancel_round})["snapshot"]
	_expect(cancelled["ball_vel"] == Vector2(0, 20) and not sanjeok.is_holding_ball() and sanjeok.get_ball_speed_cap() == 0.0, "stun cancels charge into normal return without dead ball")
	_expect(cancel_audio.calls.is_empty() and not cancel_round.get_hitstop_state().is_active() and sanjeok.impact_serial == cancel_serial and sanjeok.get_gauge_burst() == -1.0, "cancelled charge never cracks, freezes or bursts")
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
		var needed := int(ceil(sanjeok.charge_total_frames / (60.0 / float(tick_rate)) - 0.0001))
		for tick in needed - 1:
			ball_update.update(1.0 / float(tick_rate), context, {"tower_sanjeok_combat_state": sanjeok})
		_expect(sanjeok.is_holding_ball(), "no early release at %d Hz" % tick_rate)
		ball_update.update(1.0 / float(tick_rate), context, {"tower_sanjeok_combat_state": sanjeok})
		_expect(not sanjeok.is_holding_ball() and sanjeok.boosted_speed == 30.0, "rolled release at %d Hz after %d ticks" % [tick_rate, needed])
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
	var tooltip: Dictionary = hud.call("_get_tooltip_info", skill)
	_expect(tooltip.get("name") == "방망이강타" and str(tooltip.get("description", "")).contains("0.7~2초") and str(tooltip.get("description", "")).contains("게이지"), "dedicated tooltip names the 0.7~2 s charge and the gauge")
	registry.flow.encounter_id = ""
	_expect(not ball_builder.build_update_deps(registry, context).has("tower_sanjeok_combat_state"), "same-stage cache reverses to Podo")
	_expect(not effects_builder.build_deps(registry, 1, "smasher", "podo").has("tower_sanjeok_combat_state"), "effects cache reverses to Podo")
	_expect(Identity.skill_variant(registry, 2, "podo") == "podo", "other stage unchanged")
	_verify_normal_return_baseline(context)
	_verify_charge_roll()
	_verify_presentation()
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
		print("tower_sanjeok_club_strike_smoke: ok assertions=%d disconnected=3 cooldown=30 vertical=1 boost=1.5 guard_restore=1 cache_reverse=2 charge_seconds=0.7..2 swing_frame=2 pinned_ball=1 pinned_boss=1 release_frame=3 hitstop=8 cancel=1 baseline=ordinary_return presentation=1" % assertions)
		quit(0)
	else:
		for failure in failures: push_error(failure)
		quit(1)

func _expect(ok: bool, message: String) -> void:
	assertions += 1
	if not ok: failures.append(message)


func _club_reverse() -> String:
	return OS.get_environment(CLUB_REVERSE_ENV)


func _new_state() -> Object:
	var mode := _club_reverse()
	if mode.is_empty():
		return State.new()
	var state := ReverseState.new()
	state.mode = mode
	return state


func _release_charge(state: Object, context: Dictionary) -> void:
	BallUpdate.new().update(state.charge_remaining_frames / 60.0 + 0.001, context, {"tower_sanjeok_combat_state": state})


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
			strong.merge(update.update(state.charge_remaining_frames / 60.0 + 0.001, strong, deps)["snapshot"], true)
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


func _verify_release_impact(state: Object, recorder: AudioRecorder, round_state: Object, feedback: Object, ball_effects: Object, held: Vector2, serial_before: int) -> void:
	_expect(recorder.count("crack") == 1 and recorder.count("swing") == 1, "release plays the crack once and no second swing")
	var hitstop: Object = round_state.get_hitstop_state()
	_expect(hitstop.is_active() and is_equal_approx(float(hitstop.remaining_frames), State.IMPACT_HITSTOP_FRAMES), "release requests the 8-frame hitstop")
	var peak: Vector2 = feedback.get_decaying_shake_amplitude()
	_expect(peak.is_equal_approx(State.IMPACT_SHAKE_PEAK) and is_equal_approx(float(feedback.decaying_shake_duration), State.IMPACT_SHAKE_SECONDS), "release pushes the vertical-heavy decaying shake")
	var pulse: Dictionary = ball_effects.get_hit_pulse_event()
	_expect(pulse.get("kind") == State.SKILL_ID and pulse.get("pos") == held and is_equal_approx(float(pulse.get("intensity", 0.0)), 1.0), "release pulses the ball at the contact point")
	var draw: Dictionary = state.get_draw_context()
	_expect(state.impact_serial == serial_before + 1 and draw["sanjeok_club_impact_serial"] == state.impact_serial and draw["sanjeok_club_impact_pos"] == held, "release publishes one impact event")
	_expect((draw["sanjeok_club_impact_velocity"] as Vector2).is_equal_approx(Vector2(0, 39.75)) and int(draw["sanjeok_club_impact_usec"]) > 0, "impact carries the launch velocity and its clock")
	_expect(is_equal_approx(float(draw["sanjeok_club_gauge_burst"]), 0.0), "gauge bursts at its peak on the contact tick")


# Recovery ticks on the effects path only, so the burst holds through hitstop
# and fades over GAUGE_BURST_FRAMES of live frames.
func _verify_gauge_burst(state: Object, effects: Object, frame: Dictionary, effect_deps: Dictionary) -> void:
	var previous := 0.0
	for tick in int(State.GAUGE_BURST_FRAMES) - 1:
		effects.update(1.0 / 60.0, frame, effect_deps)
		var burst: float = state.get_gauge_burst()
		_expect(burst > previous and burst < 1.0, "burst fades forward with recovery: %d" % tick)
		previous = burst
	effects.update(1.0 / 60.0, frame, effect_deps)
	_expect(state.get_gauge_burst() == -1.0, "gauge is gone after the burst window")


func _verify_charge_roll() -> void:
	# 사용자 2026-10-06: 1~3초에서 0.7~2초로 줄였다.
	_expect(is_equal_approx(State.CHARGE_MIN_FRAMES, 42.0) and is_equal_approx(State.CHARGE_MAX_FRAMES, 120.0), "the charge spans 0.7..2 s (42..120 frames)")
	var roller := _new_state()
	roller.seed_charge_rng(7)
	var low := INF
	var high := -INF
	var total := 0.0
	for index in 600:
		var roll: float = roller.roll_charge_frames()
		low = minf(low, roll)
		high = maxf(high, roll)
		total += roll
	_expect(low >= State.CHARGE_MIN_FRAMES and high <= State.CHARGE_MAX_FRAMES, "rolls stay within 0.7..2 s")
	var slack := (State.CHARGE_MAX_FRAMES - State.CHARGE_MIN_FRAMES) * 0.05
	var mean := (State.CHARGE_MIN_FRAMES + State.CHARGE_MAX_FRAMES) * 0.5
	_expect(low < State.CHARGE_MIN_FRAMES + slack and high > State.CHARGE_MAX_FRAMES - slack and absf(total / 600.0 - mean) < slack, "rolls cover the whole 0.7..2 s span (%.1f..%.1f mean %.1f)" % [low, high, total / 600.0])
	var isolated := _new_state()
	isolated.cooldown_remaining_frames = 0.0
	seed(424242)
	var expected := randf()
	seed(424242)
	isolated.register_boss_hit(Vector2(0, 20), {"ball_pos": Vector2(380, 79), "boss_pos": Vector2(330, 25)})
	_expect(randf() == expected and isolated.is_holding_ball(), "the charge roll never consumes the global RNG")


func _club_draw(base: Dictionary, state: Object) -> Dictionary:
	var draw := base.duplicate()
	draw.merge(state.get_draw_context(), true)
	return draw


# Production wiring: the Stage 1 actor renderer's own prewarm step bakes the
# fragments, its runtime-node entry attaches the registered host, and its
# cleanup retires it. Timing legs pin the host clock through sync(now_usec).
func _verify_presentation() -> void:
	_expect(not ClubTextures.is_ready(), "fragments are not baked before stage-entry prewarm")
	var actor := Stage1Actor.new()
	actor.set("_prewarm_step_index", 4)
	var steps := 0
	while not bool(actor.prewarm_assets_step()) and steps < 16:
		steps += 1
	_expect(ClubTextures.is_ready() and steps >= 5, "Stage 1 actor prewarm bakes the club fragments one per step (%d)" % steps)
	var disc: Image = ClubTextures.disc().get_image()
	_expect(disc.get_size() == Vector2i(64, 64) and disc.get_pixel(32, 32).a > 0.95 and disc.get_pixel(0, 0).a == 0.0 and disc.get_pixel(63, 32).a < 0.02, "soft disc: bright core, zero rim")
	var band: Image = ClubTextures.band().get_image()
	var band_peak := band.get_pixel(64 + int(63.5 * ClubTextures.BAND_RADIUS_RATIO), 64).a
	_expect(band.get_size() == Vector2i(128, 128) and band_peak > 0.9 and band.get_pixel(64, 64).a < 0.01 and band.get_pixel(127, 64).a == 0.0, "light band: soft ring of light with a clear centre and rim")
	var band_edge := band.get_pixel(64 + int(63.5 * (ClubTextures.BAND_RADIUS_RATIO + 0.12)), 64).a
	_expect(band_edge > 0.05 and band_edge < 0.5, "light band falls off softly instead of ending in a stroke (%.2f)" % band_edge)
	var ray: Image = ClubTextures.ray().get_image()
	_expect(ray.get_size() == Vector2i(128, 32) and ray.get_pixel(20, 15).a > ray.get_pixel(110, 15).a and ray.get_pixel(20, 0).a < 0.05 and ray.get_pixel(127, 15).a < 0.02, "ray tapers from its base to a point")
	var capsule: Image = ClubTextures.capsule().get_image()
	_expect(capsule.get_pixel(48, 24).a == 1.0 and capsule.get_pixel(0, 0).a == 0.0 and capsule.get_pixel(48, 1).a > 0.3, "capsule: solid body, clear corners")
	_expect(capsule.get_pixel(40, 24).is_equal_approx(capsule.get_pixel(56, 24)), "capsule middle columns stay uniform for three-slice")
	var knot: Image = ClubTextures.knot().get_image()
	var bead := knot.get_pixel(16, 16)
	_expect(bead.a == 1.0 and bead.r > bead.g and knot.get_pixel(0, 0).a == 0.0, "knot: crimson bead in a gilded diamond")
	var canvas := Node2D.new()
	root.add_child(canvas)
	actor.prewarm_runtime_nodes(canvas)
	var renderer: Object = actor.sanjeok_club_renderer
	if _club_reverse() in ["no_adoption", "no_stale_guard"] and renderer.host != null:
		var variant := ReverseHost.new()
		variant.mode = _club_reverse()
		variant.name = "SanjeokClubFxReverse"
		variant.prepare()
		variant.attach_to_canvas(canvas)
		renderer.host.tear_down()
		renderer.host = variant
	var host: Object = renderer.host
	_expect(host != null and host.is_inside_tree() and host.clip.clip_contents and not host.visible, "stage entry attaches the hidden registered club host")
	_expect(actor.sanjeok_bomb_renderer.host != null and actor.sanjeok_bomb_renderer.host != host, "club host is its own node beside the bomb host")
	if host == null:
		canvas.free()
		return
	var state := _new_state()
	state.seed_charge_rng(11)
	state.cooldown_remaining_frames = 0.0
	var hit_context := {"ball_pos": Vector2(380, 79), "boss_pos": Vector2(330, 25)}
	state.register_boss_hit(Vector2(0, 20), hit_context)
	var base := {"boss_sprite_identity": "sanjeok", "game_offset": Vector2(150, 30), "game_size": Vector2(760, 750), "render_scale": 1.0,
		"width": 760.0, "height": 750.0, "boss_pos": Vector2(330, 25), "boss_paddle_size": Vector2(100, 40), "boss_hitbox_height": 40.0,
		"boss_sprite_draw_size": Vector2(152, 152), "boss_visual_center_y_offset": 30.0}
	# A strike from an earlier battle is still on the persistent owner: the
	# fresh host must adopt its serial, not replay it.
	state.impact_serial = 5
	state.impact_usec = Time.get_ticks_usec()
	var draw := _club_draw(base, state)
	renderer.draw(canvas, draw, Vector2.ZERO)
	var debug: Dictionary = host.get_debug_state()
	_expect(host.visible and debug.gauge_visible and not debug.impact_active and debug.seen_serial == state.impact_serial, "holding shows the gauge and adopts the impact serial without replay")
	var rect: Rect2 = debug.gauge_rect
	var feet_y := 25.0 + 20.0 + 30.0 + 152.0 * 0.348
	_expect(rect.position.y >= feet_y and rect.position.y <= feet_y + 8.0 and absf(rect.get_center().x - (380.0 + 152.0 * 0.045)) < 0.01 and rect.size == Vector2(96, 12), "gauge hangs under the bandit's feet (%s)" % str(rect))
	_expect(debug.clip_contents and debug.clip_size == Vector2(760, 750) and not debug.base_additive and debug.light_additive, "760 clip, MIX body and ADD light layers")
	_expect(host.position == Vector2(150, 30) and host.scale == Vector2.ONE, "host maps field units through game_offset and render_scale")
	var wall := draw.duplicate()
	wall["boss_pos"] = Vector2(-30, 25)
	host.sync(wall, Vector2.ZERO)
	_expect((host.get_debug_state().gauge_rect as Rect2).position.x >= ClubHost.GAUGE_EDGE_MARGIN + ClubHost.GAUGE_KNOT_SIZE * 0.5 - 0.01, "gauge clamps inside the left wall")
	var wide := draw.duplicate()
	wide["width"] = 1334.0
	wide["game_size"] = Vector2(1334, 750)
	host.sync(wide, Vector2.ZERO)
	_expect(host.get_debug_state().clip_size == Vector2(1334, 750), "clip follows the 1334 full-bleed field")
	var held: Vector2 = state.held_ball_pos
	state.advance_ball_hold(state.charge_remaining_frames + 1.0, {"ball_pos": held}, {})
	var at: int = state.impact_usec
	draw = _club_draw(base, state)
	host.sync(draw, Vector2.ZERO, at + 1000)
	debug = host.get_debug_state()
	_expect(debug.impact_active and debug.ray_count == ClubHost.RAY_COUNT and debug.spark_count == ClubHost.SPARK_COUNT and debug.impact_pos == held, "a new serial starts one impact at the contact point")
	_expect(debug.gauge_visible and is_equal_approx(float(debug.gauge_burst), 0.0), "the gauge bursts with the strike")
	var through_hitstop := draw.duplicate()
	host.sync(through_hitstop, Vector2.ZERO, at + int((ClubHost.HITSTOP_SECONDS + 0.05) * 1000000.0))
	debug = host.get_debug_state()
	_expect(debug.impact_active and float(debug.impact_elapsed) > ClubHost.HITSTOP_SECONDS, "the light keeps its real-time clock through the hitstop")
	var ended := draw.duplicate()
	ended["sanjeok_club_gauge_burst"] = -1.0
	host.sync(ended, Vector2.ZERO, at + int(ClubHost.IMPACT_DURATION * 1000000.0) + 1000)
	_expect(not host.visible and not host.get_debug_state().impact_active, "the idle host tears itself down after the strike")
	state.cooldown_remaining_frames = 0.0
	state.register_boss_hit(Vector2(0, 20), hit_context)
	state.advance_ball_hold(state.charge_remaining_frames + 1.0, {"ball_pos": held}, {})
	var stale := _club_draw(base, state)
	stale["sanjeok_club_gauge_burst"] = -1.0
	host.sync(stale, Vector2.ZERO, state.impact_usec + ClubHost.IMPACT_STALE_USEC + 1000)
	debug = host.get_debug_state()
	_expect(not debug.impact_active and debug.seen_serial == state.impact_serial and not host.visible, "a stale strike is adopted without replay")
	state.cooldown_remaining_frames = 0.0
	state.register_boss_hit(Vector2(0, 20), hit_context)
	var podo := _club_draw(base, state)
	podo["boss_sprite_identity"] = ""
	renderer.draw(canvas, podo, Vector2.ZERO)
	_expect(not host.visible, "ordinary Podo never shows the club gauge")
	renderer.draw(canvas, _club_draw(base, state), Vector2.ZERO)
	_expect(host.visible, "the Sanjeok hold shows it again")
	actor.clear_transient_canvas_items()
	_expect(not host.visible and not host.get_debug_state().gauge_visible, "actor cleanup retires the club host")
	canvas.set_meta(ClubRenderer.PLAYFIELD_SURFACE_META, {"shake_offset": Vector2(3, -2)})
	_expect(ClubRenderer.camera_shake(canvas) == Vector2(3, -2), "a published camera sample reaches the detached host")
	canvas.remove_meta(ClubRenderer.PLAYFIELD_SURFACE_META)
	_expect(ClubRenderer.camera_shake(canvas) == Vector2.ZERO, "no published sample leaves the host unshaken like other detached hosts")
	canvas.free()
