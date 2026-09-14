extends SceneTree

const BallRoundActorCleanup := preload("res://scripts/ball/ball_round_actor_cleanup.gd")
const BallRoundController := preload("res://scripts/ball/ball_round_controller.gd")
const BallRoundState := preload("res://scripts/ball/ball_round_state.gd")
const BallMotionCollisionDetector := preload("res://scripts/ball/ball_motion_collision_detector.gd")
const BallUpdateContext := preload("res://scripts/ball/ball_update_context.gd")
const BattleSceneEffectsUpdateResultApplier := preload("res://scripts/core/battle_scene_effects_update_result_applier.gd")
const BattleSceneState := preload("res://scripts/core/battle_scene_state.gd")
const BattleSceneSelectionStartupLifecycle := preload("res://scripts/core/battle_scene_selection_startup_lifecycle.gd")
const GameAudio := preload("res://scripts/audio/game_audio.gd")
const GameSelectionState := preload("res://scripts/core/game_selection_state.gd")
const GameplayModuleRegistry := preload("res://scripts/resources/gameplay_module_registry.gd")
const PaddleBounceFrameState := preload("res://scripts/ball/paddle_bounce_frame_state.gd")
const PaddleBounceBossPostHitHandler := preload("res://scripts/ball/paddle_bounce_boss_post_hit_handler.gd")
const PaddleBouncePostHitHandler := preload("res://scripts/ball/paddle_bounce_post_hit_handler.gd")
const PuppetGrabSkill := preload("res://scripts/lingpet/lingpet_puppet_grab_skill.gd")
const StageBossVariantCatalog := preload("res://scripts/stages/common/stage_boss_variant_catalog.gd")
const Stage2BattleAudio := preload("res://scripts/audio/stage2_battle_audio.gd")
const Stage2QuakeBallMotionState := preload("res://scripts/stages/stage2/stage2_quake_ball_motion_state.gd")

const SPINNING_CLAW_SOUND_PATH := "res://assets/sounds/clue.wav"
const SPINNING_CLAW_LINEAR_GAIN := 0.5


class FakeSelectionOwner:
	extends RefCounted
	var selection_state: Object
	var current_stage := 1
	var stage1_boss_variant := "dalji"
	var stage_boss_variant := ""
	var selected_character_id := ""
	var selected_runtime_character_id := ""
	var selected_character_type := ""
	var selected_character_name := ""
	var ai_mode := ""
	var chance_gems_count := 0
	var chance_gems_max := 3
	func _init(value: Object) -> void:
		selection_state = value

	func get_node_or_null(path: NodePath) -> Object:
		return selection_state if str(path) == "/root/GameSelectionState" else null


class ResetSnapshotCapture:
	extends RefCounted
	var snapshot: Dictionary = {}

	func apply(value: Dictionary) -> void:
		snapshot = value.duplicate(true)


class FakeBallOwner:
	extends RefCounted
	var current_stage := 2
	var stage1_boss_variant := "dalji"
	var stage_boss_variant := "molewang"
	var selected_character_type := "smasher"
	var ai_mode := "champion"
	var battle_textures := {}
	var ball_active := true
	var ball_pos := Vector2(380.0, 300.0)
	var ball_vel := Vector2(2.0, -8.0)
	var ball_size := 32.0
	var boss_pos := Vector2(330.0, 25.0)
	var boss_vel := 0.0
	var boss_paddle_width := 124.0
	var boss_hitbox_height := 40.0
	var player_pos := Vector2(302.5, 700.0)
	var player_paddle_width := 155.0
	var player_paddle_height := 50.0
	var boss_collision_cooldown := 0.0
	var lingpet_puppet_grab_active := false
	var stage2_molewang_tunnel_scripted_active := false
	var stage2_molewang_tunnel_boss_collision_blocked := false
	var special_gauge_max := 500.0


class FakeAudio:
	var claw_hits := 0
	var tunnel_cries := 0
	var spike_spawns := 0
	var tunnel_impacts := 0
	var friend_mole_spawns := 0
	var friend_mole_hits := 0

	func play_stage2_molewang_spinning_claw() -> void:
		claw_hits += 1

	func play_stage2_molewang_tunnel_start() -> void:
		tunnel_cries += 1

	func play_stage2_molewang_tunnel_spike() -> void:
		spike_spawns += 1

	func play_stage2_molewang_tunnel_impact() -> void:
		tunnel_impacts += 1

	func play_stage2_friend_mole_spawn() -> void:
		friend_mole_spawns += 1

	func play_stage2_friend_mole_hit() -> void:
		friend_mole_hits += 1


class SpyGameAudio:
	extends GameAudio
	var played_players: Array[AudioStreamPlayer] = []
	var played_pitches: Array[float] = []

	func _play_with_pitch(player: AudioStreamPlayer, pitch: float) -> bool:
		played_players.append(player)
		played_pitches.append(pitch)
		return player != null and player.stream != null


class FakeMovementState:
	var knockback_count := 0
	var last_velocity := 0.0

	func start_knockback(
		velocity: float,
		_frames: float = 18.0,
		_decay: float = 0.92,
		_replace: bool = false,
		_cleansable: bool = true
	) -> bool:
		knockback_count += 1
		last_velocity = velocity
		return true


class CleanseImmune:
	func is_immune() -> bool:
		return true


class FakeArmorRuntime:
	var block_count := 0
	var last_source := ""
	var last_effect_type := ""

	func try_consume_celestial_armor_immunity(source: String, effect_type: String, _deps: Dictionary) -> bool:
		block_count += 1
		last_source = source
		last_effect_type = effect_type
		return true


class FakeStatusEffectState:
	var stun_count := 0
	var last_frames := 0.0

	func apply_status(target: String, status_id: String, frames: float, _data: Dictionary = {}, _source: String = "") -> void:
		if target == "player" and status_id == "stun":
			stun_count += 1
			last_frames = frames


class FakeStageBackground:
	var starpoint_count := 0

	func spawn_starpoint_drop(_pos: Vector2, source_type: String = "", _deps: Dictionary = {}, _context: Dictionary = {}) -> void:
		if source_type == "golden_mole":
			starpoint_count += 1


class FakeBounceEventRouter:
	func apply_drive_boss_counter(
		_ball_vel: Vector2,
		_ball_spin_strength: float,
		_drive_speed_increase: float,
		_drive_ball_active: bool,
		_drive_hit_boss: bool,
		_deps: Dictionary
	) -> Dictionary:
		return {}

	func trigger_boss_hit_anim(_boss_vel: float, _context: Dictionary, _deps: Dictionary) -> void:
		pass

	func register_rally_feedback(
		_ball_pos: Vector2,
		_ball_vel: Vector2,
		_is_player: bool,
		_power_activated: bool,
		_deps: Dictionary,
		_context: Dictionary = {},
		_special_gauge: float = -1.0,
		_drive_activated: bool = false
	) -> Dictionary:
		return {}


func _init() -> void:
	# Preserve this seven-point/gem economy fixture; ember rules have a separate seal.
	OS.set_environment("TOWER_ASCENT_EMBER_RULES", "0")
	_verify_catalog_and_selection_route()
	_verify_molewang_production_state()
	print("stage2_molewang_boss_port_smoke: ok")
	quit(0)


func _verify_catalog_and_selection_route() -> void:
	_expect(StageBossVariantCatalog.normalize_variant(2, "molewang") == "molewang", "Molewang must register as a Stage 2 variant")
	_expect(StageBossVariantCatalog.normalize_variant(3, "molewang") == "yeonmyo", "Molewang must not cross into the Stage 3 pool")
	_expect(StageBossVariantCatalog.normalize_variant(2, "unknown") == "cheongringwi", "unknown Stage 2 variants must preserve the headline boss")
	var stage2_audio := Stage2BattleAudio.new()
	_expect(str(stage2_audio.get_spec("friend_mole_spawn").get("path", "")) == "res://assets/sounds/bonemake.wav", "friend-mole spawn must use the original existing bonemake asset")
	_expect(str(stage2_audio.get_spec("friend_mole_hit").get("path", "")) == "res://assets/sounds/smallboyhit.wav", "friend-mole hit must use the original existing smallboyhit asset")
	_expect(str(stage2_audio.get_spec("molewang_tunnel_spike").get("path", "")) == "res://assets/sounds/odinspirit.wav", "Tunnel Raid spikes must wire the original existing odinspirit asset")
	_expect(bool(stage2_audio.get_spec("molewang_tunnel_spike").get("source_parity", false)), "the odinspirit mapping must be recorded as source parity")
	_expect(str(stage2_audio.get_spec("molewang_tunnel_start").get("substitution_for", "")) == "lurker_attack.wav", "missing lurker_attack must retain an explicit approved substitution")
	_expect(str(stage2_audio.get_spec("molewang_tunnel_impact").get("substitution_for", "")) == "rocking.wav", "missing rocking must retain an explicit approved substitution")
	var spinning_claw_spec: Dictionary = stage2_audio.get_spec("molewang_spinning_claw")
	_expect(str(spinning_claw_spec.get("path", "")) == SPINNING_CLAW_SOUND_PATH, "Spinning Claw must use the original clue.wav asset")
	_expect(bool(spinning_claw_spec.get("source_parity", false)), "Spinning Claw clue.wav must be recorded as source parity")
	_expect(not spinning_claw_spec.has("substitution_for") and not spinning_claw_spec.has("approved_deviation"), "Spinning Claw must not retain the prior arbitrary substitute metadata")
	_expect(is_equal_approx(db_to_linear(float(spinning_claw_spec.get("gain_db", 0.0))), SPINNING_CLAW_LINEAR_GAIN), "Spinning Claw must preserve the original linear volume 0.5")
	_verify_spinning_claw_production_audio()
	_expect(bool(stage2_audio.get_spec("molewang_tunnel_start").get("approved_deviation", false)), "missing source cues must be marked as approved deviations")
	var selection_state: Object = GameSelectionState.new()
	selection_state.set_stage(2, "dalji", false, "molewang")
	var owner := FakeSelectionOwner.new(selection_state)
	BattleSceneSelectionStartupLifecycle.new().apply_selection_state(owner)
	_expect(owner.current_stage == 2, "selection startup must carry the Stage 2 route")
	_expect(owner.stage_boss_variant == "molewang", "selection startup must carry the Molewang variant id")
	selection_state.set_stage(2, "dalji", false, "not_ported")
	BattleSceneSelectionStartupLifecycle.new().apply_selection_state(owner)
	_expect(owner.stage_boss_variant == "cheongringwi", "selection startup negative leg must fall back to Cheongringwi")
	owner.selection_state = null
	selection_state.free()


