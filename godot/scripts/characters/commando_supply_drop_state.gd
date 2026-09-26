extends RefCounted

const GrenadeExplosionDrawer := preload("res://scripts/effects/grenade_explosion_drawer.gd")
const CommandoSupplyDropFxHostLifecycle := preload("res://scripts/characters/commando_supply_drop_fx_host_lifecycle.gd")
const CommandoSupplyDropAudioState := preload("res://scripts/characters/commando_supply_drop_audio_state.gd")
const CommandoSupplyDropEffectState := preload("res://scripts/characters/commando_supply_drop_effect_state.gd")
const CommandoSupplyDropPresentationRenderer := preload("res://scripts/characters/commando_supply_drop_presentation_renderer.gd")
const CommandoSupplyDropPayloadResolver := preload("res://scripts/characters/commando_supply_drop_payload_resolver.gd")
const CommandoSupplyDropPayloadQueueState := preload("res://scripts/characters/commando_supply_drop_payload_queue_state.gd")
const CommandoSupplyDropActivationPolicy := preload("res://scripts/characters/commando_supply_drop_activation_policy.gd")
const CommandoSupplyDropHoldFeedbackState := preload("res://scripts/characters/commando_supply_drop_hold_feedback_state.gd")
const CommandoSupplyDropCrashImpactState := preload("res://scripts/characters/commando_supply_drop_crash_impact_state.gd")
const CommandoSupplyDropCrashResponse := preload("res://scripts/characters/commando_supply_drop_crash_response.gd")
const CommandoSupplyDropRuntimeContext := preload("res://scripts/characters/commando_supply_drop_runtime_context.gd")
const CommandoSupplyDropCollectibleState := preload("res://scripts/characters/commando_supply_drop_collectible_state.gd")
const CommandoSupplyDropAircraftLifecycleState := preload("res://scripts/characters/commando_supply_drop_aircraft_lifecycle_state.gd")
const CommandoSupplyDropAircraftSpriteRenderer := preload("res://scripts/characters/commando_supply_drop_aircraft_sprite_renderer.gd")
const CommandoSupplyDropAircraftCollisionResolver := preload("res://scripts/characters/commando_supply_drop_aircraft_collision_resolver.gd")
const CommandoSupplyDropSnapshotCodec := preload("res://scripts/characters/commando_supply_drop_snapshot_codec.gd")
const CommandoSupplyDropAircraftShatterState := preload("res://scripts/characters/commando_supply_drop_aircraft_shatter_state.gd")

