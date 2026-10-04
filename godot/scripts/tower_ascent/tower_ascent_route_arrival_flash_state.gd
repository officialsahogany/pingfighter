extends RefCounted

const DURATION_SEC := 1.0
const MAX_ACTIVE_EFFECTS := 1
const PARTICLES_PER_EFFECT := 16
const MAX_PARTICLES := MAX_ACTIVE_EFFECTS * PARTICLES_PER_EFFECT
const ATTACK_DURATION_SEC := 0.16
const RELEASE_DELAY_SEC := 0.28
const RELEASE_DURATION_SEC := DURATION_SEC - RELEASE_DELAY_SEC
const PRESENTATION_SEED_SALT := 0xA771FA51
const PARTICLE_VELOCITY_RETAIN_PER_SECOND := 0.24

var _active := false
var _target_id := ""
var _elapsed_sec := 0.0
var _completion_edge_emitted := false
# 오색 영기 구슬에 끌려오는 보너스가 남아 있는 동안 흐름이 켠다: 섬광은 다 그려도 완료 사건(경로 결정)을 내지 않는다.
var _completion_held := false
var _visual_model: Dictionary = {}
var _presentation_rng := RandomNumberGenerator.new()
var _particles: Array[Dictionary] = []
var _next_effect_id := 1
var _spawn_count := 0


func _init() -> void:
	debug_set_presentation_seed(PRESENTATION_SEED_SALT)


func begin_route(gameplay_rng_state: Dictionary) -> void:
	# Read only the authoritative stream's snapshot. All collision sparkle rolls
	# stay on this state-owned presentation RNG and never advance gameplay RNG.
	reset()
	var source_state := int(gameplay_rng_state.get(
		"state",
		gameplay_rng_state.get("seed", 140913)
	))
	debug_set_presentation_seed(source_state ^ PRESENTATION_SEED_SALT)


func debug_set_presentation_seed(seed_value: int) -> void:
	var safe_seed := seed_value
	if safe_seed == 0:
		safe_seed = PRESENTATION_SEED_SALT
	_presentation_rng.seed = safe_seed


func begin(
	target_id: String,
	position: Vector2 = Vector2.ZERO,
	draw_radius: float = 34.0,
	enraged: bool = false
) -> Dictionary:
	var normalized_target_id := target_id.strip_edges()
	if normalized_target_id.is_empty():
		return {"accepted": false, "reason": "missing_target_id"}
	if _active:
		return {"accepted": false, "reason": "already_active"}
	_active = true
	_target_id = normalized_target_id
	_elapsed_sec = 0.0
	_completion_edge_emitted = false
	var effect_id := _next_effect_id
	_next_effect_id += 1
	_spawn_count += 1
	_particles.clear()
	for particle_index in range(PARTICLES_PER_EFFECT):
		var angle := (
			TAU * float(particle_index) / float(PARTICLES_PER_EFFECT)
			+ _presentation_rng.randf_range(-0.16, 0.16)
		)
		var direction := Vector2.from_angle(angle)
		var speed := _presentation_rng.randf_range(72.0, 174.0)
		var base_size := _presentation_rng.randf_range(2.4, 5.2)
		_particles.append({
			"id": "route_arrival_fx_%04d_glint_%02d" % [effect_id, particle_index],
			"position": position + direction * _presentation_rng.randf_range(2.0, 9.0),
			"velocity": direction * speed,
			"base_size": base_size,
			"size": base_size,
			"rotation": angle,
			"angular_velocity": _presentation_rng.randf_range(-4.2, 4.2),
			"alpha": 1.0,
		})
	_visual_model = {
		"active": true,
		"target_id": _target_id,
		"position": position,
		"draw_radius": maxf(4.0, draw_radius),
		"enraged": enraged,
		"elapsed_sec": 0.0,
		"duration_sec": DURATION_SEC,
		"progress": 0.0,
		"attack": 0.0,
		"release": 1.0,
		"strength": 0.0,
		"radius_scale": 1.0,
		"ray_rotation": 0.0,
		"effect_count": MAX_ACTIVE_EFFECTS,
		"particles": _particles,
	}
	_update_visual_model()
	return {
		"accepted": true,
		"reason": "started",
		"target_id": _target_id,
		"duration_sec": DURATION_SEC,
	}