func _verify_spinning_claw_production_audio() -> void:
	_expect(FileAccess.file_exists(SPINNING_CLAW_SOUND_PATH), "the promoted clue.wav asset must exist")
	var stream: AudioStream = load(SPINNING_CLAW_SOUND_PATH)
	_expect(stream != null, "the promoted clue.wav asset must load as an AudioStream")
	var player := AudioStreamPlayer.new()
	player.stream = stream
	var spy := SpyGameAudio.new()
	_expect(spy.has_method("play_stage2_molewang_spinning_claw"), "GameAudio must expose the duck-typed Spinning Claw method")
	spy.stage2_molewang_spinning_claw_sfx = player
	spy.play_stage2_molewang_spinning_claw()
	_expect(spy.played_players == [player], "the production Spinning Claw method must route the clue.wav player")
	_expect(spy.played_pitches.size() == 1 and spy.played_pitches[0] >= 0.97 and spy.played_pitches[0] <= 1.04, "the production Spinning Claw method must preserve its pitch policy")
	spy.stage2_molewang_spinning_claw_sfx = null
	spy = null
	player.free()


func _verify_molewang_production_state() -> void:
	var registry: Object = GameplayModuleRegistry.new()
	var state: Object = registry.get_instance("stage2_boss_skill_state")
	var actor_renderer: Object = registry.get_instance("stage2_actor_renderer")
	_expect(state != null and state.get_script().resource_path.ends_with("stage2_boss_variant_skill_state.gd"), "production module catalog must load the Stage 2 variant state")
	_expect(actor_renderer != null and actor_renderer.has_method("draw"), "production Stage 2 actor route must remain constructible")
	var audio := FakeAudio.new()
	var movement := FakeMovementState.new()
	var status_effects := FakeStatusEffectState.new()
	var background := FakeStageBackground.new()
	var context: Dictionary = BallUpdateContext.new().build_update_context(FakeBallOwner.new())
	context["waiting_for_serve"] = false
	context["boss_y"] = 25.0
	_expect(is_equal_approx(float(context.get("boss_paddle_width", 0.0)), 124.0), "the production ball context must carry the nonzero live boss paddle width")
	_expect(is_equal_approx(float(context.get("ball_size", 0.0)), 32.0), "the production ball context must carry the nonzero live ball size")
	var deps := {
		"audio": audio,
		"movement_state": movement,
		"status_effect_state": status_effects,
		"stage_background": background,
		"stage2_boss_skill_state": state,
	}
	state.update(0.0, context, deps)
	state.molewang_state.tunnel_cooldown = 4.0
	state.molewang_state.spinning_claw_cooldown = 10.0
	var hud_skills: Array = state.get_hud_context().get("stage2_boss_skill_hud_skills", [])
	_expect(hud_skills.size() == 3, "Molewang HUD producer must publish all three skill cards")
	_expect(str(hud_skills[0].get("status", "")) == "charging" and not bool(hud_skills[0].get("ready", true)), "Tunnel Raid HUD card must expose charging and not-ready")
	_expect(is_equal_approx(float(hud_skills[0].get("progress", -1.0)), 0.84), "Tunnel Raid HUD progress must track its 25-second live cooldown")
	_expect(is_equal_approx(float(hud_skills[1].get("progress", -1.0)), 0.5), "Spinning Claw HUD progress must track its live cooldown")
	_expect(not hud_skills[1].has("activation_gauge_progress"), "Spinning Claw HUD must not publish a removed activation gauge")
	_expect(is_equal_approx(float(hud_skills[2].get("progress", -1.0)), 0.0), "inactive Friend Moles HUD progress must begin at zero")
	state.molewang_state.friend_moles_active = true
	hud_skills = state.get_hud_context().get("stage2_boss_skill_hud_skills", [])
	_expect(str(hud_skills[2].get("status", "")) == "casting" and is_equal_approx(float(hud_skills[2].get("progress", 0.0)), 1.0), "active Friend Moles HUD card must expose casting at full progress")
	state.reset()
	state.molewang_state.spinning_claw_cooldown = 0.0
	var post_hit_handler: Object = PaddleBouncePostHitHandler.new()
	post_hit_handler.event_router = FakeBounceEventRouter.new()
	context["ball_pos"] = Vector2(300.0, 60.0)
	var hit_result: Dictionary = _apply_boss_post_hit(post_hit_handler, Vector2(5.0, 8.0), 0.15, context, deps)
	_expect(_as_vector2(hit_result.get("ball_vel", Vector2.ZERO), Vector2.ZERO).is_equal_approx(Vector2(4.0, 6.4)), "Spinning Claw must return the exact x0.8 ball velocity through the production post-hit handler")
	_expect(is_equal_approx(float(hit_result.get("ball_spin_strength", 0.0)), 0.55), "Spinning Claw must return the original 0.55 spin strength through the production post-hit handler")
	var left_final_snapshot := _build_final_ball_snapshot(context, hit_result)
	_expect(int(left_final_snapshot.get("ball_spin_direction", 0)) == 1, "a ball left of the boss center must finish the production frame with spin direction +1")
	_expect(audio.claw_hits == 1, "Spinning Claw must route contact audio")
	_expect(not hit_result.has("boss_special_gauge") and not hit_result.has("stage2_boss_gauge_gain"), "Spinning Claw hit results must not republish the retired gauge schema")
	state.reset()
	state.molewang_state.spinning_claw_cooldown = 0.0
	context["ball_pos"] = Vector2(450.0, 60.0)
	var right_hit_result: Dictionary = _apply_boss_post_hit(post_hit_handler, Vector2(-5.0, 8.0), 0.15, context, deps)
	_expect(_as_vector2(right_hit_result.get("ball_vel", Vector2.ZERO), Vector2.ZERO).is_equal_approx(Vector2(-4.0, 6.4)), "right-side Spinning Claw must slow both velocity axes without changing their signs")
	var right_final_snapshot := _build_final_ball_snapshot(context, right_hit_result)
	_expect(int(right_final_snapshot.get("ball_spin_direction", 0)) == -1, "a ball right of the boss center must finish the production frame with spin direction -1")
	print("[MolewangParityR2] boss_paddle_width=%.1f ball_size=%.1f final_spin_left=%d final_spin_right=%d" % [
		float(context.get("boss_paddle_width", 0.0)),
		float(context.get("ball_size", 0.0)),
		int(left_final_snapshot.get("ball_spin_direction", 0)),
		int(right_final_snapshot.get("ball_spin_direction", 0)),
	])
	state.reset()
	context["stage_boss_variant"] = "arachne"
	var sibling_result: Dictionary = _apply_boss_post_hit(post_hit_handler, Vector2(5.0, 8.0), 0.15, context, deps)
	_expect(_as_vector2(sibling_result.get("ball_vel", Vector2.ZERO), Vector2.ZERO).is_equal_approx(Vector2(5.0, 8.0)), "non-Mole Stage 2 contacts must not inherit Spinning Claw slowdown")
	_expect(is_equal_approx(float(sibling_result.get("ball_spin_strength", 0.0)), 0.15), "non-Mole Stage 2 contacts must preserve their incoming spin strength")
	_expect(not sibling_result.has("ball_spin_direction"), "non-Mole Stage 2 contacts must not leak a Spinning Claw direction")
	for sibling_stage in [1, 3, 4]:
		state.reset()
		context["current_stage"] = sibling_stage
		context["stage_boss_variant"] = "molewang"
		var cross_stage_result: Dictionary = _apply_boss_post_hit(post_hit_handler, Vector2(5.0, 8.0), 0.15, context, deps)
		_expect(_as_vector2(cross_stage_result.get("ball_vel", Vector2.ZERO), Vector2.ZERO).is_equal_approx(Vector2(5.0, 8.0)), "Stage %d must preserve velocity through the shared boss post-hit handler" % sibling_stage)
		_expect(is_equal_approx(float(cross_stage_result.get("ball_spin_strength", 0.0)), 0.15), "Stage %d must preserve spin strength through the shared boss post-hit handler" % sibling_stage)
		_expect(not cross_stage_result.has("ball_spin_direction"), "Stage %d must not inherit Molewang spin direction" % sibling_stage)
	_verify_tunnel_scripted_paddle_cycle(state, context, deps, audio, movement, status_effects)

	state.reset()
	context["waiting_for_serve"] = true
	context["ball_active"] = false
	# This block seals the exact score gate after the independent event cooldown
	# is already eligible; reset() intentionally starts that cooldown at 2880.
	state.molewang_state.friend_moles_cooldown_ticks_remaining = 0
	state.handle_score_event("player", {"player_score": 3}, deps)
	BallRoundActorCleanup.new().reset_actor_round_state({"stage2_boss_skill_state": state})
	state.update(1.0, context, deps)
	_expect(not state.molewang_state.friend_moles_pending and not state.molewang_state.friend_moles_triggered and not state.molewang_state.friend_moles_active, "friend moles must remain locked below the unchanged exact four-point gate")
	state.handle_score_event("player", {"player_score": 4}, deps)
	BallRoundActorCleanup.new().reset_actor_round_state({"stage2_boss_skill_state": state})
	state.update(1.0, context, deps)
	_expect(state.molewang_state.friend_moles_triggered and not state.molewang_state.friend_moles_active, "the exact four-point unlock must remain pending through serve wait")
	_expect(state.molewang_state.friend_moles_duration_ticks_remaining == 0 and state.molewang_state.friend_moles_cooldown_ticks_remaining == 0, "serve wait must not advance or activate friend-mole physics timers")
	context["waiting_for_serve"] = false
	context["ball_active"] = true
	state.update(0.0, context, deps)
	_expect(state.molewang_state.friend_moles_active, "the first live physics tick after the exact four-point unlock must activate friend moles")
	_expect(state.molewang_state.friend_moles_duration_ticks_remaining == 720 and state.molewang_state.friend_moles_cooldown_ticks_remaining == 2880, "friend moles must start with exact 10-second and 40-second timers at 72 Hz")
	for _index in range(109):
		state.update(1.0 / 72.0, context, deps)
	_expect(state.molewang_state.friend_moles.size() == 1, "friend moles must spawn by the first 72 Hz tick after the original 90-frame interval")
	_expect(audio.friend_mole_spawns == 1, "friend-mole spawn must route the original bonemake cue")
	_expect(_count_particle_kind(state.molewang_state.friend_mole_particles, "dirt") == 8, "friend-mole spawn must emit the original eight dirt particles")
	var mole_pos: Vector2 = state.molewang_state.friend_moles[0].get("pos", Vector2.ZERO)
	for _index in range(15):
		state.update(1.0 / 72.0, context, deps)
	context["ball_pos"] = Vector2.ZERO
	context["tear_gas_zones"] = [{"position": mole_pos, "radius": 45.0, "radius_x": 60.0, "opacity": 0.8}]
	state.update(1.0 / 72.0, context, deps)
	_expect(str(state.molewang_state.friend_moles[0].get("phase", "")) == "falling", "an active tear-gas zone must send a rising or held friend mole immediately into falling")
	_expect(_count_particle_kind(state.molewang_state.friend_mole_particles, "smoke") == 6, "smoke dismissal must emit the original six grey puff particles")
	for _index in range(15):
		state.update(1.0 / 72.0, context, deps)
	_expect(state.molewang_state.friend_moles.is_empty(), "smoke-dismissed friend moles must leave after the 12-frame fall")
	context.erase("tear_gas_zones")
	state.molewang_state.friend_moles.append({"pos": mole_pos, "age": 0.2, "phase": "hold", "phase_age": 0.0, "golden": true, "hit": false})
	context["ball_pos"] = mole_pos
	context["ball_vel"] = Vector2(0.0, 8.0)
	var mole_hit_result: Dictionary = state.update(1.0 / 72.0, context, deps)
	_expect(_as_vector2(mole_hit_result.get("ball_vel", Vector2.ZERO), Vector2.ZERO).y < 0.0, "friend-mole contact must reflect the ball")
	_expect(str(state.molewang_state.friend_moles[0].get("phase", "")) == "falling", "friend-mole contact must begin falling immediately instead of waiting out the hold")
	_expect(_count_particle_kind(state.molewang_state.friend_mole_particles, "hit") == 10, "friend-mole contact must emit ten hit particles")
	_expect(_count_particle_kind(state.molewang_state.friend_mole_particles, "star") == 6, "friend-mole contact must emit six star particles")
	_expect(audio.friend_mole_hits == 1, "friend-mole contact must route the original smallboyhit cue")
	_expect(background.starpoint_count == 1, "golden friend moles must emit a starpoint through the Stage 2 owner")
	var score_cleanup_cooldown: int = state.molewang_state.friend_moles_cooldown_ticks_remaining
	state.handle_score_event("boss", {"player_score": 4}, deps)
	_expect(not state.molewang_state.friend_moles_active and state.molewang_state.friend_moles_duration_ticks_remaining == 0, "score events must end the active friend-mole window immediately")
	_expect(state.molewang_state.friend_moles.is_empty() and state.molewang_state.friend_mole_particles.is_empty(), "score cleanup must remove detached friend moles and particles")
	_expect(state.molewang_state.friend_moles_cooldown_ticks_remaining == score_cleanup_cooldown, "score cleanup must preserve the physics-tick cooldown")
	context["waiting_for_serve"] = true
	context["ball_active"] = false
	for _index in range(72):
		state.update(1.0 / 72.0, context, deps)
	_expect(state.molewang_state.friend_moles_cooldown_ticks_remaining == score_cleanup_cooldown, "serve wait must pause the friend-mole cooldown")
	state.molewang_state.spinning_claw_cooldown = 12.0
	state.reset_round()
	_expect(is_equal_approx(state.molewang_state.spinning_claw_cooldown, 12.0), "round reset must preserve the live Spinning Claw cooldown contract")
	_expect(not state.molewang_state.friend_moles_active and state.molewang_state.friend_moles_cooldown_ticks_remaining == score_cleanup_cooldown, "round reset must clear active actors while preserving the unlocked cooldown")

	state.reset()
	# Canonical duration/repeat timing starts from an already eligible event;
	# reset() itself intentionally installs the independent 2880-tick cooldown.
	state.molewang_state.friend_moles_cooldown_ticks_remaining = 0
	context["waiting_for_serve"] = false
	context["ball_active"] = true
	context["ball_pos"] = Vector2.ZERO
	context["ball_vel"] = Vector2.ZERO
	state.handle_score_event("player", {"player_score": 4}, deps)
	state.reset_round()
	state.update(0.0, context, deps)
	_expect(state.molewang_state.friend_moles_active and state.molewang_state.friend_moles_duration_ticks_remaining == 720 and state.molewang_state.friend_moles_cooldown_ticks_remaining == 2880, "canonical friend-mole timing must activate at 720/2880 ticks")
	for _index in range(719):
		state.update(0.0, context, deps)
	_expect(state.molewang_state.friend_moles_active and state.molewang_state.friend_moles_duration_ticks_remaining == 1 and state.molewang_state.friend_moles_cooldown_ticks_remaining == 2161, "friend moles must remain active through physics tick 719")
	state.update(0.0, context, deps)
	_expect(not state.molewang_state.friend_moles_active and state.molewang_state.friend_moles_duration_ticks_remaining == 0 and state.molewang_state.friend_moles_cooldown_ticks_remaining == 2160, "friend moles must end exactly after 720 live physics ticks")
	for _index in range(2159):
		state.update(0.0, context, deps)
	_expect(not state.molewang_state.friend_moles_active and state.molewang_state.friend_moles_cooldown_ticks_remaining == 1, "friend moles must remain inactive before the 2880-tick cycle boundary")
	state.update(0.0, context, deps)
	_expect(state.molewang_state.friend_moles_active and state.molewang_state.friend_moles_duration_ticks_remaining == 720 and state.molewang_state.friend_moles_cooldown_ticks_remaining == 2880, "friend moles must reactivate exactly 2880 live physics ticks after activation")
	state.reset_round()
	_expect(not state.molewang_state.friend_moles_active and state.molewang_state.friend_moles_cooldown_ticks_remaining == 2880 and state.molewang_state.friend_moles_triggered, "round reset must stop active friend moles without relocking or erasing cooldown")
	print("[MolewangParityR2] friend_duration_ticks=720 friend_cooldown_ticks=2880 score_cleanup=true serve_pause=true")
	state = null
	actor_renderer = null
	registry.clear_all()