const DROP_DELAY_SECONDS := 1.15
const DROP_EFFECT_SECONDS := CommandoSupplyDropEffectState.DROP_EFFECT_SECONDS
const FRAME_SECONDS := CommandoSupplyDropAircraftLifecycleState.FRAME_SECONDS
const PYTHON_SPAWN_DELAY_FRAMES := 48
const PYTHON_INITIAL_DROP_MIN_FRAMES := 12
const PYTHON_INITIAL_DROP_MAX_FRAMES := 150
const PYTHON_BURST_DROP_FRAMES := 10
const PYTHON_BURST_COOLDOWN_MIN_FRAMES := 90
const PYTHON_BURST_COOLDOWN_MAX_FRAMES := 180
const PYTHON_DELAYED_DROP_MIN_FRAMES := 120
const PYTHON_DELAYED_DROP_MAX_FRAMES := 210
const PYTHON_NORMAL_FAST_MIN_FRAMES := 10
const PYTHON_NORMAL_FAST_MAX_FRAMES := 30
const PYTHON_NORMAL_MID_MIN_FRAMES := 40
const PYTHON_NORMAL_MID_MAX_FRAMES := 80
const PYTHON_NORMAL_SLOW_MIN_FRAMES := 100
const PYTHON_NORMAL_SLOW_MAX_FRAMES := 180
const AIRCRAFT_START_X := CommandoSupplyDropAircraftLifecycleState.AIRCRAFT_START_X
const AIRCRAFT_END_X := CommandoSupplyDropAircraftLifecycleState.AIRCRAFT_END_X
const AIRCRAFT_ALTITUDE_Y := CommandoSupplyDropAircraftLifecycleState.AIRCRAFT_ALTITUDE_Y
const AIRCRAFT_SPEED_PIXELS_PER_SECOND := CommandoSupplyDropAircraftLifecycleState.AIRCRAFT_SPEED_PIXELS_PER_SECOND
const AIRCRAFT_COLLISION_SIZE := CommandoSupplyDropAircraftLifecycleState.AIRCRAFT_COLLISION_SIZE
const AIRCRAFT_TILT_SHEET_LEFT_PATH := CommandoSupplyDropAircraftSpriteRenderer.TILT_SHEET_LEFT_PATH
const AIRCRAFT_TILT_SHEET_RIGHT_PATH := CommandoSupplyDropAircraftSpriteRenderer.TILT_SHEET_RIGHT_PATH
const AIRCRAFT_TILT_FRAME_COUNT := CommandoSupplyDropAircraftSpriteRenderer.TILT_FRAME_COUNT
const AIRCRAFT_TILT_GRID_COLS := CommandoSupplyDropAircraftSpriteRenderer.TILT_GRID_COLS
const AIRCRAFT_TILT_GRID_ROWS := CommandoSupplyDropAircraftSpriteRenderer.TILT_GRID_ROWS
const AIRCRAFT_TILT_FRAME_INTERVAL := CommandoSupplyDropAircraftSpriteRenderer.TILT_FRAME_INTERVAL
const AIRCRAFT_TILT_DRAW_SIZE := CommandoSupplyDropAircraftSpriteRenderer.TILT_DRAW_SIZE
const AIRCRAFT_CRASH_SHEET_LEFT_PATH := CommandoSupplyDropAircraftSpriteRenderer.CRASH_SHEET_LEFT_PATH
const AIRCRAFT_CRASH_SHEET_RIGHT_PATH := CommandoSupplyDropAircraftSpriteRenderer.CRASH_SHEET_RIGHT_PATH
const AIRCRAFT_CRASH_FRAME_COUNT := CommandoSupplyDropAircraftSpriteRenderer.CRASH_FRAME_COUNT
const AIRCRAFT_CRASH_GRID_COLS := CommandoSupplyDropAircraftSpriteRenderer.CRASH_GRID_COLS
const AIRCRAFT_CRASH_GRID_ROWS := CommandoSupplyDropAircraftSpriteRenderer.CRASH_GRID_ROWS
# Wounded-plane descent: slower than the original 0.82s snap so the shoot-down
# reads as a real spiral crash. Single tunable lever = AIRCRAFT_CRASH_SECONDS;
# the 16-frame burning sheet stretches to span the whole descent (interval is
# derived, so it always stays in sync with the fall duration).
const AIRCRAFT_CRASH_SECONDS := CommandoSupplyDropAircraftLifecycleState.AIRCRAFT_CRASH_SECONDS
const AIRCRAFT_CRASH_FRAME_INTERVAL := AIRCRAFT_CRASH_SECONDS / float(AIRCRAFT_CRASH_FRAME_COUNT)
const AIRCRAFT_CRASH_DRAW_SIZE := CommandoSupplyDropAircraftSpriteRenderer.CRASH_DRAW_SIZE
const AIRCRAFT_INVULNERABLE_SECONDS := CommandoSupplyDropAircraftLifecycleState.AIRCRAFT_INVULNERABLE_SECONDS
# Ground-impact feedback when the wounded plane finally hits the floor.
const AIRCRAFT_CRASH_IMPACT_SHAKE_AMOUNT := 0.20
const AIRCRAFT_CRASH_IMPACT_SHAKE_INTENSITY := 7.0
# Grenade-class ground blast: drawn via the shared GrenadeExplosionDrawer
# airstrike style for the whole window; the same radius gates ball AND player
# knockback so the visual matches the felt hazard.
const AIRCRAFT_CRASH_BLAST_SECONDS := GrenadeExplosionDrawer.FIRE_SUPPORT_EXPLOSION_DURATION_FRAMES / 60.0
const AIRCRAFT_CRASH_KNOCKBACK_RADIUS := GrenadeExplosionDrawer.GRENADE_EXPLOSION_RADIUS
const AIRCRAFT_CRASH_KNOCKBACK_POWER := 16.0
const AIRCRAFT_CRASH_KNOCKBACK_SPEED_CEILING := 22.0
const AIRCRAFT_CRASH_KNOCKBACK_MIN_UP_BIAS := 0.35
# Player paddle shove: bomb-surprise precedent is ~15.6 px/frame @10f. Live QA
# tuned this up to 2x the original 18.0 — total travel ~207px with the 0.85
# decay curve (velocity is the single distance lever; frames/decay set feel).
const AIRCRAFT_CRASH_PLAYER_KNOCKBACK_VELOCITY := 36.0
const AIRCRAFT_CRASH_PLAYER_KNOCKBACK_FRAMES := 12.0
const AIRCRAFT_CRASH_PLAYER_KNOCKBACK_DECAY := 0.85
const AIRCRAFT_HIT_BALL_Y_DAMPING := 0.5
const AIRCRAFT_DEFAULT_HITBOX_PADDING := 5.0
const PAYLOAD_INTERVAL_SECONDS := CommandoSupplyDropPayloadResolver.PAYLOAD_INTERVAL_SECONDS
const SUPPLY_PAYLOAD_SPRITE_PATH := CommandoSupplyDropPresentationRenderer.SUPPLY_PAYLOAD_SPRITE_PATH
const SUPPLY_PAYLOAD_DRAW_SIZE := CommandoSupplyDropPresentationRenderer.SUPPLY_PAYLOAD_DRAW_SIZE
const SUPPLY_PAYLOAD_DRAW_OFFSET := CommandoSupplyDropPresentationRenderer.SUPPLY_PAYLOAD_DRAW_OFFSET
const MIN_PAYLOAD_COUNT := CommandoSupplyDropPayloadResolver.MIN_PAYLOAD_COUNT
const MAX_PAYLOAD_COUNT := CommandoSupplyDropPayloadResolver.MAX_PAYLOAD_COUNT
const DROP_TIMING_PATTERNS := CommandoSupplyDropPayloadResolver.DROP_TIMING_PATTERNS
const DEFAULT_FIELD_ITEM_DROP_CANDIDATES := CommandoSupplyDropPayloadResolver.DEFAULT_FIELD_ITEM_DROP_CANDIDATES
const DEFAULT_RENTAL_CANDIDATES := CommandoSupplyDropPayloadResolver.DEFAULT_RENTAL_CANDIDATES
const DEFAULT_RENTAL_WEAPON_DROP_WEIGHTS := CommandoSupplyDropPayloadResolver.DEFAULT_RENTAL_WEAPON_DROP_WEIGHTS
const DEFAULT_FIELD_ITEM_ID := CommandoSupplyDropPayloadResolver.DEFAULT_FIELD_ITEM_ID
const SAVE_SNAPSHOT_VERSION := CommandoSupplyDropSnapshotCodec.SAVE_SNAPSHOT_VERSION

