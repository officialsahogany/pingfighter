extends SceneTree

const SourceContractFunctionBody := preload("res://tests/source_contract_function_body.gd")

const BallMotionCollisionDetector := preload("res://scripts/ball/ball_motion_collision_detector.gd")
const BlacksmithThorShieldState := preload("res://scripts/characters/blacksmith_thor_shield_state.gd")
const BlacksmithPlayerController := preload("res://scripts/characters/blacksmith_player_controller.gd")
const PlayerMovementState := preload("res://scripts/characters/player_movement_state.gd")
const SmasherDashState := preload("res://scripts/characters/smasher_dash_state.gd")
const PlayerCharacterRuntime := preload("res://scripts/characters/player_character_runtime.gd")
const BattleResources := preload("res://scripts/resources/battle_resources.gd")
const PaddleBouncePlayerPostHitHandler := preload("res://scripts/ball/paddle_bounce_player_post_hit_handler.gd")
const PaddleBounceEventRouter := preload("res://scripts/ball/paddle_bounce_event_router.gd")
const ActorAnimationState := preload("res://scripts/characters/actor_animation_state.gd")
const BattleEffectsUpdateController := preload("res://scripts/effects/battle_effects_update_controller.gd")
const Stage1PlayerSpriteRenderer := preload("res://scripts/stages/stage1/stage1_player_sprite_renderer.gd")
const BattleLoadingTips := preload("res://scripts/core/battle_loading_tips.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")

var _failures: Array[String] = []


class AudioStub:
	var calls: Array[String] = []

	func play_thor_shield_open() -> void:
		calls.append("open")

	func play_thor_shield_close() -> void:
		calls.append("close")

	func play_thor_shield_swing() -> void:
		calls.append("swing")

	func play_thor_shield_block() -> void:
		calls.append("block")


class InputReaderStub:
	var snapshot: Dictionary = {}

	func get_snapshot() -> Dictionary:
		return snapshot