func _verify_tunnel_scripted_paddle_cycle(
	state: Object,
	context: Dictionary,
	deps: Dictionary,
	audio: FakeAudio,
	movement: FakeMovementState,
	status_effects: FakeStatusEffectState
) -> void:
	_expect(
		BattleSceneState.DEFAULT_VALUES.has("stage2_molewang_tunnel_scripted_active")
			and not bool(BattleSceneState.DEFAULT_VALUES.get("stage2_molewang_tunnel_scripted_active", true)),
		"GRT-025: battle scene defaults must declare the Molewang scripted-paddle owner flag as false"
	)
	state.reset()
	_prepare_tunnel_context(context)
	state.molewang_state.spinning_claw_timer = 0.0
	state.molewang_state.tunnel_cooldown = 0.0
	context["lingpet_puppet_grab_active"] = true
	_expect(not state.molewang_state.can_activate_tunnel(context), "Tunnel Raid must not activate while Puppet Grab already owns the live boss paddle")
	var puppet_owned_result: Dictionary = state.update(0.0, context, deps)
	_expect(not state.molewang_state.tunnel_active and not puppet_owned_result.has("boss_pos"), "the production update must preserve Puppet Grab ownership without a Tunnel Raid side effect")
	var puppet_blocked_hud: Array = state.get_hud_context().get("stage2_boss_skill_hud_skills", [])
	_expect(not bool(puppet_blocked_hud[0].get("ready", true)), "Tunnel Raid HUD ready must share the Puppet Grab ownership gate used by production activation")
	context["lingpet_puppet_grab_active"] = false
	var gameplay_rng_state_before: int = int(state.molewang_state.rng.state)
	var tunnel_fx_rng_state_before: int = int(state.molewang_state.tunnel_fx_rng.state)
	state.molewang_state.spinning_claw_timer = 0.0
	state.molewang_state.tunnel_cooldown = 1.0
	_expect(not state.molewang_state.can_activate_tunnel(context), "Tunnel Raid must remain blocked while its cooldown is positive")
	var blocked_tunnel_result: Dictionary = state.update(0.0, context, deps)
	_expect(state.get_status() == "charging" and not state.molewang_state.tunnel_active, "a cooldown-blocked Tunnel Raid must remain inactive")
	_expect(not blocked_tunnel_result.has("boss_pos") and audio.tunnel_cries == 0, "blocked Tunnel Raid must have no movement or audio side effect")

	state.molewang_state.tunnel_cooldown = 0.0
	_expect(state.molewang_state.can_activate_tunnel(context), "the auto-trigger predicate must accept the cooldown-ready live context")
	var ready_hud: Array = state.get_hud_context(null, context).get("stage2_boss_skill_hud_skills", [])
	_expect(
		bool(ready_hud[0].get("ready", false))
			and str(ready_hud[0].get("status", "")) == "ready"
			and str(ready_hud[0].get("trigger_type", "")) == "instant",
		"Tunnel Raid card ready must publish the exact auto-trigger activation predicate as an instant card"
	)
	# Negative legs: the auto start obeys every readiness gate. Ten seconds of
	# serve wait, then ten seconds without a live ball, must never start the
	# dig, publish a scripted transform, or emit the start cue.
	var gated_audio_count := audio.tunnel_cries
	var gated_result: Dictionary = {}
	context["waiting_for_serve"] = true
	for _step in range(200):
		gated_result = state.update(0.05, context, deps)
	_expect(
		not state.molewang_state.tunnel_active
			and state.get_status() == "charging"
			and not gated_result.has("boss_pos")
			and audio.tunnel_cries == gated_audio_count
			and is_zero_approx(state.molewang_state.tunnel_cooldown),
		"ten seconds of serve-wait production updates must not auto-start a cooldown-ready Tunnel Raid"
	)
	context["waiting_for_serve"] = false
	context["ball_active"] = false
	for _step in range(200):
		gated_result = state.update(0.05, context, deps)
	_expect(
		not state.molewang_state.tunnel_active
			and not gated_result.has("boss_pos")
			and audio.tunnel_cries == gated_audio_count,
		"ten seconds of dead-ball production updates must not auto-start a cooldown-ready Tunnel Raid"
	)
	context["ball_active"] = true
	# A boss contact never owns the start. Even with every readiness gate open,
	# one real production hit must leave Tunnel Raid charging: only the next
	# production update may start it.
	state.molewang_state.spinning_claw_cooldown = 999.0
	_expect(state.molewang_state.can_activate_tunnel(context), "the hit-negative leg must contact a fully ready Tunnel Raid")
	var ready_hit_handler := PaddleBouncePostHitHandler.new()
	ready_hit_handler.event_router = FakeBounceEventRouter.new()
	_apply_boss_post_hit(ready_hit_handler, Vector2(5.0, 8.0), 0.15, context, deps)
	_expect(
		not state.molewang_state.tunnel_active
			and state.get_status() == "charging"
			and is_zero_approx(state.molewang_state.tunnel_cooldown)
			and audio.tunnel_cries == gated_audio_count,
		"a production boss hit must never start a ready Tunnel Raid; only the update owner may"
	)
	state.molewang_state.hit_emerge_timer = 0.0
	state.molewang_state.spinning_claw_cooldown = 0.0
	_expect(
		state.molewang_state.can_activate_tunnel(context) and state.molewang_state.can_activate_spinning_claw(),
		"auto-trigger fixture must hold both Molewang skills ready on the same frame"
	)
	var claw_audio_before_auto := audio.claw_hits
	var tunnel_audio_before_auto := audio.tunnel_cries
	var auto_start_result: Dictionary = state.update(1.0 / 60.0, context, deps)
	_apply_tunnel_result_to_context(context, auto_start_result)
	_expect(
		state.molewang_state.tunnel_active
			and state.get_status() == "tunnel_dig"
			and is_equal_approx(state.molewang_state.tunnel_cooldown, 25.0)
			and bool(auto_start_result.get("molewang_tunnel_triggered", false)),
		"one ready production update must synchronously auto-start Tunnel Raid and reload 25 seconds without any boss contact"
	)
	_expect(
		bool(auto_start_result.get("stage2_molewang_tunnel_scripted_active", false))
			and auto_start_result.has("boss_pos")
			and is_zero_approx(float(auto_start_result.get("boss_vel", 1.0))),
		"the auto-start frame must already publish the scripted live boss transform and owner flag"
	)
	var casting_hud: Array = state.get_hud_context(null, context).get("stage2_boss_skill_hud_skills", [])
	_expect(
		str(casting_hud[0].get("status", "")) == "casting"
			and not bool(casting_hud[0].get("ready", true)),
		"the auto-started Tunnel Raid card must transition ready -> casting on the same frame"
	)
	_expect(
		state.molewang_state.spinning_claw_timer <= 0.0
			and is_zero_approx(state.molewang_state.spinning_claw_cooldown)
			and audio.claw_hits == claw_audio_before_auto,
		"auto-started Tunnel Raid must leave the ready Spinning Claw untouched for the next boss hit"
	)
	_expect(
		audio.tunnel_cries == tunnel_audio_before_auto + 1
			and state.molewang_state.hit_emerge_timer <= 0.0,
		"auto-started Tunnel Raid must emit exactly one start cue without retaining the competing contact-emerge pose"
	)
	# A boss contact while the dig owns the paddle must neither restart the
	# tunnel nor fire the ready claw; the ball keeps its plain post-hit flight.
	var dig_hit_handler := PaddleBouncePostHitHandler.new()
	dig_hit_handler.event_router = FakeBounceEventRouter.new()
	var dig_hit_result: Dictionary = _apply_boss_post_hit(dig_hit_handler, Vector2(5.0, 8.0), 0.15, context, deps)
	_expect(
		state.molewang_state.tunnel_active
			and state.molewang_state.tunnel_phase == "dig"
			and is_equal_approx(state.molewang_state.tunnel_cooldown, 25.0)
			and state.molewang_state.spinning_claw_timer <= 0.0
			and audio.claw_hits == claw_audio_before_auto
			and audio.tunnel_cries == tunnel_audio_before_auto + 1,
		"a boss hit during the owned dig must neither restart Tunnel Raid nor fire Spinning Claw"
	)
	_expect(
		_as_vector2(dig_hit_result.get("ball_vel", Vector2.ZERO), Vector2.ZERO).is_equal_approx(Vector2(5.0, 8.0))
			and is_equal_approx(float(dig_hit_result.get("ball_spin_strength", 0.0)), 0.15),
		"a boss hit during Tunnel Raid must preserve the plain post-hit ball flight without claw modifiers"
	)
	var locked_emerge_pos: Vector2 = state.molewang_state.tunnel_emerge_pos
	context["player_pos"] = Vector2(570.0, 700.0)
	var travel_entry: Dictionary = _advance_until_tunnel_phase(state, "travel", context, deps, 36)
	_expect(bool(travel_entry.get("reached", false)), "auto-started Tunnel Raid must advance dig -> travel")
	_expect(
		state.molewang_state.tunnel_emerge_pos.is_equal_approx(locked_emerge_pos),
		"Tunnel Raid emerge position must stay locked to the player position from the auto-start moment"
	)
	context["player_pos"] = Vector2(90.0, 700.0)
	var tunnel_result: Dictionary = travel_entry.get("result", {})
	_apply_tunnel_result_to_context(context, tunnel_result)
	_expect(state.get_status() == "tunnel_travel" and state.molewang_state.tunnel_phase == "travel", "hit activation must enter the production tunnel state machine")
	_expect(bool(tunnel_result.get("stage2_molewang_tunnel_scripted_active", false)), "activation must claim the live boss-paddle owner flag")
	_expect(tunnel_result.has("boss_pos") and tunnel_result.has("boss_vel"), "activation must publish the scripted live boss transform")
	_expect(is_zero_approx(float(tunnel_result.get("boss_vel", 1.0))), "scripted tunnel ownership must stop shared horizontal boss velocity")
	var home_pos: Vector2 = state.molewang_state.tunnel_home_pos
	_expect(is_equal_approx(home_pos.y, 25.0), "dig must begin from the canonical Stage 2 boss home band")
	var ai_context: Dictionary = state.get_boss_ai_context()
	_expect(bool(ai_context.get("stage2_boss_movement_locked", false)), "Tunnel Raid must freeze the shared boss AI while it owns the paddle")
	_expect(bool(ai_context.get("stage2_molewang_tunnel_scripted_active", false)), "boss AI context must expose the exact scripted-paddle owner flag")

	_expect(int(travel_entry.get("steps", 0)) >= 29 and int(travel_entry.get("steps", 0)) <= 31, "dig must last the intended 30-frame window")
	var emerge_entry: Dictionary = _advance_until_tunnel_phase(state, "emerge", context, deps, 66)
	_expect(bool(emerge_entry.get("reached", false)), "Tunnel Raid phase order must advance travel -> emerge")
	_expect(int(emerge_entry.get("steps", 0)) >= 39 and int(emerge_entry.get("steps", 0)) <= 41, "underground travel must last the intended 40-frame window (46 frames at +15% approach speed)")
	_expect(state.molewang_state.tunnel_mounds.size() == 10, "underground travel must publish exactly ten sequential mound pulses")
	_expect(audio.spike_spawns == 10, "each of the ten mound pulses must route the established odinspirit cue")
	_expect(int(state.molewang_state.rng.state) == gameplay_rng_state_before, "tunnel presentation must not advance the authoritative gameplay RNG")
	_expect(int(state.molewang_state.tunnel_fx_rng.state) != tunnel_fx_rng_state_before, "tunnel dirt presentation must advance only its independent FX RNG")
	var displaced_pos: Vector2 = state.molewang_state.tunnel_scripted_pos
	var player_center: Vector2 = _as_vector2(context.get("player_pos", Vector2.ZERO), Vector2.ZERO) \
		+ _as_vector2(context.get("player_paddle_size", Vector2(155.0, 50.0)), Vector2(155.0, 50.0)) * 0.5
	var boss_size: Vector2 = _as_vector2(context.get("boss_paddle_size", Vector2(124.0, 40.0)), Vector2(124.0, 40.0))
	var displaced_center: Vector2 = displaced_pos + boss_size * 0.5
	_expect(displaced_pos.y > home_pos.y + 300.0, "the live boss paddle must travel underground into the player-side band")
	_expect(is_equal_approx(displaced_pos.y, 690.0), "Tunnel Raid must preserve the measured lower emerge Y regression value")
	_expect(absf(displaced_center.x - player_center.x) <= 90.0, "the scripted paddle must emerge near the locked player position")
	var draw_context: Dictionary = state.get_actor_draw_context()
	_expect(_as_vector2(draw_context.get("molewang_tunnel_scripted_boss_pos", Vector2.ZERO), Vector2.ZERO).is_equal_approx(displaced_pos), "renderer context must consume the same live scripted boss position")
	_expect((draw_context.get("molewang_tunnel_mounds", []) as Array).size() == 10, "renderer context must expose all ten underground mound pulses")

	var hit_result: Dictionary = _advance_until_tunnel_outcome(
		state,
		context,
		deps,
		emerge_entry.get("result", {}) as Dictionary,
		48
	)
	_expect(bool(hit_result.get("molewang_tunnel_player_hit", false)), "emergence AABB overlap must register one real player hit")
	_expect(bool(hit_result.get("molewang_tunnel_player_stunned", false)), "an unprotected emergence hit must report its stun result")
	_expect(movement.knockback_count == 1 and absf(movement.last_velocity) == 14.0, "emergence must apply exactly one 14-speed player knockback")
	_expect(status_effects.stun_count == 1 and status_effects.last_frames == 60.0, "emergence must apply exactly one 60-frame player stun")
	_expect(state.molewang_state.tunnel_player_hit_iframes_remaining == 36, "a real emergence hit must arm the explicit 36-frame repeat-hit immunity")
	_expect(audio.tunnel_impacts == 1, "the emergence hit must route impact audio exactly once")
	_expect(state.molewang_state.tunnel_particles.size() >= 16, "emergence must emit a substantial dirt/debris particle burst")
	_verify_puppet_grab_mutual_exclusion()
	_verify_live_displaced_boss_collision(displaced_pos, boss_size, context, "emerge")
	var repeated_result: Dictionary = state.update(1.0 / 60.0, context, deps)
	_apply_tunnel_result_to_context(context, repeated_result)
	_expect(not bool(repeated_result.get("molewang_tunnel_player_hit", false)), "active tunnel hit i-frames must reject an overlapping repeat hit")
	_expect(bool(repeated_result.get("molewang_tunnel_player_hit_blocked_by_iframes", false)), "the explicit tunnel repeat-hit i-frame branch must be production-reachable")
	_expect(movement.knockback_count == 1 and status_effects.stun_count == 1, "repeat overlap during tunnel i-frames must not reapply stun or knockback")
	_expect(state.molewang_state.tunnel_player_hit_iframes_remaining > 0, "the repeat-hit rejection must occur while the explicit i-frame counter is live")

	var return_entry: Dictionary = _advance_until_tunnel_phase(state, "return", context, deps, 48)
	_expect(bool(return_entry.get("reached", false)), "Tunnel Raid must enter return after the 30-frame emerge window")
	_expect(int(return_entry.get("steps", 0)) >= 29 and int(return_entry.get("steps", 0)) <= 31, "emerge hold must complete in the tuned 30-frame window (50% longer surfacing)")
	var first_return_result: Dictionary = state.update(1.0 / 60.0, context, deps)
	_expect(first_return_result.has("boss_pos"), "GRT-025: every return tick must publish the live collision anchor")
	_apply_tunnel_result_to_context(context, first_return_result)
	var return_pos: Vector2 = _as_vector2(first_return_result.get("boss_pos", Vector2.ZERO), Vector2.ZERO)
	_expect(return_pos.y >= 680.0, "return must begin from the lowered emerge anchor before the slowed homeward travel")
	_verify_return_boss_collision_blocked(first_return_result, return_pos, boss_size, context)
	var idle_entry: Dictionary = _advance_until_tunnel_phase(state, "idle", context, deps, 72)
	_expect(bool(idle_entry.get("reached", false)), "Tunnel Raid must complete return -> idle")
	var return_steps := 1 + int(idle_entry.get("steps", 0))
	_expect(return_steps >= 49 and return_steps <= 51, "return must complete in the tuned 50-frame window (60 frames at +20% return speed)")
	_expect(not bool(idle_entry.get("result", {}).get("stage2_molewang_tunnel_boss_collision_blocked", true)), "natural completion must clear the boss-body collision block")
	var completed_result: Dictionary = idle_entry.get("result", {})
	_expect(not state.molewang_state.tunnel_active and state.molewang_state.tunnel_phase == "idle", "Tunnel Raid must complete emerge -> return -> idle")
	_expect(completed_result.has("stage2_molewang_tunnel_scripted_active") and not bool(completed_result.get("stage2_molewang_tunnel_scripted_active", true)), "natural completion must release scripted-paddle ownership")
	_expect(is_equal_approx(_as_vector2(completed_result.get("boss_pos", Vector2.ZERO), Vector2.ZERO).y, 25.0), "natural completion must restore the live boss to the home band")
	_expect(is_zero_approx(float(completed_result.get("boss_vel", 1.0))), "natural completion must leave boss velocity normalized")
	_expect(not bool(state.get_boss_ai_context().get("stage2_boss_movement_locked", true)), "natural completion must release the shared boss AI lock")
	_expect(movement.knockback_count == 1 and status_effects.stun_count == 1, "one tunnel emergence must never hit twice after its 36-frame i-frame tail expires")
	var claw_audio_before_next_hit := audio.claw_hits
	var next_hit_result: Dictionary = state.register_boss_hit(Vector2(5.0, 8.0), context, deps)
	_expect(
		bool(next_hit_result.get("molewang_spinning_claw_triggered", false))
			and not bool(next_hit_result.get("molewang_tunnel_triggered", true))
			and state.molewang_state.spinning_claw_timer > 0.0
			and is_equal_approx(state.molewang_state.spinning_claw_cooldown, 20.0)
			and audio.claw_hits == claw_audio_before_next_hit + 1,
		"the ready Spinning Claw left untouched by the auto-started Tunnel Raid must activate on the next boss hit"
	)

	# Cleanup has no owner in the round boundary path. Keep the displaced owner
	# transform until the next context-backed update can publish a real release.
	_activate_tunnel_for_test(state, context, deps)
	var cancel_travel: Dictionary = _advance_until_tunnel_phase(state, "travel", context, deps, 36)
	_expect(bool(cancel_travel.get("reached", false)), "ownerless-cancel setup must reach underground travel")
	state.update(0.20, context, deps)
	var cancel_displaced: Vector2 = state.molewang_state.tunnel_scripted_pos
	state.cancel(null)
	_expect(not state.molewang_state.tunnel_active, "ownerless cancel must stop the visible tunnel cycle immediately")
	_expect(state.molewang_state.tunnel_scripted_pos.is_equal_approx(cancel_displaced), "ownerless cancel must defer the live owner release instead of silently dropping it")
	var healed_result: Dictionary = state.update(0.0, context, deps)
	_apply_tunnel_result_to_context(context, healed_result)
	_expect(healed_result.has("stage2_molewang_tunnel_scripted_active") and not bool(healed_result.get("stage2_molewang_tunnel_scripted_active", true)), "the next context-backed update must self-heal an ownerless cancellation")
	_expect(is_equal_approx(_as_vector2(healed_result.get("boss_pos", Vector2.ZERO), Vector2.ZERO).y, 25.0), "ownerless-cancel self-heal must restore boss_y to the home band")
	_expect(is_equal_approx(_as_vector2(healed_result.get("boss_pos", Vector2.ZERO), Vector2.ZERO).x, home_pos.x), "ownerless-cancel self-heal must restore the activation-time home X instead of preserving the underground travel X")

	# Full reset builds its position result after invoking ownerless actor cleanup;
	# it must never replay a displaced pre-cleanup boss Y into the next round.
	_activate_tunnel_for_test(state, context, deps)
	_advance_until_tunnel_phase(state, "travel", context, deps, 36)
	state.update(0.20, context, deps)
	var pre_reset_pos: Vector2 = state.molewang_state.tunnel_scripted_pos
	_expect(pre_reset_pos.y > 25.0, "round-reset setup must hold the live boss below its home band")
	var reset_capture := ResetSnapshotCapture.new()
	var reset_result: Dictionary = BallRoundController.new().reset_ball({
		"width": 760.0,
		"height": 750.0,
		"player_pos": context.get("player_pos", Vector2(302.5, 700.0)),
		"boss_pos": pre_reset_pos,
		"player_y": 700.0,
		"boss_y": 25.0,
		"player_paddle_width": 155.0,
		"boss_paddle_width": boss_size.x,
	}, {
		"ball_round_state": BallRoundState.new(),
		"stage2_boss_skill_state": state,
	}, {"apply_ball_snapshot": Callable(reset_capture, "apply")})
	_expect(is_equal_approx(_as_vector2(reset_result.get("boss_pos", Vector2.ZERO), Vector2.ZERO).y, 25.0), "full round reset must normalize the returned boss Y to 25")
	_expect(is_equal_approx(_as_vector2(reset_result.get("boss_pos", Vector2.ZERO), Vector2.ZERO).x, 318.0), "full round reset must recenter the 124px boss paddle at x=318")
	_expect(
		reset_capture.snapshot.has("stage2_molewang_tunnel_scripted_active")
		and not bool(reset_capture.snapshot.get("stage2_molewang_tunnel_scripted_active", true)),
		"full round reset snapshot must clear the scripted-paddle owner flag"
	)
	context["boss_pos"] = reset_result.get("boss_pos", Vector2.ZERO)
	var reset_heal_result: Dictionary = state.update(0.0, context, deps)
	_expect(not bool(reset_heal_result.get("stage2_molewang_tunnel_scripted_active", true)), "first post-reset update must release any deferred scripted-paddle flag")
	_expect(_as_vector2(reset_heal_result.get("boss_pos", Vector2.ZERO), Vector2.ZERO).is_equal_approx(_as_vector2(reset_result.get("boss_pos", Vector2.ZERO), Vector2.ZERO)), "deferred tunnel release must preserve the round reset's recentered X instead of restoring a stale pre-tunnel X")

	_verify_tunnel_off_target_miss(state, context, deps, movement, status_effects)
	_verify_tunnel_fx_rng_isolation(state)
	_verify_tunnel_hit_immunity_legs(state, context, deps, movement, status_effects)

	_activate_tunnel_for_test(state, context, deps)
	_advance_until_tunnel_phase(state, "travel", context, deps, 36)
	state.update(0.20, context, deps)
	var sibling_switch_displaced: Vector2 = state.molewang_state.tunnel_scripted_pos
	_expect(sibling_switch_displaced.y > 25.0, "sibling-switch setup must hold the Molewang paddle away from home")
	context["stage_boss_variant"] = "arachne"
	var sibling_release_result: Dictionary = state.update(1.0 / 60.0, context, deps)
	_apply_tunnel_result_to_context(context, sibling_release_result)
	_expect(sibling_release_result.has("stage2_molewang_tunnel_scripted_active") and not bool(sibling_release_result.get("stage2_molewang_tunnel_scripted_active", true)), "Arachne route transition must publish Molewang scripted-paddle release")
	_expect(is_equal_approx(_as_vector2(sibling_release_result.get("boss_pos", Vector2.ZERO), Vector2.ZERO).y, 25.0), "Arachne route transition must restore the displaced Molewang paddle to home")
	_expect(is_equal_approx(_as_vector2(sibling_release_result.get("boss_pos", Vector2.ZERO), Vector2.ZERO).x, home_pos.x), "Arachne route transition must restore the activation-time home X instead of retaining underground travel X")
	_expect(not state.molewang_state.has_scripted_boss_ownership(), "Arachne sibling route must not retain Molewang paddle ownership")
	var sibling_result: Dictionary = state.update(1.0 / 60.0, context, deps)
	_expect(not bool(sibling_result.get("stage2_molewang_tunnel_scripted_active", false)), "Arachne sibling update must not inherit Molewang scripted-paddle ownership")
	_expect(not state.molewang_state.tunnel_active, "Arachne sibling route must not advance a Molewang tunnel cycle")
	# Restore the production route expected by the independent friend-mole
	# contract below; the sibling leg must not contaminate later fixtures.
	_prepare_tunnel_context(context)
	print("[MolewangTunnelAutoTrigger] trigger=update_owner card=instant gated_updates_sec=10+10 hit_starts_tunnel=false auto_start_success=true claw_untouched=true next_hit_claw=true target_lock=activation_moment")
	print("[MolewangTunnelCycle] phases=dig/travel/emerge/return emerge_y=690 return_frames=50 travel_frames=40 emerge_frames=30 mounds=10 hit_iframes=36 home_y=25 collision_emerge_live=true collision_return_live=false")