var _activation_policy: Object = CommandoSupplyDropActivationPolicy.new()
var _audio_state: Object = CommandoSupplyDropAudioState.new()
var _hold_feedback_state: Object = CommandoSupplyDropHoldFeedbackState.new()
var _crash_impact_state: Object = CommandoSupplyDropCrashImpactState.new()
var _collision_resolver: Object = CommandoSupplyDropAircraftCollisionResolver.new()
var _crash_response: Object = CommandoSupplyDropCrashResponse.new(_crash_impact_state, _collision_resolver)
var _payload_queue_state: Object = CommandoSupplyDropPayloadQueueState.new()
var _effect_state: Object = CommandoSupplyDropEffectState.new()
var _collectible_state: Object = CommandoSupplyDropCollectibleState.new()
var _aircraft_state: Object = CommandoSupplyDropAircraftLifecycleState.new()
var _fx_host_lifecycle: Object = CommandoSupplyDropFxHostLifecycle.new()
var _shatter_state: Object = CommandoSupplyDropAircraftShatterState.new()
var active := false


func reset() -> void:
	_hold_feedback_state.reset()
	active = false
	_audio_state.reset()
	_aircraft_state.reset()
	_crash_impact_state.reset()
	_shatter_state.reset()
	_payload_queue_state.reset()
	_effect_state.reset()
	_collectible_state.reset()
	_fx_host_lifecycle.tear_down(false)


func reset_round(deps: Dictionary = {}) -> void:
	_stop_hold_radio_audio(deps)
	_audio_state.stop_aircraft_loop(deps)
	# Clear any crash impulse armed on the scoring frame so it cannot fire on
	# the next serve. cancel_transient() intentionally does not touch this owner.
	_crash_impact_state.reset()
	_shatter_state.reset()
	cancel_transient(deps)


func cancel_transient(_deps: Dictionary = {}) -> void:
	# Python parity: releasing the hold never cuts a busy radio channel
	# (non-forced stop_radio_loop skips a busy channel) -- the sample
	# finishes naturally. Only round / battle cleanup force-stops.
	_hold_feedback_state.cancel_transient()


