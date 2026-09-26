extends SceneTree

# 해동청 비행선 추락 폭발·파편 씰 (사용자 2026-09-26 "바닥에 닿아서 폭발할때 연출이없음").
# 1) 땅 폭발 구역이 그리기 문맥 키 "crash_blast_zone" 으로 렌더러까지 간다(147e369f8 의 "crash_bl ast_zone" 오타로 9월 내내 안 그려졌다).
# 2) 땅에 닿는 프레임에 추락 그림 자체가 조각으로 나뉘어 그 자리에서 출발하고, 튀어 흩어졌다가 사라진다.
# 3) 연출 난수는 게임 난수를 건드리지 않고, 라운드 리셋·리셋이 조각을 치우며, 실제 그리기 경로가 오류 없이 돈다.

const CommandoSkillConfig := preload("res://scripts/characters/commando_skill_config.gd")
const CommandoSkillState := preload("res://scripts/characters/commando_skill_state.gd")
const CommandoSupplyDropState := preload("res://scripts/characters/commando_supply_drop_state.gd")
const CommandoSupplyDropPresentationRenderer := preload("res://scripts/characters/commando_supply_drop_presentation_renderer.gd")
const CommandoSupplyDropAircraftSpriteRenderer := preload("res://scripts/characters/commando_supply_drop_aircraft_sprite_renderer.gd")
const ShatterState := preload("res://scripts/characters/commando_supply_drop_aircraft_shatter_state.gd")
const GrenadeExplosionDrawer := preload("res://scripts/effects/grenade_explosion_drawer.gd")

var _failures: Array[String] = []


