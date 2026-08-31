extends RefCounted

const DURATION_SEC := 1.0
const MAX_ACTIVE_EFFECTS := 1

var _active := false
var _target_id := ""
var _elapsed_sec := 0.0
var _completion_edge_emitted := false
var _visual_model: Dictionary = {}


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
	_visual_model = {
		"active": true,
		"target_id": _target_id,
		"position": position,
		"draw_radius": maxf(4.0, draw_radius),
		"enraged": enraged,
		"elapsed_sec": 0.0,
		"duration_sec": DURATION_SEC,
		"progress": 0.0,
		"strength": 0.0,
		"radius_scale": 1.0,
		"ray_rotation": 0.0,
		"effect_count": MAX_ACTIVE_EFFECTS,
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
	_elapsed_sec = minf(DURATION_SEC, _elapsed_sec + maxf(0.0, delta))
	_update_visual_model()
	if _elapsed_sec + 0.000001 < DURATION_SEC:
		return false
	_active = false
	_visual_model["active"] = false
	if _completion_edge_emitted:
		return false
	_completion_edge_emitted = true
	return true


func reset() -> void:
	_active = false
	_target_id = ""
	_elapsed_sec = 0.0
	_completion_edge_emitted = false
	_visual_model.clear()


func is_active() -> bool:
	return _active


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
	var attack := lerpf(0.55, 1.0, smoothstep(0.0, 0.09, progress))
	var release := 1.0 - smoothstep(0.68, 1.0, progress)
	var pulse := 0.74 + 0.26 * pow(sin(progress * TAU * 4.0), 2.0)
	var strength := attack * release * pulse
	_visual_model["active"] = _active
	_visual_model["elapsed_sec"] = _elapsed_sec
	_visual_model["progress"] = progress
	_visual_model["strength"] = strength
	_visual_model["radius_scale"] = lerpf(
		1.08,
		1.92,
		smoothstep(0.0, 1.0, progress)
	)
	_visual_model["ray_rotation"] = progress * TAU * 0.42


func get_debug_snapshot() -> Dictionary:
	return {
		"active": _active,
		"target_id": _target_id,
		"elapsed_sec": _elapsed_sec,
		"duration_sec": DURATION_SEC,
		"completion_edge_emitted": _completion_edge_emitted,
		"max_active_effects": MAX_ACTIVE_EFFECTS,
	}
