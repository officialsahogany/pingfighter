extends RefCounted

const STATE_VERSION := 3
const SUPPORTED_STATE_VERSIONS: Array[int] = [1, 2, 3]
# Version 1's EVENT_REGISTRY contained only rest and taiji_elder.
const LEGACY_REGISTRY_SIZE_V1 := 2
const FALLBACK_EVENT_ID := "rest"
const EVENT_REGISTRY := {
	"sanjeok": {
		"modal_kind": "scripted_event",
		"repeat_when_exhausted": true,
		# Reserved, matching the existing unweighted entries.
		"min_floor": 0,
		"max_floor": 0,
		"weight": 1.0,
	},
	"rest": {
		"modal_kind": "rest",
		"repeat_when_exhausted": true,
		# Reserved for a future weighted/floor-gated selector; currently unread.
		"min_floor": 0,
		"max_floor": 0,
		"weight": 1.0,
	},
	"taiji_elder": {
		"modal_kind": "taiji_elder",
		"repeat_when_exhausted": false,
		# Reserved for a future weighted/floor-gated selector; currently unread.
		"min_floor": 0,
		"max_floor": 0,
		"weight": 1.0,
	},
}

var _run_seed := 0
var _generation := 0
var _consumed_event_ids: Array[String] = []
var _resolved_by_node_id: Dictionary = {}
var _resolution_order: Array[String] = []


func begin_run(run_seed: int) -> void:
	reset()
	_run_seed = run_seed


func reset() -> void:
	_run_seed = 0
	_generation = 0
	_consumed_event_ids.clear()
	_resolved_by_node_id.clear()
	_resolution_order.clear()


func get_registered_event_ids() -> Array[String]:
	var result: Array[String] = []
	for event_id_value in EVENT_REGISTRY.keys():
		result.append(str(event_id_value))
	result.sort()
	return result


func resolve_node(node_id: String) -> Dictionary:
	var normalized_node_id := node_id.strip_edges()
	if normalized_node_id.is_empty():
		return {}
	if _resolved_by_node_id.has(normalized_node_id):
		return (_resolved_by_node_id[normalized_node_id] as Dictionary).duplicate(true)
	var available: Array[String] = []
	for event_id in get_registered_event_ids():
		if not _consumed_event_ids.has(event_id):
			available.append(event_id)
	var exhausted_fallback := available.is_empty()
	if exhausted_fallback:
		available.assign(_get_exhausted_fallback_event_ids())
	_generation += 1
	var local_rng := RandomNumberGenerator.new()
	local_rng.seed = _stable_generation_seed(normalized_node_id, _generation)
	var event_id := available[local_rng.randi_range(0, available.size() - 1)]
	var spec: Dictionary = EVENT_REGISTRY.get(event_id, {})
	if spec.is_empty():
		return {}
	if not exhausted_fallback:
		_consumed_event_ids.append(event_id)
		_consumed_event_ids.sort()
	var resolution := {
		"node_id": normalized_node_id,
		"event_id": event_id,
		"modal_kind": str(spec.get("modal_kind", "")),
		"generation": _generation,
		"exhausted_fallback": exhausted_fallback,
	}
	_resolved_by_node_id[normalized_node_id] = resolution.duplicate(true)
	_resolution_order.append(normalized_node_id)
	return resolution.duplicate(true)


func get_resolved_node(node_id: String) -> Dictionary:
	var normalized_node_id := node_id.strip_edges()
	if not _resolved_by_node_id.has(normalized_node_id):
		return {}
	return (_resolved_by_node_id[normalized_node_id] as Dictionary).duplicate(true)


func export_state() -> Dictionary:
	var resolved_nodes: Array[Dictionary] = []
	for node_id in _resolution_order:
		if _resolved_by_node_id.has(node_id):
			resolved_nodes.append(
				(_resolved_by_node_id[node_id] as Dictionary).duplicate(true)
			)
	return {
		"version": STATE_VERSION,
		"registry_size": EVENT_REGISTRY.size(),
		"run_seed": _run_seed,
		"generation": _generation,
		"consumed_event_ids": _consumed_event_ids.duplicate(),
		"resolved_nodes": resolved_nodes,
	}


