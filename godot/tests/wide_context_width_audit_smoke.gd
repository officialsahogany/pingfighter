extends SceneTree

const Policy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const Fixture := preload("res://tests/support/stage1_playfield_width_fixture.gd")
const Motion := preload("res://scripts/ball/ball_frame_motion_controller.gd")
const PowerMotion := preload("res://scripts/characters/smasher_power_smash_motion_controller.gd")
const Bounds := preload("res://scripts/stages/common/stage_playfield_bounds.gd")
const Prediction := preload("res://scripts/ai/boss_ai_prediction_state.gd")
const PlayerController := preload("res://scripts/characters/smasher_player_controller.gd")
const Weather := preload("res://scripts/stages/common/weather_event_state.gd")
const WeatherRenderer := preload("res://scripts/stages/common/weather_event_renderer.gd")

class GhostSpy extends RefCounted:
	var seen: Dictionary = {}
	func is_ghost_shot_motion_active() -> bool:
		return true
	func apply_ghost_shot_motion(_scene: Dictionary, _fps: float, context: Dictionary, _deps: Dictionary) -> Dictionary:
		seen = context
		return {}

class WheelSpy extends RefCounted:
	var seen: Dictionary = {}
	func is_rebound_active() -> bool:
		return true
	func apply_rebound_ball_motion(_pos: Vector2, _vel: Vector2, _fps: float, context: Dictionary) -> Dictionary:
		seen = context
		return {}

class OverdriveSpy extends RefCounted:
	var seen: Dictionary = {}
	func apply_ball_motion(_pos: Vector2, _vel: Vector2, _boost: float, context: Dictionary) -> Dictionary:
		seen = context
		return {}

class SkillSpy extends RefCounted:
	var seen: Dictionary = {}
	func is_active() -> bool:
		return false
	func update_input(_snapshot: Dictionary, _msec: int, _gauge: float, _pos: Vector2, config: Dictionary, _deps: Dictionary) -> Dictionary:
		seen = config
		return {}

class TurnSpy extends RefCounted:
	var first_center := -1.0
	func update_velocity(_target: float, center: float, _vel: float, _fps: float, _approach: bool, _reaction: float, _speed: float, _context: Dictionary) -> float:
		if first_center < 0.0:
			first_center = center
		return 0.0

class ForwardSpy extends RefCounted:
	var seen: Dictionary = {}
	func update(_delta: float, _frame: int, _pos: Vector2, _speed: float, config: Dictionary, _deps: Dictionary) -> Dictionary:
		seen = config
		return {}

class ViperInputSpy extends RefCounted:
	var seen: Dictionary = {}
	func try_activate_before_movement(_delta: float, _pos: Vector2, _gauge: float, config: Dictionary, _deps: Dictionary) -> Dictionary:
		seen = config
		return {}

class SettlementFlow extends RefCounted:
	var active := true
	var phase := "RUN_SETTLEMENT"
	func is_active() -> bool:
		return active
	func get_phase_name() -> String:
		return phase

class FlowRegistry extends RefCounted:
	var flow: Object
	func get_cached_instance(key: String) -> Object:
		return flow if key == "tower_ascent_flow_owner" else null

