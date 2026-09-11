extends SceneTree

const Skill := preload("res://scripts/characters/viper_skill_runtime.gd")
const Jetpack := preload("res://scripts/characters/viper_jetpack_state.gd")
const Policy := preload("res://scripts/characters/viper_frame_cost_policy.gd")
const Progression := preload("res://scripts/characters/runtime_perk_progression.gd")
var failures: Array[String] = []

class Perks:
	var level := 0
	func get_runtime_skill_level(_id: String) -> int:
		return level

func _init() -> void:
	Policy.baseline = false
	var skill := Skill.new()
	_check_ball(skill, "initial")
	var revision := skill.m7_ball_revision
	_check_ball(skill, "stable")
	_expect(skill.m7_ball_revision == revision, "stable collision must skip rebuild")
	var fields := {
		"dmk_freeze_active": true, "dmk_freeze_frames": 9.0,
		"nerve_strike_freeze_active": true, "nerve_strike_phase_frames": 4.0,
		"core_flip_attack_active": true, "kick_skill_knockback_pending_pct": 50,
		"phantom_kick_speed_limit_disabled": true, "dual_glitch_state": "active",
		"dive_active": true, "dive_phase": 1, "dive_player_pos": Vector2(200, 400),
		"dive_floor_y": 680.0, "blade_motion_active": true, "blade_motion_phase": 2,
		"blade_motion_pos": Vector2(220, 450), "blade_paddle_size": Vector2(160, 55),
		"blade_dark_mode": true, "blade_motion_frames": 4.0,
	}
	for key: String in fields:
		skill.set(key, fields[key])
		_check_ball(skill, "changed " + key)
	for state: String in ["infiltrate_in", "infiltrating", "slash", "fuse", "return", "idle"]:
		skill.wall_leap_state.state = state
		_check_ball(skill, "wall " + state)
	skill.dual_glitch_clones = [{"side": 1, "hp": 2, "max_hp": 2}]
	_check_ball(skill, "clone added")
	skill.dual_glitch_clones[0]["hp"] = 1
	skill.dual_glitch_base_pos += Vector2(7, 9)
	skill.dual_glitch_paddle_size += Vector2(2, 3)
	_check_ball(skill, "same-size nested edit and movement")
	skill.dual_glitch_clones.clear()
	_check_ball(skill, "last clone removed")
	var public_context := skill.get_ball_collision_context()
	public_context["viper_dual_glitch_clone_rects"].append({"bad": true})
	public_context["viper_dmk_freeze_active"] = false
	_check_ball(skill, "caller mutation isolation")
	skill.reset_round()
	_check_ball(skill, "reset")
	skill.get_jetpack_control_context()
	var jet_revision := skill.m7_jetpack_revision
	skill.get_jetpack_control_context()
	_expect(skill.m7_jetpack_revision == jet_revision, "stable jetpack context must skip")
	for key: String in ["shadow_windup_frames", "dive_active", "marshal_active", "core_flip_attack_active", "blade_motion_active", "dive_hold_start_msec", "dive_hold_ratio"]:
		var original: Variant = skill.get(key)
		skill.set(key, not original if original is bool else 8)
		_check_jetpack(skill, "changed " + key)
		skill.set(key, original)
		_check_jetpack(skill, "reverse " + key)
	var jetpack := Jetpack.new()
	var perks := Perks.new()
	var deps := {"runtime_perk_state": perks}
	for level in [0, 1, 5, 9, 9, 0]:
		perks.level = level
		var expected := jetpack.BASE_MAX_HOLD_FRAMES * (1.0 + Progression.get_value("jetpack_enhance", "max_gauge_bonus", level))
		_expect(is_equal_approx(jetpack.get_max_hold_frames(deps), expected), "capacity effective level %d" % level)
	var capacity_revision := jetpack.m7_capacity_revision
	jetpack.get_max_hold_frames({"runtime_perk_state": Perks.new()})
	_expect(jetpack.m7_capacity_revision == capacity_revision, "equal level new owner projects same capacity")
	if OS.get_environment("STUTTER_M7_REVERSE") == "1":
		# Forge a consumed revision after changing a production input. The actual
		# cached getter must then disagree with its original production builder.
		skill.dmk_freeze_frames = 71.0
		skill._m7_ball_inputs[1] = 71.0
		_check_ball(skill, "intentional stale consumed revision")
	if failures.is_empty():
		print("stutter_m7_viper_revision_smoke: ok")
	else:
		for failure in failures:
			push_error(failure)
	quit(0 if failures.is_empty() else 1)

func _check_ball(skill: Object, label: String) -> void:
	var expected: Dictionary = skill.context_builder.build_ball_collision_context(skill)
	expected.merge(skill.wall_leap_state.get_ball_collision_context(), true)
	_expect(skill.get_ball_collision_context() == expected, label + " collision parity")

func _check_jetpack(skill: Object, label: String) -> void:
	var full: Dictionary = skill.get_snapshot()
	var narrow: Dictionary = skill.get_jetpack_control_context()
	for key: String in narrow:
		_expect(narrow[key] == full[key], label + " jetpack " + key)

func _expect(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)
