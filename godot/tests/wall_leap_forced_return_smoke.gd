extends SceneTree

const Support := preload("res://tests/wall_leap_test_support.gd")
const BallDependencyContext := preload("res://scripts/ball/ball_dependency_context.gd")
const BallUpdateController := preload("res://scripts/ball/ball_update_controller.gd")
const BallMotionStepper := preload("res://scripts/ball/ball_motion_stepper.gd")
const PaddleBounceController := preload("res://scripts/ball/paddle_bounce_controller.gd")
const PaddleBounceState := preload("res://scripts/ball/paddle_bounce_state.gd")
const Stage3BossSkillState := preload("res://scripts/stages/stage3/stage3_boss_skill_state.gd")
const BattleFrameFlowController := preload("res://scripts/core/battle_frame_flow_controller.gd")
const HudObstacleFixture := preload("res://tests/support/hud_obstacle_fixture.gd")
const ViperSkillChaosSpearRuntime := preload("res://scripts/characters/viper_skill_chaos_spear_runtime.gd")

class FlowCallbacks:
	extends RefCounted
	var fixture: Dictionary
	func _init(next_fixture: Dictionary) -> void: fixture = next_fixture
	func update_effects(_delta: float) -> void: pass
	func update_player_control(_delta: float) -> void: pass
	func update_boss_ai(_delta: float) -> void: fixture["power"].active = true
	func update_ball(_delta: float) -> void: pass
	func observe() -> void:
		fixture["runtime"].observe_wall_leap_ball_availability_from_owner(fixture["owner"], fixture["registry"])
	func queue_redraw() -> void: pass

var _support := Support.new()
var _failures: Array[String] = []


func _init() -> void:
	_verify_single_activation_cost_contracts()
	_verify_power_freeze_through_production_deps()
	_verify_previous_frame_commit_observation_a()
	_verify_boss_ai_same_frame_commit()
	_verify_real_boss_contact_observation_b()
	_verify_hud_bumper_dwell_keeps_raid()
	_verify_blackhole_during_dwell_returns_at_once()
	_finish()


func _verify_single_activation_cost_contracts() -> void:
	var pre: Dictionary = _support.make_fixture()
	_support.enter(pre)
	_support.advance_to_infiltrating(pre)
	var before_pre: float = pre["special_gauge"]
	_observe_with_ball_controller(pre, {"skip_ball_motion_step": true})
	_expect(str(pre["runtime"].get_snapshot().get("wall_leap_raid_state", "")) == "return", "precommit unavailable must force return at observation A")
	_expect(is_equal_approx(float(pre["special_gauge"]), before_pre), "precommit forced return must not spend additional gauge")

	var fuse: Dictionary = _support.make_fixture()
	_support.enter(fuse)
	_support.advance_to_infiltrating(fuse)
	_support.advance_frames(fuse, 16)
	_support.route_once(fuse, {"secondary_action_pressed": true, "secondary_action_just_pressed": true})
	var committed: float = fuse["special_gauge"]
	_expect(is_equal_approx(committed, 320.0), "FUSE must keep the gauge left after the single 180 activation cost")
	_observe_with_ball_controller(fuse, {"skip_ball_motion_step": true})
	_expect(str(fuse["runtime"].get_snapshot().get("wall_leap_raid_state", "")) == "return", "FUSE unavailable must force return")
	_expect(is_equal_approx(float(fuse["special_gauge"]), committed), "FUSE forced return must not add a second charge")


func _verify_power_freeze_through_production_deps() -> void:
	var fixture: Dictionary = _support.make_fixture()
	_support.enter(fixture)
	_support.advance_to_infiltrating(fixture)
	fixture["power"].active = true
	var deps: Dictionary = BallDependencyContext.new().build_update_deps(fixture["registry"], {
		"selected_character_type": "viper",
		"current_stage": 1,
		"stage1_boss_variant": "dalji",
	})
	_expect(deps.get("ball_power_freeze_state", null) == fixture["power"], "production ball deps must retain live power freeze for Viper")
	BallUpdateController.new().update(1.0 / 60.0, _ball_context(), deps)
	_expect(str(fixture["runtime"].get_snapshot().get("wall_leap_raid_state", "")) == "return", "production observation A must force-return on live power freeze")


func _verify_previous_frame_commit_observation_a() -> void:
	var fixture: Dictionary = _support.make_fixture()
	_support.enter(fixture)
	_support.advance_to_infiltrating(fixture)
	var stage3 := Stage3BossSkillState.new()
	stage3.set("psychoball_hitstop_timer", 0.05)
	fixture["deps"]["stage3_boss_skill_state"] = stage3
	_observe_with_ball_controller(fixture, {}, {"stage3_boss_skill_state": stage3})
	_expect(str(fixture["runtime"].get_snapshot().get("wall_leap_raid_state", "")) == "return", "previous-frame psychoball commit must be caught before ball early-return")


