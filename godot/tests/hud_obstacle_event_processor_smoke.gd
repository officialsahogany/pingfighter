extends SceneTree

const Fixture := preload("res://tests/support/hud_obstacle_fixture.gd")
const Processor := preload("res://scripts/ball/ball_motion_event_processor.gd")
const Cleanup := preload("res://scripts/ball/ball_round_cleanup.gd")
var _failures: Array[String] = []

class Audio extends RefCounted:
	var calls := 0
	var charges := 0
	var speed := 0.0
	func play_wall_hit(value: float, _x: float = 0.0) -> void:
		calls += 1
		speed = value
	func play_gauge_full() -> void:
		charges += 1

class Effects extends RefCounted:
	var calls := 0
	var kind := ""
	var strength := 0.0
	func register_hit_pulse(_pos: Vector2, _vel: Vector2, amount: float, type: String) -> void:
		calls += 1
		kind = type
		strength = amount

class Rewards extends RefCounted:
	var gold_calls := 0
	var gauge_calls := 0
	func award_perk_fusion_wall_bounce_gold(_context: Dictionary, _deps: Dictionary) -> int:
		gold_calls += 1
		return 0
	func apply_chargebag_wall_bounce_gauge(gauge: float, _context: Dictionary, _deps: Dictionary) -> float:
		gauge_calls += 1
		return gauge + 10.0

class Overdrive extends RefCounted:
	var calls := 0
	func notify_ball_reflected(_vel: Vector2, _pos: Vector2) -> void:
		calls += 1

class Items extends RefCounted:
	var calls := 0
	func use_slot(_index: int, _owner: Object, _registry: Object) -> bool:
		calls += 1
		return true

func _init() -> void:
	var fixture := Fixture.new()
	var audio := Audio.new()
	var effects := Effects.new()
	var rewards := Rewards.new()
	var overdrive := Overdrive.new()
	var deps := fixture.deps
	deps.merge({"audio": audio, "ball_effects": effects, "runtime_perk_state": rewards,
		"mythic_item_runtime": rewards, "smasher_overdrive_state": overdrive}, true)
	var context := fixture.context
	context.current_msec = 1000
	var scene := {"ball_pos": Vector2(227, 650), "ball_vel": Vector2(-20, 0), "ball_impact_boost": 1.0, "special_gauge": 123.0}
	var processor := Processor.new()
	processor.step_motion(scene, 1.0, context, deps, {})
	_expect(audio.calls == 1 and audio.speed == 20.0, "one wall cue with normal impact speed")
	_expect(effects.calls == 1 and effects.kind == "hud_obstacle" and effects.strength == 0.58, "one dedicated hit pulse")
	_expect(fixture.hits.last_hit_msec.get("player_gauge", -1) == 1000, "register exact bumper timestamp")
	_expect(rewards.gold_calls == 0 and rewards.gauge_calls == 0 and scene.special_gauge == 123.0, "no gold or chargebag award")
	_expect(Processor.OVERDRIVE_REFLECTION_EVENTS.has("hud_obstacle") and overdrive.calls == 1, "actual overdrive reflection notification")
	_expect(fixture.hits.brightness("player_gauge", 1000) == 0.60, "initial brightness +60 percent")
	_expect(is_equal_approx(fixture.hits.brightness("player_gauge", 1125), 0.30), "half pulse at 125ms")
	_expect(fixture.hits.brightness("player_gauge", 1250) == 0.0, "pulse expires at 250ms")
	# Positive control: spies must observe the ordinary wall's award path.
	scene.ball_pos = Vector2(1318, 300)
	scene.ball_vel = Vector2(20, 0)
	processor.step_motion(scene, 1.0, context, deps, {})
	_expect(rewards.gold_calls == 1 and rewards.gauge_calls == 1, "ordinary wall reward spies are live")
	_expect(fixture.hits.consecutive_hits == 1, "wall keeps bumper streak")
	fixture.hits.observe_event("player_paddle")
	_expect(fixture.hits.consecutive_hits == 0, "paddle breaks streak")
	for boundary in ["serve", "reset", "score", "inactive", "demotion"]:
		fixture.hits.register_hit("boss_orb", 1500)
		if boundary == "serve":
			Cleanup.new().reset_for_serve({"hud_obstacle_hit_state": fixture.hits})
		elif boundary == "reset":
			Cleanup.new().reset_for_ball_reset({"registry": fixture.registry})
		elif boundary == "score":
			fixture.hits.observe_event("player_scored")
		else:
			fixture.owner.set("ball_active", boundary != "inactive")
			fixture.owner.set("playfield_width", 760.0 if boundary == "demotion" else 1334.0)
			fixture.builder.build_update_context(fixture.owner)
		_expect(fixture.hits.last_hit_msec.is_empty() and fixture.hits.consecutive_hits == 0, boundary + " clears feedback and streak")
	_check_item_contact()
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("hud_obstacle_event_processor_smoke: ok")
	quit(0 if _failures.is_empty() else 1)

func _check_item_contact() -> void:
	for hitter in ["player", "boss", ""]:
		# Real item consumption is covered by the payload/refund smokes; this
		# probe catches any attempted dispatch alongside physical presentation.
		var item := Fixture.new()
		var slots := [{"name": "gauge_charge"}]
		item.owner.set("active_item_slots", slots)
		var items := Items.new()
		var rect: Rect2
		for obstacle in item.context.hud_obstacles:
			if obstacle.id == "item_slot_0": rect = obstacle.rect
		var audio := Audio.new()
		var effects := Effects.new()
		item.deps.merge({"audio": audio, "ball_effects": effects, "active_item_runtime": items,
			"owner": item.owner, "registry": item.registry}, true)
		item.context.last_hit_by = hitter
		var scene := {"ball_pos": Vector2(rect.position.x - 22, rect.get_center().y), "ball_vel": Vector2(20, 0), "ball_impact_boost": 1.0}
		Processor.new().step_motion(scene, 1.0, item.context, item.deps, {})
		_expect(scene.ball_vel.x < 0.0, "PW7 item rect reflects " + hitter)
		_expect(audio.calls == 1 and audio.charges == 0, "PW7 item wall cue without charge cue")
		_expect(effects.calls == 1 and effects.kind == "hud_obstacle" and effects.strength == 0.58, "PW7 item default ring pulse")
		_expect(item.hits.last_hit_msec.has("item_slot_0") and item.hits.last_payload_msec.is_empty(), "PW7 item contact record without payload")
		_expect(items.calls == 0 and item.owner.get("active_item_slots") == slots, "PW7 item retained without any use dispatch")
		item.deps.clear()
		item.owner.set("gameplay_modules", null)
		item.registry.modules.clear()

func _expect(value: bool, label: String) -> void:
	if not value:
		_failures.append(label)
