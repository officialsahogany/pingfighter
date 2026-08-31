extends RefCounted

const KIND_GOLD := "gold"
const KIND_MUHON := "muhon"

const EVENT_LIFETIME_SEC := 0.84
const FRAGMENTS_PER_EVENT := 8
const MAX_EVENTS := 10
const MAX_FRAGMENTS := MAX_EVENTS * FRAGMENTS_PER_EVENT
const PRESENTATION_SEED_SALT := 0x5EEDC0DE
const GRAVITY_PER_SECOND_SQUARED := Vector2(0.0, 310.0)

var _presentation_rng := RandomNumberGenerator.new()
var _events: Array[Dictionary] = []
var _next_event_id := 1
var _spawn_count := 0


func begin_route(gameplay_rng_state: Dictionary) -> void:
	clear()
	_next_event_id = 1
	_spawn_count = 0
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


func spawn(kind: String, position: Vector2) -> Dictionary:
	if kind != KIND_GOLD and kind != KIND_MUHON:
		return {"accepted": false, "reason": "unsupported_kind"}
	while _events.size() >= MAX_EVENTS:
		# Sparse effects are never stride-sampled: overflow removes one complete,
		# oldest event so every shard in the contiguous live window is rendered.
		_events.pop_front()
	var event_id := _next_event_id
	_next_event_id += 1
	_spawn_count += 1
	var fragments: Array[Dictionary] = []
	for fragment_index in range(FRAGMENTS_PER_EVENT):
		var angle := _presentation_rng.randf_range(-PI, PI)
		var speed := _presentation_rng.randf_range(105.0, 255.0)
		var launch_direction := Vector2(cos(angle), sin(angle) * 0.78 - 0.24).normalized()
		var base_size := _presentation_rng.randf_range(3.2, 6.8)
		fragments.append({
			"id": "route_pickup_fx_%04d_shard_%02d" % [event_id, fragment_index],
			"position": (
				position + launch_direction * _presentation_rng.randf_range(1.0, 6.0)
			),
			"velocity": launch_direction * speed,
			"base_size": base_size,
			"size": base_size,
			"rotation": _presentation_rng.randf_range(-PI, PI),
			"angular_velocity": _presentation_rng.randf_range(-8.5, 8.5),
			"shape_variant": fragment_index % 2,
		})
	_events.append({
		"id": event_id,
		"kind": kind,
		"position": position,
		"center": position,
		"age_sec": 0.0,
		"lifetime_sec": EVENT_LIFETIME_SEC,
		"progress": 0.0,
		"alpha": 1.0,
		"flare_radius": 24.0,
		"fragments": fragments,
	})
	return {
		"accepted": true,
		"reason": "spawned",
		"event_id": event_id,
		"fragment_count": fragments.size(),
	}


func advance(delta: float) -> void:
	var safe_delta := maxf(0.0, delta)
	if safe_delta <= 0.0 or _events.is_empty():
		return
	for event in _events:
		var age_sec := float(event.get("age_sec", 0.0)) + safe_delta
		var lifetime_sec := maxf(
			0.001,
			float(event.get("lifetime_sec", EVENT_LIFETIME_SEC))
		)
		var progress := clampf(age_sec / lifetime_sec, 0.0, 1.0)
		event["age_sec"] = age_sec
		event["progress"] = progress
		event["alpha"] = pow(1.0 - progress, 0.58)
		event["flare_radius"] = lerpf(24.0, 8.0, progress)
		var fragments_variant: Variant = event.get("fragments", null)
		if not fragments_variant is Array:
			continue
		for fragment_variant in fragments_variant as Array:
			if not fragment_variant is Dictionary:
				continue
			var fragment: Dictionary = fragment_variant
			var velocity: Vector2 = fragment.get("velocity", Vector2.ZERO)
			velocity += GRAVITY_PER_SECOND_SQUARED * safe_delta
			fragment["velocity"] = velocity
			fragment["position"] = (
				(fragment.get("position", Vector2.ZERO) as Vector2)
				+ velocity * safe_delta
			)
			fragment["rotation"] = (
				float(fragment.get("rotation", 0.0))
				+ float(fragment.get("angular_velocity", 0.0)) * safe_delta
			)
			fragment["size"] = (
				float(fragment.get("base_size", 4.0)) * lerpf(1.0, 0.42, progress)
			)
	while (
		not _events.is_empty()
		and float(_events.front().get("age_sec", 0.0))
		>= float(_events.front().get("lifetime_sec", EVENT_LIFETIME_SEC))
	):
		_events.pop_front()


func clear() -> void:
	_events.clear()


func reset() -> void:
	clear()
	_next_event_id = 1
	_spawn_count = 0
	_presentation_rng.seed = PRESENTATION_SEED_SALT


func get_draw_models() -> Array[Dictionary]:
	# The renderer receives this stable state-owned window directly. All motion is
	# advanced above, so _draw performs neither model allocation nor sparse slicing.
	return _events


func get_debug_snapshot() -> Dictionary:
	var event_ids: Array[int] = []
	var fragment_ids: Array[String] = []
	for event in _events:
		event_ids.append(int(event.get("id", 0)))
		var fragments_variant: Variant = event.get("fragments", null)
		if fragments_variant is Array:
			for fragment_variant in fragments_variant as Array:
				if fragment_variant is Dictionary:
					fragment_ids.append(str((fragment_variant as Dictionary).get("id", "")))
	return {
		"event_count": _events.size(),
		"fragment_count": fragment_ids.size(),
		"event_ids": event_ids,
		"fragment_ids": fragment_ids,
		"spawn_count": _spawn_count,
		"max_events": MAX_EVENTS,
		"max_fragments": MAX_FRAGMENTS,
		"fragments_per_event": FRAGMENTS_PER_EVENT,
		"lifetime_sec": EVENT_LIFETIME_SEC,
	}
