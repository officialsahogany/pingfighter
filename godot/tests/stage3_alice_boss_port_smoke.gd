extends SceneTree

const StageBossVariantCatalog := preload("res://scripts/stages/common/stage_boss_variant_catalog.gd")
const AliceBossState := preload("res://scripts/stages/stage3/stage3_alice_boss_state.gd")
const Stage3BossVariantSkillState := preload("res://scripts/stages/stage3/stage3_boss_variant_skill_state.gd")
const BallUpdateContext := preload("res://scripts/ball/ball_update_context.gd")
const BallMotionCollisionDetector := preload("res://scripts/ball/ball_motion_collision_detector.gd")
const BallRenderer := preload("res://scripts/ball/ball_renderer.gd")
const BallRoundActorCleanup := preload("res://scripts/ball/ball_round_actor_cleanup.gd")
const BattleEffectsUpdateController := preload("res://scripts/effects/battle_effects_update_controller.gd")
const BattleDrawBallContext := preload("res://scripts/core/battle_draw_ball_context.gd")
const BattleSceneEffectsUpdateResultApplier := preload("res://scripts/core/battle_scene_effects_update_result_applier.gd")
const BattleSceneDrawer := preload("res://scripts/core/battle_scene_drawer.gd")
const BossSkillTriggerClass := preload("res://scripts/stages/common/boss_skill_trigger_class.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const Stage3VariantBossRenderer := preload("res://scripts/stages/stage3/stage3_variant_boss_renderer.gd")

var failures: Array[String] = []


class FakeOwner:
	extends RefCounted
	var current_stage := 3
	var stage_boss_variant := "alice"
	var stage3_alice_mirror_active := false
	var stage3_alice_mirror_ratio := 0.0
	var ball_active := true
	var ball_size := 28.6
	var ball_pos := Vector2(380.0, 400.0)
	var ball_vel := Vector2(5.0, 8.0)
	var ball_visual_type := "energy"
	var player_pos := Vector2(302.5, 680.0)
	var player_paddle_width := 155.0
	var boss_pos := Vector2(330.0, 25.0)
	var boss_paddle_width := 100.0
	var boss_hitbox_height := 40.0
	var ai_mode := "champion"
	var redraw_count := 0

	func queue_redraw() -> void:
		redraw_count += 1


class FakeRoundState:
	extends RefCounted

	func is_waiting_for_serve() -> bool:
		return false

	func does_player_serve() -> bool:
		return true


class FakePrismRenderer:
	extends RefCounted
	var size_scale := -1.0

	func draw(_canvas: CanvasItem, _pos: Vector2, visual_size_scale: float, _visual_alpha: float) -> void:
		size_scale = visual_size_scale


class FakePingpongRenderer:
	extends RefCounted
	var size_scale := -1.0

	func draw(
		_canvas: CanvasItem,
		_pos: Vector2,
		_texture: Variant,
		_ball_vel: Vector2,
		visual_size_scale: float,
		_visual_alpha: float
	) -> void:
		size_scale = visual_size_scale


class FakeBombRenderer:
	extends RefCounted
	var size_scale := -1.0

	func draw(_canvas: CanvasItem, _pos: Vector2, visual_size_scale: float, _visual_alpha: float) -> void:
		size_scale = visual_size_scale


class FakeEnergyRenderer:
	extends RefCounted
	var size_scale := -1.0

	func hide_node_fx() -> void:
		pass

	func draw(
		_canvas: CanvasItem,
		_pos: Vector2,
		_boost_charging_active: bool,
		_ball_vel: Vector2,
		_node_fx_layout: Dictionary,
		_hit_pulse_event: Dictionary,
		_skill_fx_mode: String,
		_enable_node_fx: bool,
		_fx_lod_scale: float,
		_visual_alpha: float,
		_contact_deformation: Dictionary,
		visual_size_scale: float
	) -> void:
		size_scale = visual_size_scale


class FakeMovementState:
	extends RefCounted
	var calls: Array = []

	func start_knockback(velocity: float, frames: float = 18.0, decay: float = 0.86, replace: bool = false, cleansable: bool = true) -> bool:
		calls.append({"velocity": velocity, "frames": frames, "decay": decay, "replace": replace, "cleansable": cleansable})
		return true


class FakeAudio:
	extends RefCounted
	var calls: Array[String] = []

	func play_stage3_dollcurse() -> void:
		calls.append("mirror")

	func play_lingpet_gravity_accel_cast() -> void:
		calls.append("size")

	func play_lingpet_dwarf_magic_cast() -> void:
		calls.append("rabbit_cast")

	func play_lingpet_dwarf_magic_hit() -> void:
		calls.append("rabbit_hit")


class FakeRuntimePerkState:
	extends RefCounted
	var collected_starpoints := 0
	var collection_calls := 0

	func collect_star_points(
		amount: int,
		_character_type: String,
		_runtime_perk_catalog: Object,
		_owner: Object,
		_registry: Object
	) -> bool:
		collected_starpoints += amount
		collection_calls += 1
		return false


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	LanguageSettings.set_test_locale_override(LanguageSettings.LANGUAGE_KOREAN)
	_verify_catalog_and_proxy()
	_verify_mirror_contract_and_playfield_transform()
	_verify_mirror_auto_activation_guards_and_hit_rotation()
	_verify_dynamic_ball_size_consumers_and_restore()
	_verify_rabbit_lifecycle_smoke_dash_and_knockback()
	_verify_golden_rabbit_probability_render_and_muhon_route()
	_verify_kuromi_awakening_lifecycle()
	_verify_cleanup_hud_and_negative_route()
	if failures.is_empty():
		print("stage3_alice_boss_port_smoke: ok")
		quit(0)
		return
	for failure in failures:
		push_error(failure)
	quit(1)


func _verify_catalog_and_proxy() -> void:
	_expect(StageBossVariantCatalog.normalize_variant(3, "alice") == "alice", "Alice must register as a Stage 3 variant")
	_expect(StageBossVariantCatalog.normalize_variant(2, "alice") == "cheongringwi", "Alice must fail closed outside Stage 3")
	_expect(StageBossVariantCatalog.normalize_variant(3, "unknown") == "yeonmyo", "unknown Stage 3 variants must preserve Yeonmyo")
	var proxy := Stage3BossVariantSkillState.new()
	var result := proxy.update(0.0, _context(), {})
	_expect(proxy.active_variant == "alice", "Stage 3 proxy must route Alice")
	_expect(result.get("stage3_alice_mirror_active", true) == false, "idle Alice route must project mirror-off state")
	var headline := _context()
	headline["stage_boss_variant"] = "yeonmyo"
	proxy.update(0.0, headline, {})
	_expect(proxy.active_variant == "yeonmyo", "Stage 3 headline route must remain intact")
	_expect(not proxy.is_curse_reverse_active(), "idle headline reverse state must remain false")


func _verify_mirror_contract_and_playfield_transform() -> void:
	_expect(is_equal_approx(AliceBossState.MIRROR_COOLDOWN_SEC, 70.0), "mirror reload cooldown must be pinned to 70 seconds")
	_expect(is_equal_approx(AliceBossState.MIRROR_INITIAL_COOLDOWN_SEC, 70.0), "mirror initial cooldown must be pinned to 70 seconds")
	var state := AliceBossState.new()
	var audio := FakeAudio.new()
	state.mirror_cooldown = 0.0
	var ready_card := _get_skill_card(state, "mirror_world")
	_expect(bool(ready_card.get("ready", false)), "zero-cooldown mirror card must publish ready before the automatic update")
	_expect(str(ready_card.get("status", "")) == "ready", "zero-cooldown mirror card must transition through ready")
	_expect(str(ready_card.get("trigger_type", "")) == BossSkillTriggerClass.TRIGGER_INSTANT, "mirror card must advertise automatic activation")
	var activation_result := state.update(0.0, _context(), {"audio": audio})
	_expect(bool(activation_result.get("stage3_alice_mirror_active", false)), "live-ball update must auto-activate zero-cooldown mirror")
	_expect(is_equal_approx(AliceBossState.MIRROR_BALL_SPEED_SCALE, 0.7), "mirror activation ball-speed scale must be pinned to -30%")
	var activation_vel: Variant = activation_result.get("ball_vel", null)
	_expect(activation_vel is Vector2 and (activation_vel as Vector2).is_equal_approx(Vector2(5.0, 8.0) * 0.7), "mirror activation frame must publish the ball velocity scaled to 0.7 (%s)" % str(activation_vel))
	var follow_result := state.update(0.0, _context(), {"audio": audio})
	_expect(not follow_result.has("ball_vel"), "frames after mirror activation must not keep rescaling the ball velocity")
	_expect(state.mirror_active, "automatic update must own the real mirror state")
	_expect(is_equal_approx(state.mirror_cooldown, AliceBossState.MIRROR_COOLDOWN_SEC), "automatic activation must reload the 70-second cooldown")
	_expect(str(state.get_actor_draw_context().get("stage3_alice_mirror_banner_text", "")) == "경화수월!", "automatic activation must arm the Korean mirror banner")
	_expect(audio.calls.count("mirror") == 1, "automatic activation must play the Stage 3 mirror one-shot exactly once")
	var casting_card := _get_skill_card(state, "mirror_world")
	_expect(str(casting_card.get("status", "")) == "casting", "automatic activation must advance the mirror card from ready to casting")
	var hit_result := state.register_boss_hit(Vector2.ZERO, _context(), {"audio": audio})
	_expect(not bool(hit_result.get("alice_mirror_triggered", true)), "boss contact must retain a false mirror compatibility flag")
	_expect(audio.calls.count("mirror") == 1, "boss contact must not replay the automatic mirror one-shot")
	state.update(0.25, _context(), {})
	_expect(state.mirror_active and float(state.get_actor_draw_context().get("stage3_alice_mirror_ratio", 0.0)) > 0.0, "mirror must expose its 30f fade window")
	var owner := FakeOwner.new()
	owner.stage3_alice_mirror_active = true
	var transform := BattleSceneDrawer.new()._resolve_playfield_transform({
		"width": 760.0,
		"render_scale": 1.5,
		"game_offset": Vector2(80.0, 0.0),
		"shake_offset": Vector2(2.0, 3.0),
		"context_owner": owner,
	})
	_expect(bool(transform.get("mirrored", false)), "real playfield transform must detect active Alice mirror")
	_expect(Vector2(transform.get("scale", Vector2.ZERO)).is_equal_approx(Vector2(-1.5, 1.5)), "mirror must flip only the playfield X scale")
	_expect(Vector2(transform.get("origin", Vector2.ZERO)).is_equal_approx(Vector2(1223.0, 4.5)), "mirrored transform must retain game offset and shake")
	for _index in range(60):
		state.update(0.05, _context(), {})
	_expect(not state.mirror_active, "mirror must expire after 180f")
	_expect(absf(state.mirror_cooldown - 66.95) <= 0.001, "180f duration must leave about 67s of the 70-second cooldown")
	print("[AliceMirrorAuto70Seal] cooldown=70.0 initial=70.0 trigger=update banner=경화수월 audio_calls=%d card=ready_to_casting" % audio.calls.count("mirror"))


func _verify_kuromi_awakening_lifecycle() -> void:
	var state := AliceBossState.new()
	state.handle_score_event("player", {"player_score": 3}, {})
	var opening_context := state.get_actor_draw_context(true)
	_expect(bool(opening_context.get("stage3_kuromi_petrified", false)), "Alice Kuromi must begin the shared score-three awakening petrified")
	_expect(bool(opening_context.get("stage3_kuromi_awakening", false)), "Alice score-three event must start the shared awakening timer")
	state.reset_round()
	_expect(bool(state.get_actor_draw_context().get("stage3_kuromi_awakening", false)), "Alice round cleanup must preserve an in-progress Kuromi awakening")
	for _index in range(61):
		state.update(0.05, _context(), {})
	var awakened_context := state.get_actor_draw_context(true)
	_expect(bool(awakened_context.get("stage3_kuromi_awakened", false)), "Alice Kuromi must finish on the shared three-second timing")
	_expect(not bool(awakened_context.get("stage3_kuromi_petrified", true)), "Alice Kuromi must remove the stone state after awakening")
	var proxy := Stage3BossVariantSkillState.new()
	proxy.active_variant = "alice"
	proxy.alice_state = state
	_expect(not proxy.is_kuromi_awakening_active(), "Alice proxy must expose the completed awakening as no longer freezing")
	state.reset()
	var reset_context := state.get_actor_draw_context(true)
	_expect(bool(reset_context.get("stage3_kuromi_petrified", false)), "Alice match reset must restore petrified Kuromi")
	_expect(not bool(reset_context.get("stage3_kuromi_awakening", true)) and not bool(reset_context.get("stage3_kuromi_awakened", true)), "Alice match reset must leave no awakening residue")
	_expect((reset_context.get("stage3_kuromi_crack_particles", []) as Array).is_empty(), "Alice reset must clear detached Kuromi fracture particles")


func _verify_mirror_auto_activation_guards_and_hit_rotation() -> void:
	var blocked_contexts := [
		{"label": "serve wait", "updates": {"waiting_for_serve": true}},
		{"label": "inactive ball", "updates": {"ball_active": false}},
		{"label": "puppet boss script", "updates": {"lingpet_puppet_grab_active": true}},
		{"label": "tunnel boss script", "updates": {"stage2_molewang_tunnel_scripted_active": true}},
	]
	for spec_value in blocked_contexts:
		var spec: Dictionary = spec_value
		var blocked_state := AliceBossState.new()
		var blocked_audio := FakeAudio.new()
		var blocked_context := _context()
		blocked_context.merge(spec.get("updates", {}) as Dictionary, true)
		blocked_state.mirror_cooldown = 0.0
		for _tick in range(200):
			blocked_state.update(0.05, blocked_context, {"audio": blocked_audio})
		_expect(not blocked_state.mirror_active, "%s must block mirror auto-activation for ten seconds" % spec.get("label", "guard"))
		_expect(blocked_audio.calls.count("mirror") == 0, "%s must keep mirror audio silent" % spec.get("label", "guard"))

	var rotation_state := AliceBossState.new()
	rotation_state.mirror_cooldown = 0.0
	rotation_state.size_shift_cooldown = 999.0
	rotation_state.rabbit_cooldown = 999.0
	var mirror_hit_triggers := 0
	for _hit_index in range(20):
		var result := rotation_state.register_boss_hit(Vector2.ZERO, _context(), {})
		if bool(result.get("alice_mirror_triggered", false)):
			mirror_hit_triggers += 1
	_expect(mirror_hit_triggers == 0, "twenty consecutive boss contacts must never trigger mirror world")

	var size_state := AliceBossState.new()
	size_state.mirror_cooldown = 0.0
	size_state.size_shift_cooldown = 0.0
	size_state.rabbit_cooldown = 999.0
	var size_result := size_state.register_boss_hit(Vector2.ZERO, _context(), {})
	_expect(bool(size_result.get("alice_size_shift_triggered", false)), "size shift must remain a boss-hit skill when mirror is auto-ready")
	_expect(not bool(size_result.get("alice_mirror_triggered", true)), "size-shift contact must not trigger mirror")
	_expect(is_equal_approx(AliceBossState.SIZE_SHIFT_COOLDOWN_SEC, 28.0), "size shift cooldown must be pinned to 28 seconds")
	_expect(is_equal_approx(size_state.size_shift_cooldown, 28.0), "size shift cast must reload the 28-second cooldown")

	var rabbit_state := AliceBossState.new()
	rabbit_state.mirror_cooldown = 0.0
	rabbit_state.size_shift_cooldown = 999.0
	rabbit_state.rabbit_cooldown = 0.0
	var rabbit_result := rabbit_state.register_boss_hit(Vector2.ZERO, _context(), {})
	_expect(bool(rabbit_result.get("alice_rabbit_triggered", false)), "rabbit projectile must remain a boss-hit skill when mirror is auto-ready")
	_expect(not bool(rabbit_result.get("alice_mirror_triggered", true)), "rabbit-projectile contact must not trigger mirror")
	_expect(is_equal_approx(AliceBossState.RABBIT_COOLDOWN_SEC, 18.0), "rabbit projectile cooldown must be pinned to 18 seconds")
	_expect(is_equal_approx(rabbit_state.rabbit_cooldown, 18.0), "rabbit cast must reload the 18-second cooldown")
	print("[AliceMirrorAuto70NegativeSeal] blocked_updates=4x10s blocked_audio=0 mirror_hit_triggers=%d contacts=20 size_hit=true rabbit_hit=true" % mirror_hit_triggers)


func _verify_dynamic_ball_size_consumers_and_restore() -> void:
	_verify_random_size_shift_branches()
	_verify_ball_visual_subtype_size_routing()
	var state := AliceBossState.new()
	var audio := FakeAudio.new()
	var context := _context()
	context["ball_size"] = 28.6
	state._activate_size_shift(context, {"audio": audio}, 2.0)
	var proxy := Stage3BossVariantSkillState.new()
	proxy.active_variant = "alice"
	proxy.alice_state = state
	var controller := BattleEffectsUpdateController.new()
	var deps := {"stage3_boss_skill_state": proxy}
	var result := controller.update(0.0, context, deps)
	_expect(is_equal_approx(float(result.get("ball_size", 0.0)), 57.2), "production effects controller must publish the 2.0x live ball size")
	_expect(audio.calls.has("size"), "size shift must route gravityaccel audio")
	var owner := FakeOwner.new()
	BattleSceneEffectsUpdateResultApplier.new().apply_effects_result(owner, result)
	_expect(is_equal_approx(owner.ball_size, 57.2), "effects result must reach the production owner")
	var update_config := {"ball_size": 28.6, "ball_render_radius": 26.6175}
	BallUpdateContext.new()._apply_ball_owner_state(update_config, owner)
	_expect(is_equal_approx(float(update_config.get("ball_size", 0.0)), 57.2), "ball physics context must consume the owner size")
	_expect(is_equal_approx(float(update_config.get("ball_render_radius", 0.0)), 53.235), "render radius must scale with collision size")
	var serve_config := BallUpdateContext.new().build_serve_config(owner)
	_expect(is_equal_approx(float(serve_config.get("ball_size", 0.0)), 57.2), "serve placement must consume the shifted size")
	_verify_compact_draw_and_collision_size(owner, 2.0, true)
	for _index in range(239):
		context["ball_size"] = owner.ball_size
		result = controller.update(1.0 / 60.0, context, deps)
		BattleSceneEffectsUpdateResultApplier.new().apply_effects_result(owner, result)
	_expect(state.size_shift_active and is_equal_approx(owner.ball_size, 57.2), "size shift must remain active through frame 239 of 240")
	context["ball_size"] = owner.ball_size
	result = controller.update(0.02, context, deps)
	BattleSceneEffectsUpdateResultApplier.new().apply_effects_result(owner, result)
	_expect(not state.size_shift_active and is_equal_approx(owner.ball_size, 28.6), "size shift must restore the exact pre-shift size after 240f")
	_verify_compact_draw_and_collision_size(owner, 1.0, false)

	var half_state := AliceBossState.new()
	half_state._activate_size_shift(_context(), {}, 0.5)
	proxy.alice_state = half_state
	result = controller.update(0.0, _context(), deps)
	BattleSceneEffectsUpdateResultApplier.new().apply_effects_result(owner, result)
	_expect(is_equal_approx(owner.ball_size, 14.3), "production effects controller must publish the 0.5x live ball size")
	_verify_compact_draw_and_collision_size(owner, 0.5, false)

	owner.ball_size = 57.2
	state.original_ball_size = 28.6
	state.size_shift_active = true
	proxy.active_variant = "alice"
	proxy.alice_state = state
	BallRoundActorCleanup.new().reset_actor_round_state({
		"stage3_boss_skill_state": proxy,
		"owner": owner,
	})
	_expect(is_equal_approx(owner.ball_size, 28.6), "round cleanup must restore size before clearing Alice state")


func _verify_random_size_shift_branches() -> void:
	var seen_half := false
	var seen_double := false
	for seed_value in range(1, 65):
		var state := AliceBossState.new()
		state.rng.seed = seed_value
		state._activate_size_shift(_context(), {})
		var scale_value := float(state.size_shift_scale)
		_expect(
			is_equal_approx(scale_value, 0.5) or is_equal_approx(scale_value, 2.0),
			"unforced size shift must choose only the legacy 0.5x/2.0x branches"
		)
		seen_half = seen_half or is_equal_approx(scale_value, 0.5)
		seen_double = seen_double or is_equal_approx(scale_value, 2.0)
	_expect(seen_half and seen_double, "deterministic seed sweep must reach both random size-shift branches")


func _verify_ball_visual_subtype_size_routing() -> void:
	var renderer := BallRenderer.new()
	var prism := FakePrismRenderer.new()
	var pingpong := FakePingpongRenderer.new()
	var bomb := FakeBombRenderer.new()
	var energy := FakeEnergyRenderer.new()
	renderer.prism_renderer = prism
	renderer.pingpong_renderer = pingpong
	renderer.bomb_renderer = bomb
	renderer.energy_renderer = energy
	var canvas := Node2D.new()
	var base_context := {
		"ball_size": 57.2,
		"ball_render_radius": 53.235,
		"ball_ground_shadow_enabled": false,
		"effect_lod_scale": 0.48,
	}
	var context: Dictionary = base_context.duplicate(true)
	context["ball_visual_type"] = "prism"
	renderer.draw_current(canvas, Vector2.ZERO, context, null, false)
	context = base_context.duplicate(true)
	context["ball_visual_type"] = "pingpong"
	renderer.draw_current(canvas, Vector2.ZERO, context, null, false)
	context = base_context.duplicate(true)
	context["ball_visual_type"] = "energy"
	context["bomb_ball_loaded"] = true
	renderer.draw_current(canvas, Vector2.ZERO, context, null, false)
	context = base_context.duplicate(true)
	context["ball_visual_type"] = "energy"
	renderer.draw_current(canvas, Vector2.ZERO, context, null, false)
	_expect(is_equal_approx(prism.size_scale, 2.0), "prism renderer must receive the 2.0x Alice visual scale")
	_expect(is_equal_approx(pingpong.size_scale, 2.0), "ping-pong renderer must receive the 2.0x Alice visual scale")
	_expect(is_equal_approx(bomb.size_scale, 2.0), "bomb renderer must receive the 2.0x Alice visual scale")
	_expect(is_equal_approx(energy.size_scale, 2.0), "energy renderer must receive the 2.0x Alice visual scale")
	canvas.free()


func _verify_compact_draw_and_collision_size(owner: FakeOwner, expected_scale: float, expect_large_contact: bool) -> void:
	var update_config := {"ball_size": 28.6, "ball_render_radius": 26.6175}
	BallUpdateContext.new()._apply_ball_owner_state(update_config, owner)
	update_config.merge({
		"ball_active": true,
		"ball_pos": Vector2(380.0, 400.0),
		"ball_vel": Vector2(0.0, 8.0),
		"ball_visual_type": "energy",
		"selected_character_type": "smasher",
	}, true)
	var draw_result := BattleDrawBallContext.new().build_draw(
		update_config,
		{"round_state": FakeRoundState.new()}
	)
	var compact_context: Dictionary = draw_result.get("context", {})
	if OS.get_environment("FEEDBACK13_B3_DROP_RENDER_SIZE_FIXTURE") == "1":
		compact_context.erase("ball_size")
		compact_context.erase("ball_render_radius")
	_expect(
		is_equal_approx(float(compact_context.get("ball_size", 28.6)), 28.6 * expected_scale),
		"compact production draw context must retain the shifted collision diameter"
	)
	_expect(
		is_equal_approx(float(compact_context.get("ball_render_radius", 26.6175)), 26.6175 * expected_scale),
		"compact production draw context must retain the shifted render radius"
	)
	var renderer := BallRenderer.new()
	_expect(renderer.has_method("resolve_visual_size_scale"), "BallRenderer must expose its production visual-size resolver")
	if renderer.has_method("resolve_visual_size_scale"):
		_expect(
			is_equal_approx(float(renderer.resolve_visual_size_scale(compact_context)), expected_scale),
			"BallRenderer must consume the compact shifted render radius"
		)
	var fallback_draw: Dictionary = BattleDrawBallContext.new().build_draw(
		{
			"ball_active": true,
			"ball_size": 28.6 * expected_scale,
			"ball_render_interpolation_enabled": false,
		},
		{"round_state": FakeRoundState.new()}
	)
	_expect(
		is_equal_approx(
			float((fallback_draw.get("context", {}) as Dictionary).get("ball_render_radius", 0.0)),
			26.6175 * expected_scale
		),
		"compact draw fallback radius must preserve the production visual-to-collision ratio"
	)

	var detector := BallMotionCollisionDetector.new()
	var wall_result: Dictionary = detector.check_wall(
		Vector2(20.0, 400.0),
		float(update_config.get("ball_size", 28.6)),
		760.0
	)
	var paddle_context := {
		"hitbox_padding": 5.0,
		"player_collision_cooldown": 0.0,
		"player_pos": Vector2(302.5, 680.0),
		"player_paddle_size": Vector2(155.0, 50.0),
		"player_guard_available": true,
	}
	var paddle_result: Dictionary = detector.check_paddles(
		Vector2(380.0, 660.0),
		Vector2(0.0, 8.0),
		float(update_config.get("ball_size", 28.6)),
		paddle_context
	)
	_expect(
		(not wall_result.is_empty()) == expect_large_contact,
		"wall collision must use the same shifted diameter as the owner/render path"
	)
	_expect(
		(not paddle_result.is_empty()) == expect_large_contact,
		"paddle collision must use the same shifted diameter as the owner/render path"
	)


func _verify_rabbit_lifecycle_smoke_dash_and_knockback() -> void:
	var state := AliceBossState.new()
	var audio := FakeAudio.new()
	var movement := FakeMovementState.new()
	var context := _context()
	state._activate_rabbits()
	for _index in range(11):
		state.update(0.05, context, {"audio": audio, "movement_state": movement})
	_expect(state.rabbit_projectiles.size() >= 3 and state.rabbit_projectiles.size() <= 4, "30f windup must launch 3..4 rabbits")
	_expect(audio.calls.has("rabbit_cast"), "rabbit launch must route smallboyshoot audio")
	var rabbit: Dictionary = state.rabbit_projectiles[0]
	rabbit["pos"] = _player_center(context)
	rabbit["vel"] = Vector2.ZERO
	state.rabbit_projectiles[0] = rabbit
	state.update(1.0 / 60.0, context, {"audio": audio, "movement_state": movement})
	_expect(not state.perched_rabbits.is_empty(), "rabbit-player contact must attach to the paddle for 120f")
	for _index in range(31):
		state.update(1.0 / 60.0, context, {"movement_state": movement})
	_expect(not movement.calls.is_empty(), "perched rabbit must apply its 30f knockback through player movement state")
	var before_smoke := state.rabbit_projectiles.size()
	if before_smoke > 0:
		var smoke_rabbit: Dictionary = state.rabbit_projectiles[0]
		var smoke_pos := Vector2(180.0, 240.0)
		smoke_rabbit["pos"] = smoke_pos
		state.rabbit_projectiles[0] = smoke_rabbit
		var smoke_context := context.duplicate(true)
		smoke_context["smoke_zones"] = [{"center": smoke_pos, "radius": 45.0, "opacity": 1.0}]
		state.update(1.0 / 60.0, smoke_context, {})
		_expect(state.rabbit_projectiles.size() == before_smoke - 1, "dense smoke must neutralize a flying rabbit")
	var perched_before_dash := state.perched_rabbits.size()
	var dash_context := context.duplicate(true)
	dash_context["dash_snapshot"] = {"active": true}
	state.update(1.0 / 60.0, dash_context, {"audio": audio})
	_expect(perched_before_dash > 0 and state.perched_rabbits.is_empty(), "active dash must instantly destroy perched rabbits")
	_expect(state.rabbit_burst_particles.size() == perched_before_dash * 10, "dash neutralization must spawn ten particles per rabbit")


func _verify_golden_rabbit_probability_render_and_muhon_route() -> void:
	var golden_count := 0
	var rabbit_count := 0
	var seen_golden := false
	var seen_normal := false
	for seed_value in range(1, 65):
		var state := AliceBossState.new()
		state.rng.seed = seed_value
		var expected_rng := RandomNumberGenerator.new()
		expected_rng.seed = seed_value
		var expected_count := expected_rng.randi_range(3, 4)
		state._launch_rabbits(_context(), {})
		_expect(state.rabbit_projectiles.size() == expected_count, "golden seed sweep must preserve the legacy 3..4 rabbit count")
		for rabbit_index in range(mini(expected_count, state.rabbit_projectiles.size())):
			expected_rng.randf_range(-18.0, 18.0)
			expected_rng.randf_range(120.0, 180.0)
			var expected_golden := expected_rng.randf() < 0.30
			var rabbit: Dictionary = state.rabbit_projectiles[rabbit_index]
			var actual_golden := bool(rabbit.get("golden", false))
			_expect(actual_golden == expected_golden, "each rabbit must consume the exact legacy 30% golden roll after angle and flight time")
			golden_count += int(actual_golden)
			rabbit_count += 1
			seen_golden = seen_golden or actual_golden
			seen_normal = seen_normal or not actual_golden
			expected_rng.randf_range(-15.0, 15.0)
			expected_rng.randf_range(0.0, TAU)
			expected_rng.randf_range(16.0, 22.0)
			expected_rng.randf_range(-0.2, 0.2)
			expected_rng.randf_range(-30.0, 30.0)
	_expect(seen_golden and seen_normal, "64-seed golden-rabbit sweep must reach both 30% outcomes")
	print("[AliceGoldenRabbitProbabilitySeal] chance=0.30 seeds=64 golden=%d total=%d both=%s" % [golden_count, rabbit_count, str(seen_golden and seen_normal)])

	var renderer := Stage3VariantBossRenderer.new()
	_expect(renderer.has_method("resolve_alice_rabbit_palette"), "production Alice renderer must expose its consumed normal/golden palette")
	if renderer.has_method("resolve_alice_rabbit_palette"):
		var normal_palette: Dictionary = renderer.resolve_alice_rabbit_palette(false)
		var golden_palette: Dictionary = renderer.resolve_alice_rabbit_palette(true)
		_expect(Color(golden_palette.get("body", Color.BLACK)).is_equal_approx(Color("ffe164")), "golden rabbit body must use the legacy #ffe164 palette")
		_expect(Color(golden_palette.get("ear_outer", Color.BLACK)).is_equal_approx(Color("f0c83c")), "golden rabbit ears must use the legacy #f0c83c palette")
		_expect(golden_palette != normal_palette, "production renderer must visibly distinguish golden and normal rabbits")

	var contact_proxy := Stage3BossVariantSkillState.new()
	contact_proxy.active_variant = "alice"
	var contact_state: Object = contact_proxy.alice_state
	contact_state.rabbit_active = true
	contact_state.rabbit_projectiles = [{
		"pos": _player_center(_context()),
		"vel": Vector2.ZERO,
		"remaining": 1.0,
		"hop_phase": 0.0,
		"size": 18.0,
		"ear_angle": 0.0,
		"target": _player_center(_context()),
		"golden": true,
	}]
	contact_proxy.update(1.0 / 60.0, _context(), {})
	_expect(contact_state.perched_rabbits.size() == 1 and bool(contact_state.perched_rabbits[0].get("golden", false)), "player contact must carry golden identity into the perched rabbit")
	_expect((contact_proxy.get_snapshot().get("stage3_starpoint_drops", []) as Array).is_empty(), "legacy contact only perches the golden rabbit; it must not duplicate the dash reward")

	var proxy := Stage3BossVariantSkillState.new()
	proxy.active_variant = "alice"
	proxy.alice_state.rabbit_active = true
	proxy.alice_state.perched_rabbits = [_perched_rabbit(true, 1.0)]
	var owner := FakeOwner.new()
	var runtime_perk_state := FakeRuntimePerkState.new()
	var deps := {"runtime_perk_state": runtime_perk_state}
	var dash_context := _context()
	dash_context["dash_snapshot"] = {"active": true}
	dash_context["owner"] = owner
	dash_context["selected_character_type"] = "smasher"
	proxy.update(1.0 / 60.0, dash_context, deps)
	var draw_context: Dictionary = proxy.get_actor_draw_context(true)
	var drops: Array = draw_context.get("stage3_starpoint_drops", [])
	_expect(drops.size() == 1, "golden perched rabbit destroyed by dash must spawn exactly one primary Muhon")
	if not drops.is_empty():
		_expect(str((drops[0] as Dictionary).get("source_type", "")) == "golden_rabbit", "Alice reward must retain the golden_rabbit production source type")
	if OS.get_environment("FEEDBACK13_B4_REMOVED_MUHON_ROUTE_FIXTURE") == "1":
		deps.erase("runtime_perk_state")
	dash_context["dash_snapshot"] = {"active": false}
	for _frame in range(240):
		proxy.update(1.0 / 60.0, dash_context, deps)
		if runtime_perk_state.collected_starpoints > 0:
			break
	_expect(runtime_perk_state.collection_calls == 1 and runtime_perk_state.collected_starpoints == 1, "golden rabbit Muhon must traverse Stage3StarpointState into RuntimePerkState.collect_star_points exactly once")
	_expect(owner.redraw_count == 1, "golden rabbit Muhon collection must request the production owner redraw")

	var normal_proxy := Stage3BossVariantSkillState.new()
	normal_proxy.active_variant = "alice"
	normal_proxy.alice_state.rabbit_active = true
	normal_proxy.alice_state.perched_rabbits = [_perched_rabbit(false, 1.0)]
	normal_proxy.update(1.0 / 60.0, dash_context.merged({"dash_snapshot": {"active": true}}, true), {})
	_expect((normal_proxy.get_snapshot().get("stage3_starpoint_drops", []) as Array).is_empty(), "normal rabbit dash destruction must not spawn Muhon")

	var smoke_proxy := Stage3BossVariantSkillState.new()
	smoke_proxy.active_variant = "alice"
	smoke_proxy.alice_state.rabbit_active = true
	smoke_proxy.alice_state.perched_rabbits = [_perched_rabbit(true, 1.0)]
	var smoke_context := _context()
	smoke_context["smoke_zones"] = [{"center": Vector2(380.0, 662.0), "radius": 60.0, "opacity": 1.0}]
	smoke_proxy.update(1.0 / 60.0, smoke_context, {})
	_expect((smoke_proxy.get_snapshot().get("stage3_starpoint_drops", []) as Array).is_empty(), "smoke removal must not grant the dash-only golden rabbit reward")

	var expiry_proxy := Stage3BossVariantSkillState.new()
	expiry_proxy.active_variant = "alice"
	expiry_proxy.alice_state.rabbit_active = true
	expiry_proxy.alice_state.perched_rabbits = [_perched_rabbit(true, 0.0)]
	expiry_proxy.update(1.0 / 60.0, _context(), {})
	_expect((expiry_proxy.get_snapshot().get("stage3_starpoint_drops", []) as Array).is_empty(), "natural golden rabbit expiry must not grant the dash-only reward")
	print("[AliceGoldenRabbitMuhonSeal] source=golden_rabbit primary=%d grants=%d amount=%d redraw=%d normal=0 smoke=0 expiry=0" % [drops.size(), runtime_perk_state.collection_calls, runtime_perk_state.collected_starpoints, owner.redraw_count])


func _perched_rabbit(golden: bool, remaining: float) -> Dictionary:
	return {
		"offset_x": 0.0,
		"remaining": remaining,
		"knockback_clock": 1.0,
		"hop_phase": 0.0,
		"taunt_phase": 0.0,
		"size": 18.0,
		"direction": 1,
		"golden": golden,
	}


func _verify_cleanup_hud_and_negative_route() -> void:
	var state := AliceBossState.new()
	state.mirror_cooldown = 2.0
	state.rabbit_projectiles = [{"pos": Vector2.ONE}]
	state.rabbit_active = true
	var hud := state.get_hud_context()
	_expect(hud.get("stage3_boss_skill_hud_boss_name", "") == "옥토선자", "HUD must use the catalog-backed Korean boss name")
	_expect((hud.get("stage3_boss_skill_hud_skills", []) as Array).size() == 3, "Alice HUD must list all three skills")
	_expect(not bool(hud.get("stage3_boss_skill_hud_show_boss_gauge", true)), "Alice HUD must hide the retired boss gauge")
	state.reset_round()
	_expect(state.rabbit_projectiles.is_empty() and is_equal_approx(state.mirror_cooldown, 2.0), "round cleanup must clear hazards while preserving the active-reload cooldown marker")
	var wrong_stage := _context()
	wrong_stage["current_stage"] = 2
	var before := state.mirror_cooldown
	_expect(state.register_boss_hit(Vector2.ZERO, wrong_stage, {}).is_empty(), "wrong-stage contact must fail closed")
	_expect(is_equal_approx(state.mirror_cooldown, before), "wrong-stage contact must not mutate Alice cooldowns")
	state.reset()
	_expect(is_equal_approx(state.mirror_cooldown, AliceBossState.MIRROR_INITIAL_COOLDOWN_SEC), "match reset must restore Alice initial cooldown")


func _get_skill_card(state: Object, skill_id: String) -> Dictionary:
	for skill_value in state.get_hud_context().get("stage3_boss_skill_hud_skills", []):
		var skill: Dictionary = skill_value
		if str(skill.get("id", "")) == skill_id:
			return skill
	return {}


func _context() -> Dictionary:
	return {
		"current_stage": 3,
		"stage_boss_variant": "alice",
		"ball_active": true,
		"waiting_for_serve": false,
		"boss_pos": Vector2(330.0, 25.0),
		"boss_paddle_width": 100.0,
		"boss_hitbox_height": 40.0,
		"player_pos": Vector2(302.5, 680.0),
		"player_paddle_size": Vector2(155.0, 50.0),
		"ball_pos": Vector2(380.0, 400.0),
		"ball_vel": Vector2(5.0, 8.0),
		"ball_size": 28.6,
		"dash_snapshot": {"active": false},
	}


func _player_center(context: Dictionary) -> Vector2:
	return Vector2(context["player_pos"]) + Vector2(context["player_paddle_size"]) * 0.5


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
