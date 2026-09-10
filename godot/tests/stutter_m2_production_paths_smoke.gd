extends SceneTree

const Counts := preload("res://scripts/core/battle_perf_content_counters.gd")
const PerfLogger := preload("res://scripts/core/battle_perf_logger.gd")
const Bounce := preload("res://scripts/ball/paddle_bounce_controller.gd")
const BounceState := preload("res://scripts/ball/paddle_bounce_state.gd")
const Payloads := preload("res://scripts/ball/ball_effect_payload_factory.gd")
const Akamu := preload("res://scripts/stages/stage7/stage7_akamu_state.gd")
const Flow := preload("res://scripts/core/battle_frame_flow_controller.gd")
const Driver := preload("res://scripts/core/battle_scene_update_driver.gd")
const Fixture := preload("res://tools/stutter_m2_content_fixture.gd")
const BattleState := preload("res://scripts/core/battle_scene_state.gd")

var _failures := 0
var _effect_updates := 0


class OwnerFixture extends RefCounted:
	var scene_state := BattleState.new()
	func _get(key: StringName) -> Variant:
		return scene_state.get_value(str(key)) if scene_state.has_key(str(key)) else null


class CacheFixture extends RefCounted:
	var instance_cache: Dictionary = {}


class RegistryFixture extends RefCounted:
	var cache := CacheFixture.new()
	var logger: Object
	func get_instance(key: String) -> Object:
		return logger if key == "battle_perf_logger" else get_cached_instance(key)
	func get_cached_instance(key: String) -> Object:
		return cache.instance_cache.get(Fixture.FLOW_PATH) if key == "battle_frame_flow_controller" else null


class CallbackFixture extends RefCounted:
	var callbacks: Dictionary = {}
	func build_frame_callbacks(_owner: Object, _registry: Object) -> Dictionary:
		return callbacks


func _expect(okay: bool, message: String) -> void:
	if not okay:
		_failures += 1
		push_error("M2_PRODUCTION_SEAL: " + message)


func _init() -> void:
	var logger := PerfLogger.new()
	logger.log_checked = true
	logger.log_enabled = true
	logger.reset_content_window()
	var before := Counts.snapshot()
	var bounce := Bounce.new()
	var context := {"ball_pos": Vector2(380, 80), "ball_vel": Vector2(0, -12)}
	_expect(bounce.bounce(330, 100, false, context, {}).is_empty(), "rejected bounce has no contact")
	_expect(Counts.paddle_contacts == int(before.paddle_contacts), "negative paddle leg")
	var reflected := bounce.bounce(330, 100, false, context, {"paddle_bounce_state": BounceState.new()})
	_expect(not reflected.is_empty() and (reflected.ball_vel as Vector2).y > 0, "production paddle actually reflects ball")
	_expect(Counts.paddle_contacts == int(before.paddle_contacts) + 1, "accepted production reflection counted once")
	var spawn_before := Counts.vfx_spawns
	var payload := Payloads.build_ghost_trail_point(Vector2.ONE, 0.5, 4.0)
	_expect(payload.pos == Vector2.ONE and Counts.vfx_spawns == spawn_before + 1, "production payload creation counted")
	var state := Akamu.new()
	state.debug_seed_rng(71207)
	state.debug_set_gauge(100.0)
	state.debug_set_shuriken_cooldown_remaining(0.0, 8.0)
	var cast_before := Counts.boss_casts
	var battle_context := {"current_stage": 7, "selected_character_type": "smasher", "ball_active": true,
		"waiting_for_serve": false, "boss_pos": Vector2(330, 25), "boss_paddle_width": 100.0,
		"boss_hitbox_height": 40.0, "player_pos": Vector2(302.5, 690),
		"player_paddle_size": Vector2(155, 50), "player_speed": 5.0,
		"special_gauge": 100.0, "gauge_max": 500.0, "dash_snapshot": {}}
	state.update(1.0 / 72.0, battle_context)
	_expect(bool(state.debug_get_shuriken_snapshot().casting), "production scheduler starts a ready shuriken")
	_expect(Counts.boss_casts == cast_before + 1, "production cast counted once")
	state.update(1.0 / 72.0, battle_context)
	_expect(Counts.boss_casts == cast_before + 1, "ongoing cast not recounted")
	var row := logger._build_content_window()
	_expect(row.paddle_contacts == 1 and row.boss_casts == 1 and row.vfx_spawns >= 1, "logger window includes production events")
	logger.reset_content_window()
	row = logger._build_content_window()
	_expect(row.paddle_contacts == 0 and row.boss_casts == 0 and row.vfx_spawns == 0, "next window excludes earlier events")

	var owner := OwnerFixture.new()
	owner.scene_state.set_value("ball_pos", Vector2(700, 400))
	owner.scene_state.set_value("ball_vel", Vector2(0, 10))
	owner.scene_state.set_value("player_pos", Vector2(350, 680))
	var registry := RegistryFixture.new()
	registry.logger = logger
	var flow := Flow.new()
	registry.cache.instance_cache[Fixture.FLOW_PATH] = flow
	var callbacks := CallbackFixture.new()
	callbacks.callbacks = {"update_effects": Callable(self, "_effects")}
	var driver := Driver.new()
	driver._callbacks = callbacks
	var content := Fixture.new()
	_expect(content.install(owner, registry, "A", 0), "A uses actual production scene-state keys")
	driver.update(owner, registry, 1.0 / 72.0)
	_expect(Input.is_action_pressed("ui_right") and _effect_updates == 1, "A reaches real flow callbacks through real timed driver")
	content.retire(registry)
	var synthetic := Fixture.new()
	_expect(synthetic.install(owner, registry, "B", 10000), "B decorates production flow")
	driver.update(owner, registry, 1.0 / 72.0)
	_expect(_effect_updates == 2 and synthetic.update_calls == 1, "B retains production updates")
	_expect(int(logger.samples["physics.update_driver.flow_update"].count) == 2, "unchanged production timer measures both arms")
	synthetic.retire(registry)
	if _failures == 0:
		print("stutter_m2_production_paths_smoke: ok")
	quit(0 if _failures == 0 else 1)


func _effects(_delta: float) -> void:
	_effect_updates += 1