func advance(delta: float) -> bool:
	if not _active:
		return false
	var safe_delta := maxf(0.0, delta)
	_elapsed_sec = minf(DURATION_SEC, _elapsed_sec + safe_delta)
	if safe_delta > 0.0:
		var velocity_retain: float = pow(
			PARTICLE_VELOCITY_RETAIN_PER_SECOND,
			safe_delta
		)
		var particle_scale := clampf(float(Tween.interpolate_value(
			1.0,
			-0.68,
			_elapsed_sec,
			DURATION_SEC,
			Tween.TRANS_QUAD,
			Tween.EASE_IN
		)), 0.32, 1.0)
		for particle in _particles:
			var velocity: Vector2 = particle.get("velocity", Vector2.ZERO)
			velocity *= velocity_retain
			particle["velocity"] = velocity
			particle["position"] = (
				(particle.get("position", Vector2.ZERO) as Vector2)
				+ velocity * safe_delta
			)
			particle["rotation"] = (
				float(particle.get("rotation", 0.0))
				+ float(particle.get("angular_velocity", 0.0)) * safe_delta
			)
			particle["size"] = float(particle.get("base_size", 3.0)) * particle_scale
	_update_visual_model()
	if _elapsed_sec + 0.000001 < DURATION_SEC:
		return false
	if _completion_held:
		# 섬광 그림은 이미 다 사라졌다(release = 0). 보류가 풀리는 틱에 같은 완료 사건을 한 번 낸다.
		return false
	_active = false
	_visual_model["active"] = false
	_particles.clear()
	_visual_model["particles"] = _particles
	if _completion_edge_emitted:
		return false
	_completion_edge_emitted = true
	return true


func reset() -> void:
	_active = false
	_target_id = ""
	_elapsed_sec = 0.0
	_completion_edge_emitted = false
	_completion_held = false
	_visual_model.clear()
	_particles.clear()
	_next_effect_id = 1
	_spawn_count = 0
	_presentation_rng.seed = PRESENTATION_SEED_SALT


func is_active() -> bool:
	return _active


func set_completion_hold(held: bool) -> void:
	_completion_held = held


func is_completion_held() -> bool:
	return _completion_held


func get_target_id() -> String:
	return _target_id


func get_visual_model() -> Dictionary:
	# This is the state-owned model built at collision and updated on selective
	# ticks. The renderer reads it directly without allocating or scanning targets.
	return _visual_model


func _update_visual_model() -> void:
	if _visual_model.is_empty():
		return
	var progress := clampf(_elapsed_sec / DURATION_SEC, 0.0, 1.0)
	var attack_elapsed := minf(_elapsed_sec, ATTACK_DURATION_SEC)
	var attack := clampf(float(Tween.interpolate_value(
		0.16,
		0.84,
		attack_elapsed,
		ATTACK_DURATION_SEC,
		Tween.TRANS_BACK,
		Tween.EASE_OUT
	)), 0.0, 1.0)
	var release_elapsed := clampf(
		_elapsed_sec - RELEASE_DELAY_SEC,
		0.0,
		RELEASE_DURATION_SEC
	)
	var release := clampf(float(Tween.interpolate_value(
		1.0,
		-1.0,
		release_elapsed,
		RELEASE_DURATION_SEC,
		Tween.TRANS_CUBIC,
		Tween.EASE_IN
	)), 0.0, 1.0)
	var radius_scale := float(Tween.interpolate_value(
		1.02,
		0.90,
		_elapsed_sec,
		DURATION_SEC,
		Tween.TRANS_EXPO,
		Tween.EASE_OUT
	))
	var pulse := 0.74 + 0.26 * pow(sin(progress * TAU * 4.0), 2.0)
	var strength := attack * release * pulse
	_visual_model["active"] = _active
	_visual_model["elapsed_sec"] = _elapsed_sec
	_visual_model["progress"] = progress
	_visual_model["attack"] = attack
	_visual_model["release"] = release
	_visual_model["strength"] = strength
	_visual_model["radius_scale"] = radius_scale
	_visual_model["ray_rotation"] = progress * TAU * 0.42
	for particle in _particles:
		particle["alpha"] = release


func get_debug_snapshot() -> Dictionary:
	var particle_ids: Array[String] = []
	for particle in _particles:
		particle_ids.append(str(particle.get("id", "")))
	return {
		"active": _active,
		"target_id": _target_id,
		"elapsed_sec": _elapsed_sec,
		"duration_sec": DURATION_SEC,
		"completion_edge_emitted": _completion_edge_emitted,
		"completion_held": _completion_held,
		"max_active_effects": MAX_ACTIVE_EFFECTS,
		"particle_count": _particles.size(),
		"particle_ids": particle_ids,
		"particles_per_effect": PARTICLES_PER_EFFECT,
		"max_particles": MAX_PARTICLES,
		"spawn_count": _spawn_count,
	}
