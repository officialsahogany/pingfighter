extends SceneTree

# Stage 2 golden banana: 50% roll at release, soft-glow presentation state
# advancing through the production effects controller, and exactly one 무혼
# (starpoint) drop routed through the shared `stage_background` dep when the
# golden banana is stomped by the player or the boss.

const BattleEffectsUpdateController := preload("res://scripts/effects/battle_effects_update_controller.gd")
const GameplayStageModuleCatalog := preload("res://scripts/resources/gameplay_stage_module_catalog.gd")
const Stage2PillarBackground := preload("res://scripts/stages/stage2/stage2_pillar_background.gd")

const EVENT_MODULE_KEY := "stage2_monkey_banana_event"
const ROLL_TRIALS := 400
const ROLL_SEED := 20260912


class FakeAudio:
	extends RefCounted

	var banana_throw_count := 0
	var banana_slip_count := 0

	func update(_delta: float) -> void:
		pass

	func play_banana_throw() -> void:
		banana_throw_count += 1

	func play_banana_slip() -> void:
		banana_slip_count += 1


class FakeStageBackground:
	extends RefCounted

	var spawn_calls: Array = []
	var update_count := 0

	func update(_delta: float, _context: Dictionary, _deps: Dictionary) -> void:
		update_count += 1

	func spawn_starpoint_drop(pos: Vector2, source_type: String = "", _deps: Dictionary = {}, _context: Dictionary = {}) -> void:
		spawn_calls.append({"pos": pos, "source_type": source_type})


var _failures: Array[String] = []