func _verify_tunnel_hit_immunity_legs(
	state: Object,
	context: Dictionary,
	deps: Dictionary,
	movement: FakeMovementState,
	status_effects: FakeStatusEffectState
) -> void:
	var base_knockbacks := movement.knockback_count
	var base_stuns := status_effects.stun_count
	var cleanse_deps: Dictionary = deps.duplicate()
	cleanse_deps["smasher_cleanse_state"] = CleanseImmune.new()
	_activate_tunnel_for_test(state, context, cleanse_deps)
	var cleanse_result: Dictionary = _advance_until_tunnel_outcome(state, context, cleanse_deps, {}, 120)
	_expect(bool(cleanse_result.get("molewang_tunnel_player_hit_blocked_by_cleanse", false)), "cleanse immunity must block the whole tunnel emergence hit")
	_expect(movement.knockback_count == base_knockbacks and status_effects.stun_count == base_stuns, "cleanse-blocked emergence must apply neither stun nor knockback")

	var armor := FakeArmorRuntime.new()
	var armor_deps: Dictionary = deps.duplicate()
	armor_deps["mythic_item_runtime"] = armor
	_activate_tunnel_for_test(state, context, armor_deps)
	var armor_result: Dictionary = _advance_until_tunnel_outcome(state, context, armor_deps, {}, 120)
	_expect(bool(armor_result.get("molewang_tunnel_player_hit_blocked_by_armor", false)), "celestial armor must block the whole tunnel emergence hit")
	_expect(armor.block_count == 1 and armor.last_effect_type == "stun", "armor must roll exactly once through the stun-bearing whole-hit gate")
	_expect(movement.knockback_count == base_knockbacks and status_effects.stun_count == base_stuns, "armor-blocked emergence must apply neither stun nor knockback")
	var armor_completion: Dictionary = _advance_until_tunnel_complete(state, context, armor_deps, 130)
	_expect(not bool(armor_completion.get("stage2_molewang_tunnel_scripted_active", true)), "armor-blocked cycle must still complete and release scripted-paddle ownership")
	_expect(armor.block_count == 1, "an armor-blocked emergence must not re-roll the whole-hit gate after the 36-frame i-frame tail expires")


