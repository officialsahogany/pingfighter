extends SceneTree

const BallMotionCollisionDetector := preload("res://scripts/ball/ball_motion_collision_detector.gd")
const BallMotionEventProcessor := preload("res://scripts/ball/ball_motion_event_processor.gd")
const BallMotionStepper := preload("res://scripts/ball/ball_motion_stepper.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const SmasherSkillConfig := preload("res://scripts/characters/smasher_skill_config.gd")
const SmasherSkillOrbTooltipRenderer := preload("res://scripts/hud/smasher_skill_orb_tooltip_renderer.gd")
const WarpGateState := preload("res://scripts/characters/smasher_warp_gate_state.gd")


class FakePaddleBounceController:
	var received_context: Dictionary = {}
	var received_deps: Dictionary = {}

	func bounce(
		_paddle_x: float,
		_paddle_w: float,
		_is_player: bool,
		context: Dictionary,
		deps: Dictionary,
		_callbacks: Dictionary
	) -> Dictionary:
		received_context = context
		received_deps = deps
		var incoming: Vector2 = context.get("ball_vel", Vector2(0.0, 12.0))
		return {
			"ball_pos": context.get("ball_pos", Vector2.ZERO),
			"ball_vel": Vector2(incoming.x, -maxf(1.0, absf(incoming.y))),
			"player_collision_cooldown": 5.0,
			"power_activated": false,
			"drive_activated": false,
		}


class FakeLaunchSkill:
	var launch_calls := 0
	var reflection_calls := 0

	func try_launch_on_player_hit(_ball_vel: Vector2, _context: Dictionary, _deps: Dictionary) -> Dictionary:
		launch_calls += 1
		return {"launched": true}

	func notify_ball_reflected(_ball_vel: Vector2, _impact_pos: Vector2) -> void:
		reflection_calls += 1


class FakePendingSkill:
	pass


class FakeDashState:
	func is_active() -> bool:
		return true

	func is_recovering() -> bool:
		return false

	func get_snapshot() -> Dictionary:
		return {"active": true, "recovering": false}


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	LanguageSettings.set_test_locale_override("ko")
	var config: Object = SmasherSkillConfig.new()
	var skill_data: Dictionary = config.get_skill_data("warp_gate")
	_expect(str(skill_data.get("description", "")).contains("2초"), "Korean warp gate tooltip should explain the 2-second afterimage")
	_expect(str(skill_data.get("description", "")).contains("한 번"), "warp gate tooltip should explain the one-return limit")
	_expect(int(skill_data.get("description_max_lines", 0)) >= 7, "expanded warp gate tooltip should reserve enough rendered lines")
	var tooltip_renderer: Object = SmasherSkillOrbTooltipRenderer.new()
	var tooltip_text_width: float = SmasherSkillOrbTooltipRenderer.TOOLTIP_WIDTH - SmasherSkillOrbTooltipRenderer.PADDING * 2.0
	for language in ["ko", "en", "zh", "ja", "es", "pt-BR", "ru"]:
		LanguageSettings.set_test_locale_override(language)
		var localized_data: Dictionary = SmasherSkillConfig.new().get_skill_data("warp_gate")
		_expect(str(localized_data.get("description", "")).contains("2"), "%s warp gate tooltip should localize the 2-second afterimage" % language)
		var wrapped_lines: Array = tooltip_renderer.call(
			"_wrap_text",
			str(localized_data.get("description", "")),
			ThemeDB.fallback_font,
			12,
			tooltip_text_width,
			99
		)
		_expect(wrapped_lines.size() <= int(localized_data.get("description_max_lines", 5)), "%s rendered warp gate description should not be clipped" % language)
	LanguageSettings.set_test_locale_override("")

	var warp_gate: Object = WarpGateState.new()
	var afterimage: Object = warp_gate.get_afterimage_state_for_tests()
	var paddle_size := Vector2(155.0, 50.0)
	warp_gate.active = true
	var wrap_result: Dictionary = warp_gate.wrap_player_position(
		Vector2(-4.0, 700.0),
		paddle_size,
		100.0,
		{"current_msec": 1000}
	)
	_expect(bool(wrap_result.get("wrapped", false)), "the first wall overshoot frame should start the afterimage production path")
	_expect(afterimage.is_hit_available(), "a gate crossing should arm one afterimage return")
	_expect(afterimage.get_active_until_msec() == 3000, "afterimage collision window should last exactly 2 seconds")

	afterimage.update(1150, Vector2(510.0, 700.0), paddle_size)
	afterimage.update(1300, Vector2(420.0, 700.0), paddle_size)
	afterimage.update(1450, Vector2(330.0, 700.0), paddle_size)
	var samples: Array = warp_gate.get_actor_draw_context(Vector2(330.0, 700.0), paddle_size).get("warp_gate_afterimage_samples", [])
	_expect(samples.size() == 3, "moving during the afterimage window should leave a bounded path trail")
	_expect(float(samples[0].get("alpha", 0.0)) < float(samples[2].get("alpha", 0.0)), "the rear/oldest afterimage should fade before newer samples")

	# A dash crossing must seed the entry side immediately, then keep sampling the
	# post-portal dash by distance even though 150 ms has not elapsed.
	warp_gate.update_input({}, 1590, 100.0, Vector2(570.0, 700.0), {
		"paddle_width": 155.0,
		"paddle_height": 50.0,
	}, {})
	wrap_result = warp_gate.wrap_player_position(
		Vector2(609.0, 700.0),
		paddle_size,
		100.0,
		{"current_msec": 1600, "dash_state": FakeDashState.new()}
	)
	_expect(bool(wrap_result.get("wrapped", false)), "a dash traversal should refresh the afterimage")
	_expect(afterimage.get_sample_count() >= 3, "a dash crossing should immediately seed multiple ghosts across the portal")
	warp_gate.end_msec = 100000
	warp_gate.update_effects(1.0, {
		"current_msec": 1616,
		"player_pos": Vector2(74.0, 700.0),
		"player_paddle_size": paddle_size,
		"dash_snapshot": {"active": true},
	}, {})
	var dash_samples: Array = warp_gate.get_actor_draw_context(Vector2(74.0, 700.0), paddle_size).get("warp_gate_afterimage_samples", [])
	_expect(dash_samples.size() >= 5, "post-portal dash motion should add distance-spaced ghosts before the normal 150 ms interval")
	_expect(float(dash_samples[0].get("player_pos", Vector2.ZERO).x) > 500.0, "dash trail should retain the entry-side rear ghost")
	_expect(float(dash_samples[-1].get("player_pos", Vector2.ZERO).x) < 100.0, "dash trail should continue behind the player on the exit side")
	_expect(float(dash_samples[0].get("alpha", 0.0)) < float(dash_samples[-1].get("alpha", 0.0)), "the rear dash ghost should fade before the newest exit-side ghost")
	var dash_sample_count: int = dash_samples.size()
	warp_gate.update_effects(1.0, {
		"current_msec": 1632,
		"player_pos": Vector2(80.0, 700.0),
		"player_paddle_size": paddle_size,
		"dash_snapshot": {"active": true},
	}, {})
	_expect(afterimage.get_sample_count() == dash_sample_count, "sub-spacing dash motion should not overfill the bounded trail")

	# Mirror the production path through the left wall as the reverse leg.
	warp_gate.update_input({}, 1640, 100.0, Vector2(35.0, 700.0), {
		"paddle_width": 155.0,
		"paddle_height": 50.0,
	}, {})
	wrap_result = warp_gate.wrap_player_position(
		Vector2(-4.0, 700.0),
		paddle_size,
		100.0,
		{"current_msec": 1640, "dash_state": FakeDashState.new()}
	)
	_expect(bool(wrap_result.get("wrapped", false)), "a leftward dash traversal should refresh the mirrored trail")
	warp_gate.update_effects(1.0, {
		"current_msec": 1656,
		"player_pos": Vector2(531.0, 700.0),
		"player_paddle_size": paddle_size,
		"dash_snapshot": {"active": true},
	}, {})
	dash_samples = warp_gate.get_actor_draw_context(Vector2(531.0, 700.0), paddle_size).get("warp_gate_afterimage_samples", [])
	_expect(dash_samples.size() >= 5, "leftward post-portal dash motion should also add distance-spaced ghosts")
	_expect(float(dash_samples[0].get("player_pos", Vector2.ZERO).x) < 100.0, "leftward dash trail should retain the left entry-side rear ghost")
	_expect(float(dash_samples[-1].get("player_pos", Vector2.ZERO).x) > 500.0, "leftward dash trail should continue behind the player on the right exit side")
	dash_sample_count = dash_samples.size()

	var collision_context: Dictionary = warp_gate.get_ball_collision_context(Vector2(330.0, 700.0), paddle_size)
	var collision_entries: Array = collision_context.get("warp_gate_afterimage_rects", [])
	_expect(collision_entries.size() == dash_sample_count, "every armed dash ghost should expose a production collision rect")
	var entry: Dictionary = collision_entries[0]
	var afterimage_rect: Rect2 = entry.get("rect", Rect2())
	var ball_pos := afterimage_rect.get_center()
	var detector: Object = BallMotionCollisionDetector.new()
	var detector_context := {
		"player_pos": Vector2(330.0, 700.0),
		"player_paddle_size": paddle_size,
		"player_collision_cooldown": 0.0,
		"player_guard_available": true,
		"hitbox_padding": 5.0,
		"warp_gate_afterimage_rects": collision_entries,
	}
	var collision: Dictionary = detector.check_paddles(ball_pos, Vector2(0.0, 12.0), 28.6, detector_context)
	_expect(str(collision.get("event", "")) == "player_paddle", "ball should meet the afterimage through the production paddle detector")
	_expect(bool(collision.get("warp_gate_afterimage_hit", false)), "detector should mark the virtual paddle as a warp-gate afterimage")
	_expect(int(collision.get("warp_gate_afterimage_id", -1)) == int(entry.get("id", -2)), "detector should preserve the hit sample id")

	# Production event routing may reuse the normal bounce, but it must lock and
	# detach every pending Han Miryang contact skill before doing so.
	var bounce_controller := FakePaddleBounceController.new()
	var overdrive := FakeLaunchSkill.new()
	var void_phantom := FakeLaunchSkill.new()
	var deps := {
		"motion_stepper": BallMotionStepper.new(),
		"paddle_bounce_controller": bounce_controller,
		"smasher_warp_gate_state": warp_gate,
		"smasher_overdrive_state": overdrive,
		"smasher_void_phantom_state": void_phantom,
		"smasher_wheel_state": FakePendingSkill.new(),
		"smasher_cleanse_state": FakePendingSkill.new(),
		"smasher_magnum_grip_state": FakePendingSkill.new(),
		"power_state": FakePendingSkill.new(),
		"skill_state": FakePendingSkill.new(),
	}
	var scene := {
		"ball_pos": ball_pos,
		"ball_vel": Vector2(0.0, 12.0),
		"ball_impact_boost": 1.0,
		"player_collision_cooldown": 0.0,
		"boss_collision_cooldown": 0.0,
	}
	var event_context := detector_context.duplicate()
	event_context.merge(collision_context, true)
	event_context["selected_character_type"] = "smasher"
	event_context["ball_size"] = 28.6
	event_context["width"] = 760.0
	event_context["height"] = 750.0
	var processor: Object = BallMotionEventProcessor.new()
	processor.step_motion(scene, 1.0, event_context, deps, {})
	_expect(_as_vector2(scene.get("ball_vel", Vector2.ZERO)).y < 0.0, "afterimage should return the ball with a normal upward reflection")
	_expect(bool(bounce_controller.received_context.get("warp_gate_afterimage_hit", false)), "afterimage identity should reach the normal bounce context")
	_expect(bool(bounce_controller.received_deps.get("player_skill_input_locked", false)), "afterimage bounce should lock player skill input")
	for detached_key in ["power_state", "skill_state", "smasher_cleanse_state", "smasher_magnum_grip_state", "smasher_wheel_state", "smasher_void_phantom_state"]:
		_expect(not bounce_controller.received_deps.has(detached_key), "%s should not be consumed by an afterimage return" % detached_key)
	_expect(overdrive.launch_calls == 0 and overdrive.reflection_calls == 0, "Thunderbolt Meteor should neither launch nor advance on an afterimage return")
	_expect(void_phantom.launch_calls == 0, "Void Phantom should not launch on an afterimage return")
	_expect(not afterimage.is_hit_available() and afterimage.get_sample_count() == 0, "one ball return should consume the complete afterimage trail")
	_expect(afterimage.get_smoke_puffs().size() >= 2, "consumed trail should dissolve into smoke along the path and impact")
	_expect(afterimage.get_collision_entries_for_tests().is_empty(), "consumed afterimage should immediately lose collision")

	afterimage.update(2300, Vector2(330.0, 700.0), paddle_size)
	_expect(afterimage.get_smoke_puffs().is_empty(), "afterimage smoke should clean itself up after its short lifetime")
	afterimage.start(3000, Vector2(330.0, 700.0), paddle_size)
	afterimage.update(5000, Vector2(420.0, 700.0), paddle_size)
	_expect(not afterimage.is_hit_available(), "afterimage collision should expire at the 2-second boundary")
	_expect(afterimage.get_sample_count() == 0, "afterimage visuals should not outlive the 2-second window")
	warp_gate.pause_between_rounds(5000)
	_expect(not afterimage.needs_update(), "round pause should clear afterimage gameplay and presentation state")

	# The bounce spy retains the copied deps (including itself); break that test-only cycle
	# before the deferred exit so every production RefCounted can be released.
	bounce_controller.received_deps.clear()
	call_deferred("_finish", 0)
	print("warp_gate_afterimage_smoke: ok")


func _finish(exit_code: int) -> void:
	quit(exit_code)


func _as_vector2(value: Variant) -> Vector2:
	return value if value is Vector2 else Vector2.ZERO


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	push_error(message)
	quit(1)