func update(delta: float, deps: Dictionary = {}) -> Dictionary:
	var safe_delta: float = max(0.0, delta)
	_effect_state.advance(safe_delta)
	_collectible_state.update(safe_delta, deps)
	_hold_feedback_state.advance(safe_delta, active)
	_crash_impact_state.advance(safe_delta)
	_shatter_state.advance(safe_delta)
	if _crash_impact_state.has_active_blast():
		# Re-check every blast frame so a paddle WALKING INTO the erupting blast
		# still gets shoved, not only one parked there at the explosion instant.
		_try_apply_crash_response_to_player(deps)
	if _aircraft_state.crashing:
		var crash_result: Dictionary = _aircraft_state.advance_crash(safe_delta)
		if crash_result.has("smoke_position"):
			_effect_state.spawn_aircraft_smoke(
				_get_vector2(crash_result.get("smoke_position", _aircraft_state.pos), _aircraft_state.pos),
				_aircraft_state.direction
			)
		if bool(crash_result.get("crash_finished", false)):
			_resolve_aircraft_crash_impact(
				deps,
				_get_vector2(crash_result.get("impact_pos", _aircraft_state.pos), _aircraft_state.pos)
			)
		return _merge_update_results(crash_result, _resolve_collectible_pickups(deps))
	var lifecycle_result: Dictionary = {}
	if active:
		var flight_update: Dictionary = _aircraft_state.advance_active_flight(safe_delta, active, deps)
		if bool(flight_update.get("aircraft_spawned", false)):
			_on_aircraft_spawned(deps)
		if not _aircraft_state.spawned:
			return _merge_update_results(flight_update, _resolve_collectible_pickups(deps))
		var obstacle_result: Dictionary = _resolve_aircraft_obstacle_collision_from_deps(deps)
		if not obstacle_result.is_empty():
			return _merge_update_results(obstacle_result, _resolve_collectible_pickups(deps))
		var payload_timer_delta: float = max(0.0, float(flight_update.get("payload_timer_delta", 0.0)))
		var aircraft_offscreen: bool = bool(flight_update.get("aircraft_offscreen", false))
		# Flight bookkeeping is internal to this owner transaction. Preserve the
		# host's established public update result, which exposes arrival edges but
		# not per-frame motion diagnostics.
		flight_update.erase("previous_flight_elapsed")
		flight_update.erase("flight_elapsed")
		flight_update.erase("payload_timer_delta")
		flight_update.erase("aircraft_offscreen")
		lifecycle_result = flight_update
		_payload_queue_state.advance_timer(payload_timer_delta)
		if (payload_timer_delta > 0.0 or _aircraft_state.is_over_payload_drop_zone(deps)) and _payload_queue_state.is_ready():
			lifecycle_result = _merge_update_results(lifecycle_result, _resolve_ready_drops(deps))
		if active and _aircraft_state.spawned and aircraft_offscreen:
			_complete_aircraft_flight(deps)
	return _merge_update_results(lifecycle_result, _resolve_collectible_pickups(deps))


func update_input(input_snapshot: Dictionary, delta: float, special_gauge: float, skill_config: Object, skill_state: Object, deps: Dictionary = {}) -> Dictionary:
	if active:
		return update(delta, deps)
	var current_msec: int = _activation_policy.get_current_msec(deps)
	if _hold_feedback_state.is_queued():
		# The call was already made during the serve / post-serve window; releasing the key does not undo it.
		if (
			not _activation_policy.can_accept_supply_hold(deps, current_msec)
			or not _activation_policy.can_activate(special_gauge, skill_config, skill_state, current_msec)
		):
			cancel_transient(deps)
			return update(delta, deps)
		if not _activation_policy.is_supply_drop_activation_ready(
			special_gauge,
			skill_config,
			skill_state,
			deps,
			current_msec
		):
			return update(delta, deps)
		return _activate(skill_config, deps)
	var holding: bool = _activation_policy.is_supply_drop_hold_pressed(input_snapshot)
	if not holding:
		cancel_transient(deps)
		return update(delta, deps)
	if not _activation_policy.can_accept_supply_hold(deps, current_msec):
		cancel_transient(deps)
		return update(delta, deps)
	if not _activation_policy.can_activate(special_gauge, skill_config, skill_state, current_msec):
		# Gauge or cooldown not ready (the skill orb shows why): buffer the hold without the gauge.
		_hold_feedback_state.accumulate_pending_hold(delta)
		return update(delta, deps)
	# Only the serve / post-serve window may still block the call. The hold is shown either way, so the key
	# visibly registers; a hold that completes inside the window is queued instead of being dropped.
	var round_window_open: bool = _activation_policy.is_supply_drop_activation_ready(
		special_gauge,
		skill_config,
		skill_state,
		deps,
		current_msec
	)
	_hold_feedback_state.cache_gauge_anchor(deps)
	if not _hold_feedback_state.advance_hold(delta):
		if _hold_feedback_state.sync_hold_feedback(active):
			_audio_state.play_hold_radio(deps)
		return update(delta, deps)
	if not round_window_open:
		_hold_feedback_state.queue_activation()
		return update(delta, deps)
	return _activate(skill_config, deps)


func _activate(skill_config: Object, deps: Dictionary) -> Dictionary:
	var should_play_radio_cue: bool = _hold_feedback_state.begin_activation()
	active = true
	var aircraft_begin: Dictionary = _aircraft_state.begin(deps)
	_audio_state.reset()
	_payload_queue_state.begin(deps)
	# Python parity (start_supply_radio_loop channel-busy dedupe): a hold radio
	# sample that is already playing continues to its natural end; replaying
	# the same radio.wav here made the radio cue audibly fire twice per
	# activation.
	if should_play_radio_cue:
		_audio_state.play_activation_radio(deps)
	if _aircraft_state.arrival_delay <= 0.0:
		_activate_aircraft_flight(deps)
	return {
		"activated": true,
		"skill_name": "supply_drop",
		"aircraft_arrival_delay": float(aircraft_begin.get("aircraft_arrival_delay", _aircraft_state.arrival_delay)),
		"special_gauge_delta": -float(skill_config.get_skill_cost("supply_drop") if skill_config != null and skill_config.has_method("get_skill_cost") else 350.0),
	}