func _verify_tunnel_off_target_miss(
	state: Object,
	context: Dictionary,
	deps: Dictionary,
	movement: FakeMovementState,
	status_effects: FakeStatusEffectState
) -> void:
	var base_knockbacks := movement.knockback_count
	var base_stuns := status_effects.stun_count
	_activate_tunnel_for_test(state, context, deps)
	var travel_entry: Dictionary = _advance_until_tunnel_phase(state, "travel", context, deps, 36)
	_expect(bool(travel_entry.get("reached", false)), "off-target fixture must lock the original player position before travel")
	context["player_pos"] = Vector2(570.0, 700.0)
	var saw_player_hit := false
	var completed_result: Dictionary = {}
	for _step in range(240):
		completed_result = state.update(1.0 / 60.0, context, deps)
		_apply_tunnel_result_to_context(context, completed_result)
		saw_player_hit = saw_player_hit or bool(completed_result.get("molewang_tunnel_player_hit", false))
		if not state.molewang_state.tunnel_active:
			break
	_expect(not saw_player_hit, "a player who leaves the locked emergence AABB must not be hit")
	_expect(movement.knockback_count == base_knockbacks and status_effects.stun_count == base_stuns, "an off-target emergence must apply neither stun nor knockback")
	_expect(not bool(completed_result.get("stage2_molewang_tunnel_scripted_active", true)), "an off-target tunnel cycle must still return home and release ownership")