func _init() -> void:
	var event: Object = _instantiate_registered_event()
	if event != null:
		_verify_release_roll_distribution(event)
		_verify_golden_presentation_state_advances(event)
		_verify_player_stomp_drops_one_muhon(event)
		_verify_boss_stomp_drops_one_muhon(event)
		_verify_plain_banana_drops_nothing(event)
		_verify_missing_background_dep_is_safe(event)
		_verify_real_pillar_background_route(event)

	if _failures.is_empty():
		print("stage2_golden_banana_muhon_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _instantiate_registered_event() -> Object:
	var module_spec: Dictionary = GameplayStageModuleCatalog.MODULES.get(EVENT_MODULE_KEY, {})
	_expect(not module_spec.is_empty(), "stage module catalog should register the Stage 2 monkey-banana production owner")
	var event_script: Script = load(str(module_spec.get("path", ""))) as Script
	_expect(event_script != null, "registered Stage 2 monkey-banana production script should load")
	if event_script == null:
		return null
	var event: Object = event_script.new()
	event.sync_layout(_build_context())
	event.prewarm_assets()
	return event


func _verify_release_roll_distribution(event: Object) -> void:
	event.reset()
	_expect(is_equal_approx(float(event.GOLDEN_BANANA_PROBABILITY), 0.5), "golden banana probability should be the requested 50%")
	_expect(int(event.GOLDEN_BANANA_MUHON_DROP_COUNT) == 1, "golden banana should drop exactly one 무혼")
	var snapshot: Dictionary = event.get_debug_snapshot()
	_expect(is_equal_approx(float(snapshot.get("golden_banana_probability", 0.0)), 0.5), "debug snapshot should publish the golden roll probability")

	event.rng.seed = ROLL_SEED
	var monkey := {"position": Vector2(300.0, 300.0), "side": "left", "facing_right": true}
	var golden_count := 0
	var plain_count := 0
	for _trial in range(ROLL_TRIALS):
		event._throw_banana(monkey, {})
	_expect(event.bananas.size() == ROLL_TRIALS, "every production release should append one banana payload")
	for banana_value in event.bananas:
		var banana: Dictionary = banana_value
		_expect(banana.has("golden"), "released banana payload should carry the golden flag")
		_expect(is_zero_approx(float(banana.get("age", -1.0))), "released banana payload should start its presentation clock at zero")
		if bool(banana.get("golden", false)):
			golden_count += 1
		else:
			plain_count += 1
	var golden_ratio: float = float(golden_count) / float(ROLL_TRIALS)
	_expect(golden_count > 0 and plain_count > 0, "seeded release rolls should produce both golden and plain bananas")
	_expect(
		golden_ratio >= 0.40 and golden_ratio <= 0.60,
		"seeded golden ratio should sit near 50%% (got %d / %d)" % [golden_count, ROLL_TRIALS]
	)
	event.reset()


func _verify_golden_presentation_state_advances(event: Object) -> void:
	event.reset()
	var context := _build_noncolliding_context()
	var controller := BattleEffectsUpdateController.new()
	var audio := FakeAudio.new()
	var background := FakeStageBackground.new()
	event.debug_spawn_landed_banana(Vector2(320.0, 400.0), true, true)
	var banana: Dictionary = event.bananas[0]
	_expect(bool(banana.get("golden", false)), "debug landed golden banana should carry the golden flag")
	_step(controller, event, 0.25, context, audio, background)
	_step(controller, event, 0.25, context, audio, background)
	_expect(float(banana.get("age", 0.0)) >= 0.499, "golden halo clock must advance through the production effects controller")
	_expect(str(banana.get("state", "")) == "landed", "unstepped golden banana should remain landed")
	_expect(background.spawn_calls.is_empty(), "an unstepped golden banana must not drop 무혼")
	_step(controller, event, 1.6, context, audio, background)
	_expect(event.bananas.is_empty(), "unstepped golden banana should expire on the shared landing window")
	_expect(background.spawn_calls.is_empty(), "an expired golden banana must not drop 무혼")


func _verify_player_stomp_drops_one_muhon(event: Object) -> void:
	event.reset()
	var context := _build_context()
	var controller := BattleEffectsUpdateController.new()
	var audio := FakeAudio.new()
	var background := FakeStageBackground.new()
	var spawn_pos := Vector2(320.0, 700.0)
	event.debug_spawn_landed_banana(spawn_pos, true, true)
	_step(controller, event, 0.0, context, audio, background)
	_expect(event.is_player_slipping(), "golden banana must keep the player slip contract")
	_expect(audio.banana_slip_count == 1, "golden banana stomp should play slip audio exactly once")
	_expect(not event.bananas.is_empty() and str(event.bananas[0].get("state", "")) == "bursting", "stomped golden banana should burst")
	_expect(background.spawn_calls.size() == 1, "player stomp on a golden banana should drop exactly one 무혼")
	if background.spawn_calls.size() == 1:
		var call: Dictionary = background.spawn_calls[0]
		_expect(str(call.get("source_type", "")) == "golden_banana", "무혼 drop should be tagged with the golden banana source")
		_expect(_as_vector2(call.get("pos", Vector2.ZERO)).is_equal_approx(spawn_pos), "무혼 drop should spawn at the stomped banana position")
	var particles: Array = event.bananas[0].get("particles", [])
	_expect(particles.size() >= 16, "golden burst should use the richer particle budget")
	for particle_value in particles:
		var color: Color = (particle_value as Dictionary).get("color", Color.BLACK)
		_expect(event.GOLDEN_BURST_COLORS.has(color), "golden burst particles should use the golden palette")
	_step(controller, event, 0.2, context, audio, background)
	_step(controller, event, 0.3, context, audio, background)
	_expect(event.bananas.is_empty(), "golden burst should expire on the shared burst window")
	_expect(background.spawn_calls.size() == 1, "bursting golden banana must not drop a second 무혼")
	_expect(audio.banana_slip_count == 1, "bursting golden banana must not retrigger slip audio")


func _verify_boss_stomp_drops_one_muhon(event: Object) -> void:
	event.reset()
	var context := _build_context()
	context["player_pos"] = Vector2(-1000.0, -1000.0)
	context["boss_vel"] = 5.0
	var controller := BattleEffectsUpdateController.new()
	var audio := FakeAudio.new()
	var background := FakeStageBackground.new()
	event.debug_spawn_landed_banana(Vector2(340.0, 50.0), false, true)
	_step(controller, event, 0.0, context, audio, background)
	_expect(event.is_boss_slipping(), "golden banana must keep the boss slip contract")
	_expect(background.spawn_calls.size() == 1, "boss stomp on a golden banana should drop exactly one 무혼")
	_step(controller, event, 0.5, context, audio, background)
	_expect(background.spawn_calls.size() == 1, "boss-stomped golden banana must not drop a second 무혼")


func _verify_plain_banana_drops_nothing(event: Object) -> void:
	event.reset()
	var context := _build_context()
	var controller := BattleEffectsUpdateController.new()
	var audio := FakeAudio.new()
	var background := FakeStageBackground.new()
	event.debug_spawn_landed_banana(Vector2(320.0, 700.0), true, false)
	_step(controller, event, 0.0, context, audio, background)
	_expect(event.is_player_slipping(), "plain banana should keep slipping the player")
	_expect(background.spawn_calls.is_empty(), "plain banana stomp must not drop 무혼")
	var particles: Array = event.bananas[0].get("particles", [])
	for particle_value in particles:
		var color: Color = (particle_value as Dictionary).get("color", Color.BLACK)
		_expect(event.BURST_COLORS.has(color), "plain burst particles should keep the plain palette")


func _verify_missing_background_dep_is_safe(event: Object) -> void:
	event.reset()
	var context := _build_context()
	var controller := BattleEffectsUpdateController.new()
	var audio := FakeAudio.new()
	event.debug_spawn_landed_banana(Vector2(320.0, 700.0), true, true)
	controller.update(0.0, context, {"stage2_monkey_banana_event": event, "audio": audio})
	_expect(event.is_player_slipping(), "golden banana without a background dep should still slip the player")
	_expect(str(event.bananas[0].get("state", "")) == "bursting", "golden banana without a background dep should still burst")


# The production route: effects controller -> banana event -> real Stage 2
# pillar background -> starpoint coordinator -> retained starpoint state.
func _verify_real_pillar_background_route(event: Object) -> void:
	event.reset()
	var context := _build_context()
	var controller := BattleEffectsUpdateController.new()
	var audio := FakeAudio.new()
	var background := Stage2PillarBackground.new()
	background.reset()
	_expect(background.starpoint_drops.is_empty(), "fresh Stage 2 background should hold no starpoint drops")
	var spawn_pos := Vector2(320.0, 700.0)
	event.debug_spawn_landed_banana(spawn_pos, true, true)
	controller.update(0.0, context, {
		"stage2_monkey_banana_event": event,
		"audio": audio,
		"stage_background": background,
	})
	_expect(background.starpoint_drops.size() == 1, "golden banana stomp should append exactly one 무혼 drop to the real Stage 2 starpoint state")
	if background.starpoint_drops.size() == 1:
		var drop: Dictionary = background.starpoint_drops[0]
		_expect(_as_vector2(drop.get("pos", Vector2.ZERO)).is_equal_approx(spawn_pos), "real 무혼 drop should start at the stomped banana position")
		_expect(float(drop.get("life", 0.0)) > 0.0, "real 무혼 drop should carry a positive lifetime")
	_expect(not background.starpoint_particles.is_empty(), "golden banana 무혼 drop should emit the shared starpoint spawn particles")


func _step(controller: Object, event: Object, delta: float, context: Dictionary, audio: Object, background: Object) -> Dictionary:
	return controller.update(delta, context, {
		"stage2_monkey_banana_event": event,
		"audio": audio,
		"stage_background": background,
	})


func _build_context() -> Dictionary:
	return {
		"current_stage": 2,
		"width": 760.0,
		"height": 750.0,
		"view_size": Vector2(1488.0, 918.0),
		"game_offset": Vector2(364.0, 84.0),
		"game_size": Vector2(760.0, 750.0),
		"player_pos": Vector2(280.0, 690.0),
		"player_paddle_size": Vector2(155.0, 50.0),
		"dash_snapshot": {"active": false, "direction": 0},
		"boss_pos": Vector2(300.0, 25.0),
		"boss_vel": 0.0,
		"boss_paddle_width": 100.0,
		"boss_hitbox_height": 40.0,
		"special_gauge": 0.0,
		"ball_active": true,
	}


func _build_noncolliding_context() -> Dictionary:
	var context := _build_context()
	context["player_pos"] = Vector2(-1000.0, -1000.0)
	context["boss_pos"] = Vector2(-1000.0, -1000.0)
	return context


func _as_vector2(value: Variant) -> Vector2:
	if value is Vector2:
		return value
	return Vector2.ZERO


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
