extends SceneTree

const Policy := preload("res://scripts/core/battle_playfield_width_policy.gd")

class Owner extends RefCounted:
	var current_stage := 1
	var playfield_width := 760.0

class Flow extends RefCounted:
	var active := true
	var phase := "COMBAT"
	func is_active() -> bool:
		return active
	func get_phase_name() -> String:
		return phase

class Registry extends RefCounted:
	var flow_id := 0
	func get_cached_instance(key: String) -> Object:
		return instance_from_id(flow_id) if key == "tower_ascent_flow_owner" and flow_id != 0 else null

var _failures: Array[String] = []


func _init() -> void:
	_expect(Policy.get_boss_movement_scale(760.0) == 1.0, "760 boss movement unchanged")
	_expect(is_equal_approx(Policy.get_boss_movement_scale(1334.0), 1334.0 / 760.0), "wide boss crossing-time ratio")
	_expect(Policy.get_player_movement_scale(760.0) == 1.0, "760 player movement unchanged")
	_expect(is_equal_approx(Policy.get_player_movement_scale(1334.0), Policy.PLAYER_WIDE_MOVEMENT_SCALE) and Policy.PLAYER_WIDE_MOVEMENT_SCALE == 1.5, "wide player movement scale 1.5 (PW-6 B, user decision)")
	_expect(Policy.get_player_dash_distance_scale(760.0) == 1.0 and is_equal_approx(Policy.get_player_dash_distance_scale(1334.0), 1.3), "wide dash distance scale 1.3, 760 unchanged")
	var owner := Owner.new()
	var registry := Registry.new()
	var flow := Flow.new()
	_expect(Policy.get_width(null) == 760.0, "null fallback")
	_expect(Policy.width_for_stage(1) == Policy.STAGE1_PLAYFIELD_WIDTH, "stage 1 width")
	for stage in range(2, 8):
		_expect(Policy.width_for_stage(stage) == 1334.0, "PW-9 released stage width")
	_expect(Policy.width_for_stage(8) == 760.0, "unreleased stage width")
	_expect(Policy.apply_stage_entry(owner) == Policy.STAGE1_PLAYFIELD_WIDTH and owner.playfield_width == Policy.STAGE1_PLAYFIELD_WIDTH, "entry writes width")
	_expect(Policy.sync_frame(owner, null) == Policy.STAGE1_PLAYFIELD_WIDTH, "no registry preserves entry")
	_expect(Policy.sync_frame(owner, registry) == Policy.STAGE1_PLAYFIELD_WIDTH, "no flow preserves entry")
	registry.flow_id = flow.get_instance_id()
	flow.active = false
	_expect(Policy.sync_frame(owner, registry) == Policy.STAGE1_PLAYFIELD_WIDTH, "inactive flow preserves entry")
	flow.active = true
	for phase in ["NODE_MODAL", "RUN_SETTLEMENT", "ENDING_CHOICE", "GAUNTLET_TRANSITION", "FAKE_ENDING_TEASER"]:
		owner.playfield_width = Policy.STAGE1_PLAYFIELD_WIDTH
		flow.phase = phase
		_expect(Policy.sync_frame(owner, registry) == 760.0, phase + " demotes")
		_expect(Policy.sync_frame(owner, registry) == 760.0, phase + " idempotent")
	for phase in ["COMBAT", "MAP_TRANSITION", "ROUTE_AIM"]:
		owner.playfield_width = 760.0
		flow.phase = phase
		_expect(Policy.sync_frame(owner, registry) == Policy.STAGE1_PLAYFIELD_WIDTH, phase + " promotes")
		_expect(Policy.sync_frame(owner, registry) == Policy.STAGE1_PLAYFIELD_WIDTH, phase + " idempotent")
	flow.phase = "MAP_OVERLAY"
	for width in [760.0, Policy.STAGE1_PLAYFIELD_WIDTH]:
		owner.playfield_width = width
		_expect(Policy.sync_frame(owner, registry) == width, "overlay retains underlying width")
	owner.current_stage = 2
	flow.phase = "COMBAT"
	_expect(Policy.sync_frame(owner, registry) == 1334.0, "stage 2 combat")
	_expect(Policy.apply_stage_entry(owner) == 1334.0, "stage 2 entry")
	if _failures.is_empty():
		print("battle_playfield_width_policy_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