func get_snapshot() -> Dictionary:
	var snapshot := {
		"active": active,
		"collectible_drops": _collectible_state.get_snapshot(),
	}
	var audio_snapshot: Dictionary = _audio_state.get_snapshot()
	for key in audio_snapshot.keys():
		snapshot[key] = audio_snapshot[key]
	var effect_snapshot: Dictionary = _effect_state.get_snapshot()
	for key in effect_snapshot.keys():
		snapshot[key] = effect_snapshot[key]
	var payload_queue_snapshot: Dictionary = _payload_queue_state.get_snapshot()
	if active and not _aircraft_state.spawned and not _aircraft_state.crashing:
		payload_queue_snapshot["timer"] = _aircraft_state.arrival_timer
	for key in payload_queue_snapshot.keys():
		snapshot[key] = payload_queue_snapshot[key]
	var hold_snapshot: Dictionary = _hold_feedback_state.get_snapshot(active)
	for key in hold_snapshot.keys():
		snapshot[key] = hold_snapshot[key]
	var crash_impact_snapshot: Dictionary = _crash_impact_state.get_snapshot()
	for key in crash_impact_snapshot.keys():
		snapshot[key] = crash_impact_snapshot[key]
	var aircraft_snapshot: Dictionary = _aircraft_state.get_snapshot()
	for key in aircraft_snapshot.keys():
		snapshot[key] = aircraft_snapshot[key]
	return snapshot


func get_save_snapshot() -> Dictionary:
	return CommandoSupplyDropSnapshotCodec.build_save_snapshot(get_snapshot())


func build_save_snapshot() -> Dictionary:
	return get_save_snapshot()


func apply_save_snapshot(snapshot: Dictionary, deps: Dictionary = {}) -> Dictionary:
	_stop_hold_radio_audio(deps)
	_audio_state.stop_aircraft_loop(deps)
	reset()
	var normalized: Dictionary = CommandoSupplyDropSnapshotCodec.normalize_for_restore(
		snapshot,
		{
			"radio_duration": _hold_feedback_state.get_radio_duration(),
			"aircraft_pos": _aircraft_state.pos,
			"aircraft_play_width": _aircraft_state.play_width,
			"aircraft_crash_target_pos": _aircraft_state.crash_target_pos,
		},
		_aircraft_state.get_travel_duration(),
		PAYLOAD_INTERVAL_SECONDS
	)
	if normalized.is_empty():
		return {
			"restored": false,
			"reason": "empty_snapshot",
		}

	active = bool(normalized.get("active", false))
	_hold_feedback_state.restore(normalized)
	_aircraft_state.restore(normalized, active)
	_payload_queue_state.restore(normalized, _aircraft_state.spawned)
	_crash_impact_state.restore(normalized)
	_shatter_state.reset()
	_effect_state.restore(normalized)
	_collectible_state.restore(normalized.get("collectible_drops", []))
	_audio_state.restore(normalized, deps)
	return {
		"restored": true,
		"active": active,
		"pending_payloads": _payload_queue_state.get_pending_count(),
		"collectible_count": _collectible_state.drops.size(),
	}


func restore_save_snapshot(snapshot: Dictionary, deps: Dictionary = {}) -> Dictionary:
	return apply_save_snapshot(snapshot, deps)


func is_aircraft_audio_active() -> bool:
	return _audio_state.is_aircraft_loop_active()


func is_hold_radio_audio_active() -> bool:
	return _hold_feedback_state.is_radio_audio_active()


func get_fx_host() -> Object:
	return _fx_host_lifecycle.get_host()


func build_hold_gauge_status() -> Dictionary:
	return _hold_feedback_state.build_gauge_status(active)


func build_aircraft_sprite_status() -> Dictionary:
	return CommandoSupplyDropAircraftSpriteRenderer.build_status(
		_aircraft_state.direction,
		_aircraft_state.flight_elapsed,
		_aircraft_state.crash_elapsed,
		AIRCRAFT_CRASH_FRAME_INTERVAL,
		AIRCRAFT_SPEED_PIXELS_PER_SECOND,
		_aircraft_state.get_travel_duration()
	)


func build_payload_sprite_status() -> Dictionary:
	return CommandoSupplyDropPresentationRenderer.build_payload_sprite_status()


func has_visible_effects() -> bool:
	return (active and _aircraft_state.spawned) or _aircraft_state.crashing or _crash_impact_state.has_active_blast() or _hold_feedback_state.is_radio_motion() or _hold_feedback_state.is_display_visible(active) or _effect_state.has_effects() or not _collectible_state.drops.is_empty() or _fx_host_lifecycle.is_visible() or _shatter_state.has_pieces()


func prewarm_assets() -> void:
	prewarm_vfx_assets()


func draw(
	canvas: CanvasItem,
	shake_offset: Vector2 = Vector2.ZERO,
	layout_context: Dictionary = {}
) -> void:
	if canvas == null:
		return
	prewarm_vfx_assets()
	_fx_host_lifecycle.sync(
		canvas,
		get_snapshot(),
		shake_offset,
		_has_supply_vfx_layers(),
		layout_context
	)
	CommandoSupplyDropPresentationRenderer.draw(canvas, _build_presentation_context(shake_offset))


