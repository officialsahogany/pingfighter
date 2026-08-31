extends SceneTree

const BattleEffectsUpdateController := preload("res://scripts/effects/battle_effects_update_controller.gd")
const BossAiState := preload("res://scripts/ai/boss_ai_state.gd")
const GameplayStageModuleCatalog := preload("res://scripts/resources/gameplay_stage_module_catalog.gd")

const EVENT_MODULE_KEY := "stage2_monkey_banana_event"
const EXPECTED_EVENT_PATH := "res://scripts/stages/stage2/stage2_monkey_banana_event.gd"
const EXPECTED_THROW_SHEET_PATH := "res://assets/sprites/hud/stage2_monkey_throw_sheet_imagegen_v3.png"
const EXPECTED_BANANA_TEXTURE_PATH := "res://assets/sprites/items/banana.png"
const EXPECTED_THROW_SHEET_SHA256 := "E2EBAD3C86428EA6774547CF6123643BC910647E7AFA23A6C934C1B2FE10B0BE"
const EXPECTED_BANANA_TEXTURE_SHA256 := "23D292964445A4E02B3F829ABFD223E6C1AF7ECBE3D560515711343E96B72AC0"
const EPSILON_SEC := 0.001


class FakeAudio:
	extends RefCounted

	var update_count := 0
	var banana_throw_count := 0
	var banana_slip_count := 0

	func update(_delta: float) -> void:
		update_count += 1

	func play_banana_throw() -> void:
		banana_throw_count += 1

	func play_banana_slip() -> void:
		banana_slip_count += 1


var _failures: Array[String] = []


