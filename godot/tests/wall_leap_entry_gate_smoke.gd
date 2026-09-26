extends SceneTree

const Support := preload("res://tests/wall_leap_test_support.gd")
const Stage3BossSkillState := preload("res://scripts/stages/stage3/stage3_boss_skill_state.gd")
const ViperSkillConfig := preload("res://scripts/characters/viper_skill_config.gd")

var _support := Support.new()
var _failures: Array[String] = []


func _init() -> void:
	_verify_denied("skip_ball_motion_step", func(f): f["context"]["skip_ball_motion_step"] = true)
	_verify_denied("psychoball_hitstop", func(f):
		var stage3 := Stage3BossSkillState.new()
		stage3.set("psychoball_hitstop_timer", 0.05)
		f["deps"]["stage3_boss_skill_state"] = stage3
	)
	_verify_denied("power_freeze", func(f): f["power"].active = true)
	_verify_denied("dmk_freeze", func(f): f["runtime"].dmk_freeze_active = true)
	_verify_denied("stopwatch_freeze", func(f): f["context"]["stopwatch_freeze_active"] = true)
	_verify_denied("serve_wait", func(f): f["round"].waiting = true)
	_verify_denied("inactive_ball", func(f): f["context"]["ball_active"] = false)
	_verify_denied("gauge_179", func(f): f["special_gauge"] = 179.0)
	_verify_denied("dash_flight", func(f): f["dash"].active = true)
	_verify_single_activation_cost()
	_finish()


func _verify_denied(label: String, configure: Callable) -> void:
	var fixture: Dictionary = _support.make_fixture()
	configure.call(fixture)
	var before_gauge: float = fixture["special_gauge"]
	var result: Dictionary = _support.enter(fixture)
	_expect(not bool(result.get("activated", false)), "%s must block entry" % label)
	_expect(is_equal_approx(float(fixture["special_gauge"]), before_gauge), "%s must not spend gauge" % label)
	_expect(str(fixture["runtime"].get_snapshot().get("wall_leap_raid_state", "")) == "idle", "%s must keep state idle" % label)
	_expect(fixture["skill_state"].cooldowns.is_empty(), "%s must not start cooldown" % label)


func _verify_single_activation_cost() -> void:
	_expect(is_equal_approx(float(ViperSkillConfig.SKILL_COSTS.get("wall_leap_raid", 0.0)), 180.0), "HUD skill cost must advertise the 180 activation cost")
	var config := ViperSkillConfig.new()
	_expect(is_equal_approx(float(config.get_skill_data("wall_leap_raid").get("cost", 0.0)), 180.0), "tooltip skill data must advertise the 180 activation cost")

	var slash: Dictionary = _support.make_fixture(180.0)
	var slash_entry: Dictionary = _support.enter(slash)
	_expect(bool(slash_entry.get("activated", false)), "exactly 180 gauge must activate Wall-Leap Raid")
	_expect(is_zero_approx(float(slash["special_gauge"])), "activation must spend exactly 180 gauge")
	_support.advance_to_infiltrating(slash)
	_support.route_once(slash, {"mouse_left_pressed": true, "mouse_left_just_pressed": true})
	_expect(str(slash["runtime"].get_snapshot().get("wall_leap_raid_state", "")) == "slash", "slash follow-up must activate at zero remaining gauge")
	_expect(is_zero_approx(float(slash["special_gauge"])), "slash follow-up must not spend additional gauge")

	var blast: Dictionary = _support.make_fixture(180.0)
	_support.enter(blast)
	_support.advance_to_infiltrating(blast)
	_support.advance_frames(blast, 16)
	_support.route_once(blast, {"secondary_action_pressed": true, "secondary_action_just_pressed": true})
	_expect(str(blast["runtime"].get_snapshot().get("wall_leap_raid_state", "")) == "fuse", "blast follow-up must activate at zero remaining gauge")
	_expect(is_zero_approx(float(blast["special_gauge"])), "blast follow-up must not spend additional gauge")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _finish() -> void:
	if _failures.is_empty():
		print("wall_leap_entry_gate_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)