class DrawProbe:
	extends Node2D

	var context: Dictionary = {}
	var draw_count := 0

	func _draw() -> void:
		draw_count += 1
		CommandoSupplyDropPresentationRenderer.draw(self, context)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_verify_blast_zone_reaches_renderer()
	_verify_shards_start_on_the_sprite()
	_verify_debris_flies_bounces_and_expires()
	_verify_presentation_rng_is_independent()
	_verify_round_reset_clears_debris()
	await _verify_real_draw_pass()
	if _failures.is_empty():
		print("commando_supply_drop_aircraft_shatter_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _verify_blast_zone_reaches_renderer() -> void:
	var supply_state: Object = _crash_to_ground({"commando_supply_drop_aircraft_arrival_delay": 0.0})
	var context: Dictionary = supply_state.call("_build_presentation_context", Vector2.ZERO)
	for key in context.keys():
		_expect(str(key).find(" ") < 0, "presentation context keys must not contain spaces: %s" % str(key))
	var zone: Dictionary = context.get("crash_blast_zone", {})
	_expect(not zone.is_empty(), "the ground crash should publish crash_blast_zone to the renderer")
	_expect(bool(zone.get("active", false)), "the published blast zone should be active on the impact frame")
	_expect(str(zone.get("explosion_style", "")) == GrenadeExplosionDrawer.FIRE_SUPPORT_EXPLOSION_STYLE, "the ground crash should use the large airstrike explosion")
	_expect(is_equal_approx(float(zone.get("radius", 0.0)), CommandoSupplyDropState.AIRCRAFT_CRASH_KNOCKBACK_RADIUS), "explosion size should match the shove radius")
	_expect(bool(zone.get("soft_smoke", false)), "the crash explosion should draw its smoke as soft puffs, not hard discs")
	var plan: Dictionary = CommandoSupplyDropPresentationRenderer.build_draw_plan(context)
	_expect(not (plan.get("crash_blast_zone", {}) as Dictionary).is_empty(), "the renderer plan should carry the blast zone")
	_expect(not (plan.get("aircraft_shatter", {}) as Dictionary).is_empty(), "the renderer plan should carry the aircraft shatter")


func _verify_shards_start_on_the_sprite() -> void:
	var supply_state: Object = _crash_to_ground({"commando_supply_drop_aircraft_arrival_delay": 0.0})
	var snapshot: Dictionary = supply_state.get_snapshot()
	var impact: Vector2 = snapshot.get("aircraft_pos", Vector2.ZERO)
	var data: Dictionary = supply_state.call("_build_presentation_context", Vector2.ZERO).get("aircraft_shatter", {})
	var shards: Array = data.get("shards", [])
	_expect(shards.size() == ShatterState.GRID_COLS * ShatterState.GRID_ROWS * 2, "the crash sprite should split into the full triangle grid")
	_expect(int(data.get("frame", -1)) == CommandoSupplyDropAircraftSpriteRenderer.CRASH_FRAME_COUNT - 1, "shards should cut the last crash frame, the one on screen at impact")
	_expect(str(data.get("direction", "")) == str(snapshot.get("aircraft_direction", "?")), "shards should use the crashing aircraft's facing sheet")
	var draw_size: Vector2 = CommandoSupplyDropAircraftSpriteRenderer.CRASH_DRAW_SIZE
	var half_diag: float = draw_size.length() * 0.5 + 0.5
	var area := 0.0
	var inside := true
	for shard_value in shards:
		var shard: Dictionary = shard_value
		var points: PackedVector2Array = shard["points"]
		var pos: Vector2 = shard["pos"]
		var rot: float = float(shard["rot"])
		var world := PackedVector2Array()
		for point in points:
			var p: Vector2 = pos + point.rotated(rot)
			world.append(p)
			if p.distance_to(impact) > half_diag:
				inside = false
		area += absf((world[1] - world[0]).cross(world[2] - world[0])) * 0.5
	_expect(inside, "every shard vertex should start on the crash sprite, not somewhere else")
	_expect(absf(area - draw_size.x * draw_size.y) < draw_size.x * draw_size.y * 0.01, "the shards together should cover the whole sprite (area %.1f)" % area)
	_expect((data.get("chips", []) as Array).size() == ShatterState.SCRAP_WOOD_COUNT + ShatterState.SCRAP_ROPE_COUNT, "wood and rope chips should fly with the shards")
	_expect((data.get("hanji", []) as Array).size() == ShatterState.SCRAP_HANJI_COUNT, "hanji scraps should fly with the shards")
	_expect((data.get("embers", []) as Array).size() == ShatterState.EMBER_COUNT, "embers should rise from the wreck")


func _verify_debris_flies_bounces_and_expires() -> void:
	var supply_state: Object = _crash_to_ground({"commando_supply_drop_aircraft_arrival_delay": 0.0})
	var impact: Vector2 = supply_state.get_snapshot().get("aircraft_pos", Vector2.ZERO)
	var start_spread := _mean_shard_distance(supply_state, impact)
	var rose := false
	var bounced := false
	for _step in range(60):
		supply_state.update(1.0 / 60.0, {})
		for shard_value in _shatter_data(supply_state).get("shards", []):
			var shard: Dictionary = shard_value
			if (shard["pos"] as Vector2).y < impact.y - 40.0:
				rose = true
			if int(shard["bounces"]) > 0:
				bounced = true
	var spread := _mean_shard_distance(supply_state, impact)
	_expect(spread > start_spread + 60.0, "shards should fly apart (mean distance %.1f -> %.1f)" % [start_spread, spread])
	_expect(rose, "some shards should be thrown up out of the blast")
	_expect(bounced, "shards should hit the ground and bounce")
	_expect(supply_state.has_visible_effects(), "falling debris should keep the supply renderer alive")
	for _step in range(150):
		supply_state.update(1.0 / 60.0, {})
	var data := _shatter_data(supply_state)
	_expect((data.get("shards", []) as Array).is_empty() and (data.get("hanji", []) as Array).is_empty(), "all debris should settle and fade out")
	_expect(not supply_state.has_visible_effects(), "the crash visuals should end once the debris is gone")


func _verify_presentation_rng_is_independent() -> void:
	seed(424242)
	var control_a := randi()
	var control_b := randi()
	seed(424242)
	var shatter: Object = ShatterState.new()
	shatter.spawn(Vector2(380.0, 660.0), "left_to_right", 0.45, 15, Vector2(148.0, 148.0))
	for _step in range(30):
		shatter.advance(1.0 / 60.0)
	_expect(randi() == control_a and randi() == control_b, "crash debris must not consume the global gameplay RNG")
	var twin: Object = ShatterState.new()
	twin.spawn(Vector2(380.0, 660.0), "left_to_right", 0.45, 15, Vector2(148.0, 148.0))
	var first: Dictionary = (twin.get_draw_data().get("shards", []) as Array)[7]
	var fresh: Object = ShatterState.new()
	fresh.spawn(Vector2(380.0, 660.0), "left_to_right", 0.45, 15, Vector2(148.0, 148.0))
	var again: Dictionary = (fresh.get_draw_data().get("shards", []) as Array)[7]
	_expect((first["vel"] as Vector2).is_equal_approx(again["vel"]), "the same crash should shatter the same way (seeded presentation RNG)")


func _verify_round_reset_clears_debris() -> void:
	var supply_state: Object = _crash_to_ground({"commando_supply_drop_aircraft_arrival_delay": 0.0})
	_expect(supply_state.has_visible_effects(), "setup: the crash should leave visible debris")
	supply_state.reset_round({})
	_expect((_shatter_data(supply_state).get("shards", []) as Array).is_empty(), "round reset should clear the crash debris with the blast")
	var second: Object = _crash_to_ground({"commando_supply_drop_aircraft_arrival_delay": 0.0})
	second.reset()
	var cleared := _shatter_data(second)
	_expect(
		(cleared.get("shards", []) as Array).is_empty()
		and (cleared.get("chips", []) as Array).is_empty()
		and (cleared.get("hanji", []) as Array).is_empty()
		and (cleared.get("embers", []) as Array).is_empty(),
		"reset should clear the crash debris"
	)


func _verify_real_draw_pass() -> void:
	var supply_state: Object = _crash_to_ground({"commando_supply_drop_aircraft_arrival_delay": 0.0})
	supply_state.update(0.12, {})
	var probe := DrawProbe.new()
	probe.context = supply_state.call("_build_presentation_context", Vector2.ZERO)
	get_root().add_child(probe)
	probe.queue_redraw()
	for _frame in range(3):
		await process_frame
	_expect(probe.draw_count > 0, "the real presentation draw should run with blast and shatter layers")
	probe.queue_free()
	await process_frame


func _crash_to_ground(deps: Dictionary) -> Object:
	var supply_state: Object = CommandoSupplyDropState.new()
	var skill_config: Object = CommandoSkillConfig.new()
	var skill_state: Object = CommandoSkillState.new()
	var activate_result: Dictionary = supply_state.update_input(
		{"down_pressed": true, "action_pressed": true},
		1.0,
		500.0,
		skill_config,
		skill_state,
		deps
	)
	_expect(bool(activate_result.get("activated", false)), "setup: supply drop should activate")
	supply_state.update(0.35, deps)
	for _step in range(200):
		if bool(supply_state.get_snapshot().get("aircraft_spawned", false)):
			break
		supply_state.update(0.05, deps)
	var aircraft_pos: Vector2 = supply_state.get_snapshot().get("aircraft_pos", Vector2.ZERO)
	for _step in range(40):
		if supply_state.resolve_ball_collision({
			"previous_ball_pos": aircraft_pos + Vector2(0.0, 22.0),
			"ball_pos": aircraft_pos,
			"ball_vel": Vector2(0.0, -12.0),
		}, {"ball_size": 28.6, "last_hit_by": "player"}, deps):
			break
		supply_state.update(0.05, deps)
		aircraft_pos = supply_state.get_snapshot().get("aircraft_pos", Vector2.ZERO)
	_expect(bool(supply_state.get_snapshot().get("aircraft_crashing", false)), "setup: the ball should shoot the aircraft down")
	var crash_steps := int(ceil(CommandoSupplyDropState.AIRCRAFT_CRASH_SECONDS / (1.0 / 60.0))) + 2
	for _step in range(crash_steps):
		var result: Dictionary = supply_state.update(1.0 / 60.0, deps)
		if bool(result.get("aircraft_exploded", false)):
			break
	_expect(bool(supply_state.get_snapshot().get("aircraft_exploded", false)), "setup: the aircraft should hit the ground")
	return supply_state


func _shatter_data(supply_state: Object) -> Dictionary:
	return supply_state.call("_build_presentation_context", Vector2.ZERO).get("aircraft_shatter", {})


func _mean_shard_distance(supply_state: Object, center: Vector2) -> float:
	var shards: Array = _shatter_data(supply_state).get("shards", [])
	if shards.is_empty():
		return 0.0
	var total := 0.0
	for shard_value in shards:
		total += ((shard_value as Dictionary)["pos"] as Vector2).distance_to(center)
	return total / float(shards.size())


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