func _verify_boss_ai_same_frame_commit() -> void:
	var fixture: Dictionary = _support.make_fixture()
	_support.enter(fixture)
	_support.advance_to_infiltrating(fixture)
	var probe := FlowCallbacks.new(fixture)
	BattleFrameFlowController.new().update(1.0 / 60.0, {
		"current_stage": 1,
		"scoreboard_state": null,
		"skill_orb_tooltip_active": false,
		"power_state": fixture["power"],
		"round_state": fixture["round"],
	}, {
		"update_effects": Callable(probe, "update_effects"),
		"update_player_control": Callable(probe, "update_player_control"),
		"update_boss_ai": Callable(probe, "update_boss_ai"),
		"update_ball": Callable(probe, "update_ball"),
		"observe_viper_wall_leap_ball_availability": Callable(probe, "observe"),
		"queue_redraw": Callable(probe, "queue_redraw"),
	})
	_expect(str(fixture["runtime"].get_snapshot().get("wall_leap_raid_state", "")) == "return", "boss-AI commit must be observed in the same frame before ball update")


func _verify_real_boss_contact_observation_b() -> void:
	var fixture: Dictionary = _support.make_fixture()
	_support.enter(fixture)
	_support.advance_to_infiltrating(fixture)
	var stage3 := Stage3BossSkillState.new()
	stage3.set("psycho_cooldown", 0.0)
	stage3.set("tears_cooldown", 10.0)
	stage3.set("curse_cooldown", 10.0)
	var context: Dictionary = _ball_context()
	context["current_stage"] = 3
	context["ball_pos"] = Vector2(377.5, 75.0)
	context["ball_vel"] = Vector2(0.0, -8.0)
	var deps: Dictionary = fixture["deps"].duplicate()
	deps.merge({
		"stage3_boss_skill_state": stage3,
		"motion_stepper": BallMotionStepper.new(),
		"paddle_bounce_controller": PaddleBounceController.new(),
		"paddle_bounce_state": PaddleBounceState.new(),
	}, true)
	BallUpdateController.new().update(1.0 / 60.0, context, deps)
	_expect(stage3.is_psychoball_hitstop_active(), "real boss paddle contact must call register_boss_hit and start psychoball")
	_expect(str(fixture["runtime"].get_snapshot().get("wall_leap_raid_state", "")) == "return", "post-step live observation B must see same-frame psychoball commit")


# 2026-10-05 회귀: 1334 전장에서 공이 HUD 구슬에 닿으면 범퍼 눌림이 6~8프레임 공을 소유(skip)하는데,
# 이것을 "공 없음"으로 읽어 잠입이 진입 X 로 끌려 내려왔다. 실제 공 업데이트(HUD 장애물·범퍼 눌림
# 실물)를 관통해 눌림 내내 잠입이 유지되고, 같은 하네스에서 눌림이 아닌 공 소유는 여전히 강제귀환함을 본다.
func _verify_hud_bumper_dwell_keeps_raid() -> void:
	var raid: Dictionary = _support.make_fixture()
	_support.enter(raid)
	_support.advance_to_infiltrating(raid)
	var hud := HudObstacleFixture.new()
	hud.context["selected_character_type"] = "viper"
	hud.deps["viper_skill_runtime"] = raid["runtime"]
	var orb: Dictionary = {}
	for value in hud.context.get("hud_obstacles", []):
		var obstacle: Dictionary = value
		if str(obstacle.get("id", "")) == "player_gauge":
			orb = obstacle
	_expect(not orb.is_empty(), "1334 HUD layout must publish the player gauge orb")
	if orb.is_empty():
		return
	var center: Vector2 = orb.get("center", Vector2.ZERO)
	var toward_field := (Vector2(667.0, 375.0) - center).normalized()
	hud.context["ball_pos"] = center + toward_field * (float(orb.get("radius", 55.0)) + 14.3 + 18.0)
	hud.context["ball_vel"] = -toward_field * 6.0
	var dwell_frames := 0
	var released := false
	for _frame in range(60):
		hud.tick()
		if hud.dwell.is_active():
			dwell_frames += 1
			var during: Dictionary = raid["runtime"].get_snapshot()
			if str(during.get("wall_leap_raid_state", "")) != "infiltrating":
				break
		elif dwell_frames > 0:
			released = true
			break
	var snapshot: Dictionary = raid["runtime"].get_snapshot()
	_expect(dwell_frames >= 2, "live ball must enter a HUD bumper dwell to avoid a vacuous GREEN (frames=%d)" % dwell_frames)
	_expect(released, "the bumper dwell must release the ball inside the leg")
	_expect(str(snapshot.get("wall_leap_raid_state", "")) == "infiltrating", "HUD bumper dwell must not force the raid home (state=%s)" % str(snapshot.get("wall_leap_raid_state", "")))
	_expect(str(snapshot.get("wall_leap_raid_forced_return_reason", "")) == "", "HUD bumper dwell must not record a forced-return reason")
	# 반증 다리: 같은 하네스에서 범퍼 눌림이 아닌 공 소유(흑점·포획 등)는 그대로 강제귀환한다.
	hud.context["skip_ball_motion_step"] = true
	hud.tick()
	var owned: Dictionary = raid["runtime"].get_snapshot()
	_expect(not hud.dwell.is_active(), "reverse leg must run without a live bumper dwell")
	_expect(str(owned.get("wall_leap_raid_state", "")) == "return", "non-dwell ball ownership must still force the raid home")
	_expect(str(owned.get("wall_leap_raid_forced_return_reason", "")) == "ball_unavailable", "non-dwell ball ownership must keep the ball path reason")