func _verify_tunnel_fx_rng_isolation(template_state: Object) -> void:
	var state_script: Script = template_state.get_script()
	var first_state: Object = state_script.new()
	var second_state: Object = state_script.new()
	var first_context: Dictionary = {}
	var second_context: Dictionary = {}
	_prepare_tunnel_context(first_context)
	_prepare_tunnel_context(second_context)
	first_state.reset()
	second_state.reset()
	first_state.molewang_state.rng.seed = 33117
	second_state.molewang_state.rng.seed = 33117
	first_state.molewang_state.tunnel_fx_rng.seed = 51001
	second_state.molewang_state.tunnel_fx_rng.seed = 51002
	first_state.molewang_state.spinning_claw_timer = 0.0
	second_state.molewang_state.spinning_claw_timer = 0.0
	first_state.molewang_state.tunnel_cooldown = 0.0
	second_state.molewang_state.tunnel_cooldown = 0.0
	var gameplay_rng_before := int(first_state.molewang_state.rng.state)
	var first_result: Dictionary = first_state.update(0.0, first_context, {})
	var second_result: Dictionary = second_state.update(0.0, second_context, {})
	_expect(
		bool(first_result.get("molewang_tunnel_triggered", false))
			and bool(second_result.get("molewang_tunnel_triggered", false)),
		"FX isolation fixtures must auto-start Tunnel Raid through the production update owner"
	)
	_expect(
		int(first_state.molewang_state.rng.state) == gameplay_rng_before
		and int(second_state.molewang_state.rng.state) == gameplay_rng_before,
		"different tunnel FX seeds must not advance or diverge authoritative gameplay RNG"
	)
	_expect(
		first_state.molewang_state.tunnel_phase == second_state.molewang_state.tunnel_phase
		and first_state.molewang_state.tunnel_scripted_pos.is_equal_approx(second_state.molewang_state.tunnel_scripted_pos)
		and is_equal_approx(first_state.molewang_state.tunnel_cooldown, second_state.molewang_state.tunnel_cooldown)
		and _as_vector2(first_result.get("boss_pos", Vector2.ZERO), Vector2.ZERO).is_equal_approx(_as_vector2(second_result.get("boss_pos", Vector2.ZERO), Vector2.ZERO)),
		"different tunnel FX seeds must preserve the same production gameplay state"
	)
	_expect(
		str(first_state.molewang_state.tunnel_particles) != str(second_state.molewang_state.tunnel_particles),
		"different tunnel FX seeds must produce a differential presentation sample"
	)