func restore_state(value: Variant, expected_run_seed: Variant = null) -> bool:
	if not (value is Dictionary):
		return false
	var state := value as Dictionary
	var restored_version := int(state.get("version", 0))
	if not SUPPORTED_STATE_VERSIONS.has(restored_version):
		return false
	var restored_registry_size := LEGACY_REGISTRY_SIZE_V1
	if restored_version >= 2:
		if not state.has("registry_size"):
			return false
		restored_registry_size = int(state.get("registry_size", 0))
		if restored_registry_size < 1:
			return false
	var restored_seed := int(state.get("run_seed", 0))
	if expected_run_seed != null and restored_seed != int(expected_run_seed):
		return false
	var consumed_value: Variant = state.get("consumed_event_ids", [])
	var resolved_value: Variant = state.get("resolved_nodes", [])
	if not (consumed_value is Array) or not (resolved_value is Array):
		return false
	var restored_consumed: Array[String] = []
	for event_id_value in consumed_value as Array:
		var event_id := str(event_id_value)
		if not EVENT_REGISTRY.has(event_id):
			continue
		if restored_consumed.has(event_id):
			return false
		restored_consumed.append(event_id)
	restored_consumed.sort()
	# Removed registry entries cannot make a saved exhausted pool unrestorable.
	restored_registry_size = mini(restored_registry_size, EVENT_REGISTRY.size())
	var restored_by_node_id: Dictionary = {}
	var restored_order: Array[String] = []
	var expected_generation := 1
	var seen_node_ids: Dictionary = {}
	var unique_resolution_ids: Array[String] = []
	for resolution_value in resolved_value as Array:
		if not (resolution_value is Dictionary):
			return false
		var resolution := (resolution_value as Dictionary).duplicate(true)
		var node_id := str(resolution.get("node_id", "")).strip_edges()
		var event_id := str(resolution.get("event_id", ""))
		var spec: Dictionary = EVENT_REGISTRY.get(event_id, {})
		var exhausted_fallback := bool(resolution.get("exhausted_fallback", false))
		if (
			node_id.is_empty()
			or seen_node_ids.has(node_id)
			or int(resolution.get("generation", 0)) != expected_generation
		):
			return false
		seen_node_ids[node_id] = true
		expected_generation += 1
		# Retired resolutions are dropped with their consumed id; keep known nodes.
		if spec.is_empty():
			continue
		if str(resolution.get("modal_kind", "")) != str(spec.get("modal_kind", "")):
			return false
		if exhausted_fallback:
			if (
				not _get_exhausted_fallback_event_ids().has(event_id)
				or restored_consumed.size() < restored_registry_size
			):
				return false
		else:
			if unique_resolution_ids.has(event_id):
				return false
			unique_resolution_ids.append(event_id)
		resolution["generation"] = restored_order.size() + 1
		restored_by_node_id[node_id] = resolution
		restored_order.append(node_id)
	if int(state.get("generation", -1)) != (resolved_value as Array).size():
		return false
	for event_id in unique_resolution_ids:
		if not restored_consumed.has(event_id):
			return false
	if restored_consumed.size() != unique_resolution_ids.size():
		return false
	_run_seed = restored_seed
	_generation = restored_order.size()
	_consumed_event_ids.assign(restored_consumed)
	_resolved_by_node_id = restored_by_node_id
	_resolution_order.assign(restored_order)
	return true


func _get_exhausted_fallback_event_ids() -> Array[String]:
	var repeatable_event_ids: Array[String] = []
	for event_id in get_registered_event_ids():
		var spec: Dictionary = EVENT_REGISTRY.get(event_id, {})
		if bool(spec.get("repeat_when_exhausted", false)):
			repeatable_event_ids.append(event_id)
	if repeatable_event_ids.is_empty():
		repeatable_event_ids.append(FALLBACK_EVENT_ID)
	return repeatable_event_ids


func _stable_generation_seed(node_id: String, generation: int) -> int:
	var mixed := int(_run_seed) & 0x7fffffff
	mixed = (mixed * 1103515245 + generation * 12345 + 1013904223) & 0x7fffffff
	for index in range(node_id.length()):
		mixed = (
			mixed * 1664525
			+ node_id.unicode_at(index)
			+ 1013904223
		) & 0x7fffffff
	return maxi(1, mixed)