# 리뷰 2026-10-05: 잠입 중 범퍼 눌림이 공을 쥔 채 흑점이 형성되면(흑점은 공이 어디 있든 끌어온다)
# 범퍼가 끝나기를 기다리지 않고 그 프레임에 강제귀환한다. 실제 충돌->흑점 전환과 실제 공 업데이트를 쓴다.
func _verify_blackhole_during_dwell_returns_at_once() -> void:
	var raid: Dictionary = _support.make_fixture()
	_support.enter(raid)
	_support.advance_to_infiltrating(raid)
	var runtime: Object = raid["runtime"]
	var hud := HudObstacleFixture.new()
	hud.context["selected_character_type"] = "viper"
	hud.deps["viper_skill_runtime"] = runtime
	hud.dwell.begin("player_gauge", Vector2(147.0, 595.0), Vector2.UP, Vector2(0.0, -8.0), Vector2(147.0, 650.0), 55.0)
	hud.tick()
	_expect(hud.dwell.is_active() and bool(hud.context.get("skip_ball_motion_step", false)), "overlap leg must start from a live bumper-owned ball")
	_expect(str(runtime.get_snapshot().get("wall_leap_raid_state", "")) == "infiltrating", "bumper-only ownership must keep the raid before the black hole forms")
	runtime.chaos_state = "impact"
	runtime.chaos_phase_frames = 21.0
	runtime.chaos_target = Vector2(667.0, 200.0)
	ViperSkillChaosSpearRuntime.update_effects(runtime, 1.0, hud.context, {}, {"impact_frames": 21.6})
	hud.tick()
	var snapshot: Dictionary = runtime.get_snapshot()
	_expect(str(runtime.chaos_state) == "blackhole" and runtime.chaos_ball_motion_owned == true, "overlap leg must form a real black hole that owns the ball")
	_expect(hud.dwell.is_active(), "the black hole must form while the bumper dwell still owns the ball")
	_expect(str(snapshot.get("wall_leap_raid_state", "")) == "return", "black hole ownership must force the raid home without waiting for the bumper dwell")
	_expect(str(snapshot.get("wall_leap_raid_forced_return_reason", "")) == "ball_unavailable", "black hole over a bumper dwell must keep the ball path reason")
	# 흑점 겹침 레지스트리는 정적이라 다른 다리에 남기지 않는다.
	runtime._reset_chaos_spear_runtime(true)
	hud.deps.erase("viper_skill_runtime")


func _observe_with_ball_controller(fixture: Dictionary, overrides: Dictionary, extra_deps: Dictionary = {}) -> void:
	var context: Dictionary = _ball_context()
	context.merge(overrides, true)
	var deps: Dictionary = fixture["deps"].duplicate()
	deps.merge(extra_deps, true)
	BallUpdateController.new().update(1.0 / 60.0, context, deps)


func _ball_context() -> Dictionary:
	var result: Dictionary = _support.base_context()
	result.merge({
		"ball_pos": Vector2(377.5, 360.0),
		"ball_vel": Vector2(0.0, -8.0),
		"ball_size": 28.6,
		"current_stage": 1,
		"player_pos": Vector2(300.0, 680.0),
		"boss_collision_cooldown": 0.0,
		"player_collision_cooldown": 0.0,
	}, true)
	return result


func _expect(condition: bool, message: String) -> void:
	if not condition: _failures.append(message)


func _finish() -> void:
	if _failures.is_empty():
		print("wall_leap_forced_return_smoke: ok")
		quit(0)
		return
	for failure in _failures: push_error(failure)
	quit(1)