func _verify_puppet_grab_mutual_exclusion() -> void:
	var owned_before_launch := FakeBallOwner.new()
	owned_before_launch.stage2_molewang_tunnel_scripted_active = true
	var blocked_launch := PuppetGrabSkill.new()
	_expect(not blocked_launch.launch(Vector2(180.0, 620.0), owned_before_launch, {"stage2_molewang_tunnel_scripted_active": false}), "Puppet Grab must trust live owner state over a stale false launch snapshot while Molewang owns the paddle")
	var context_blocked_owner := FakeBallOwner.new()
	var context_blocked_launch := PuppetGrabSkill.new()
	_expect(not context_blocked_launch.launch(Vector2(180.0, 620.0), context_blocked_owner, {"stage2_molewang_tunnel_scripted_active": true}), "Puppet Grab must also reject a launch-context frame that already declares Molewang ownership")

	var claimed_during_flight := FakeBallOwner.new()
	var in_flight := PuppetGrabSkill.new()
	_expect(in_flight.launch(Vector2(180.0, 620.0), claimed_during_flight, {}), "Puppet Grab control fixture must launch before Molewang claims ownership")
	claimed_during_flight.stage2_molewang_tunnel_scripted_active = true
	in_flight.update(PuppetGrabSkill.EXTEND_SECONDS + 0.01, claimed_during_flight, null, {})
	_expect(not claimed_during_flight.lingpet_puppet_grab_active, "in-flight Puppet Grab must abort before writing ownership when Molewang claims the paddle")
	_expect(not in_flight.is_active(), "aborted in-flight Puppet Grab must leave no live ownership or deferred release")


func _verify_return_boss_collision_blocked(return_result: Dictionary, displaced_pos: Vector2, boss_size: Vector2, context: Dictionary) -> void:
	# GRT-018: the block is produced on the effects path and consumed on the ball
	# path. Drive the real applier -> owner -> ball context -> detector route.
	_expect(bool(return_result.get("stage2_molewang_tunnel_boss_collision_blocked", false)), "every return tick must publish the boss-body collision block")
	var owner := FakeBallOwner.new()
	owner.boss_pos = displaced_pos
	owner.ball_pos = displaced_pos + boss_size * 0.5
	owner.ball_vel = Vector2(0.0, -12.0)
	owner.boss_collision_cooldown = 0.0
	BattleSceneEffectsUpdateResultApplier.new().apply_effects_result(owner, return_result)
	_expect(owner.stage2_molewang_tunnel_boss_collision_blocked, "the effects result applier must land the return collision block on the owner")
	var ball_context: Dictionary = BallUpdateContext.new().build_update_context(owner)
	_expect(bool(ball_context.get("boss_collision_blocked", false)), "the production ball context must read the owner collision block")
	var detector := BallMotionCollisionDetector.new()
	var ball_size := float(context.get("ball_size", 32.0))
	var blocked: Dictionary = detector.check_paddles(owner.ball_pos, owner.ball_vel, ball_size, ball_context)
	_expect(str(blocked.get("event", "")) != BallMotionCollisionDetector.EVENT_BOSS_PADDLE, "a rising ball must pass through the returning (underground) boss body")
	ball_context["boss_collision_blocked"] = false
	var live: Dictionary = detector.check_paddles(owner.ball_pos, owner.ball_vel, ball_size, ball_context)
	_expect(str(live.get("event", "")) == BallMotionCollisionDetector.EVENT_BOSS_PADDLE, "reverse leg: the same anchor must collide once the block is cleared")
	var released := FakeBallOwner.new()
	released.stage2_molewang_tunnel_boss_collision_blocked = true
	BattleSceneEffectsUpdateResultApplier.new().apply_effects_result(released, {"stage2_molewang_tunnel_boss_collision_blocked": false})
	_expect(not released.stage2_molewang_tunnel_boss_collision_blocked, "an explicit release result must clear the owner collision block")