func _init() -> void:
	_verify_runtime_routing()
	_verify_imagegen_stretch_draw_path()
	_verify_stretch_texture_in_prewarm_specs()
	_verify_shield_open_close_visual_states()
	_verify_shield_open_swing_and_speed()
	_verify_shield_collision_and_hit_reward()
	_verify_hitbox_tracks_visible_shield()
	_verify_shield_hit_repositions_to_shield_surface()
	_verify_single_tick_per_dual_path_frame()
	_verify_mid_open_input_and_hits_keep_deploying()
	_verify_unlimited_shield_never_breaks()
	_verify_raised_shield_blocks_dash()
	_verify_deploy_anim_locks_movement()
	_verify_dedicated_audio_cues()
	_verify_shield_root_stops_residual_speed()
	_verify_repeat_contact_keeps_block_feedback()
	_verify_folded_hitbox_tracks_tilted_art()
	_verify_swing_motion_table_matches_original_frames()
	_verify_swing_sequence_carries_player_through_controller()
	_verify_player_facing_name_is_byeorak_shield()
	_verify_swing_level_trigger_and_sequence_gates()
	_verify_guard_turn_brakes_before_reversing()
	_verify_guard_collision_replaces_paddle_hitbox()
	_verify_moving_plate_guards_with_body()
	_verify_swing_hitbox_follows_tilted_plate()
	_verify_swing_pose_winds_up_then_sweeps_continuously()
	_verify_guard_blocks_do_not_start_paddle_swing()
	_verify_guard_pose_outranks_paddle_hit_sheet()
	_verify_deploy_pose_profile_rides_painted_shield()
	_verify_folded_plate_leans_with_painted_shield()
	_verify_open_plate_is_wider_and_flatter()
	_verify_plate_unfolds_gradually()
	_verify_plate_slices_keep_emblem_round()

	if _failures.is_empty():
		print("blacksmith_thor_shield_runtime_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _verify_runtime_routing() -> void:
	var runtime: Object = PlayerCharacterRuntime.new()
	_expect(runtime.normalize("blacksmith") == "blacksmith", "Blacksmith should normalize to blacksmith")
	_expect(runtime.normalize("baltor") == "blacksmith", "Baltor alias should normalize to blacksmith")
	_expect(runtime.normalize("kohaku") == "blacksmith", "Kohaku alias should normalize to blacksmith")
	_expect(runtime.get_player_controller_key("blacksmith") == "blacksmith_player_controller", "Blacksmith should route to its player controller")
	_expect(runtime.get_input_reader_key("blacksmith") == "blacksmith_input_reader", "Blacksmith should route to its input reader")
	_expect(runtime.get_skill_state_key("blacksmith") == "blacksmith_skill_state", "Blacksmith should expose its skill-state compatibility shell")
	_expect(runtime.get_combo_state_key("blacksmith") == "", "Blacksmith should not inherit Smasher combo state")


func _verify_imagegen_stretch_draw_path() -> void:
	var source: String = FileAccess.get_file_as_string("res://scripts/characters/blacksmith_thor_shield_state.gd")
	var draw_body: String = _function_body(source, "func draw(")
	_expect(draw_body.find("_draw_integrated_thor_shield_stretch_texture") >= 0, "Thor Shield draw should use the imagegen stretch texture path")
	_expect(draw_body.find("_draw_original_thor_shield_plate") < 0, "Thor Shield draw must not fall back to the legacy procedural canopy")
	# The shield body must gate on the stretch texture, NOT on the overhead deploy
	# sheet. Coupling the body render to `has_blacksmith_thor_shield_deploy_sheet`
	# silently hid the shield whenever the stretch texture was missing from the cache.
	_expect(draw_body.find("has_blacksmith_thor_shield_deploy_sheet") < 0, "Thor Shield draw body must not gate the stretch render on the overhead deploy sheet")
	# User 2026-10-05 "지워뿌라": 벼리 holds the plate on both hands, so the old umbrella handle
	# (rod behind the plate, gold grip disc and hand dot on top) must not come back.
	var plate_body: String = _function_body(source, "func _draw_integrated_thor_shield_stretch_texture(")
	_expect(plate_body.find("draw_primitive") >= 0, "Fixture: the plate draw body should be found (it submits the plate slices)")
	_expect(source.find("_draw_integrated_thor_shield_handle") < 0, "The old umbrella handle draw must stay removed")
	for primitive in ["draw_circle", "draw_line", "draw_polyline"]:
		_expect(plate_body.find(str(primitive)) < 0, "The plate draw must not paint a handle (%s)" % primitive)


func _verify_stretch_texture_in_prewarm_specs() -> void:
	# Regression guard for the "shield never appears" bug: the stretch-shield PNG
	# must live in the blacksmith texture SPEC list, not only in the direct
	# `_load_blacksmith_player_textures` loader. The runtime boot / stage-transition
	# prewarm path (`prewarm_transition_textures_step` -> `_get_player_texture_specs`)
	# is what fills `_resource_cache` in normal gameplay; a spec omission leaves
	# `blacksmith_thor_shield_stretch_texture` null at runtime even though the PNG is
	# on disk and `load_all` would have loaded it on the synchronous fallback path.
	var resources: Object = BattleResources.new()
	var specs: Variant = resources.call("_get_blacksmith_player_texture_specs", false, false)
	var found := false
	if specs is Array:
		for spec in specs:
			if not (spec is Dictionary):
				continue
			var keys_value: Variant = spec.get("keys", [])
			if keys_value is Array and (keys_value as Array).has("blacksmith_thor_shield_stretch_texture"):
				found = true
				break
	_expect(found, "Blacksmith prewarm texture specs must include blacksmith_thor_shield_stretch_texture so the shield body loads in normal gameplay")


func _verify_shield_open_swing_and_speed() -> void:
	var state: Object = BlacksmithThorShieldState.new()
	var config := {
		"paddle_width": 155.0,
		"paddle_height": 50.0,
		"player_skill_input_locked": false,
	}
	var open_result: Dictionary = state.update_input(
		0.016,
		{"up_just_pressed": true, "action_just_pressed": false, "blacksmith_swing_direction": 0},
		1000,
		90.0,
		Vector2(302.5, 700.0),
		config,
		{}
	)
	_expect(bool(open_result.get("blacksmith_umbrella_open", false)), "Up input should open Thor Shield")
	_expect(float(state.get_player_speed_multiplier()) < 0.26, "Open Thor Shield should slow movement to the legacy guard rate")
	state.update_input(
		0.80,
		{"up_just_pressed": false, "action_just_pressed": true, "blacksmith_swing_direction": -1},
		1800,
		90.0,
		Vector2(302.5, 700.0),
		config,
		{}
	)
	var swing_snapshot: Dictionary = state.get_snapshot()
	_expect(bool(swing_snapshot.get("blacksmith_umbrella_swing_active", false)), "Action plus horizontal input should start Thor Shield swing")
	_expect(int(swing_snapshot.get("blacksmith_umbrella_swing_direction", 0)) == -1, "Swing direction should preserve the exclusive horizontal input")


func _verify_shield_open_close_visual_states() -> void:
	var state: Object = BlacksmithThorShieldState.new()
	var config := {
		"paddle_width": 155.0,
		"paddle_height": 50.0,
		"player_skill_input_locked": false,
	}
	var closed_snapshot: Dictionary = state.get_snapshot()
	_expect(str(closed_snapshot.get("blacksmith_umbrella_visual_state", "")) == "closed", "Thor Shield should start in the folded visual state")
	_expect(bool(closed_snapshot.get("blacksmith_umbrella_folded", false)), "Closed Thor Shield snapshot should mark folded=true")
	_expect(is_zero_approx(float(closed_snapshot.get("blacksmith_umbrella_open_ratio", -1.0))), "Closed Thor Shield open ratio should be 0")
	_expect(int(closed_snapshot.get("blacksmith_umbrella_anim_direction", 0)) == 1, "Closed Thor Shield should reset to the opening/default direction")

	var opening_snapshot: Dictionary = state.update_input(
		0.0,
		{"up_just_pressed": true, "action_just_pressed": false, "blacksmith_swing_direction": 0},
		1000,
		75.0,
		Vector2(302.5, 700.0),
		config,
		{}
	)
	_expect(bool(opening_snapshot.get("blacksmith_umbrella_open", false)), "Opening Thor Shield should keep the umbrella-open flag")
	_expect(str(opening_snapshot.get("blacksmith_umbrella_visual_state", "")) == "opening", "Up input should publish the opening Thor Shield visual state")
	_expect(int(opening_snapshot.get("blacksmith_umbrella_anim_direction", 0)) == 1, "Opening Thor Shield should use the original +1 animation direction")
	_expect(is_zero_approx(float(opening_snapshot.get("blacksmith_umbrella_open_ratio", -1.0))), "Opening starts from the original folded progress")

	var raising_snapshot: Dictionary = state.update_input(
		0.30,
		{"up_just_pressed": false, "action_just_pressed": false, "blacksmith_swing_direction": 0},
		1300,
		75.0,
		Vector2(302.5, 700.0),
		config,
		{}
	)
	_expect(float(raising_snapshot.get("blacksmith_umbrella_raise_amount", 0.0)) > 0.90, "Original Thor Shield raise phase should finish before the plate fully opens")
	_expect(float(raising_snapshot.get("blacksmith_umbrella_shield_open_amount", 0.0)) < 0.25, "Original Thor Shield plate opening should lag behind the raise phase")

	var deployed_snapshot: Dictionary = state.update_input(
		0.50,
		{"up_just_pressed": false, "action_just_pressed": false, "blacksmith_swing_direction": 0},
		1800,
		75.0,
		Vector2(302.5, 700.0),
		config,
		{}
	)
	_expect(str(deployed_snapshot.get("blacksmith_umbrella_visual_state", "")) == "open", "Thor Shield should publish the fully-open visual state after the deploy timer")
	_expect(bool(deployed_snapshot.get("blacksmith_umbrella_deployed", false)), "Fully opened Thor Shield should mark deployed=true")
	_expect(is_equal_approx(float(deployed_snapshot.get("blacksmith_umbrella_shield_open_amount", 0.0)), 1.0), "Fully opened Thor Shield should expose open_amount=1")
	var integrated_metrics: Dictionary = state.call("_get_integrated_thor_shield_overlay_metrics", Vector2.ZERO)
	var visual_width: float = float(integrated_metrics.get("shield_width", 0.0))
	var visual_height: float = float(integrated_metrics.get("shield_height", 0.0))
	var hand_value: Variant = integrated_metrics.get("hand_anchor", Vector2.ZERO)
	var hand_anchor: Vector2 = hand_value if hand_value is Vector2 else Vector2.ZERO
	# 2026-10-04: the open plate is wider and flatter (420x100 draw, see _verify_open_plate_is_wider_and_flatter).
	_expect(visual_width >= 400.0 and visual_width <= 440.0, "Integrated Thor Shield should widen the plate without becoming screen-sized")
	_expect(visual_height >= 90.0 and visual_height <= 110.0, "Integrated Thor Shield should keep the flatter compact plate height")
	# hand_anchor must seat ONTO Kohaku's raised hand, not float ~66px overhead like
	# the first pass did. With player_pos.y=700 the sprite top is ~634 and her raised
	# shield/hand sits ~666; the anchor should land in that band, above the paddle
	# baseline (700) but well below the old floating-overhead position (~578).
	_expect(hand_anchor.y > 615.0 and hand_anchor.y < 685.0, "Integrated Thor Shield hand anchor should seat onto the raised hand, not float overhead")

	var closing_snapshot: Dictionary = state.update_input(
		0.0,
		{"up_just_pressed": true, "action_just_pressed": false, "blacksmith_swing_direction": 0},
		1900,
		75.0,
		Vector2(302.5, 700.0),
		config,
		{}
	)
	_expect(bool(closing_snapshot.get("blacksmith_umbrella_open", false)), "Closing Thor Shield should preserve the original open flag until retract completes")
	_expect(bool(closing_snapshot.get("blacksmith_umbrella_retracting", false)), "Closing Thor Shield should mark retracting=true")
	_expect(str(closing_snapshot.get("blacksmith_umbrella_visual_state", "")) == "closing", "Closing Thor Shield should publish the closing visual state")
	_expect(int(closing_snapshot.get("blacksmith_umbrella_anim_direction", 0)) == -1, "Closing Thor Shield should use the original -1 animation direction")

	var closing_collision_context: Dictionary = state.get_ball_collision_context({
		"player_pos": Vector2(302.5, 700.0),
		"player_paddle_size": Vector2(155.0, 50.0),
	})
	_expect(bool(closing_collision_context.get("blacksmith_thor_shield_active", false)), "Closing Thor Shield should keep the original retract grace collision context")
	_expect(str(closing_collision_context.get("blacksmith_umbrella_visual_state", "")) == "closing", "Collision context should include the closing Thor Shield visual state")

	var final_snapshot: Dictionary = state.update_input(
		0.80,
		{"up_just_pressed": false, "action_just_pressed": false, "blacksmith_swing_direction": 0},
		2700,
		75.0,
		Vector2(302.5, 700.0),
		config,
		{}
	)
	_expect(not bool(final_snapshot.get("blacksmith_umbrella_open", true)), "Retracted Thor Shield should clear the open flag")
	_expect(not bool(final_snapshot.get("blacksmith_umbrella_retracting", true)), "Retracted Thor Shield should clear retracting")
	_expect(str(final_snapshot.get("blacksmith_umbrella_visual_state", "")) == "closed", "Retracted Thor Shield should return to the closed visual state")
	_expect(bool(final_snapshot.get("blacksmith_umbrella_folded", false)), "Retracted Thor Shield should mark folded=true again")
	_expect(is_zero_approx(float(final_snapshot.get("blacksmith_umbrella_open_ratio", -1.0))), "Retracted Thor Shield open ratio should return to 0")
	_expect(is_equal_approx(float(state.get_player_speed_multiplier()), 1.0), "Retracted Thor Shield should restore normal movement speed")


func _verify_shield_collision_and_hit_reward() -> void:
	var state: Object = BlacksmithThorShieldState.new()
	var config := {
		"paddle_width": 155.0,
		"paddle_height": 50.0,
	}
	state.update_input(
		0.80,
		{"up_just_pressed": true, "action_just_pressed": false, "blacksmith_swing_direction": 0},
		1000,
		100.0,
		Vector2(302.5, 700.0),
		config,
		{}
	)
	var collision_context: Dictionary = state.get_ball_collision_context({
		"player_pos": Vector2(302.5, 700.0),
		"player_paddle_size": Vector2(155.0, 50.0),
	})
	_expect(bool(collision_context.get("blacksmith_thor_shield_active", false)), "Open Thor Shield should publish a ball collision context")
	var shield_rect: Rect2 = collision_context.get("blacksmith_thor_shield_rect", Rect2())
	var detector: Object = BallMotionCollisionDetector.new()
	var result: Dictionary = detector.check_paddles(
		shield_rect.get_center(),
		Vector2(0.0, 12.0),
		20.0,
		{
			"player_pos": Vector2(302.5, 700.0),
			"player_paddle_size": Vector2(155.0, 50.0),
			"hitbox_padding": 5.0,
			"player_collision_cooldown": 0.0,
			"boss_collision_cooldown": 0.0,
			"blacksmith_thor_shield_active": true,
			"blacksmith_thor_shield_rect": shield_rect,
			"blacksmith_umbrella_gauge_gain": 60.0,
		}
	)
	_expect(str(result.get("event", "")) == "player_paddle", "Thor Shield hitbox should resolve through the player paddle event")
	_expect(bool(result.get("blacksmith_thor_shield_hit", false)), "Thor Shield collision should mark the shield-hit flag")

	var hit_result: Dictionary = state.notify_ball_hit(
		shield_rect.get_center(),
		Vector2(0.0, 12.0),
		100.0,
		130.0,
		{"current_msec": 2000, "gauge_max": 500.0, "blacksmith_umbrella_gauge_gain": 60.0},
		{}
	)
	_expect(is_equal_approx(float(hit_result.get("special_gauge", 0.0)), 160.0), "Thor Shield hit should raise base paddle gauge gain to 60")
	_expect(int(hit_result.get("blacksmith_umbrella_gauge", 0)) == 5, "Thor Shield hit must not spend durability (no shield gauge, 2026-10-04)")
	_expect(bool(state.is_guard_active()), "Thor Shield should stay up after a block")
	_expect(bool(hit_result.get("suppress_paddle_hit_knockback", false)), "Thor Shield hit should suppress normal paddle knockback")


func _verify_hitbox_tracks_visible_shield() -> void:
	# Regression guard for the "shield image and Thor Shield hitbox don't line up"
	# bug: the ball-collision rect must be derived from the same integrated overlay
	# metrics the renderer draws the stretch shield with, NOT the old paddle-baseline
	# formula. Open the shield fully, then compare the published collision rect
	# against the visual metrics.
	var state: Object = BlacksmithThorShieldState.new()
	var config := {
		"paddle_width": 155.0,
		"paddle_height": 50.0,
		"player_skill_input_locked": false,
	}
	state.update_input(
		0.80,
		{"up_just_pressed": true, "action_just_pressed": false, "blacksmith_swing_direction": 0},
		1000,
		90.0,
		Vector2(302.5, 700.0),
		config,
		{}
	)
	var metrics: Dictionary = state.call("_get_integrated_thor_shield_overlay_metrics", Vector2.ZERO)
	var visual_center_value: Variant = metrics.get("shield_center", Vector2.ZERO)
	var visual_center: Vector2 = visual_center_value if visual_center_value is Vector2 else Vector2.ZERO
	var visual_width: float = float(metrics.get("shield_width", 0.0))
	var collision_context: Dictionary = state.get_ball_collision_context({
		"player_pos": Vector2(302.5, 700.0),
		"player_paddle_size": Vector2(155.0, 50.0),
	})
	var rect: Rect2 = collision_context.get("blacksmith_thor_shield_rect", Rect2())
	var rect_center: Vector2 = rect.get_center()
	_expect(rect_center.distance_to(visual_center) <= 4.0, "Thor Shield hitbox center should track the visible stretch-shield center")
	_expect(absf(rect.size.x - visual_width) <= 2.0, "Thor Shield hitbox width should match the drawn stretch-shield width")
	_expect(rect.size.y < rect.size.x, "Thor Shield hitbox should stay shield-shaped (wider than tall), not paddle-square")
	# player_pos.y = 700; the lifted overhead shield judges well above the paddle
	# baseline. The old paddle-baseline rect centered near y~683, so this also guards
	# against silently reverting to that formula.
	_expect(rect_center.y < 650.0, "Thor Shield hitbox should follow the raised shield above the paddle baseline")


func _verify_shield_hit_repositions_to_shield_surface() -> void:
	# Regression guard for "the ball teleports to the player when it hits the shield":
	# a Thor Shield hit must seat the ball just above the shield's TOP surface, NOT
	# snap down to the player paddle baseline (player_y).
	var state: Object = BlacksmithThorShieldState.new()
	var config := {
		"paddle_width": 155.0,
		"paddle_height": 50.0,
		"player_skill_input_locked": false,
	}
	state.update_input(
		0.80,
		{"up_just_pressed": true, "action_just_pressed": false, "blacksmith_swing_direction": 0},
		1000,
		90.0,
		Vector2(302.5, 700.0),
		config,
		{}
	)
	var collision_context: Dictionary = state.get_ball_collision_context({
		"player_pos": Vector2(302.5, 700.0),
		"player_paddle_size": Vector2(155.0, 50.0),
	})
	var shield_rect: Rect2 = collision_context.get("blacksmith_thor_shield_rect", Rect2())
	var ball_size := 28.6
	var player_y := 700.0
	var handler: Object = PaddleBouncePlayerPostHitHandler.new()
	var shield_center: Vector2 = shield_rect.get_center()
	var snapped: Vector2 = handler.call("_snap_player_hit_ball_pos", shield_center, {
		"blacksmith_thor_shield_hit": true,
		"blacksmith_thor_shield_rect": shield_rect,
		"player_y": player_y,
		"ball_size": ball_size,
	})
	var expected_y: float = shield_rect.position.y - ball_size
	_expect(absf(snapped.y - expected_y) <= 0.5, "Thor Shield hit should seat the ball above the shield top surface")
	_expect(snapped.y < player_y - 60.0, "Thor Shield hit must not snap the ball down to the player paddle baseline")
	# Control: a normal player hit (no shield flag) still snaps to the paddle surface.
	var normal: Vector2 = handler.call("_snap_player_hit_ball_pos", Vector2(380.0, 560.0), {
		"player_y": player_y,
		"ball_size": ball_size,
	})
	_expect(absf(normal.y - (player_y - ball_size)) <= 0.5, "Non-shield player hit should still snap to the player paddle surface")


func _default_config() -> Dictionary:
	return {
		"paddle_width": 155.0,
		"paddle_height": 50.0,
		"player_skill_input_locked": false,
	}


func _idle_input() -> Dictionary:
	return {"up_just_pressed": false, "action_just_pressed": false, "blacksmith_swing_direction": 0}


func _up_input() -> Dictionary:
	return {"up_just_pressed": true, "action_just_pressed": false, "blacksmith_swing_direction": 0}


func _tick_dual_path_frame(state: Object, delta: float, input_snapshot: Dictionary, msec: int) -> void:
	# Reproduce the REAL integrated frame flow: battle_frame_flow_controller
	# calls update_player_control (-> update_input) AND update_effects in the
	# SAME physics frame. The state object must advance its timers exactly once
	# per frame under this dual-path drive.
	state.update_input(delta, input_snapshot, msec, 75.0, Vector2(302.5, 700.0), _default_config(), {})
	state.update_effects(delta * 60.0, {
		"player_pos": Vector2(302.5, 700.0),
		"player_paddle_size": Vector2(155.0, 50.0),
		"special_gauge": 75.0,
	}, {})


func _verify_single_tick_per_dual_path_frame() -> void:
	var state: Object = BlacksmithThorShieldState.new()
	var frame_delta: float = 1.0 / 60.0
	_tick_dual_path_frame(state, frame_delta, _up_input(), 1000)
	# 21 more dual-path frames = 0.35s of game time. With the old double tick
	# (input path + effects path both decremented the timer) the nominal 0.70s
	# deploy already finished here; the fixed single tick must sit near 50%.
	for frame_index in range(21):
		_tick_dual_path_frame(state, frame_delta, _idle_input(), 1100 + frame_index * 16)
	var mid_ratio: float = float(state.get_open_ratio())
	_expect(mid_ratio > 0.40 and mid_ratio < 0.65, "Dual-path frame drive must advance the deploy timer once per frame (0.35s in => ~50%% open, got %.2f)" % mid_ratio)
	_expect(not bool(state.is_deployed()), "Thor Shield must NOT be fully deployed after 0.35s of dual-path frames (double-tick regression)")
	for frame_index in range(24):
		_tick_dual_path_frame(state, frame_delta, _idle_input(), 1600 + frame_index * 16)
	_expect(bool(state.is_deployed()), "Thor Shield should finish deploying after ~0.75s of dual-path frames")


func _verify_mid_open_input_and_hits_keep_deploying() -> void:
	var state: Object = BlacksmithThorShieldState.new()
	state.update_input(0.0, _up_input(), 1000, 75.0, Vector2(302.5, 700.0), _default_config(), {})
	state.update_input(0.20, _idle_input(), 1200, 75.0, Vector2(302.5, 700.0), _default_config(), {})
	var ratio_before_press: float = float(state.get_open_ratio())
	# Original parity: a manual fold press while the deploy animation still runs
	# must be IGNORED (no retract, no pose snap).
	state.update_input(0.0, _up_input(), 1250, 75.0, Vector2(302.5, 700.0), _default_config(), {})
	_expect(not bool(state.get_snapshot().get("blacksmith_umbrella_retracting", true)), "Manual fold input during the deploy animation must be ignored (original anim_timer==0 gate)")
	_expect(absf(float(state.get_open_ratio()) - ratio_before_press) <= 0.02, "Ignored mid-open fold press must not change the open ratio")
	# No shield gauge (user 2026-10-04): boss balls on the half-raised shield never
	# fold it. The original force-folded it once its 5 durability points ran out.
	for hit_index in range(6):
		state.notify_ball_hit(
			Vector2(302.5, 620.0),
			Vector2(0.0, 12.0),
			75.0,
			75.0,
			{"current_msec": 5000 + hit_index * 600, "gauge_max": 500.0, "last_hit_by": "boss"},
			{}
		)
	_expect(not bool(state.get_snapshot().get("blacksmith_umbrella_retracting", true)), "Boss balls on the half-raised shield must not force a fold")
	state.update_input(0.60, _idle_input(), 9000, 75.0, Vector2(302.5, 700.0), _default_config(), {})
	_expect(bool(state.is_guard_ready()), "The shield should finish deploying after blocking mid-deploy")


func _verify_unlimited_shield_never_breaks() -> void:
	# User 2026-10-04: "환격전에서는 그런게이지가 없고 무제한으로 토르쉴드를 사용할 수 있게 해줘".
	# The original spent one of 5 durability points per boss ball (0.5s apart),
	# force-folded the shield at 0, and refused a deploy until a 6s folded recharge.
	var state: Object = BlacksmithThorShieldState.new()
	var pos := Vector2(302.5, 700.0)
	state.update_input(0.0, _up_input(), 1000, 75.0, pos, _default_config(), {})
	state.update_input(0.80, _idle_input(), 1800, 75.0, pos, _default_config(), {})
	_expect(bool(state.is_guard_ready()), "Fixture: the guard should be fully up before the blocks")
	var full_blocks := 0
	for hit_index in range(12):
		var hit_msec: int = 2000 + hit_index * 600
		var hit: Dictionary = state.notify_ball_hit(
			Vector2(380.0, 620.0),
			Vector2(0.0, 12.0),
			75.0,
			75.0,
			{"current_msec": hit_msec, "gauge_max": 500.0, "last_hit_by": "boss"},
			{}
		)
		if bool(hit.get("suppress_paddle_hit_knockback", false)) and int(hit.get("blacksmith_umbrella_gauge", -1)) == 5:
			full_blocks += 1
		state.update_input(0.30, _idle_input(), hit_msec + 300, 75.0, pos, _default_config(), {})
	_expect(full_blocks == 12, "Every boss ball should get a full block with the gauge pinned at 5, got %d/12" % full_blocks)
	_expect(bool(state.is_guard_ready()), "Twelve boss balls 0.6s apart must not fold the shield (the original folded at the 5th)")
	# Fold, then raise it again at once: no refusal and no 6s folded recharge.
	state.update_input(0.0, _up_input(), 10000, 75.0, pos, _default_config(), {})
	state.update_input(0.80, _idle_input(), 10800, 75.0, pos, _default_config(), {})
	_expect(not bool(state.get_snapshot().get("blacksmith_umbrella_open", true)), "Fixture: the manual fold should finish")
	var reopen: Dictionary = state.update_input(0.0, _up_input(), 10817, 75.0, pos, _default_config(), {})
	_expect(bool(reopen.get("blacksmith_umbrella_open", false)), "A deploy right after the fold must be accepted with no recharge wait")
	# A gauge restored from an older tower checkpoint is pinned back to full:
	# no deploy refusal and no stale crack on the plate.
	var legacy: Object = BlacksmithThorShieldState.new()
	legacy.set("umbrella_gauge", 0)
	_expect(int(legacy.get("umbrella_gauge")) == 0, "Fixture: the restored gauge should start empty")
	var legacy_open: Dictionary = legacy.update_input(0.0, _up_input(), 20000, 75.0, pos, _default_config(), {})
	_expect(bool(legacy_open.get("blacksmith_umbrella_open", false)), "A restored empty gauge must not refuse the deploy")
	var legacy_gauge: int = int(legacy_open.get("blacksmith_umbrella_gauge", -1))
	_expect(legacy_gauge == 5, "A restored empty gauge should read 5 after one tick, got %d" % legacy_gauge)


func _verify_deploy_anim_locks_movement() -> void:
	var state: Object = BlacksmithThorShieldState.new()
	_expect(is_equal_approx(float(state.get_player_speed_multiplier()), 1.0), "Folded Thor Shield should not slow movement")
	state.update_input(0.0, _up_input(), 1000, 75.0, Vector2(302.5, 700.0), _default_config(), {})
	_expect(is_zero_approx(float(state.get_player_speed_multiplier())), "Deploy animation must fully root the paddle (original umbrella_lock_active)")
	state.update_input(0.80, _idle_input(), 1800, 75.0, Vector2(302.5, 700.0), _default_config(), {})
	_expect(is_equal_approx(float(state.get_player_speed_multiplier()), 0.25), "Fully deployed guard should move at the 25% crawl")
	state.update_input(0.0, _up_input(), 1900, 75.0, Vector2(302.5, 700.0), _default_config(), {})
	_expect(is_zero_approx(float(state.get_player_speed_multiplier())), "Retract animation must fully root the paddle")
	state.update_input(0.80, _idle_input(), 2700, 75.0, Vector2(302.5, 700.0), _default_config(), {})
	_expect(is_equal_approx(float(state.get_player_speed_multiplier()), 1.0), "Completed retract should restore normal movement")


func _verify_dedicated_audio_cues() -> void:
	var state: Object = BlacksmithThorShieldState.new()
	var audio: AudioStub = AudioStub.new()
	var deps: Dictionary = {"audio": audio}
	state.update_input(0.0, _up_input(), 1000, 75.0, Vector2(302.5, 700.0), _default_config(), deps)
	_expect(audio.calls.has("open"), "Deploy should play the dedicated umbopen cue")
	state.update_input(0.80, _idle_input(), 1800, 75.0, Vector2(302.5, 700.0), _default_config(), deps)
	state.update_input(
		0.0,
		{"up_just_pressed": false, "action_just_pressed": true, "blacksmith_swing_direction": -1},
		1900,
		75.0,
		Vector2(302.5, 700.0),
		_default_config(),
		deps
	)
	_expect(not audio.calls.has("swing"), "Swing cue must wait for the 0.5s prep phase (original sound delay)")
	state.update_input(0.60, _idle_input(), 2500, 75.0, Vector2(302.5, 700.0), _default_config(), deps)
	_expect(audio.calls.has("swing"), "Swing cue should fire when the main swing phase starts")
	state.notify_ball_hit(
		Vector2(302.5, 620.0),
		Vector2(0.0, 12.0),
		75.0,
		75.0,
		{"current_msec": 9000, "gauge_max": 500.0},
		deps
	)
	_expect(audio.calls.has("block"), "Shield block should play the dedicated blocking cue")
	state.update_input(1.20, _idle_input(), 10000, 75.0, Vector2(302.5, 700.0), _default_config(), deps)
	state.update_input(0.0, _up_input(), 10100, 75.0, Vector2(302.5, 700.0), _default_config(), deps)
	_expect(audio.calls.has("close"), "Manual fold should play the dedicated umbclose cue")


func _verify_shield_root_stops_residual_speed() -> void:
	# Integration guard for the "multiplier 0 zeroes decel so move_toward
	# preserves the carried speed" hole: drive the REAL blacksmith controller +
	# movement state with a paddle already sliding at 6 px/frame, deploy the
	# shield, and require an actual stop (position unchanged, speed 0).
	var controller: Object = BlacksmithPlayerController.new()
	var shield: Object = BlacksmithThorShieldState.new()
	var reader: InputReaderStub = InputReaderStub.new()
	reader.snapshot = {
		"up_just_pressed": true,
		"action_just_pressed": false,
		"blacksmith_swing_direction": 0,
		"left_pressed": false,
		"right_pressed": false,
		"action_pressed": false,
		"direction": 0.0,
	}
	var deps := {
		"input_reader": reader,
		"blacksmith_thor_shield_state": shield,
		"movement_state": PlayerMovementState.new(),
	}
	var config := {
		"paddle_width": 155.0,
		"paddle_height": 50.0,
		"play_left": 0.0,
		"play_right": 760.0,
		"paddle_speed": 6.0,
		"paddle_max_speed": 6.0,
		"paddle_accel": 1.2,
		"paddle_decel": 0.8,
		"paddle_turn_decel": 1.5,
		"special_gauge": 75.0,
		"player_skill_input_locked": false,
	}
	var start_pos := Vector2(302.5, 700.0)
	var result: Dictionary = controller.update(1.0 / 60.0, 0, start_pos, 6.0, config, deps)
	_expect(bool(result.get("blacksmith_umbrella_open", false)), "Root-stop leg: shield should have opened")
	_expect(is_zero_approx(float(result.get("player_speed", -1.0))), "Deploy must zero the carried player speed, not just the speed config keys")
	var result_pos: Vector2 = result.get("player_pos", start_pos)
	_expect(absf(result_pos.x - start_pos.x) <= 0.01, "Deploying paddle must not slide on residual speed (moved %.2fpx)" % absf(result_pos.x - start_pos.x))
	# Second frame while still deploying: held horizontal input must not move it either.
	reader.snapshot = {
		"up_just_pressed": false,
		"action_just_pressed": false,
		"blacksmith_swing_direction": 0,
		"left_pressed": false,
		"right_pressed": true,
		"action_pressed": false,
		"direction": 1.0,
	}
	var second: Dictionary = controller.update(1.0 / 60.0, 1, result_pos, float(result.get("player_speed", 0.0)), config, deps)
	var second_pos: Vector2 = second.get("player_pos", result_pos)
	_expect(absf(second_pos.x - result_pos.x) <= 0.01, "Held input during the deploy animation must not move the rooted paddle")


func _verify_repeat_contact_keeps_block_feedback() -> void:
	var state: Object = BlacksmithThorShieldState.new()
	state.update_input(0.80, _up_input(), 1000, 75.0, Vector2(302.5, 700.0), _default_config(), {})
	var first: Dictionary = state.notify_ball_hit(
		Vector2(302.5, 620.0), Vector2(0.0, 12.0), 75.0, 75.0,
		{"current_msec": 2000, "gauge_max": 500.0, "last_hit_by": "boss"}, {}
	)
	_expect(bool(first.get("suppress_paddle_hit_knockback", false)), "First boss-ball contact should get the shield block")
	_expect(float(state.get_snapshot().get("blacksmith_umbrella_damage_flash_timer", 0.0)) > 0.0, "First boss-ball contact should light the impact flash")
	# Re-contact INSIDE the 0.5s flash debounce: guard feedback (knockback
	# suppression, gauge gain) must still process.
	var second: Dictionary = state.notify_ball_hit(
		Vector2(302.5, 620.0), Vector2(0.0, 12.0), 75.0, 75.0,
		{"current_msec": 2100, "gauge_max": 500.0, "last_hit_by": "boss", "blacksmith_umbrella_gauge_gain": 60.0}, {}
	)
	_expect(not second.is_empty(), "Re-contact within the flash debounce must still return a block result")
	_expect(bool(second.get("suppress_paddle_hit_knockback", false)), "Re-contact within the debounce must still suppress paddle knockback")
	_expect(is_equal_approx(float(second.get("special_gauge", 0.0)), 135.0), "Re-contact within the debounce should still grant the shield gauge gain")
	# A ball whose PREVIOUS hitter was the player still gets block feedback.
	var player_ball: Dictionary = state.notify_ball_hit(
		Vector2(302.5, 620.0), Vector2(0.0, 12.0), 75.0, 75.0,
		{"current_msec": 3000, "gauge_max": 500.0, "last_hit_by": "player"}, {}
	)
	_expect(bool(player_ball.get("suppress_paddle_hit_knockback", false)), "Player-last-hit ball still gets shield block feedback")
	_expect(int(player_ball.get("blacksmith_umbrella_gauge", -1)) == 5, "No contact may spend durability (no shield gauge)")


func _verify_folded_hitbox_tracks_tilted_art() -> void:
	# The folded/closing shield PNG is drawn tilted (the deploy sheet's measured
	# lean, ~93 degrees on Byeori v8 frame 1; 75 degrees without a profile); the judged rect
	# must be the AABB of that rotated visible quad (taller than wide), not the
	# untilted folded rectangle (wider than tall).
	var state: Object = BlacksmithThorShieldState.new()
	state.update_input(0.0, _up_input(), 1000, 75.0, Vector2(302.5, 700.0), _default_config(), {})
	state.update_input(0.05, _idle_input(), 1100, 75.0, Vector2(302.5, 700.0), _default_config(), {})
	var collision_context: Dictionary = state.get_ball_collision_context({
		"player_pos": Vector2(302.5, 700.0),
		"player_paddle_size": Vector2(155.0, 50.0),
	})
	_expect(bool(collision_context.get("blacksmith_thor_shield_active", false)), "Opening shield should already publish a collision context")
	var rect: Rect2 = collision_context.get("blacksmith_thor_shield_rect", Rect2())
	_expect(rect.size.y > rect.size.x, "Folded-state hitbox must track the tilted art (AABB taller than wide), got %.0fx%.0f" % [rect.size.x, rect.size.y])


func _verify_swing_motion_table_matches_original_frames() -> void:
	# Checkpoints come from replaying the ORIGINAL per-frame loop
	# (pingfighter.py swing dash / slide block, 60 fps) outside this port:
	# windup backstep ends at frame 23, the delay at 30, the dash at 42.
	# 환격전 tuning (user 2026-10-05, x1.3 then "스윙 순간속도 50%증가, 최종거리 20%증가"): the
	# burst (transition + dash) runs SWING_BURST_BOOST x the original speed over the same frames,
	# so the original checkpoints keep the windup's -34.5px and scale the part travelled forward
	# from there; the slide is solved so the swing nets SWING_TOTAL_TRAVEL. The timeline below
	# stays original.
	var burst: float = BlacksmithThorShieldState.SWING_BURST_BOOST
	_expect(is_equal_approx(burst, 1.95), "The swing burst should run 1.3 x 1.5 = 1.95x the original, got %.3f" % burst)
	var checkpoints := [[23, -34.5], [30, 27.45], [42, 142.448]]
	for checkpoint in checkpoints:
		var want: float = -34.5 + (float(checkpoint[1]) + 34.5) * burst
		var got: float = BlacksmithThorShieldState.get_swing_motion_offset_at(float(checkpoint[0]) / 60.0)
		_expect(absf(got - want) <= 0.05, "Swing travel after original frame %d should be %.3fpx, got %.3f" % [int(checkpoint[0]), want, got])
	# 순간속도: the first dash frame is the swing's peak, 1.5x the x1.3 tuning's 50.6 px/frame.
	var peak_want: float = 59.0 * exp(-5.0 / 12.0) * 1.3 * 1.5
	var peak: float = BlacksmithThorShieldState.get_swing_motion_offset_at(31.0 / 60.0) - BlacksmithThorShieldState.get_swing_motion_offset_at(30.0 / 60.0)
	_expect(absf(peak - peak_want) <= 0.05, "The swing's peak speed should be %.2f px/frame, got %.2f" % [peak_want, peak])
	var total: float = BlacksmithThorShieldState.get_swing_motion_total()
	_expect(absf(total - 383.0) <= 0.05, "Swing windup+dash+slide should net 383.0px (319.2 x 1.2), got %.3f" % total)
	_expect(is_equal_approx(BlacksmithThorShieldState.get_swing_slide_start_seconds(), 42.0 / 60.0), "Slide should start on original frame 43")
	_expect(is_equal_approx(BlacksmithThorShieldState.get_swing_recovery_start_seconds(), 63.0 / 60.0), "Post-lag should start on original frame 64")
	_expect(is_equal_approx(BlacksmithThorShieldState.get_swing_sequence_seconds(), 93.0 / 60.0), "Swing sequence should end after the 30-frame post-lag")
	# The same total must land at the shipped 72 Hz physics rate.
	var elapsed := 0.0
	var accumulated := 0.0
	while elapsed < 1.3:
		var next_elapsed: float = elapsed + 1.0 / 72.0
		accumulated += BlacksmithThorShieldState.get_swing_motion_offset_at(next_elapsed) - BlacksmithThorShieldState.get_swing_motion_offset_at(elapsed)
		elapsed = next_elapsed
	_expect(absf(accumulated - total) <= 0.05, "72 Hz ticks must accumulate the original swing travel, got %.3f" % accumulated)


func _verify_player_facing_name_is_byeorak_shield() -> void:
	# User 2026-10-05 "벼락방패 좋네": the shield is called 벼락방패 to players (the character
	# select already said so). The loading tips in every language and the translated character
	# profiles must not fall back to the old Thor Shield name; code ids keep `thor_shield`.
	var old_names := ["토르", "실드", "Thor", "雷神", "トール", "Тора"]
	_expect(BattleLoadingTips.character_tip_text_for_language("blacksmith", "ko").contains("벼락방패"), "벼리's Korean control tip should name the shield 벼락방패")
	for language in LanguageSettings.SUPPORTED_LANGUAGES:
		var tip: String = BattleLoadingTips.character_tip_text_for_language("blacksmith", str(language))
		for old_name in old_names:
			_expect(not tip.contains(str(old_name)), "벼리's %s control tip still says %s: %s" % [language, old_name, tip])
	var profile_maps := [LanguageSettings.CHARACTER_EN, LanguageSettings.CHARACTER_ZH, LanguageSettings.CHARACTER_JA, LanguageSettings.CHARACTER_ES, LanguageSettings.CHARACTER_PT_BR, LanguageSettings.CHARACTER_RU]
	for profile_map in profile_maps:
		var profile: Dictionary = (profile_map as Dictionary).get("baltor", {})
		_expect(not profile.is_empty(), "Every translated character table should carry 벼리's profile under the baltor key")
		for field in ["description", "special"]:
			var text := str(profile.get(field, ""))
			for old_name in old_names:
				_expect(not text.contains(str(old_name)), "벼리's translated %s still says %s: %s" % [field, old_name, text])


func _swing_controller_config() -> Dictionary:
	return {
		"paddle_width": 155.0,
		"paddle_height": 50.0,
		"play_left": 0.0,
		"play_right": 760.0,
		"paddle_speed": 6.0,
		"paddle_max_speed": 6.0,
		"paddle_accel": 1.2,
		"paddle_decel": 0.8,
		"paddle_turn_decel": 1.5,
		"special_gauge": 75.0,
		"player_skill_input_locked": false,
	}


func _controller_input(direction: int, action: bool, up: bool) -> Dictionary:
	return {
		"up_just_pressed": up,
		"action_just_pressed": action,
		"action_pressed": action,
		"blacksmith_swing_direction": direction if action else 0,
		"left_pressed": direction < 0,
		"right_pressed": direction > 0,
		"direction": float(direction),
	}


func _deploy_guard_through_controller(controller: Object, reader: InputReaderStub, deps: Dictionary, config: Dictionary, start: Vector2) -> Dictionary:
	reader.snapshot = _controller_input(0, false, true)
	var result: Dictionary = controller.update(1.0 / 60.0, 0, start, 0.0, config, deps)
	reader.snapshot = _controller_input(0, false, false)
	for frame in range(50):
		result = controller.update(1.0 / 60.0, frame + 1, result.get("player_pos", start), float(result.get("player_speed", 0.0)), config, deps)
	return result


func _verify_swing_sequence_carries_player_through_controller() -> void:
	var controller: Object = BlacksmithPlayerController.new()
	var shield: Object = BlacksmithThorShieldState.new()
	var reader: InputReaderStub = InputReaderStub.new()
	var deps := {"input_reader": reader, "blacksmith_thor_shield_state": shield, "movement_state": PlayerMovementState.new()}
	var config: Dictionary = _swing_controller_config()
	var start := Vector2(200.0, 700.0)
	var result: Dictionary = _deploy_guard_through_controller(controller, reader, deps, config, start)
	_expect(bool(shield.is_guard_ready()), "Swing leg: guard should be fully deployed before the swing")
	var guard_pos: Vector2 = result.get("player_pos", start)
	# One frame of the right + attack chord starts the swing, then hands off.
	reader.snapshot = _controller_input(1, true, false)
	var delta: float = 1.0 / 72.0
	result = controller.update(delta, 100, guard_pos, float(result.get("player_speed", 0.0)), config, deps)
	_expect(bool(shield.is_swing_sequence_active()), "Swing leg: the chord should start the swing sequence")
	reader.snapshot = _controller_input(0, false, false)
	var min_offset := 0.0
	var elapsed := delta
	var recovery_moved := false
	while elapsed < 1.6:
		var in_recovery: bool = bool(shield.is_swing_recovery_locked())
		# During the post-lag, steering input must not move the paddle.
		reader.snapshot = _controller_input(-1 if in_recovery else 0, false, false)
		var before_x: float = (result.get("player_pos", guard_pos) as Vector2).x
		result = controller.update(delta, 101, result.get("player_pos", guard_pos), float(result.get("player_speed", 0.0)), config, deps)
		var now_x: float = (result.get("player_pos", guard_pos) as Vector2).x
		if in_recovery and bool(shield.is_swing_recovery_locked()) and absf(now_x - before_x) > 0.05:
			recovery_moved = true
		min_offset = minf(min_offset, now_x - guard_pos.x)
		elapsed += delta
	var travel: float = (result.get("player_pos", guard_pos) as Vector2).x - guard_pos.x
	_expect(min_offset < -30.0 and min_offset > -40.0, "Swing windup should backstep ~34.5px against the swing, got %.1f" % min_offset)
	_expect(absf(travel - 383.0) <= 8.0, "Swing should carry 벼리 ~383px toward the swing through the real controller (319.2 x 1.2), got %.1f" % travel)
	_expect(not recovery_moved, "Swing post-lag must lock steering (horizontal_input_locked)")
	_expect(not bool(shield.is_swing_sequence_active()), "Swing sequence should end after its post-lag")
	# Wall clamp: a swing toward the right wall stops at the field edge.
	var wall_shield: Object = BlacksmithThorShieldState.new()
	var wall_deps := {"input_reader": reader, "blacksmith_thor_shield_state": wall_shield, "movement_state": PlayerMovementState.new()}
	var wall_start := Vector2(560.0, 700.0)
	var wall_result: Dictionary = _deploy_guard_through_controller(controller, reader, wall_deps, config, wall_start)
	reader.snapshot = _controller_input(1, true, false)
	wall_result = controller.update(delta, 200, wall_result.get("player_pos", wall_start), 0.0, config, wall_deps)
	reader.snapshot = _controller_input(0, false, false)
	for _frame in range(100):
		wall_result = controller.update(delta, 201, wall_result.get("player_pos", wall_start), float(wall_result.get("player_speed", 0.0)), config, wall_deps)
	var wall_x: float = (wall_result.get("player_pos", wall_start) as Vector2).x
	_expect(wall_x <= 760.0 - 155.0 + 0.01, "Swing travel must clamp at the right field wall, got x=%.1f" % wall_x)


func _verify_swing_level_trigger_and_sequence_gates() -> void:
	# 환격전 (user 2026-10-06 "벼락방패는 스윙하는 동안 혹은 스윙이 끝나고 난 뒤에도 즉시 벼락방패를 접을 수
	# 있게"): ↑ folds at once during the swing, with the chord still held, through the cooldown /
	# post-lag, and right after the chord is released (the original refused all of them). Only ↑ on
	# the frame a held chord starts a NEW swing still counts as that swing.
	var pos := Vector2(302.5, 700.0)
	var chord := {"up_just_pressed": false, "action_just_pressed": false, "action_pressed": true, "blacksmith_swing_direction": 1}
	var chord_with_up := chord.duplicate()
	chord_with_up["up_just_pressed"] = true
	var state: Object = _ready_guard_state(pos)
	state.update_input(0.0, chord, 1900, 75.0, pos, _default_config(), {})
	_expect(bool(state.get_snapshot().get("blacksmith_umbrella_swing_active", false)), "Held attack + direction should start the swing (original space_pressed_raw level trigger)")
	state.update_input(0.0, chord_with_up, 1900, 75.0, pos, _default_config(), {})
	_expect(bool(state.get_snapshot().get("blacksmith_umbrella_retracting", false)), "↑ while the swing chord is still held should fold the shield at once")
	_expect(not bool(state.get_snapshot().get("blacksmith_umbrella_swing_active", true)), "The fold should end the visual swing")
	var diagonal: Object = _ready_guard_state(pos)
	diagonal.update_input(0.0, chord_with_up, 1900, 75.0, pos, _default_config(), {})
	_expect(bool(diagonal.get_snapshot().get("blacksmith_umbrella_swing_active", false)) and not bool(diagonal.get_snapshot().get("blacksmith_umbrella_retracting", true)), "↑ on the frame a held chord starts a swing should count as that swing (a diagonal pad stick reads → and ↑ together)")
	# Windup fold: the swing never lunged, so it is called off (no dash, no post-lag).
	var windup: Object = _ready_guard_state(pos)
	windup.update_input(0.0, chord, 1900, 75.0, pos, _default_config(), {})
	windup.update_input(0.20, _idle_input(), 2100, 75.0, pos, _default_config(), {})
	windup.consume_swing_motion_step()
	windup.update_input(0.0, _up_input(), 2100, 75.0, pos, _default_config(), {})
	_expect(bool(windup.get_snapshot().get("blacksmith_umbrella_retracting", false)), "↑ during the swing windup should fold the shield at once")
	_expect(not bool(windup.is_swing_sequence_active()), "A fold before the lunge should call the swing off")
	var windup_travel := 0.0
	var windup_locked := false
	for _frame in range(100):
		windup.update_input(1.0 / 60.0, _idle_input(), 2200, 75.0, pos, _default_config(), {})
		windup_travel += float(windup.consume_swing_motion_step())
		windup_locked = windup_locked or bool(windup.is_swing_recovery_locked())
	_expect(absf(windup_travel) < 0.01, "A swing folded in its windup must not lunge afterwards, moved %.1f" % windup_travel)
	_expect(not windup_locked, "A swing folded in its windup must leave no post-lag")
	# Lunge fold: the shield folds at once and 벼리 keeps the dash she already started.
	var lunge: Object = _ready_guard_state(pos)
	lunge.update_input(0.0, chord, 1900, 75.0, pos, _default_config(), {})
	lunge.update_input(0.60, _idle_input(), 2500, 75.0, pos, _default_config(), {})
	lunge.consume_swing_motion_step()
	lunge.update_input(0.0, _up_input(), 2500, 75.0, pos, _default_config(), {})
	_expect(bool(lunge.get_snapshot().get("blacksmith_umbrella_retracting", false)), "↑ during the lunge should fold the shield at once")
	_expect(bool(lunge.is_swing_sequence_active()), "A fold during the lunge keeps the dash 벼리 already started")
	lunge.update_input(1.0 / 60.0, _idle_input(), 2520, 75.0, pos, _default_config(), {})
	_expect(float(lunge.consume_swing_motion_step()) > 0.5, "The lunge should keep carrying 벼리 after the fold")
	# Cooldown / post-lag fold.
	var lag: Object = _ready_guard_state(pos)
	lag.update_input(0.0, chord, 1900, 75.0, pos, _default_config(), {})
	lag.update_input(1.20, _idle_input(), 3100, 75.0, pos, _default_config(), {})
	_expect(not bool(lag.get_snapshot().get("blacksmith_umbrella_swing_active", true)) and bool(lag.is_swing_sequence_active()), "Fixture: at 1.2s the visual swing is over but the post-lag still runs")
	lag.update_input(0.0, _up_input(), 3100, 75.0, pos, _default_config(), {})
	_expect(bool(lag.get_snapshot().get("blacksmith_umbrella_retracting", false)), "↑ right after the swing (cooldown / post-lag) should fold the shield at once")
	# Released chord: ↑ a few frames later folds (the original's 10-frame chord buffer is gone).
	var released: Object = _ready_guard_state(pos)
	released.update_input(0.0, chord, 1900, 75.0, pos, _default_config(), {})
	released.update_input(1.52, _idle_input(), 3420, 75.0, pos, _default_config(), {})
	released.update_input(0.0, chord, 3420, 75.0, pos, _default_config(), {})
	released.update_input(0.05, _idle_input(), 3470, 75.0, pos, _default_config(), {})
	_expect(not bool(released.is_swing_sequence_active()), "Fixture: the sequence should have ended")
	released.update_input(0.0, _up_input(), 3470, 75.0, pos, _default_config(), {})
	_expect(bool(released.get_snapshot().get("blacksmith_umbrella_retracting", false)), "↑ a few frames after releasing the swing chord should fold the shield at once")
	# The swing re-trigger gates are unchanged.
	var gates: Object = _ready_guard_state(pos)
	gates.update_input(0.0, chord, 1900, 75.0, pos, _default_config(), {})
	gates.update_input(1.20, _idle_input(), 3100, 75.0, pos, _default_config(), {})
	gates.update_input(0.0, chord, 3100, 75.0, pos, _default_config(), {})
	_expect(not bool(gates.get_snapshot().get("blacksmith_umbrella_swing_active", true)), "A held chord must not restart the swing before the post-lag ends")
	gates.update_input(0.36, chord, 3460, 75.0, pos, _default_config(), {})
	_expect(bool(gates.get_snapshot().get("blacksmith_umbrella_swing_active", false)), "A still-held chord should swing again once the 1.55s sequence ends")
	_verify_swing_fold_through_controller()


func _ready_guard_state(pos: Vector2) -> Object:
	var state: Object = BlacksmithThorShieldState.new()
	state.update_input(0.0, _up_input(), 1000, 75.0, pos, _default_config(), {})
	state.update_input(0.80, _idle_input(), 1800, 75.0, pos, _default_config(), {})
	return state


func _verify_swing_fold_through_controller() -> void:
	# Production path: ↑ through the real controller folds mid-swing. A windup fold stops 벼리 where
	# the backstep left her; a lunge fold lets the dash and slide finish under the folding shield.
	var controller: Object = BlacksmithPlayerController.new()
	var reader: InputReaderStub = InputReaderStub.new()
	var config: Dictionary = _swing_controller_config()
	var delta: float = 1.0 / 72.0
	for fold_at: float in [0.2, 0.6]:
		var shield: Object = BlacksmithThorShieldState.new()
		var deps := {"input_reader": reader, "blacksmith_thor_shield_state": shield, "movement_state": PlayerMovementState.new()}
		var start := Vector2(200.0, 700.0)
		var result: Dictionary = _deploy_guard_through_controller(controller, reader, deps, config, start)
		var guard_pos: Vector2 = result.get("player_pos", start)
		reader.snapshot = _controller_input(1, true, false)
		result = controller.update(delta, 100, guard_pos, float(result.get("player_speed", 0.0)), config, deps)
		reader.snapshot = _controller_input(0, false, false)
		var elapsed := delta
		while elapsed < fold_at:
			result = controller.update(delta, 101, result.get("player_pos", guard_pos), float(result.get("player_speed", 0.0)), config, deps)
			elapsed += delta
		reader.snapshot = _controller_input(0, false, true)
		result = controller.update(delta, 102, result.get("player_pos", guard_pos), float(result.get("player_speed", 0.0)), config, deps)
		_expect(bool(shield.get_snapshot().get("blacksmith_umbrella_retracting", false)), "↑ through the real controller should fold the shield %.1fs into the swing" % fold_at)
		var fold_x: float = (result.get("player_pos", guard_pos) as Vector2).x
		reader.snapshot = _controller_input(0, false, false)
		for _frame in range(90):
			result = controller.update(delta, 103, result.get("player_pos", guard_pos), float(result.get("player_speed", 0.0)), config, deps)
		var moved: float = (result.get("player_pos", guard_pos) as Vector2).x - fold_x
		if fold_at < BlacksmithThorShieldState.get_swing_lunge_start_seconds():
			_expect(absf(moved) < 0.5, "A windup fold must call the lunge off through the controller, moved %.1f" % moved)
		else:
			_expect(moved > 50.0, "A lunge fold keeps 벼리's dash through the controller, moved %.1f" % moved)
		_expect(bool(shield.is_folded()), "The fold %.1fs into the swing should finish within 90 frames" % fold_at)


func _verify_guard_turn_brakes_before_reversing() -> void:
	var controller: Object = BlacksmithPlayerController.new()
	var shield: Object = BlacksmithThorShieldState.new()
	var reader: InputReaderStub = InputReaderStub.new()
	var deps := {"input_reader": reader, "blacksmith_thor_shield_state": shield, "movement_state": PlayerMovementState.new()}
	var config: Dictionary = _swing_controller_config()
	var result: Dictionary = _deploy_guard_through_controller(controller, reader, deps, config, Vector2(300.0, 700.0))
	reader.snapshot = _controller_input(1, false, false)
	for frame in range(90):
		result = controller.update(1.0 / 60.0, frame, result.get("player_pos", Vector2(300.0, 700.0)), float(result.get("player_speed", 0.0)), config, deps)
	var guard_speed: float = float(result.get("player_speed", 0.0))
	_expect(guard_speed > 1.0, "Guard crawl should build rightward speed before the reversal, got %.2f" % guard_speed)
	var guard_frames := _frames_until_reversed(controller, reader, deps, config, result)
	# Control: the same reversal with the shield folded turns with the snappy boost.
	var open_shield: Object = BlacksmithThorShieldState.new()
	var open_deps := {"input_reader": reader, "blacksmith_thor_shield_state": open_shield, "movement_state": PlayerMovementState.new()}
	reader.snapshot = _controller_input(1, false, false)
	var open_result: Dictionary = {"player_pos": Vector2(300.0, 700.0), "player_speed": 0.0}
	for frame in range(20):
		open_result = controller.update(1.0 / 60.0, frame, open_result.get("player_pos", Vector2(300.0, 700.0)), float(open_result.get("player_speed", 0.0)), config, open_deps)
	var open_frames := _frames_until_reversed(controller, reader, open_deps, config, open_result)
	_expect(guard_frames >= 5, "Reversing under the raised shield should brake for several frames first, got %d" % guard_frames)
	_expect(open_frames <= 3, "Control: reversing with the shield folded should turn quickly, got %d" % open_frames)
	_expect(not bool(shield.should_brake_guard_turn(1.0, 1.4)), "Same-direction input is not a guard turn")
	_expect(bool(shield.should_brake_guard_turn(-1.0, 1.4)), "Reversed input over the speed epsilon is a guard turn")
	_expect(not bool(shield.should_brake_guard_turn(-1.0, 0.2)), "Near-stopped paddle turns normally under the shield")


func _frames_until_reversed(controller: Object, reader: InputReaderStub, deps: Dictionary, config: Dictionary, result: Dictionary) -> int:
	reader.snapshot = _controller_input(-1, false, false)
	for frame in range(60):
		result = controller.update(1.0 / 60.0, frame, result.get("player_pos", Vector2(300.0, 700.0)), float(result.get("player_speed", 0.0)), config, deps)
		if float(result.get("player_speed", 0.0)) < 0.0:
			return frame + 1
	return 60


func _shield_blocks_falling_ball(detector: Object, guard_context: Dictionary, x: float) -> bool:
	# A ball falling straight down at x: blocked when some step of its fall hits the shield.
	var y := 560.0
	while y <= 760.0:
		var hit: Dictionary = detector.check_paddles(Vector2(x, y), Vector2(0.0, 12.0), 20.0, guard_context)
		if str(hit.get("event", "")) == "player_paddle":
			return bool(hit.get("blacksmith_thor_shield_hit", false))
		y += 6.0
	return false


func _verify_moving_plate_guards_with_body() -> void:
	# User 2026-10-05 "벼락방패를 활성화하는순간 방패를 펼칠때도 방패가 공과 타격이 되게" (the
	# original guard rect covered her from the activation frame). The drawn plate starts as the
	# small shield at her side, and raising it used to drop the body hitbox: right after the
	# press a ball falling on her right half went through. Every ball falling onto her body
	# must now be a shield block through the whole deploy and the fold.
	var pos := Vector2(302.5, 700.0)
	var paddle := Vector2(155.0, 50.0)
	var detector: Object = BallMotionCollisionDetector.new()
	var base_context := {
		"player_pos": pos,
		"player_paddle_size": paddle,
		"hitbox_padding": 5.0,
		"player_collision_cooldown": 0.0,
		"boss_collision_cooldown": 0.0,
	}
	var state: Object = BlacksmithThorShieldState.new()
	state.update_input(0.0, _up_input(), 1000, 75.0, pos, _default_config(), {})
	var gaps: Array[String] = []
	var samples := 0
	for frame in range(0, 43):
		if frame % 3 == 0:
			var guard_context: Dictionary = base_context.duplicate()
			guard_context.merge(state.get_ball_collision_context(base_context), true)
			_expect(bool(guard_context.get("blacksmith_thor_shield_active", false)), "Fixture: the shield should be active while it deploys")
			var x := pos.x
			while x <= pos.x + paddle.x:
				if not _shield_blocks_falling_ball(detector, guard_context, x):
					gaps.append("t=%.2f x=%d" % [float(frame) / 60.0, int(x)])
				x += 10.0
			samples += 1
		state.update_input(1.0 / 60.0, _idle_input(), 1000 + frame * 16, 75.0, pos, _default_config(), {})
	_expect(samples == 15, "Fixture: the deploy leg should sample 15 times, got %d" % samples)
	_expect(gaps.is_empty(), "While the plate spreads every ball falling onto 벼리 must hit the shield, gaps: %s" % ", ".join(gaps))
	# The press frame itself, on her right half (the old gap): a shield block seated on her.
	var fresh: Object = BlacksmithThorShieldState.new()
	fresh.update_input(0.0, _up_input(), 1000, 75.0, pos, _default_config(), {})
	var press_context: Dictionary = base_context.duplicate()
	press_context.merge(fresh.get_ball_collision_context(base_context), true)
	_expect(bool(press_context.get("blacksmith_thor_shield_body_guard", false)), "The deploying shield should let her body guard")
	var press_hit: Dictionary = detector.check_paddles(Vector2(440.0, 722.0), Vector2(0.0, 12.0), 20.0, press_context)
	_expect(str(press_hit.get("event", "")) == "player_paddle" and bool(press_hit.get("blacksmith_thor_shield_hit", false)), "A ball on her right half right after the press should be a shield block")
	var seat: Rect2 = press_hit.get("blacksmith_thor_shield_rect", Rect2())
	_expect(absf(seat.position.y - (pos.y - 5.0)) <= 0.5, "A body block should seat the ball on her paddle top, got %.1f" % seat.position.y)
	# Fully spread: only the plate guards again (see _verify_guard_collision_replaces_paddle_hitbox).
	state.update_input(0.20, _idle_input(), 2000, 75.0, pos, _default_config(), {})
	_expect(bool(state.is_guard_ready()), "Fixture: the shield should be fully spread")
	_expect(not bool(state.get_ball_collision_context(base_context).get("blacksmith_thor_shield_body_guard", true)), "A fully spread plate must not let the body guard")
	# Folding: the plate shrinks back to her side, so the body guards again.
	state.update_input(0.0, _up_input(), 2100, 75.0, pos, _default_config(), {})
	state.update_input(0.45, _idle_input(), 2550, 75.0, pos, _default_config(), {})
	_expect(bool(state.get_snapshot().get("blacksmith_umbrella_retracting", false)), "Fixture: the shield should still be folding")
	var fold_context: Dictionary = base_context.duplicate()
	fold_context.merge(state.get_ball_collision_context(base_context), true)
	var fold_hit: Dictionary = detector.check_paddles(Vector2(440.0, 722.0), Vector2(0.0, 12.0), 20.0, fold_context)
	_expect(bool(fold_hit.get("blacksmith_thor_shield_hit", false)), "A ball on her body while the plate folds should be a shield block")


func _verify_guard_collision_replaces_paddle_hitbox() -> void:
	var state: Object = BlacksmithThorShieldState.new()
	var pos := Vector2(302.5, 700.0)
	state.update_input(0.0, _up_input(), 1000, 75.0, pos, _default_config(), {})
	state.update_input(0.80, _idle_input(), 1800, 75.0, pos, _default_config(), {})
	var collision_context: Dictionary = state.get_ball_collision_context({"player_pos": pos, "player_paddle_size": Vector2(155.0, 50.0)})
	var shield_rect: Rect2 = collision_context.get("blacksmith_thor_shield_rect", Rect2())
	var body_ball := Vector2(380.0, 722.0)
	var ball_size := 20.0
	var body_ball_rect := Rect2(body_ball - Vector2.ONE * ball_size * 0.5, Vector2.ONE * ball_size)
	_expect(not shield_rect.intersects(body_ball_rect), "Fixture: the body ball must sit outside the raised shield rect")
	var detector: Object = BallMotionCollisionDetector.new()
	var base_context := {
		"player_pos": pos,
		"player_paddle_size": Vector2(155.0, 50.0),
		"hitbox_padding": 5.0,
		"player_collision_cooldown": 0.0,
		"boss_collision_cooldown": 0.0,
	}
	var guard_context: Dictionary = base_context.duplicate()
	guard_context.merge(collision_context, true)
	var guarded: Dictionary = detector.check_paddles(body_ball, Vector2(0.0, 12.0), ball_size, guard_context)
	_expect(str(guarded.get("event", "")) != "player_paddle", "With the Thor Shield up the paddle body must not be a second hitbox (original umbrella_guard_active)")
	var unguarded: Dictionary = detector.check_paddles(body_ball, Vector2(0.0, 12.0), ball_size, base_context)
	_expect(str(unguarded.get("event", "")) == "player_paddle", "Control: without the shield the same ball hits the paddle body")
	var shield_hit: Dictionary = detector.check_paddles(shield_rect.get_center(), Vector2(0.0, 12.0), ball_size, guard_context)
	_expect(bool(shield_hit.get("blacksmith_thor_shield_hit", false)), "With the Thor Shield up the shield rect is the player's hitbox")


func _verify_swing_hitbox_follows_tilted_plate() -> void:
	# User 2026-10-04: "토르쉴드펼쳤을땐 괜찮은데, 스윙으로 휘두를때 타격범위가 급 커짐". The published
	# rect only bounds the plate; tilted in the swing it balloons (64 degrees -> ~5x taller).
	# Only a ball on the drawn plate may hit, and the hit seats it on the plate's upper face.
	var detector: Object = BallMotionCollisionDetector.new()
	var pos := Vector2(302.5, 700.0)
	var paddle := Vector2(155.0, 50.0)
	# Level guard: the plate box equals the rect, so nothing changes there.
	var level: Object = BlacksmithThorShieldState.new()
	level.update_input(0.0, _up_input(), 1000, 75.0, pos, _default_config(), {})
	level.update_input(0.80, _idle_input(), 1800, 75.0, pos, _default_config(), {})
	var level_context: Dictionary = level.get_ball_collision_context({"player_pos": pos, "player_paddle_size": paddle})
	var level_rect: Rect2 = level_context.get("blacksmith_thor_shield_rect", Rect2())
	var level_hit: Dictionary = detector.check_paddles(level_rect.get_center(), Vector2(0.0, 12.0), 20.0, _shield_hit_context(level_context, pos, paddle))
	_expect(bool(level_hit.get("blacksmith_thor_shield_hit", false)), "Level guard: a ball on the plate should hit the shield")
	_expect(level_hit.get("blacksmith_thor_shield_rect", Rect2()) == level_rect, "Level guard: the contact rect should stay the plate rect, got %s" % str(level_hit.get("blacksmith_thor_shield_rect", null)))
	# Drive a real swing and keep the steepest plate.
	var swing: Object = BlacksmithThorShieldState.new()
	swing.update_input(0.0, _up_input(), 1000, 75.0, pos, _default_config(), {})
	swing.update_input(0.80, _idle_input(), 1800, 75.0, pos, _default_config(), {})
	var chord := {"up_just_pressed": false, "action_just_pressed": true, "action_pressed": true, "blacksmith_swing_direction": 1}
	swing.update_input(0.0, chord, 1900, 75.0, pos, _default_config(), {})
	var steepest := 0.0
	var context: Dictionary = {}
	for step in range(90):
		swing.update_input(1.0 / 60.0, _idle_input(), 1900 + step * 16, 75.0, pos, _default_config(), {})
		var candidate: Dictionary = swing.get_ball_collision_context({"player_pos": pos, "player_paddle_size": paddle})
		var candidate_axis: Vector2 = candidate.get("blacksmith_thor_shield_box_axis", Vector2.RIGHT)
		var tilt: float = absf(rad_to_deg(atan2(candidate_axis.y, candidate_axis.x)))
		if tilt > steepest:
			steepest = tilt
			context = candidate
	_expect(steepest > 45.0, "Fixture: the swing should tilt the plate past 45 degrees, got %.1f" % steepest)
	var rect: Rect2 = context.get("blacksmith_thor_shield_rect", Rect2())
	var center: Vector2 = context.get("blacksmith_thor_shield_box_center", Vector2.ZERO)
	var axis_right: Vector2 = context.get("blacksmith_thor_shield_box_axis", Vector2.RIGHT)
	var half: Vector2 = context.get("blacksmith_thor_shield_box_half", Vector2.ZERO)
	var axis_down := Vector2(-axis_right.y, axis_right.x)
	_expect(rect.size.y > half.y * 2.0 * 3.0, "Fixture: the swinging plate's bound should balloon past 3x its thickness, got %.1f vs %.1f" % [rect.size.y, half.y * 2.0])
	var collision: Dictionary = _shield_hit_context(context, pos, paddle)
	# Balls in the bound's empty corners, 60px off either face of the plate, must miss.
	for side in [-1.0, 1.0]:
		var probe: Vector2 = center + axis_down * (half.y + 60.0) * side
		_expect(rect.has_point(probe), "Fixture: the %s probe should sit inside the ballooned bound" % ("upper" if side < 0.0 else "lower"))
		var probe_hit: Dictionary = detector.check_paddles(probe, Vector2(0.0, 12.0), 20.0, collision)
		_expect(probe_hit.is_empty(), "A ball in the empty %s corner of the swinging plate's bound must not hit, got %s" % ["upper" if side < 0.0 else "lower", str(probe_hit.get("event", ""))])
	# A ball on the plate's lower half still hits, seated on the plate's upper face above it
	# (far below the bound's top, which the old seat used).
	var low_side: float = -1.0 if axis_right.y < 0.0 else 1.0
	var on_plate: Vector2 = center + axis_right * (half.x * 0.5 * low_side)
	var plate_hit: Dictionary = detector.check_paddles(on_plate, Vector2(0.0, 12.0), 20.0, collision)
	_expect(str(plate_hit.get("event", "")) == "player_paddle" and bool(plate_hit.get("blacksmith_thor_shield_hit", false)), "A ball on the swinging plate should hit the shield")
	var contact: Rect2 = plate_hit.get("blacksmith_thor_shield_rect", Rect2())
	var face_y: float = _scan_box_top_y(center, axis_right, axis_down, half, on_plate.x, rect.position.y, rect.end.y)
	_expect(absf(contact.position.y - face_y) <= 0.5, "The hit should seat the ball on the plate's upper face (%.2f), got %.2f" % [face_y, contact.position.y])
	_expect(contact.position.y > rect.position.y + 40.0, "The seat must not be the ballooned bound's top (%.1f), got %.1f" % [rect.position.y, contact.position.y])


func _shield_hit_context(shield_context: Dictionary, pos: Vector2, paddle: Vector2) -> Dictionary:
	var collision_context: Dictionary = {
		"player_pos": pos,
		"player_paddle_size": paddle,
		"player_collision_cooldown": 0.0,
		"boss_collision_cooldown": 0.0,
	}
	collision_context.merge(shield_context, true)
	return collision_context


# Independent of the detector's edge walk: scan down the column until the point is inside the box.
func _scan_box_top_y(center: Vector2, axis_right: Vector2, axis_down: Vector2, half: Vector2, x: float, from_y: float, to_y: float) -> float:
	var y: float = from_y
	while y <= to_y:
		var local: Vector2 = Vector2(x, y) - center
		if absf(local.dot(axis_right)) <= half.x and absf(local.dot(axis_down)) <= half.y:
			return y
		y += 0.05
	return INF


func _shield_center_x(state: Object) -> float:
	var metrics: Dictionary = state.call("_get_integrated_thor_shield_overlay_metrics", Vector2.ZERO)
	var center_value: Variant = metrics.get("shield_center", Vector2.ZERO)
	return (center_value as Vector2).x if center_value is Vector2 else 0.0


func _verify_swing_pose_winds_up_then_sweeps_continuously() -> void:
	var state: Object = BlacksmithThorShieldState.new()
	var pos := Vector2(302.5, 700.0)
	state.update_input(0.0, _up_input(), 1000, 75.0, pos, _default_config(), {})
	state.update_input(0.80, _idle_input(), 1800, 75.0, pos, _default_config(), {})
	var guard_x: float = _shield_center_x(state)
	var chord := {"up_just_pressed": false, "action_just_pressed": true, "action_pressed": true, "blacksmith_swing_direction": 1}
	state.update_input(0.0, chord, 1900, 75.0, pos, _default_config(), {})
	state.update_input(0.49, _idle_input(), 2390, 75.0, pos, _default_config(), {})
	var windup_x: float = _shield_center_x(state)
	state.update_input(0.02, _idle_input(), 2410, 75.0, pos, _default_config(), {})
	var seam_x: float = _shield_center_x(state)
	state.update_input(0.48, _idle_input(), 2890, 75.0, pos, _default_config(), {})
	var sweep_x: float = _shield_center_x(state)
	state.update_input(0.02, _idle_input(), 2910, 75.0, pos, _default_config(), {})
	var relax_x: float = _shield_center_x(state)
	state.update_input(0.60, _idle_input(), 3510, 75.0, pos, _default_config(), {})
	var settled_x: float = _shield_center_x(state)
	_expect(windup_x < guard_x - 10.0, "A right swing should first pull the shield back to the left (windup), got %.1f vs guard %.1f" % [windup_x, guard_x])
	_expect(absf(seam_x - windup_x) <= 8.0, "The windup -> sweep seam must not jump (%.1f -> %.1f)" % [windup_x, seam_x])
	_expect(sweep_x > guard_x + 40.0, "The sweep should carry the shield through to the pressed side, got %.1f vs guard %.1f" % [sweep_x, guard_x])
	_expect(relax_x > guard_x + 25.0, "Right after the swing the shield should still be relaxing, not snapped back (got %.1f)" % relax_x)
	_expect(absf(settled_x - guard_x) <= 3.0, "The shield should settle back to the guard pose (got %.1f vs %.1f)" % [settled_x, guard_x])


func _approach_context() -> Dictionary:
	return {
		"player_has_attack_sheet": true,
		"ball_active": true,
		"ball_pos": Vector2(380.0, 640.0),
		"ball_vel": Vector2(0.0, 12.0),
		"ball_size": 28.6,
		"ball_impact_boost": 1.0,
		"player_pos": Vector2(302.5, 700.0),
		"player_paddle_size": Vector2(155.0, 50.0),
		"player_collision_cooldown": 0.0,
		"player_hit_frame_count": 16,
		"player_hit_impact_frame": 0,
		"player_hit_anim_duration": 0.36,
	}


func _verify_guard_blocks_do_not_start_paddle_swing() -> void:
	var guard: Object = BlacksmithThorShieldState.new()
	guard.update_input(0.0, _up_input(), 1000, 75.0, Vector2(302.5, 700.0), _default_config(), {})
	guard.update_input(0.80, _idle_input(), 1800, 75.0, Vector2(302.5, 700.0), _default_config(), {})
	# Effects path: the incoming-ball attack windup must not start under the raised shield.
	var effects: Object = BattleEffectsUpdateController.new()
	var guarded_animation: Object = ActorAnimationState.new()
	effects.call("_update_actor_animation", 1.0 / 60.0, _approach_context(), {"animation_state": guarded_animation, "blacksmith_thor_shield_state": guard}, {})
	_expect(not bool(guarded_animation.get("player_state").get("hit_active")), "An incoming ball must not start the paddle attack windup while the Thor Shield is up")
	var folded_animation: Object = ActorAnimationState.new()
	effects.call("_update_actor_animation", 1.0 / 60.0, _approach_context(), {"animation_state": folded_animation, "blacksmith_thor_shield_state": BlacksmithThorShieldState.new()}, {})
	_expect(bool(folded_animation.get("player_state").get("hit_active")), "Control: with the shield folded the same approach starts the attack windup")
	# Ball path: a shield block is a guard, not a paddle swing.
	var router: Object = PaddleBounceEventRouter.new()
	var block_animation: Object = ActorAnimationState.new()
	router.call("_trigger_player_hit_anim", 20.0, {"blacksmith_thor_shield_hit": true, "player_has_hit_sprite": true}, {"animation_state": block_animation})
	_expect(not bool(block_animation.get("player_state").get("hit_active")), "A Thor Shield block must not play the paddle swing animation")
	var paddle_animation: Object = ActorAnimationState.new()
	router.call("_trigger_player_hit_anim", 20.0, {"player_has_hit_sprite": true}, {"animation_state": paddle_animation})
	_expect(bool(paddle_animation.get("player_state").get("hit_active")), "Control: a normal paddle hit still plays the swing animation")


func _verify_guard_pose_outranks_paddle_hit_sheet() -> void:
	var renderer: Object = Stage1PlayerSpriteRenderer.new()
	var deploy_sheet: Texture2D = ImageTexture.create_from_image(Image.create(640, 640, false, Image.FORMAT_RGBA8))
	var attack_sheet: Texture2D = ImageTexture.create_from_image(Image.create(640, 640, false, Image.FORMAT_RGBA8))
	var context := {
		"player_hit_active": true,
		"player_hit_side": 1,
		"player_attack_right_sheet": attack_sheet,
		"player_attack_left_sheet": attack_sheet,
		"blacksmith_thor_shield_deploy_active": true,
		"blacksmith_thor_shield_deploy_sheet": deploy_sheet,
		"blacksmith_thor_shield_deploy_frame": 15,
		"blacksmith_thor_shield_deploy_frame_count": 16,
		"blacksmith_thor_shield_deploy_grid_cols": 4,
		"blacksmith_thor_shield_deploy_grid_rows": 4,
	}
	var visual_rect := Rect2(316.0, 634.0, 128.0, 128.0)
	var resolved: Dictionary = renderer.resolve_current_sprite(context, visual_rect, false, Vector2(302.5, 700.0), Vector2(155.0, 50.0), Vector2.ZERO)
	_expect(resolved.get("texture", null) == deploy_sheet, "While the Thor Shield is up the raise/guard sheet must outrank a still-running paddle-hit sheet")
	context["blacksmith_thor_shield_deploy_active"] = false
	resolved = renderer.resolve_current_sprite(context, visual_rect, false, Vector2(302.5, 700.0), Vector2(155.0, 50.0), Vector2.ZERO)
	_expect(resolved.get("texture", null) == attack_sheet, "Control: with the shield down the paddle-hit sheet still draws")


func _verify_deploy_pose_profile_rides_painted_shield() -> void:
	# Expected points come from the actor renderer's visual-rect formula, not
	# from the state: sprite top-left = (paddle center - 64, paddle bottom + 12 - 128),
	# cell px x 128/160. Frame follows round(open_ratio * 15) like the actor context.
	var state: Object = BlacksmithThorShieldState.new()
	var pos := Vector2(302.5, 700.0)
	state.update_input(0.0, _up_input(), 1000, 75.0, pos, _default_config(), {})
	state.update_input(0.18, _idle_input(), 1180, 75.0, pos, _default_config(), {})
	var ratio: float = float(state.get_open_ratio())
	_expect(int(round(ratio * 15.0)) == 4, "Fixture: 0.18s into the raise should show deploy frame 4, got ratio %.3f" % ratio)
	var raise_metrics: Dictionary = state.call("_get_integrated_thor_shield_overlay_metrics", Vector2.ZERO)
	var raise_center: Vector2 = raise_metrics.get("shield_center", Vector2.ZERO)
	# Byeori deploy frame 4 painted shield (v9 frames 0-6 are v8 byte for byte), measured by
	# Codex (shield_measurements_v8.json).
	var painted_frame4 := Vector2(316.0, 634.0) + Vector2(47.5, 92.0) * 0.8
	_expect(raise_center.distance_to(painted_frame4) <= 0.5, "Before the plate spreads, the Thor Shield should sit on the painted shield of the visible frame (%s vs %s)" % [str(raise_center), str(painted_frame4)])
	state.update_input(0.60, _idle_input(), 1780, 75.0, pos, _default_config(), {})
	var guard_metrics: Dictionary = state.call("_get_integrated_thor_shield_overlay_metrics", Vector2.ZERO)
	var guard_center: Vector2 = guard_metrics.get("shield_center", Vector2.ZERO)
	# Deploy v9 (2026-10-04): the small shield is gone from the spread frames, so the plate rests
	# on her hands: profile guard_seat (72.5, -3.75) cell px, 7px below the old paddle-top -76 seat.
	var guard_seat := Vector2(316.0, 634.0) + Vector2(72.5, -3.75) * 0.8
	_expect(absf(guard_seat.y - (pos.y - 69.0)) <= 0.01 and absf(guard_seat.x - 374.0) <= 0.01, "Fixture: the v9 seat should sit at paddle top -69 on the old seat x 374, got %s" % str(guard_seat))
	_expect(guard_center.distance_to(guard_seat) <= 0.5, "Fully spread, the Thor Shield should settle on her hands at the v9 guard seat (%s vs %s)" % [str(guard_center), str(guard_seat)])



func _verify_folded_plate_leans_with_painted_shield() -> void:
	# Byeori deploy v8 measured long-axis angles (shield_measurements_v8.json, image
	# y-down): frame 4 = -37.15 (right end up), frame 1 = +87.08 (near vertical). The
	# folded plate's right axis must follow those, not the legacy fixed 75 degree lean.
	var state: Object = BlacksmithThorShieldState.new()
	var pos := Vector2(302.5, 700.0)
	state.update_input(0.0, _up_input(), 1000, 75.0, pos, _default_config(), {})
	state.update_input(0.18, _idle_input(), 1180, 75.0, pos, _default_config(), {})
	_expect(int(round(float(state.get_open_ratio()) * 15.0)) == 4, "Fixture: 0.18s into the raise should show deploy frame 4")
	var frame4_axis: Vector2 = state.call("_get_integrated_thor_shield_overlay_metrics", Vector2.ZERO).get("axis_right", Vector2.ZERO)
	var frame4_degrees: float = rad_to_deg(atan2(-frame4_axis.y, frame4_axis.x))
	_expect(absf(frame4_degrees - 37.15) <= 0.5, "Frame 4 folded plate should lean with the painted shield (37.15 deg right end up), got %.2f" % frame4_degrees)
	var fresh: Object = BlacksmithThorShieldState.new()
	fresh.update_input(0.0, _up_input(), 1000, 75.0, pos, _default_config(), {})
	fresh.update_input(0.05, _idle_input(), 1050, 75.0, pos, _default_config(), {})
	_expect(int(round(float(fresh.get_open_ratio()) * 15.0)) == 1, "Fixture: 0.05s into the raise should show deploy frame 1")
	var frame1_axis: Vector2 = fresh.call("_get_integrated_thor_shield_overlay_metrics", Vector2.ZERO).get("axis_right", Vector2.ZERO)
	var frame1_degrees: float = rad_to_deg(atan2(-frame1_axis.y, frame1_axis.x))
	_expect(absf(frame1_degrees - 92.92) <= 0.5, "Frame 1 folded plate should stand with the near-vertical painted shield (92.92 deg), got %.2f" % frame1_degrees)
	_expect(absf(frame1_degrees - 75.0) > 5.0, "Frame 1 folded plate must not fall back to the legacy fixed 75 degree lean")
	state.update_input(0.60, _idle_input(), 1780, 75.0, pos, _default_config(), {})
	var open_axis: Vector2 = state.call("_get_integrated_thor_shield_overlay_metrics", Vector2.ZERO).get("axis_right", Vector2.ZERO)
	_expect(absf(open_axis.y) <= 0.01 and open_axis.x > 0.99, "Fully spread plate should sit level, got axis %s" % str(open_axis))


func _verify_plate_unfolds_gradually() -> void:
	# User 2026-10-05 "토르쉴드를 펼칠때 원본처럼 접은상태에서 말아올리면서 돌리면서 자연스럽게 실제로
	# 펼치는듯한 연출이 필요함. 지금은 너무 갑자기 빠르게 펼쳐지는 느낌". The old ease-out-back spread
	# most of the plate within ~0.1s (up to ~56px wider per 60 fps frame). It now widens on an
	# ease-in-out across the whole open span, and is solid from deploy frame 7 where the painted
	# small shield leaves the sheet.
	var state: Object = BlacksmithThorShieldState.new()
	var pos := Vector2(302.5, 700.0)
	state.update_input(0.0, _up_input(), 1000, 75.0, pos, _default_config(), {})
	var previous_width := -1.0
	var widest_step := 0.0
	var narrowing := false
	var width_at_frame7 := -1.0
	var height_at_frame7 := -1.0
	var solid_at_frame7 := -1.0
	var midway_width := -1.0
	for frame in range(1, 46):
		state.update_input(1.0 / 60.0, _idle_input(), 1000 + frame * 16, 75.0, pos, _default_config(), {})
		var metrics: Dictionary = state.call("_get_integrated_thor_shield_overlay_metrics", Vector2.ZERO)
		var width: float = float(metrics.get("shield_width", 0.0))
		if previous_width >= 0.0:
			widest_step = maxf(widest_step, width - previous_width)
			narrowing = narrowing or width < previous_width - 0.01
		previous_width = width
		if int(round(float(state.get_open_ratio()) * 15.0)) == 7 and width_at_frame7 < 0.0:
			width_at_frame7 = width
			height_at_frame7 = float(metrics.get("shield_height", 0.0))
			solid_at_frame7 = float(metrics.get("solid", 0.0))
		if frame == 28:
			midway_width = width
	_expect(widest_step <= 20.0, "The plate should unfold gradually, widest step %.1f px per frame" % widest_step)
	_expect(not narrowing, "The plate should never narrow while it deploys")
	_expect(solid_at_frame7 >= 0.999, "The plate should be solid when the painted small shield leaves (frame 7), got %.2f" % solid_at_frame7)
	_expect(width_at_frame7 > 0.0 and width_at_frame7 < 210.0, "At deploy frame 7 the plate should still be unfolding, width %.1f" % width_at_frame7)
	_expect(height_at_frame7 > 0.0 and width_at_frame7 / height_at_frame7 >= 2.6, "The small plate should keep the art's aspect, not squeeze its emblem (%.1f x %.1f)" % [width_at_frame7, height_at_frame7])
	_expect(midway_width > 150.0 and midway_width < 330.0, "Midway through the open span the plate should be part-way open, width %.1f" % midway_width)
	_expect(absf(previous_width - 420.0) <= 1.0, "The plate should end fully spread at 420, got %.1f" % previous_width)


func _verify_open_plate_is_wider_and_flatter() -> void:
	# 2026-10-04 user: shorter, wider open shield with a really larger judged area.
	var state: Object = BlacksmithThorShieldState.new()
	var pos := Vector2(302.5, 700.0)
	state.update_input(0.0, _up_input(), 1000, 75.0, pos, _default_config(), {})
	state.update_input(0.80, _idle_input(), 1800, 75.0, pos, _default_config(), {})
	var rect: Rect2 = state.get_ball_collision_context({"player_pos": pos, "player_paddle_size": Vector2(155.0, 50.0)}).get("blacksmith_thor_shield_rect", Rect2())
	_expect(absf(rect.size.x - 420.0) <= 1.0, "Open Thor Shield should judge 420px wide, got %.1f" % rect.size.x)
	_expect(absf(rect.size.y - 68.8) <= 1.0, "Open Thor Shield should judge 68.8px tall, got %.1f" % rect.size.y)
	_expect(rect.size.x * rect.size.y > 310.0 * 84.0 * 1.05, "Open Thor Shield judged area should grow over the old 310x84 plate, got %.0f" % (rect.size.x * rect.size.y))


func _verify_plate_slices_keep_emblem_round() -> void:
	# The wide plate stretches only the two plain bands; the pointed ends and the emblem keep
	# the art's aspect (144/192 of the height each), so the triskelion stays round.
	var edges: PackedFloat32Array = BlacksmithThorShieldState.get_plate_slice_edges(420.0, 100.0)
	_expect(edges.size() == 6 and absf(edges[5] - 420.0) <= 0.05, "Plate slices should span the whole plate, got %s" % str(edges))
	var keep_width: float = 100.0 * 144.0 / 192.0
	for index in [0, 2, 4]:
		var got: float = edges[index + 1] - edges[index]
		_expect(absf(got - keep_width) <= 0.05, "Plate slice %d should keep the art aspect (%.2f wide), got %.2f" % [index, keep_width, got])
	_expect(absf((edges[2] - edges[1]) - (edges[4] - edges[3])) <= 0.05, "The two stretched plain bands should stay symmetric")
	var narrow: PackedFloat32Array = BlacksmithThorShieldState.get_plate_slice_edges(96.0, 92.0)
	_expect(absf(narrow[2] - 96.0 * 0.359375) <= 0.05, "A plate narrower than the art should stay one uniform stretch, got %.2f" % narrow[2])


func _dash_rig() -> Dictionary:
	var reader := InputReaderStub.new()
	var shield: Object = BlacksmithThorShieldState.new()
	var dash_state: Object = SmasherDashState.new()
	dash_state.reset_full(1)
	return {
		"controller": BlacksmithPlayerController.new(),
		"reader": reader,
		"shield": shield,
		"dash_state": dash_state,
		"deps": {
			"input_reader": reader,
			"blacksmith_thor_shield_state": shield,
			"movement_state": PlayerMovementState.new(),
			"dash_state": dash_state,
		},
	}


func _dash_chord_input(direction: int, up: bool) -> Dictionary:
	var snapshot: Dictionary = _controller_input(direction, false, up)
	snapshot["down_pressed"] = true
	return snapshot


func _verify_raised_shield_blocks_dash() -> void:
	# User 2026-10-04: "토르쉴드를 활성화 한상태에서는 활주를 사용할 수 없음". Original
	# parity: umbrella_lock_active / umbrella_action_block clear down_pressed from
	# the deploy press to the fold's last tick. Drives the real
	# BlacksmithPlayerController -> SmasherPlayerController -> SmasherDashState
	# with S + right held the whole time.
	var config: Dictionary = _swing_controller_config()
	var start := Vector2(300.0, 700.0)
	var delta: float = 1.0 / 60.0
	var control: Dictionary = _dash_rig()
	var control_controller: Object = control["controller"]
	var control_reader: InputReaderStub = control["reader"]
	var control_dash: Object = control["dash_state"]
	control_reader.snapshot = _dash_chord_input(1, false)
	control_controller.update(delta, 0, start, 0.0, config, control["deps"])
	_expect(bool(control_dash.is_active()), "Fixture: S + right should dash at once with the Thor Shield folded")
	var rig: Dictionary = _dash_rig()
	var controller: Object = rig["controller"]
	var reader: InputReaderStub = rig["reader"]
	var shield: Object = rig["shield"]
	var dash_state: Object = rig["dash_state"]
	var deps: Dictionary = rig["deps"]
	var pos: Vector2 = start
	var speed := 0.0
	var frame := 0
	var dashing_frames := 0
	var saw_guard := false
	var saw_fold := false
	# Frame 0 presses up together with S + right, so the deploy and the dash chord
	# share a frame; frame 60 presses up again to fold.
	while frame < 240:
		reader.snapshot = _dash_chord_input(1, frame == 0 or frame == 60)
		var result: Dictionary = controller.update(delta, frame, pos, speed, config, deps)
		pos = result.get("player_pos", pos)
		speed = float(result.get("player_speed", speed))
		frame += 1
		if not bool(shield.blocks_dash()):
			break
		saw_guard = saw_guard or bool(shield.is_guard_ready())
		saw_fold = saw_fold or bool(shield.get_snapshot().get("blacksmith_umbrella_retracting", false))
		if bool(dash_state.is_active()):
			dashing_frames += 1
	_expect(saw_guard and saw_fold, "Fixture: the held chord should span the deploy, the guard and the fold (guard=%s fold=%s)" % [saw_guard, saw_fold])
	_expect(frame > 90 and frame < 110, "Fixture: the fold should end ~0.7s after the frame-60 press, ended at frame %d" % frame)
	_expect(dashing_frames == 0, "No dash may start while the Thor Shield is up, got %d dashing frames" % dashing_frames)
	_expect(not deps.has("dash_input_reader"), "The dash block must swap the lane in a copy, never in the caller's deps")
	# Reverse leg: the held chord dashes as soon as the fold has ended.
	var dashed_after_fold: bool = bool(dash_state.is_active())
	if not dashed_after_fold:
		reader.snapshot = _dash_chord_input(1, false)
		controller.update(delta, frame, pos, speed, config, deps)
		dashed_after_fold = bool(dash_state.is_active())
	_expect(dashed_after_fold, "The held S + right should dash once the Thor Shield is folded")

func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _function_body(source: String, signature: String) -> String:
	var start: int = source.find(signature)
	if start < 0:
		return ""
	return SourceContractFunctionBody.extract(source, signature)