func _build_presentation_context(shake_offset: Vector2) -> Dictionary:
	var crash_blast_zone: Dictionary = {}
	if _crash_impact_state.has_active_blast():
		crash_blast_zone = _crash_impact_state.build_blast_zone(
			AIRCRAFT_CRASH_KNOCKBACK_RADIUS,
			GrenadeExplosionDrawer.FIRE_SUPPORT_EXPLOSION_STYLE,
			AIRCRAFT_CRASH_BLAST_SECONDS * 60.0
		)
		# 해동청 추락 폭발만 연기를 퍼지는 먹빛 덩어리로 그린다(공용 공습 폭발의 딱딱한 원판 연기 대신, 2026-09-26).
		crash_blast_zone["soft_smoke"] = true
	return {
		"shake_offset": shake_offset,
		"hold_gauge_status": _hold_feedback_state.build_gauge_status(active),
		"explosion_effects": _effect_state.get_explosion_effects(),
		"aircraft": {
			"visible": (active and _aircraft_state.spawned) or _aircraft_state.crashing,
			"pos": _aircraft_state.pos,
			"direction": _aircraft_state.direction,
			"rotation": _aircraft_state.crash_rotation if _aircraft_state.crashing else 0.0,
			"crashing": _aircraft_state.crashing,
			"flight_elapsed": _aircraft_state.flight_elapsed,
			"crash_elapsed": _aircraft_state.crash_elapsed,
			"crash_frame_interval": AIRCRAFT_CRASH_FRAME_INTERVAL,
		},
		"drop_effects": _effect_state.get_drop_effects(),
		"collectible_drops": _collectible_state.drops,
		"crash_blast_zone": crash_blast_zone,
		"aircraft_shatter": _shatter_state.get_draw_data(),
	}


static func prewarm_vfx_assets() -> void:
	CommandoSupplyDropFxHostLifecycle.prewarm_assets()
	CommandoSupplyDropPresentationRenderer.prewarm_assets()


func build_vfx_remaster_plan() -> Dictionary:
	prewarm_vfx_assets()
	var host_status: Dictionary = CommandoSupplyDropFxHostLifecycle.build_pipeline_status()
	var lifecycle_status: Dictionary = _fx_host_lifecycle.get_status()
	var aircraft_sprite_status: Dictionary = build_aircraft_sprite_status()
	var drop_effect_count: int = _effect_state.get_drop_effect_count()
	var explosion_effect_count: int = _effect_state.get_explosion_effect_count()
	var explosion_layer_count: int = min(explosion_effect_count, 24)
	var visible_effect_count: int = drop_effect_count + _collectible_state.drops.size() + explosion_effect_count
	if active and _aircraft_state.spawned:
		visible_effect_count += 1
	if _aircraft_state.crashing:
		visible_effect_count += 1
	var plan := {
		"godot_native_vfx_remaster": true,
		"texture_piece_pipeline": true,
		"shader_host_pipeline": bool(host_status.get("shader_host_pipeline", false)),
		"gpu_particle_pipeline": bool(host_status.get("gpu_particle_pipeline", false)),
		"tween_pipeline": true,
		"direct_draw_fallback": true,
		"aircraft_sprite_sheet_pipeline": true,
		"aircraft_sprite_sheet_loaded": bool(aircraft_sprite_status.get("active_loaded", false)),
		"aircraft_sprite_frame_count": AIRCRAFT_TILT_FRAME_COUNT,
		"aircraft_crash_sprite_sheet_pipeline": true,
		"aircraft_crash_sprite_sheet_loaded": bool(aircraft_sprite_status.get("crash_active_loaded", false)),
		"aircraft_crash_sprite_frame_count": AIRCRAFT_CRASH_FRAME_COUNT,
		"aircraft_speed_pixels_per_second": AIRCRAFT_SPEED_PIXELS_PER_SECOND,
		"collectible_payload_sprite_pipeline": true,
		"collectible_payload_sprite_loaded": bool(build_payload_sprite_status().get("active_loaded", false)),
		"aircraft_spawned": _aircraft_state.spawned,
		"aircraft_arrival_delay": _aircraft_state.arrival_delay,
		"aircraft_arrival_timer": _aircraft_state.arrival_timer if active and not _aircraft_state.spawned else 0.0,
		"aircraft_texture_layers": 3 if (active and _aircraft_state.spawned) or _aircraft_state.crashing else 0,
		"drop_texture_layers": drop_effect_count * 3,
		"collectible_texture_layers": _collectible_state.drops.size() * 3,
		"parachute_texture_layers": (drop_effect_count + _collectible_state.drops.size()) * 3,
		"crash_texture_layers": explosion_layer_count,
		"visible_effect_count": visible_effect_count,
		"fx_host_attached": bool(lifecycle_status.get("attached", false)),
		"fx_host_active": bool(lifecycle_status.get("visible", false)),
	}
	for key in host_status.keys():
		plan[key] = host_status[key]
	return plan