func _init() -> void:
	var event: Object = _instantiate_registered_event()
	if event != null:
		_verify_runtime_banana_assets(event)
		_verify_throw_flight_and_landing_timing(event)
		_verify_player_slip_timing(event)
		_verify_wall_slip_timing(event)
		_verify_boss_slip_timing(event)
		_verify_stage_gate_negative(event)

	if _failures.is_empty():
		print("stage2_monkey_banana_visual_contract_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _instantiate_registered_event() -> Object:
	var module_spec: Dictionary = GameplayStageModuleCatalog.MODULES.get(EVENT_MODULE_KEY, {})
	_expect(not module_spec.is_empty(), "stage module catalog should register the Stage 2 monkey-banana production owner")
	var module_path: String = str(module_spec.get("path", ""))
	_expect(module_path == EXPECTED_EVENT_PATH, "stage module catalog should route the monkey-banana event to its production owner")
	var event_script: Script = load(module_path) as Script
	_expect(event_script != null, "registered Stage 2 monkey-banana production script should load")
	if event_script == null:
		return null
	var event: Object = event_script.new()
	event.sync_layout(_build_context())
	return event


func _verify_runtime_banana_assets(event: Object) -> void:
	event.prewarm_assets()
	_expect(event.throw_sheet != null, "production event should prewarm the approved throw sheet")
	_expect(event.banana_texture != null, "production event should prewarm the shared combat banana texture")
	if event.throw_sheet == null or event.banana_texture == null:
		return

	_expect(event.MONKEY_THROW_SHEET_PATH == EXPECTED_THROW_SHEET_PATH, "production throw sheet path should remain the approved banana-in-hand sheet")
	_expect(event.BANANA_TEXTURE_PATH == EXPECTED_BANANA_TEXTURE_PATH, "production projectile path should remain the shared banana texture")
	_expect(event.throw_sheet.resource_path == EXPECTED_THROW_SHEET_PATH, "prewarmed production throw texture should resolve from the banana throw sheet")
	_expect(event.banana_texture.resource_path == EXPECTED_BANANA_TEXTURE_PATH, "prewarmed production projectile should resolve from banana.png")
	_expect(
		FileAccess.get_sha256(EXPECTED_THROW_SHEET_PATH).to_upper() == EXPECTED_THROW_SHEET_SHA256,
		"approved banana-in-hand throw sheet bytes should remain unchanged"
	)
	_expect(
		FileAccess.get_sha256(EXPECTED_BANANA_TEXTURE_PATH).to_upper() == EXPECTED_BANANA_TEXTURE_SHA256,
		"shared combat banana texture bytes should remain unchanged"
	)
	for rejected_token in ["gourd", "bottle", "liquor", "potion", "alcohol"]:
		_expect(event.throw_sheet.resource_path.to_lower().find(rejected_token) < 0, "throw sheet must not route to a %s visual" % rejected_token)
		_expect(event.banana_texture.resource_path.to_lower().find(rejected_token) < 0, "projectile must not route to a %s visual" % rejected_token)

	_expect(event.throw_sheet.get_size() == Vector2(1024.0, 128.0), "banana throw sheet should retain its 8 x 128px frame contract")
	_expect(event.banana_texture.get_size() == Vector2(32.0, 32.0), "combat banana should retain its 32px field texture contract")
	var banana_image: Image = event.banana_texture.get_image()
	_expect(banana_image != null and not banana_image.is_empty(), "runtime banana texture should expose imported pixels")
	if banana_image != null and not banana_image.is_empty():
		if banana_image.is_compressed():
			banana_image.decompress()
		var opaque_count := 0
		var banana_yellow_count := 0
		for y_value in range(banana_image.get_height()):
			for x_value in range(banana_image.get_width()):
				var pixel: Color = banana_image.get_pixel(x_value, y_value)
				if pixel.a > 8.0 / 255.0:
					opaque_count += 1
					if pixel.r >= 0.62 and pixel.g >= 0.42 and pixel.b <= 0.38:
						banana_yellow_count += 1
		_expect(opaque_count >= 80 and opaque_count <= 420, "banana field texture should remain a compact transparent cutout, not a filled bottle silhouette")
		_expect(banana_yellow_count >= 35, "banana field texture should retain its visible yellow fruit pixels")
		_expect(banana_image.get_pixel(0, 0).a <= 8.0 / 255.0, "banana field texture should keep a transparent corner")
		_expect(banana_image.get_pixel(31, 31).a <= 8.0 / 255.0, "banana field texture should keep the opposite corner transparent")

	_expect(event._get_throw_frame_index(event.MONKEY_THROW_RELEASE_SEC - 0.01) == 2, "throw sheet should still hold the banana immediately before release")
	_expect(event._get_throw_frame_index(event.MONKEY_THROW_RELEASE_SEC) == event.MONKEY_THROW_HAND_EMPTY_FRAME, "projectile release should coincide with the first hand-empty frame")


func _verify_throw_flight_and_landing_timing(event: Object) -> void:
	event.reset()
	var context := _build_noncolliding_context()
	var controller := BattleEffectsUpdateController.new()
	var audio := FakeAudio.new()
	_expect(event.force_spawn_monkey("left"), "production event should force-spawn the left pillar thrower")
	_expect(event.active_monkeys.size() == 1, "forced pillar thrower should enter the production event state")
	if event.active_monkeys.is_empty():
		return
	var monkey: Dictionary = event.active_monkeys[0]
	_expect(float(monkey.get("throw_delay", 0.0)) >= 1.5 and float(monkey.get("throw_delay", 0.0)) <= 3.0, "pillar throw wait should retain the 1.5-3.0 second timing window")
	monkey["state"] = "throwing"
	monkey["throw_timer"] = 0.0
	monkey["has_thrown"] = false
	# Keep the forced left-pillar fixture outside the playfield. The production
	# target roll spans the playfield, so every seed must travel inward.
	monkey["position"] = Vector2(_as_vector2(context.get("game_offset", Vector2.ZERO)).x - 64.0, 300.0)

	_step(controller, event, event.MONKEY_THROW_RELEASE_SEC - EPSILON_SEC, context, audio)
	_expect(event.bananas.is_empty(), "production update path must not release the banana before 2/7 second")
	_expect(audio.banana_throw_count == 0, "pre-release production tick must not play throw audio")
	_step(controller, event, EPSILON_SEC * 2.0, context, audio)
	_expect(event.bananas.size() == 1, "production update path should release exactly one banana when crossing 2/7 second")
	_expect(audio.banana_throw_count == 1, "banana release should play throw audio exactly once")
	_step(controller, event, 0.1, context, audio)
	_expect(event.bananas.size() == 1 and audio.banana_throw_count == 1, "subsequent throw ticks must not duplicate the projectile or audio")
	if event.bananas.is_empty():
		return

	var banana: Dictionary = event.bananas[0]
	_expect(str(banana.get("state", "")) == "flying", "released production payload should enter the flying state")
	_expect(_as_vector2(banana.get("start", Vector2.ZERO)).x < _as_vector2(banana.get("target", Vector2.ZERO)).x, "left-pillar throw should travel toward the playfield")
	banana["flight_progress"] = 0.0
	banana["position"] = _as_vector2(banana.get("start", Vector2.ZERO))
	_step(controller, event, 0.999, context, audio)
	_expect(str(banana.get("state", "")) == "flying", "banana should remain airborne immediately before the 1.0 second flight threshold")
	_expect(float(banana.get("flight_progress", 0.0)) >= 0.998, "airborne banana should advance through the production flight integrator")
	_step(controller, event, 0.002, context, audio)
	_expect(str(banana.get("state", "")) == "landed", "banana should land immediately after the 1.0 second flight threshold")
	_expect(_as_vector2(banana.get("position", Vector2.ZERO)).is_equal_approx(_as_vector2(banana.get("target", Vector2.ONE))), "landed banana should snap to its production target")

	_step(controller, event, 1.999, context, audio)
	_expect(event.bananas.size() == 1 and str(banana.get("state", "")) == "landed", "unstepped banana should remain for just under the 2.0 second landing window")
	_step(controller, event, 0.002, context, audio)
	_expect(event.bananas.is_empty(), "unstepped banana should expire immediately after the 2.0 second landing window")


func _verify_player_slip_timing(event: Object) -> void:
	event.reset()
	var context := _build_context()
	var controller := BattleEffectsUpdateController.new()
	var audio := FakeAudio.new()
	event.debug_spawn_landed_banana(Vector2(320.0, 700.0), true)
	var collision_result: Dictionary = _step(controller, event, 0.0, context, audio)
	_expect(event.is_player_slipping(), "landed banana should activate player slip through the production update controller")
	_expect(audio.banana_slip_count == 1, "player banana collision should play slip audio exactly once")
	_expect(collision_result.has("player_pos"), "player banana collision should publish the movement result through the effects controller")
	_expect(not event.bananas.is_empty() and str(event.bananas[0].get("state", "")) == "bursting", "stepped banana should enter the burst state")

	_step(controller, event, 0.799, context, audio)
	_expect(event.is_player_slipping(), "normal player slip should remain active immediately before 0.8 second")
	_step(controller, event, 0.002, context, audio)
	_expect(not event.is_player_slipping(), "normal player slip should end immediately after 0.8 second")
	_expect(audio.banana_slip_count == 1, "bursting banana must not retrigger player slip audio")


func _verify_wall_slip_timing(event: Object) -> void:
	event.reset()
	var context := _build_context()
	context["dash_snapshot"] = {"active": true, "direction": -1}
	var controller := BattleEffectsUpdateController.new()
	var audio := FakeAudio.new()
	event.debug_spawn_landed_banana(Vector2(320.0, 700.0), true)
	_step(controller, event, 0.0, context, audio)
	_expect(event.is_player_slipping() and event.player_wall_slip, "dash collision should preserve the wall-slip production branch")
	_expect(event.player_slip_direction == -1, "wall slip should inherit the active dash direction")
	_step(controller, event, 1.199, context, audio)
	_expect(event.is_player_slipping(), "wall slip should remain active immediately before 1.2 seconds")
	_step(controller, event, 0.002, context, audio)
	_expect(not event.is_player_slipping(), "wall slip should end immediately after 1.2 seconds")


func _verify_boss_slip_timing(event: Object) -> void:
	event.reset()
	var context := _build_context()
	context["player_pos"] = Vector2(-1000.0, -1000.0)
	context["boss_vel"] = 5.0
	var controller := BattleEffectsUpdateController.new()
	var audio := FakeAudio.new()
	event.debug_spawn_landed_banana(Vector2(340.0, 50.0), false)
	_step(controller, event, 0.0, context, audio)
	var boss_context: Dictionary = event.get_boss_ai_context()
	_expect(bool(boss_context.get("stage2_monkey_banana_boss_slip_active", false)), "landed banana should activate the boss slip context")
	_expect(int(boss_context.get("stage2_monkey_banana_boss_slip_direction", 0)) == 1, "boss slip should inherit positive boss movement")
	var boss_result: Dictionary = BossAiState.new().update(1.0 / 60.0, Vector2(300.0, 25.0), 5.0, boss_context)
	_expect(float(boss_result.get("boss_vel", 0.0)) > 0.0, "boss AI should consume the banana slip context and keep sliding forward")
	_expect(audio.banana_slip_count == 1, "boss banana collision should play slip audio exactly once")
	_step(controller, event, 0.999, context, audio)
	_expect(event.is_boss_slipping(), "boss slip should remain active immediately before 1.0 second")
	_step(controller, event, 0.002, context, audio)
	_expect(not event.is_boss_slipping(), "boss slip should end immediately after 1.0 second")


func _verify_stage_gate_negative(event: Object) -> void:
	event.reset()
	var context := _build_context()
	context["current_stage"] = 1
	var controller := BattleEffectsUpdateController.new()
	var audio := FakeAudio.new()
	event.debug_spawn_landed_banana(Vector2(320.0, 700.0), true)
	_step(controller, event, 1.0 / 60.0, context, audio)
	_expect(not event.is_player_slipping(), "non-Stage-2 effects update must not resolve banana collisions")
	_expect(audio.banana_slip_count == 0, "non-Stage-2 effects update must not play banana slip audio")
	_expect(event.bananas.size() == 1 and str(event.bananas[0].get("state", "")) == "landed", "non-Stage-2 effects update must leave the Stage 2 event untouched")


func _step(controller: Object, event: Object, delta: float, context: Dictionary, audio: Object) -> Dictionary:
	return controller.update(delta, context, {
		"stage2_monkey_banana_event": event,
		"audio": audio,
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
