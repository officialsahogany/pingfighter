extends SceneTree

const Support := preload("res://tests/wall_leap_test_support.gd")
const Stage3BossSkillState := preload("res://scripts/stages/stage3/stage3_boss_skill_state.gd")
const ViperSkillConfig := preload("res://scripts/characters/viper_skill_config.gd")
const BattleSceneActorUpdateDriver := preload("res://scripts/core/battle_scene_actor_update_driver.gd")
const ViperPlayerController := preload("res://scripts/characters/viper_player_controller.gd")
const HudBumperDwellState := preload("res://scripts/ball/hud_bumper_dwell_state.gd")
const SmasherDashState := preload("res://scripts/characters/smasher_dash_state.gd")
const HudObstacleFixture := preload("res://tests/support/hud_obstacle_fixture.gd")
const ViperSkillChaosSpearRuntime := preload("res://scripts/characters/viper_skill_chaos_spear_runtime.gd")


class DriverOwner:
	extends RefCounted
	var selected_character_type := "viper"
	var ball_active := true
	var skip_ball_motion_step := false
	var special_gauge := 500.0
	var player_pos := Vector2(300.0, 680.0)
	var player_speed := 0.0
	var gameplay_frame_counter := 0
	var current_stage := 1


class DriverContextBuilder:
	extends RefCounted
	var deps: Dictionary = {}
	func build_player_control_deps(_registry: Object, _character_type: String, _current_stage: int = 0) -> Dictionary:
		return deps.duplicate()


class DriverConfigBuilder:
	extends RefCounted
	var config: Dictionary = {}
	func build_config(_owner: Object, _registry: Object, _character_type: String, _context_builder: Object) -> Dictionary:
		return config.duplicate(true)


class DriverResultApplier:
	extends RefCounted
	var calls := 0
	func apply_player_result(owner: Object, _registry: Object, result: Dictionary) -> void:
		calls += 1
		if result.has("special_gauge"):
			owner.set("special_gauge", float(result["special_gauge"]))
		if result.has("player_pos"):
			owner.set("player_pos", result["player_pos"])
	func apply_boss_result(_owner: Object, _registry: Object, _result: Dictionary) -> void:
		pass


class StopwatchItemRuntime:
	extends RefCounted
	func get_ball_collision_context() -> Dictionary:
		return {"stopwatch_freeze_active": true}


class PerkResumeState:
	extends RefCounted
	func get_ball_resume_context() -> Dictionary:
		return {"perk_resume_freeze_active": true}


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
	_verify_production_driver_entry_gate()
	_verify_blackhole_overrides_dwell_entry()
	_verify_blackhole_first_frame_blocks_entry()
	_verify_ricochet_carry_overrides_dwell_exemption()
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


# 위 _verify_denied 의 skip/스톱워치 다리는 픽스처 config 에 키를 직접 넣는다. 실전 플레이어 조작
# config 에는 그 키가 없어 진입이 통과하고 같은 프레임 공 경로가 강제귀환했다(기력 180·쿨타임만
# 소모, 2026-10-05). 실제 액터 드라이버(update_player_control)가 deps 에 배틀 오너를 싣는 경로로
# 오너의 공 소유·시간 정지·무공 재개 정지가 진입을 막는지, 범퍼 눌림 소유는 막지 않는지 본다.
func _verify_production_driver_entry_gate() -> void:
	var control: Dictionary = _drive_entry(func(_owner: DriverOwner, _registry: Object): pass)
	_expect_entered(control, "driver control leg (no live ownership)")
	var owned: Dictionary = _drive_entry(func(owner: DriverOwner, _registry: Object): owner.skip_ball_motion_step = true)
	_expect_blocked(owned, "owner ball ownership (black hole / carry / capture)")
	var dwell := HudBumperDwellState.new()
	dwell.begin("player_gauge", Vector2(147.0, 595.0), Vector2.UP, Vector2(0.0, -8.0), Vector2(147.0, 650.0), 55.0)
	_expect(dwell.is_active(), "dwell leg must start a live bumper dwell")
	var dwell_owned: Dictionary = _drive_entry(func(owner: DriverOwner, registry: Object):
		owner.skip_ball_motion_step = true
		registry.instances["hud_bumper_dwell_state"] = dwell
	)
	_expect_entered(dwell_owned, "HUD bumper dwell ownership")
	var stopwatch: Dictionary = _drive_entry(func(_owner: DriverOwner, registry: Object): registry.instances["active_item_runtime"] = StopwatchItemRuntime.new())
	_expect_blocked(stopwatch, "active-item stopwatch freeze")
	var perk_resume: Dictionary = _drive_entry(func(_owner: DriverOwner, registry: Object): registry.instances["runtime_perk_state"] = PerkResumeState.new())
	_expect_blocked(perk_resume, "runtime perk resume freeze")
	# 수호령 탑승 우클릭 중재도 같은 판정이어야 막힌 진입이 버튼만 삼키지 않는다.
	_expect(not bool(owned["fixture"]["runtime"].is_command_armable(owned["owner"], owned["fixture"]["registry"])), "blocked live ownership must not claim RMB from the mount")
	_expect(bool(dwell_owned["fixture"]["runtime"].wall_leap_state.is_raid_ball_unavailable_from_owner(dwell_owned["owner"], dwell_owned["fixture"]["registry"])) == false, "bumper dwell must not read as live ball loss")