func get_aircraft_collision_rect() -> Rect2:
	return _aircraft_state.get_collision_rect()


func resolve_ball_collision(scene: Dictionary, context: Dictionary, deps: Dictionary = {}) -> bool:
	# Consume the post-crash ground blast before the shoot-down gate: once the
	# plane is crashing/exploded _can_aircraft_be_hit() returns false, so the
	# impulse must be applied ahead of that early-out.
	_crash_response.apply_pending_ball_impulse(
		scene,
		AIRCRAFT_CRASH_KNOCKBACK_RADIUS,
		AIRCRAFT_CRASH_KNOCKBACK_POWER,
		AIRCRAFT_CRASH_KNOCKBACK_SPEED_CEILING,
		AIRCRAFT_CRASH_KNOCKBACK_MIN_UP_BIAS
	)
	if not _can_aircraft_be_hit(context, deps):
		return false
	var ball_pos: Vector2 = _get_vector2(scene.get("ball_pos", Vector2.ZERO), Vector2.ZERO)
	var previous_ball_pos: Vector2 = _get_vector2(
		scene.get("previous_ball_pos", context.get("ball_pos", ball_pos)),
		ball_pos
	)
	var ball_radius: float = max(1.0, float(context.get("ball_size", 28.6)) * 0.5)
	if not _collision_resolver.ball_path_hits(
		get_aircraft_collision_rect(),
		previous_ball_pos,
		ball_pos,
		ball_radius
	):
		return false

	if not shoot_down_aircraft(deps, "ball"):
		return false
	var ball_vel: Vector2 = _get_vector2(scene.get("ball_vel", Vector2.ZERO), Vector2.ZERO)
	scene["ball_vel"] = _collision_resolver.reflect_aircraft_hit_velocity(
		ball_vel,
		AIRCRAFT_HIT_BALL_Y_DAMPING
	)
	scene["commando_supply_aircraft_hit"] = true
	return true


func resolve_obstacle_collision(context: Dictionary, deps: Dictionary = {}) -> Dictionary:
	if not _aircraft_state.is_hittable(active):
		return {}
	var aircraft_rect: Rect2 = get_aircraft_collision_rect()
	var collision: Dictionary = _collision_resolver.resolve_obstacle(
		aircraft_rect,
		context,
		AIRCRAFT_DEFAULT_HITBOX_PADDING
	)
	if collision.is_empty():
		return {}
	var source: String = str(collision.get("source", ""))
	if not shoot_down_aircraft(deps, source):
		return {}
	var result := {
		"aircraft_collision": true,
		"source": source,
		"aircraft_crashing": true,
	}
	if source == "brick_wall":
		result["wall_index"] = int(collision.get("wall_index", -1))
		result["impact_pos"] = _get_vector2(collision.get("impact_pos", _aircraft_state.pos), _aircraft_state.pos)
	return result


func shoot_down_aircraft(deps: Dictionary = {}, source: String = "unknown") -> bool:
	if not _aircraft_state.begin_crash(active, source):
		return false
	active = false
	_payload_queue_state.clear_pending()
	_audio_state.stop_aircraft_loop(deps)
	_effect_state.spawn_aircraft_hit(_aircraft_state.pos)
	return true


func _get_field_item_drop_candidates(deps: Dictionary) -> Array[Dictionary]:
	return CommandoSupplyDropPayloadResolver.get_field_item_drop_candidates(deps)


func _resolve_ready_drops(deps: Dictionary) -> Dictionary:
	if _aircraft_state.crashing or _aircraft_state.exploded:
		return {}
	var resolved_drops: Array[Dictionary] = []
	for drop in _payload_queue_state.resolve_ready_drops():
		resolved_drops.append(_dispatch_resolved_drop(drop, deps))
	if resolved_drops.is_empty():
		return {}
	return {
		"drop_resolved": true,
		"drop": resolved_drops[0],
		"drops": resolved_drops,
		"pending_payloads": _payload_queue_state.get_pending_count(),
	}


func _dispatch_resolved_drop(queued_drop: Dictionary, deps: Dictionary) -> Dictionary:
	var drop: Dictionary = queued_drop.duplicate(true)
	var drop_position: Vector2 = CommandoSupplyDropRuntimeContext.get_payload_spawn_position(_aircraft_state.pos, deps)
	drop["drop_position"] = drop_position
	drop["collectible_pending"] = true
	drop["drop_spawned"] = true
	_collectible_state.spawn(drop, drop_position)
	_effect_state.spawn_drop(drop, drop_position)
	_audio_state.play_drop(deps)
	return drop


