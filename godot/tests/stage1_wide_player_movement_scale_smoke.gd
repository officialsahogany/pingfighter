extends SceneTree

const Fixture := preload("res://tests/support/stage1_playfield_width_fixture.gd")
const Builder := preload("res://scripts/core/battle_scene_player_control_config_builder.gd")
const Update := preload("res://scripts/core/battle_update_context.gd")
const Policy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const Nimbus := preload("res://scripts/characters/smasher_nimbus_ride_state.gd")
var _failures: Array[String] = []

class Firearm extends RefCounted:
	func get_movement_speed_multiplier() -> float:
		return 0.6

class SharedController extends RefCounted:
	var seen: Dictionary = {}
	func update(_delta: float, _frame: int, _pos: Vector2, _speed: float, config: Dictionary, _deps: Dictionary) -> Dictionary:
		seen = config
		return {}

func _init() -> void:
	var owner := Fixture.SelectionOwner.new()
	var registry := Fixture.Registry.new()
	var builder := Builder.new()
	owner.set("playfield_width", 760.0)
	var legacy := builder.build_config(owner, registry, "smasher", Update.new())
	owner.set("playfield_width", 1334.0)
	# PW-8 이후 로프 밴드는 owner 의 player_pos.y(정책 플레이어 열)에서 온다: 실제 owner 처럼 채워 준다.
	owner.set("player_pos", Vector2(1334.0 * 0.5 - 77.5, Policy.get_player_lane_y(1334.0, 50.0)))
	var wide := builder.build_config(owner, registry, "smasher", Update.new())
	_expect(not legacy.has("hud_ropes"), "760 keeps the original movement context key set")
	_expect(wide.has("hud_ropes") and not wide.hud_ropes.is_empty(), "PW-4 wide context adds cached ropes")
	var scale := Policy.get_player_movement_scale(1334.0)
	if scale == 1.0:
		var normalized := wide.duplicate()
		normalized.width = legacy.width
		normalized.play_right = legacy.play_right
		# PW-4 adds contact dependencies, not speed scaling. Compare the same
		# legacy movement payload, with the new owner metadata sealed above.
		for key in ["hud_ropes", "hud_obstacle_hit_state", "rope_audio"]:
			normalized.erase(key)
		_expect(var_to_bytes(normalized) == var_to_bytes(legacy), "default wide movement config byte identity")
	else:
		_expect(wide.paddle_accel == legacy.paddle_accel * scale, "optional acceleration scales")
		_expect(wide.paddle_turn_decel == legacy.paddle_turn_decel * scale, "optional turning scales")
		_expect(wide.paddle_decel == legacy.paddle_decel, "release deceleration remains unchanged")
	var nimbus := Nimbus.new()
	nimbus.state = Nimbus.Phase.FLY
	var flying := nimbus.apply_movement_config(wide, 0.0, 1.0)
	_expect(is_equal_approx(flying.paddle_max_speed_multiplier, scale * 1.8), "Nimbus multiplies width knob by 1.8")
	var injected := {"width": 1334.0, "paddle_max_speed_multiplier": 1.2, "paddle_accel": 0.5, "paddle_turn_decel": 1.0}
	builder._apply_wide_movement_scale(injected)
	_expect(is_equal_approx(injected.paddle_max_speed_multiplier, 1.2 * scale), "prior movement factor survives")
	var commando := preload("res://scripts/characters/commando_player_controller.gd").new()
	var shared := SharedController.new()
	commando.shared_controller = shared
	commando.update(1.0 / 60.0, 0, Vector2(300, 700), 0.0, injected, {"commando_firearm_runtime": Firearm.new()})
	_expect(is_equal_approx(shared.seen.get("paddle_max_speed_multiplier", 0.0), 1.2 * scale * 0.6), "firearm multiplies rather than overwrites")
	print("PW2_REV1_PLAYER scale=", scale, " nimbus=", flying.paddle_max_speed_multiplier, " firearm=", shared.seen.get("paddle_max_speed_multiplier"))
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("stage1_wide_player_movement_scale_smoke: ok")
	quit(0 if _failures.is_empty() else 1)

func _expect(value: bool, message: String) -> void:
	if not value:
		_failures.append(message)