# 리뷰 2026-10-05: 범퍼 눌림과 흑점이 함께 공을 쥐면 흑점이 우선이다. 공유 skip 플래그는 마지막에 쓴
# 범퍼 값만 남으므로 겹침을 플래그로 가릴 수 없다. 실제 충돌->흑점 전환과 실제 공 업데이트가 세운 소유
# 플래그로 실제 액터 드라이버 진입을 시도한다(플래그 직접 주입 없음). 흑점 단독 다리가 대조군이다.
func _verify_blackhole_overrides_dwell_entry() -> void:
	_drive_blackhole_entry(false)
	_drive_blackhole_entry(true)


func _drive_blackhole_entry(with_dwell: bool) -> void:
	var hud := HudObstacleFixture.new()
	hud.context["selected_character_type"] = "viper"
	var driven: Dictionary = _drive_entry(func(owner: DriverOwner, registry: Object):
		var runtime: Object = registry.instances["viper_skill_runtime"]
		hud.deps["viper_skill_runtime"] = runtime
		registry.instances["hud_bumper_dwell_state"] = hud.dwell
		if with_dwell:
			hud.dwell.begin("player_gauge", Vector2(147.0, 595.0), Vector2.UP, Vector2(0.0, -8.0), Vector2(147.0, 650.0), 55.0)
			hud.tick()
		runtime.chaos_state = "impact"
		runtime.chaos_phase_frames = 21.0
		runtime.chaos_target = Vector2(667.0, 200.0)
		ViperSkillChaosSpearRuntime.update_effects(runtime, 1.0, hud.context, {}, {"impact_frames": 21.6})
		hud.tick()
		owner.skip_ball_motion_step = bool(hud.context.get("skip_ball_motion_step", false))
	)
	var runtime: Object = driven["fixture"]["runtime"]
	var label := "real black hole ownership (dwell=%s)" % str(with_dwell)
	_expect(str(runtime.chaos_state) == "blackhole" and runtime.chaos_ball_motion_owned == true, "%s must come from the production impact transition" % label)
	_expect((driven["owner"] as DriverOwner).skip_ball_motion_step, "%s must publish ball ownership through the real ball update" % label)
	_expect(hud.dwell.is_active() == with_dwell, "%s must keep the bumper dwell state of the leg" % label)
	_expect_blocked(driven, label)
	# 흑점 겹침 레지스트리는 정적이다. 다음 다리의 같은 자리 흑점이 이 흑점과 겹쳐 소모되지 않게 내린다.
	runtime._reset_chaos_spear_runtime(true)
	hud.deps.erase("viper_skill_runtime")


# 리뷰 2026-10-05 첫 프레임: 흑점은 효과 갱신에서 형성되고 다음 공 업데이트에서야 공을 끌어온다. 실전 프레임
# 흐름은 플레이어 조작이 공 업데이트보다 먼저라, 형성 직후 틱의 오너 skip 은 아직 false 다. 그 틱의 우클릭도
# 기력·쿨타임 없이 막혀야 하고, 이어지는 공 업데이트가 실제로 공을 흑점에 넘기는 것으로 그 창이 실재함을 보인다.
func _verify_blackhole_first_frame_blocks_entry() -> void:
	var hud := HudObstacleFixture.new()
	hud.context["selected_character_type"] = "viper"
	var driven: Dictionary = _drive_entry(func(owner: DriverOwner, registry: Object):
		var runtime: Object = registry.instances["viper_skill_runtime"]
		hud.deps["viper_skill_runtime"] = runtime
		runtime.chaos_state = "impact"
		runtime.chaos_phase_frames = 21.0
		runtime.chaos_target = Vector2(667.0, 200.0)
		ViperSkillChaosSpearRuntime.update_effects(runtime, 1.0, hud.context, {}, {"impact_frames": 21.6})
		owner.skip_ball_motion_step = bool(hud.context.get("skip_ball_motion_step", false))
	)
	var runtime: Object = driven["fixture"]["runtime"]
	var owner: DriverOwner = driven["owner"]
	_expect(str(runtime.chaos_state) == "blackhole", "first-frame leg must form a real black hole")
	_expect(not owner.skip_ball_motion_step, "first-frame leg must run before any ball pass publishes ownership")
	_expect(not bool(runtime.is_command_armable(owner, driven["fixture"]["registry"])), "a freshly formed black hole must not claim RMB from the mount")
	_expect_blocked(driven, "freshly formed black hole before its first ball pass")
	hud.tick()
	_expect(bool(hud.context.get("skip_ball_motion_step", false)) and runtime.chaos_ball_motion_owned == true, "the next ball pass must hand the ball to the black hole")
	runtime._reset_chaos_spear_runtime(true)
	hud.deps.erase("viper_skill_runtime")


