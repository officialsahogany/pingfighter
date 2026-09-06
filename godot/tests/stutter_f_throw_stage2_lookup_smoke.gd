extends SceneTree

const ThrowController := preload("res://scripts/items/active_item_throw_controller.gd")
const Stage2SkillState := preload("res://scripts/stages/stage2/stage2_boss_skill_state.gd")

var _failures: Array[String] = []


class Registry:
	extends RefCounted
	var instances: Dictionary = {}
	var created: Array[String] = []

	func get_cached_instance(key: String) -> Object:
		return instances.get(key)

	func get_instance(key: String) -> Object:
		if key == "stage2_boss_skill_state" and not instances.has(key):
			created.append(key)
			instances[key] = Stage2SkillState.new()
		return instances.get(key)


func _init() -> void:
	var registry := Registry.new()
	var controller: Object = ThrowController.new()
	seed(90712)
	var expected_rng := randf()
	seed(90712)
	controller.grenade_boss_stun_timer_frames = 60.0
	controller.update(null, registry, 1.0 / 60.0)
	_expect(registry.created.is_empty(), "Other-stage throw update must not instantiate S2")
	_expect(not registry.instances.has("stage2_boss_skill_state"), "Missing immunity state must remain absent")
	_expect(controller.grenade_boss_stun_timer_frames == 59.0, "Missing S2 state must preserve normal stun decay")
	_expect(randf() == expected_rng, "Read-only immunity lookup must preserve authoritative RNG")

	# Use the real stage-owned state, including its independent RNG. The cache
	# optimization must preserve both inactive and active production behavior.
	var state: Object = Stage2SkillState.new()
	registry.instances["stage2_boss_skill_state"] = state
	var independent_rng: int = state.rng.state
	controller.update(null, registry, 1.0 / 60.0)
	_expect(controller.grenade_boss_stun_timer_frames == 58.0, "Cached inactive S2 must preserve stun")
	state.speed_defense_active = true
	state.speed_defense_timer = 2.25
	controller.grenade_boss_knockback_timer_frames = 12.0
	controller.grenade_boss_knockback_vel = 20.0
	controller.flare_boss_confused_timer_frames = 30.0
	controller.update(null, registry, 1.0 / 60.0)
	_expect(controller.grenade_boss_stun_timer_frames == 0.0, "Active S2 immunity must clear grenade stun")
	_expect(controller.grenade_boss_knockback_timer_frames == 0.0, "Active S2 immunity must clear knockback timer")
	_expect(controller.grenade_boss_knockback_vel == 0.0, "Active S2 immunity must clear knockback velocity")
	_expect(controller.flare_boss_confused_timer_frames == 0.0, "Active S2 immunity must clear flare confusion")
	_expect(state.speed_defense_active and state.speed_defense_timer == 2.25, "Lookup must not mutate stage-owned immunity")
	_expect(state.rng.state == independent_rng, "Lookup must not consume stage-owned RNG")
	if _failures.is_empty():
		print("stutter_f_throw_stage2_lookup_smoke: ok absent_no_creation=true cached_immunity_preserved=true rng_unchanged=true")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