func _resolve_collectible_pickups(deps: Dictionary) -> Dictionary:
	var context: Dictionary = CommandoSupplyDropRuntimeContext.build_collision_context(deps)
	var player_rect: Rect2 = _collision_resolver.get_player_paddle_rect(
		context,
		AIRCRAFT_DEFAULT_HITBOX_PADDING
	)
	return _collectible_state.resolve_pickups(player_rect, deps)


func _merge_update_results(result: Dictionary, pickup_result: Dictionary) -> Dictionary:
	if result.is_empty():
		return pickup_result
	if pickup_result.is_empty():
		return result
	var merged: Dictionary = result.duplicate(true)
	for key in pickup_result.keys():
		merged[key] = pickup_result[key]
	return merged


func _dict_has_key(value: Variant, key: String) -> bool:
	return value is Dictionary and (value as Dictionary).has(key)


func _stop_hold_radio_audio(deps: Dictionary) -> void:
	# Force-stop (Python stop_radio_loop force=True): cuts the channel even
	# when the playback gate was already released, so a still-playing sample
	# never leaks across round / save-load boundaries.
	_hold_feedback_state.force_stop_audio()
	_audio_state.stop_hold_radio(deps)


func _activate_aircraft_flight(deps: Dictionary) -> void:
	if _aircraft_state.spawn(active):
		_on_aircraft_spawned(deps)


func _on_aircraft_spawned(deps: Dictionary) -> void:
	_payload_queue_state.start_flight()
	_audio_state.start_aircraft_loop(deps)


func _complete_aircraft_flight(deps: Dictionary) -> void:
	active = false
	_aircraft_state.complete_flight()
	_payload_queue_state.clear_pending()
	_audio_state.stop_aircraft_loop(deps)


func _resolve_aircraft_obstacle_collision_from_deps(deps: Dictionary) -> Dictionary:
	return resolve_obstacle_collision(CommandoSupplyDropRuntimeContext.build_collision_context(deps), deps)


func _resolve_aircraft_crash_impact(deps: Dictionary, impact_pos: Vector2) -> void:
	_effect_state.spawn_aircraft_explosion(impact_pos)
	# 땅에 닿는 순간 화면의 비행선 그림(추락 시트 마지막 칸·같은 기울기) 자체가 조각나 튄다.
	_shatter_state.spawn(
		impact_pos,
		_aircraft_state.direction,
		_aircraft_state.crash_rotation,
		CommandoSupplyDropAircraftSpriteRenderer.get_crash_frame(AIRCRAFT_CRASH_SECONDS, AIRCRAFT_CRASH_FRAME_INTERVAL),
		CommandoSupplyDropAircraftSpriteRenderer.CRASH_DRAW_SIZE
	)
	_crash_response.apply_screen_shake(
		deps,
		AIRCRAFT_CRASH_IMPACT_SHAKE_AMOUNT,
		AIRCRAFT_CRASH_IMPACT_SHAKE_INTENSITY
	)
	_crash_impact_state.arm(impact_pos, AIRCRAFT_CRASH_BLAST_SECONDS)
	# Explosion-instant shove for a paddle already parked inside the radius; the
	# per-frame blast tick in update() covers later walk-ins.
	_try_apply_crash_response_to_player(deps)
	_audio_state.stop_aircraft_loop(deps)
	_audio_state.play_crash(deps)


func _try_apply_crash_response_to_player(deps: Dictionary) -> void:
	var context: Dictionary = CommandoSupplyDropRuntimeContext.build_collision_context(deps)
	_crash_response.try_apply_player_knockback(
		context,
		deps,
		_aircraft_state.direction,
		AIRCRAFT_DEFAULT_HITBOX_PADDING,
		AIRCRAFT_CRASH_KNOCKBACK_RADIUS,
		AIRCRAFT_CRASH_PLAYER_KNOCKBACK_VELOCITY,
		AIRCRAFT_CRASH_PLAYER_KNOCKBACK_FRAMES,
		AIRCRAFT_CRASH_PLAYER_KNOCKBACK_DECAY
	)


func _can_aircraft_be_hit(context: Dictionary, deps: Dictionary) -> bool:
	if not _aircraft_state.is_hittable(active):
		return false
	var last_hit_by: String = str(context.get("last_hit_by", ""))
	if last_hit_by == "":
		var ball_intensity: Object = deps.get("ball_intensity", null)
		if ball_intensity != null and ball_intensity.has_method("get_last_hit_by"):
			last_hit_by = str(ball_intensity.get_last_hit_by())
	return last_hit_by == "" or last_hit_by == "player"


func _has_supply_vfx_layers() -> bool:
	return (active and _aircraft_state.spawned) or _aircraft_state.crashing or _crash_impact_state.has_active_blast() or _effect_state.has_effects() or not _collectible_state.drops.is_empty() or _shatter_state.has_pieces()


func _get_vector2(value: Variant, fallback: Vector2) -> Vector2:
	return value if value is Vector2 else fallback