var _failures: Array[String] = []

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var registry := Fixture.Registry.new()
	var owner := Fixture.BattleOwner.new()
	root.add_child(owner)
	owner.gameplay_modules = registry
	var weather := Weather.new()
	var weather_renderer := WeatherRenderer.new()
	for stage in range(1, 8):
		owner.current_stage = stage
		for width in [1334.0, 760.0]:
			owner.playfield_width = width
			var ball_builder := preload("res://scripts/ball/ball_update_context.gd").new()
			var ball := ball_builder.build_update_context(owner)
			var actor_update := preload("res://scripts/core/battle_update_context.gd").new()
			var player := preload("res://scripts/core/battle_scene_player_control_config_builder.gd").new().build_config(owner, registry, "smasher", actor_update)
			var ai := actor_update.build_boss_ai_context(owner, registry)
			var effects := preload("res://scripts/core/battle_update_effects_owner_context_builder.gd").new().build_context(owner, registry, "smasher", {})
			var draw := preload("res://scripts/core/battle_draw_playfield_scene_context.gd").new().build(owner, Vector2.ZERO, registry)
			var actors := preload("res://scripts/core/battle_draw_actor_context.gd").new().build(draw, {})
			var scene_config := preload("res://scripts/core/battle_scene_config.gd").new().build_draw_context(owner)
			var pillar := preload("res://scripts/core/battle_draw_pillar_context.gd").new().build_scene_context(owner, Vector2(1920, 1080), {}, 0.0)
			for context: Dictionary in [ball, player, ai, effects, draw, actors, scene_config, pillar]:
				_expect(float(context.get("width", -1.0)) == width, "owner width stage=%d width=%s" % [stage, width])
				_expect(Bounds.get_right(context) == width, "bounds provider")
			_expect(Bounds.get_right({"width": width}) == width, "abbreviated width-only bounds")
			_expect(Bounds.get_right({"width": width, "play_right": width - 30.0}) == width - 30.0, "explicit bound precedence")
			var motion := Motion.new()
			var scene := {"ball_pos": Vector2(width - 80.0, 400), "ball_vel": Vector2(-2, -10), "ball_impact_boost": 1.0}
			var ghost := GhostSpy.new()
			motion.apply_power_motion(scene, 1.0, ball, {"power_motion_controller": PowerMotion.new(), "power_state": ghost})
			_expect(float(ghost.seen.get("width", -1.0)) == width, "frame -> power controller -> ghost motion")
			_expect(float(ghost.seen.get("height", -1.0)) == 750.0, "ghost height")
			var wheel := WheelSpy.new()
			motion.apply_smasher_wheel_rebound(scene, 1.0, ball, {"smasher_wheel_state": wheel})
			_expect(float(wheel.seen.get("width", -1.0)) == width, "rebound abbreviated dictionary")
			var overdrive := OverdriveSpy.new()
			motion.apply_smasher_overdrive(scene, 1.0, ball, {"smasher_overdrive_state": overdrive})
			_expect(float(overdrive.seen.get("width", -1.0)) == width, "overdrive abbreviated dictionary")
			for key in ["smasher_recovery_state", "smasher_cleanse_state", "smasher_overdrive_state", "smasher_plasma_state", "smasher_shield_kiting_state"]:
				var skill := SkillSpy.new()
				PlayerController.new().update(1.0 / 60.0, 0, Vector2(300, 688), 0.0, player, {key: skill})
				_expect(float(skill.seen.get("width", -1.0)) == width, "update_input reaches " + key)
			var viper := preload("res://scripts/characters/viper_player_controller.gd").new()
			var commando := preload("res://scripts/characters/commando_player_controller.gd").new()
			var viper_input := ViperInputSpy.new()
			for wrapper: Object in [viper, commando]:
				var forwarded := ForwardSpy.new()
				wrapper.shared_controller = forwarded
				var character := "viper" if wrapper == viper else "commando"
				var config := preload("res://scripts/core/battle_scene_player_control_config_builder.gd").new().build_config(owner, registry, character, actor_update)
				wrapper.update(1.0 / 60.0, 0, Vector2(300, 688), 0.0, config, {"viper_skill_runtime": viper_input})
				_expect(forwarded.seen.get("width") == width, character + " movement copy preserves width")
			_expect(viper_input.seen.get("width") == width, "Viper activation copy preserves width")
			weather.update(owner, registry, 0.0)
			weather_renderer.build_visual_snapshot(weather)
			_expect(weather.get_weather_context().width == width and weather_renderer.get("_field_width") == width, "weather owner -> reduced context -> renderer")
			var predictor := Prediction.new()
			var turn := TurnSpy.new()
			predictor.set("_turn_inertia_resolver", turn)
			predictor._simulated_evasion_clears_the_ball(
				{"width": width, "boss_center_x": width - 100.0, "boss_y": Policy.get_boss_lane_y(width)},
				Vector2(width - 100.0, 300), Vector2(0, -10), 1.0, 100.0,
				width - 100.0, -1.0, 150.0, 70.0)
			_expect(turn.first_center == width - 100.0, "prediction simulation consumes width without play_right")
	# PW-11(2026-09-16): 탑 등정 종료(RUN_SETTLEMENT)를 포함한 전투-위 비전투 국면은 프레임 동기화가 층 폭을 유지한다.
	var settlement_flow := SettlementFlow.new()
	var flow_registry := FlowRegistry.new()
	flow_registry.flow = settlement_flow
	for stage in range(1, 8):
		owner.current_stage = stage
		for phase in ["RUN_SETTLEMENT", "ENDING_CHOICE", "FAKE_ENDING_TEASER", "GAUNTLET_TRANSITION"]:
			settlement_flow.phase = phase
			owner.playfield_width = 1334.0
			_expect(Policy.sync_frame(owner, flow_registry) == 1334.0 and owner.playfield_width == 1334.0, "%s retains width stage=%d" % [phase, stage])
			owner.playfield_width = 760.0
			_expect(Policy.sync_frame(owner, flow_registry) == 1334.0, "%s promotes 760 → 1334 stage=%d" % [phase, stage])
	settlement_flow.active = false
	owner.playfield_width = 760.0
	_expect(Policy.sync_frame(owner, flow_registry) == 760.0, "inactive flow leaves width alone (negative)")
	owner.free()
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("wide_context_width_audit_smoke: ok stages=7 widths=2 roots=8 motion=3 input=5 wrappers=2 viper_input=1 weather=1 prediction=1")
	quit(0 if _failures.is_empty() else 1)

func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
