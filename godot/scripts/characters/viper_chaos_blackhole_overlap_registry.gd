extends RefCounted


static var _active_blackholes: Array = []
static var _next_spawn_order := 1


static func register_blackhole(runtime: Object, total_frames: float, overlap_radius: float) -> Dictionary:
	_prune_inactive()
	unregister_blackhole(runtime)
	var entry := {
		"runtime": weakref(runtime),
		"spawn_order": _next_spawn_order,
		"total_frames": max(1.0, total_frames),
		"overlap_radius": max(0.0, overlap_radius),
	}
	_next_spawn_order += 1
	_active_blackholes.append(entry)
	return _resolve_newest_overlap(entry)


static func unregister_blackhole(runtime: Object) -> void:
	if runtime == null:
		return
	for index in range(_active_blackholes.size() - 1, -1, -1):
		var candidate: Dictionary = _active_blackholes[index]
		var candidate_runtime: Object = _get_runtime(candidate)
		if candidate_runtime == null or candidate_runtime == runtime:
			_active_blackholes.remove_at(index)


static func _resolve_newest_overlap(new_entry: Dictionary) -> Dictionary:
	var newest_runtime: Object = _get_runtime(new_entry)
	if not _is_active_blackhole(newest_runtime):
		return {"merged": false}
	var newest_order: int = int(new_entry.get("spawn_order", 0))
	var oldest_entry: Dictionary = {}
	for candidate_value: Variant in _active_blackholes:
		var candidate: Dictionary = candidate_value
		var candidate_order: int = int(candidate.get("spawn_order", 0))
		if candidate_order >= newest_order:
			continue
		var candidate_runtime: Object = _get_runtime(candidate)
		if not _is_active_blackhole(candidate_runtime):
			continue
		if not _blackholes_overlap(candidate_runtime, candidate, newest_runtime, new_entry):
			continue
		if oldest_entry.is_empty() or candidate_order < int(oldest_entry.get("spawn_order", newest_order)):
			oldest_entry = candidate
	if oldest_entry.is_empty():
		return {"merged": false}
	var survivor: Object = _get_runtime(oldest_entry)
	_keep_longer_remaining_duration(survivor, oldest_entry, newest_runtime, new_entry)
	if newest_runtime.has_method("consume_overlapping_chaos_blackhole"):
		newest_runtime.consume_overlapping_chaos_blackhole()
	unregister_blackhole(newest_runtime)
	return {
		"merged": true,
		"survivor": survivor,
		"consumed": newest_runtime,
		"survivor_spawn_order": int(oldest_entry.get("spawn_order", 0)),
	}


static func _keep_longer_remaining_duration(
	survivor: Object,
	survivor_entry: Dictionary,
	consumed: Object,
	consumed_entry: Dictionary
) -> void:
	var survivor_total: float = max(1.0, float(survivor_entry.get("total_frames", 1.0)))
	var consumed_total: float = max(1.0, float(consumed_entry.get("total_frames", 1.0)))
	var survivor_remaining: float = max(0.0, survivor_total - float(survivor.get("chaos_phase_frames")))
	var consumed_remaining: float = max(0.0, consumed_total - float(consumed.get("chaos_phase_frames")))
	var kept_remaining: float = max(survivor_remaining, consumed_remaining)
	survivor.set("chaos_phase_frames", max(0.0, survivor_total - min(survivor_total, kept_remaining)))


static func _blackholes_overlap(
	first_runtime: Object,
	first_entry: Dictionary,
	second_runtime: Object,
	second_entry: Dictionary
) -> bool:
	var first_center: Vector2 = _get_vector2(first_runtime.get("chaos_target"), Vector2.ZERO)
	var second_center: Vector2 = _get_vector2(second_runtime.get("chaos_target"), Vector2.ZERO)
	var first_radius: float = max(0.0, float(first_entry.get("overlap_radius", 0.0)))
	var second_radius: float = max(0.0, float(second_entry.get("overlap_radius", 0.0)))
	return first_center.distance_to(second_center) <= first_radius + second_radius


static func _prune_inactive() -> void:
	for index in range(_active_blackholes.size() - 1, -1, -1):
		if not _is_active_blackhole(_get_runtime(_active_blackholes[index])):
			_active_blackholes.remove_at(index)


static func _get_runtime(entry: Dictionary) -> Object:
	var reference_value: Variant = entry.get("runtime", null)
	if reference_value is WeakRef:
		return (reference_value as WeakRef).get_ref()
	return null


static func _is_active_blackhole(runtime: Object) -> bool:
	return runtime != null and str(runtime.get("chaos_state")) == "blackhole"


static func _get_vector2(value: Variant, fallback: Vector2) -> Vector2:
	return value if value is Vector2 else fallback