func _verify_live_displaced_boss_collision(displaced_pos: Vector2, boss_size: Vector2, context: Dictionary, phase_label: String) -> void:
	var detector := BallMotionCollisionDetector.new()
	var collision_context := {
		"hitbox_padding": 5.0,
		"player_pos": context.get("player_pos", Vector2.ZERO),
		"player_paddle_size": context.get("player_paddle_size", Vector2(155.0, 50.0)),
		"boss_pos": displaced_pos,
		"boss_paddle_size": boss_size,
		"boss_collision_cooldown": 0.0,
		"stage2_molewang_tunnel_scripted_active": true,
	}
	var collision: Dictionary = detector.check_paddles(
		displaced_pos + boss_size * 0.5,
		Vector2(0.0, -12.0),
		float(context.get("ball_size", 32.0)),
		collision_context
	)
	_expect(str(collision.get("event", "")) == BallMotionCollisionDetector.EVENT_BOSS_PADDLE, "%s tunnel boss paddle must retain live rising-ball collision" % phase_label)
	var post_hit_result: Dictionary = PaddleBounceBossPostHitHandler.new().apply(
		displaced_pos + boss_size * 0.5,
		Vector2(0.0, 12.0),
		0.0,
		0.0,
		false,
		false,
		false,
		{
			"boss_y": 25.0,
			"boss_hitbox_height": boss_size.y,
			"ball_size": float(context.get("ball_size", 32.0)),
			"boss_pos": displaced_pos,
			"boss_paddle_width": boss_size.x,
			"boss_vel": 0.0,
		},
		{},
		null
	)
	var expected_snap_y: float = displaced_pos.y + boss_size.y + float(context.get("ball_size", 32.0))
	_expect(is_equal_approx(_as_vector2(post_hit_result.get("ball_pos", Vector2.ZERO), Vector2.ZERO).y, expected_snap_y), "%s boss post-hit snap must anchor below the live displaced tunnel paddle" % phase_label)
	var rearmed_cooldown: float = float(post_hit_result.get("boss_collision_cooldown", 0.0))
	_expect(rearmed_cooldown > 0.0, "a displaced tunnel boss hit must reload boss collision cooldown")
	collision_context["boss_collision_cooldown"] = rearmed_cooldown
	var recollision: Dictionary = detector.check_paddles(
		displaced_pos + boss_size * 0.5,
		Vector2(0.0, -12.0),
		float(context.get("ball_size", 32.0)),
		collision_context
	)
	_expect(str(recollision.get("event", "")) == "", "reloaded boss collision cooldown must prevent immediate tunnel-paddle recollision")
	var guard_scene := {"ball_pos": Vector2(380.0, 20.0), "ball_vel": Vector2(0.0, -8.0)}
	var guard_context: Dictionary = context.duplicate()
	guard_context["boss_pos"] = displaced_pos
	guard_context["boss_y"] = 25.0
	var guard_result: Dictionary = Stage2QuakeBallMotionState.apply_boss_launch_guard(
		guard_scene,
		guard_context,
		Vector2(0.0, -8.0),
		1.0,
		10.0,
		-8.0,
		true,
		9.0
	)
	var guarded_pos: Vector2 = _as_vector2(guard_scene.get("ball_pos", Vector2.ZERO), Vector2.ZERO)
	_expect(guarded_pos.y < 200.0 and guarded_pos.y > 65.0, "below-boss launch guards must stay anchored to home boss_y while the live paddle is displaced")
	_expect(_as_vector2(guard_result.get("ball_vel", Vector2.ZERO), Vector2.ZERO).y > 0.0, "home-band launch guard must still drive the escaped ball downward")


func _activate_tunnel_for_test(state: Object, context: Dictionary, deps: Dictionary) -> Dictionary:
	state.reset()
	_prepare_tunnel_context(context)
	# reset()/round cleanup may have no owner/context with which to release a
	# displaced live paddle. Flush that deferred release before priming the next
	# independent cycle so the release result cannot be mistaken for activation.
	var pending_release_result: Dictionary = state.update(0.0, context, deps)
	_apply_tunnel_result_to_context(context, pending_release_result)
	state.molewang_state.spinning_claw_timer = 0.0
	state.molewang_state.tunnel_cooldown = 0.0
	var result: Dictionary = state.update(0.0, context, deps)
	_expect(bool(result.get("molewang_tunnel_triggered", false)), "Tunnel Raid test fixture must traverse the production auto-trigger update owner")
	_apply_tunnel_result_to_context(context, result)
	return result


func _prepare_tunnel_context(context: Dictionary) -> void:
	context["current_stage"] = 2
	context["stage_boss_variant"] = "molewang"
	context["waiting_for_serve"] = false
	context["ball_active"] = true
	context["boss_y"] = 25.0
	context["boss_pos"] = Vector2(330.0, 25.0)
	context["boss_vel"] = 0.0
	context["stage2_molewang_tunnel_scripted_active"] = false
	# Keep the player deliberately off-center so this seal proves that the live
	# boss paddle tracks the player instead of merely travelling straight down.
	context["player_pos"] = Vector2(90.0, 700.0)
	context["player_paddle_size"] = Vector2(155.0, 50.0)


func _advance_until_tunnel_phase(
	state: Object,
	expected_phase: String,
	context: Dictionary,
	deps: Dictionary,
	max_steps: int
) -> Dictionary:
	var last_result: Dictionary = {}
	if str(state.molewang_state.tunnel_phase) == expected_phase:
		return {"reached": true, "steps": 0, "result": last_result}
	for step in range(1, max_steps + 1):
		last_result = state.update(1.0 / 60.0, context, deps)
		_apply_tunnel_result_to_context(context, last_result)
		if str(state.molewang_state.tunnel_phase) == expected_phase:
			return {"reached": true, "steps": step, "result": last_result}
	return {"reached": false, "steps": max_steps, "result": last_result}


func _advance_until_tunnel_outcome(
	state: Object,
	context: Dictionary,
	deps: Dictionary,
	seed_result: Dictionary,
	max_steps: int
) -> Dictionary:
	var result: Dictionary = seed_result
	if _is_tunnel_player_outcome(result):
		return result
	for _step in range(max_steps):
		result = state.update(1.0 / 60.0, context, deps)
		_apply_tunnel_result_to_context(context, result)
		if _is_tunnel_player_outcome(result):
			return result
	return result


func _advance_until_tunnel_complete(state: Object, context: Dictionary, deps: Dictionary, max_steps: int) -> Dictionary:
	var result: Dictionary = {}
	for _step in range(max_steps):
		result = state.update(1.0 / 60.0, context, deps)
		_apply_tunnel_result_to_context(context, result)
		if (
			not state.molewang_state.tunnel_active
			and result.has("stage2_molewang_tunnel_scripted_active")
			and not bool(result.get("stage2_molewang_tunnel_scripted_active", true))
		):
			return result
	return result


func _is_tunnel_player_outcome(result: Dictionary) -> bool:
	return (
		bool(result.get("molewang_tunnel_player_hit", false))
		or bool(result.get("molewang_tunnel_player_hit_blocked_by_cleanse", false))
		or bool(result.get("molewang_tunnel_player_hit_blocked_by_armor", false))
	)


func _apply_tunnel_result_to_context(context: Dictionary, result: Dictionary) -> void:
	if result.has("boss_pos"):
		context["boss_pos"] = result.get("boss_pos", context.get("boss_pos", Vector2.ZERO))
	if result.has("boss_vel"):
		context["boss_vel"] = result.get("boss_vel", context.get("boss_vel", 0.0))
	if result.has("stage2_molewang_tunnel_scripted_active"):
		context["stage2_molewang_tunnel_scripted_active"] = bool(result.get("stage2_molewang_tunnel_scripted_active", false))


func _apply_boss_post_hit(
	handler: Object,
	ball_vel: Vector2,
	ball_spin_strength: float,
	context: Dictionary,
	deps: Dictionary
) -> Dictionary:
	return handler.apply(
		false,
		_as_vector2(context.get("ball_pos", Vector2.ZERO), Vector2.ZERO),
		ball_vel,
		0.0,
		float(context.get("boss_paddle_width", 100.0)),
		false,
		false,
		false,
		ball_spin_strength,
		0.0,
		false,
		false,
		0.0,
		context,
		deps
	)


func _build_final_ball_snapshot(context: Dictionary, post_hit_result: Dictionary) -> Dictionary:
	var frame_state := PaddleBounceFrameState.new()
	var ball_vel := _as_vector2(post_hit_result.get("ball_vel", Vector2.ZERO), Vector2.ZERO)
	var frame: Dictionary = frame_state.build(context, null, ball_vel, ball_vel.length(), 0.0)
	frame_state.apply_post_hit_result(frame, post_hit_result)
	return frame_state.build_result_snapshot(
		frame,
		_as_vector2(post_hit_result.get("ball_pos", context.get("ball_pos", Vector2.ZERO)), Vector2.ZERO),
		ball_vel,
		float(post_hit_result.get("player_speed", context.get("player_speed", 0.0))),
		float(post_hit_result.get("boss_vel", context.get("boss_vel", 0.0)))
	)


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	push_error(message)
	quit(1)


func _as_vector2(value: Variant, fallback: Vector2) -> Vector2:
	return value if value is Vector2 else fallback


func _count_particle_kind(particles: Array, kind: String) -> int:
	var count := 0
	for value in particles:
		if value is Dictionary and str(value.get("kind", "")) == kind:
			count += 1
	return count