# 검기파 부착(칼날이 공을 달고 감)·부착 해제 대기도 범퍼 예외보다 우선한다. 오너 판정(진입 게이트·수호령
# 우클릭 중재·관측점이 공유)을 직접 부른다. 범퍼 단독이 대조군이다.
func _verify_ricochet_carry_overrides_dwell_exemption() -> void:
	var fixture: Dictionary = _support.make_fixture()
	var runtime: Object = fixture["runtime"]
	var registry: Object = fixture["registry"]
	var dwell := HudBumperDwellState.new()
	dwell.begin("player_gauge", Vector2(147.0, 595.0), Vector2.UP, Vector2(0.0, -8.0), Vector2(147.0, 650.0), 55.0)
	registry.instances["hud_bumper_dwell_state"] = dwell
	var owner := DriverOwner.new()
	owner.skip_ball_motion_step = true
	var raid: Object = runtime.wall_leap_state
	_expect(not bool(raid.is_raid_ball_unavailable_from_owner(owner, registry)), "bumper-only ownership must stay available (carry control)")
	runtime.ricochet_slash_state.projectiles.append({"carrying": true})
	_expect(bool(raid.is_raid_ball_unavailable_from_owner(owner, registry)), "a carried Ricochet blade must override the bumper exemption")
	runtime.ricochet_slash_state.projectiles.clear()
	runtime.ricochet_slash_state._carry_release_pending = true
	_expect(bool(raid.is_raid_ball_unavailable_from_owner(owner, registry)), "a pending Ricochet carry release must override the bumper exemption")
	runtime.ricochet_slash_state._carry_release_pending = false


func _drive_entry(configure: Callable) -> Dictionary:
	var fixture: Dictionary = _support.make_fixture()
	var owner := DriverOwner.new()
	var registry: Object = fixture["registry"]
	# 진입이 막히면 컨트롤러가 일반 이동(대시 입력 포함)까지 돌므로 실제 대시 상태를 쓴다.
	fixture["deps"]["dash_state"] = SmasherDashState.new()
	var context_builder := DriverContextBuilder.new()
	context_builder.deps = fixture["deps"]
	var config_builder := DriverConfigBuilder.new()
	config_builder.config = fixture["context"].duplicate(true)
	config_builder.config["special_gauge"] = owner.special_gauge
	var applier := DriverResultApplier.new()
	registry.instances.merge({
		"battle_update_context": context_builder,
		"battle_scene_player_control_config_builder": config_builder,
		"battle_scene_actor_update_result_applier": applier,
		"viper_player_controller": ViperPlayerController.new(),
		"viper_input_reader": fixture["input"],
	}, true)
	configure.call(owner, registry)
	fixture["input"].snapshot = {"secondary_action_pressed": true, "secondary_action_just_pressed": true}
	BattleSceneActorUpdateDriver.new().update_player_control(owner, registry, 1.0 / 60.0)
	fixture["input"].snapshot = {}
	# 레지스트리 → 컨텍스트 빌더 → deps → 레지스트리 순환을 끊는다(RefCounted 누수 방지).
	context_builder.deps = {}
	registry.instances.erase("battle_update_context")
	return {"fixture": fixture, "owner": owner, "applier": applier}


func _expect_entered(driven: Dictionary, label: String) -> void:
	var owner: DriverOwner = driven["owner"]
	var state := str(driven["fixture"]["runtime"].get_snapshot().get("wall_leap_raid_state", ""))
	_expect((driven["applier"] as DriverResultApplier).calls == 1, "%s must reach the production result applier" % label)
	_expect(state == "infiltrate_in", "%s must enter through the production driver (state=%s)" % [label, state])
	_expect(is_equal_approx(owner.special_gauge, 320.0), "%s must spend the single 180 entry cost (gauge=%.1f)" % [label, owner.special_gauge])


func _expect_blocked(driven: Dictionary, label: String) -> void:
	var owner: DriverOwner = driven["owner"]
	var state := str(driven["fixture"]["runtime"].get_snapshot().get("wall_leap_raid_state", ""))
	_expect((driven["applier"] as DriverResultApplier).calls == 1, "%s must reach the production result applier" % label)
	_expect(state == "idle", "%s must block entry instead of entering and returning (state=%s)" % [label, state])
	_expect(is_equal_approx(owner.special_gauge, 500.0), "%s must not spend gauge (gauge=%.1f)" % [label, owner.special_gauge])
	_expect(driven["fixture"]["skill_state"].cooldowns.is_empty(), "%s must not start the 40 s cooldown" % label)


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
