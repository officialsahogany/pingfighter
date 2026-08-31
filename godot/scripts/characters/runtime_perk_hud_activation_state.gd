extends RefCounted

# The HUD consumes authoritative gameplay activations from this bounded log. The
# raw owned-level dictionary is deliberately checked here so callers cannot make
# an effective/UI-only perk look activated.
const MAX_RETAINED_EVENTS := 16

static var _next_state_epoch := 0

var _state_epoch := 0
var _generation := 0
var _latest_serial := 0
var _events: Array[Dictionary] = []
var _last_dedupe_frames: Dictionary = {}
var _deferred_activations: Dictionary = {}
var _cached_snapshot: Dictionary = {
	"generation": 0,
	"latest_serial": 0,
	"events": [],
}


func _init() -> void:
	_next_state_epoch += 1
	_state_epoch = _next_state_epoch
	_rebuild_snapshot()


func notify_activation(
	perk_id: String,
	event_kind: String,
	raw_skill_levels: Dictionary,
	metadata: Dictionary = {},
	occurred_msec: int = -1
) -> bool:
	var normalized_perk_id := perk_id.strip_edges()
	if normalized_perk_id.is_empty():
		return false
	if int(raw_skill_levels.get(normalized_perk_id, 0)) <= 0:
		return false
	var dedupe_key := str(metadata.get("_dedupe_key", "")).strip_edges()
	var dedupe_frame := int(metadata.get("_dedupe_frame", -1))
	if (
		not dedupe_key.is_empty()
		and dedupe_frame >= 0
		and int(_last_dedupe_frames.get(dedupe_key, -1)) == dedupe_frame
	):
		return false
	if not dedupe_key.is_empty() and dedupe_frame >= 0:
		_last_dedupe_frames[dedupe_key] = dedupe_frame
	var stored_metadata := metadata.duplicate(true)
	stored_metadata.erase("_dedupe_key")
	stored_metadata.erase("_dedupe_frame")

	_latest_serial += 1
	var event_time_msec := occurred_msec
	if event_time_msec < 0:
		event_time_msec = Time.get_ticks_msec()
	_events.append({
		"perk_id": normalized_perk_id,
		"serial": _latest_serial,
		"occurred_msec": event_time_msec,
		"event_kind": event_kind.strip_edges(),
		"metadata": stored_metadata,
	})
	while _events.size() > MAX_RETAINED_EVENTS:
		_events.pop_front()
	_rebuild_snapshot()
	return true


# This is a cached read-only-by-contract view. Consumers must not mutate it.
# Rebuilding happens only on an activation or reset, never in the draw path.
func get_snapshot() -> Dictionary:
	return _cached_snapshot


func latch_deferred_activation(
	perk_id: String,
	event_kind: String,
	raw_skill_levels: Dictionary,
	metadata: Dictionary = {}
) -> bool:
	var normalized_perk_id := perk_id.strip_edges()
	if normalized_perk_id.is_empty():
		return false
	if int(raw_skill_levels.get(normalized_perk_id, 0)) <= 0:
		return false
	if _deferred_activations.has(normalized_perk_id):
		return false
	_deferred_activations[normalized_perk_id] = {
		"perk_id": normalized_perk_id,
		"event_kind": event_kind.strip_edges(),
		"metadata": metadata.duplicate(true),
	}
	return true


func has_deferred_activations() -> bool:
	return not _deferred_activations.is_empty()


func get_deferred_activation_count() -> int:
	return _deferred_activations.size()


func take_deferred_activations() -> Array:
	var perk_ids: Array = _deferred_activations.keys()
	perk_ids.sort()
	var activations: Array = []
	for perk_id_value: Variant in perk_ids:
		var perk_id := str(perk_id_value)
		var activation_value: Variant = _deferred_activations.get(perk_id, {})
		if activation_value is Dictionary:
			activations.append((activation_value as Dictionary).duplicate(true))
	_deferred_activations.clear()
	return activations


func clear_deferred_activation(perk_id: String) -> bool:
	return _deferred_activations.erase(perk_id.strip_edges())


func reset() -> void:
	_generation += 1
	_latest_serial = 0
	_events.clear()
	_last_dedupe_frames.clear()
	_deferred_activations.clear()
	_rebuild_snapshot()


func _rebuild_snapshot() -> void:
	_cached_snapshot = {
		"state_epoch": _state_epoch,
		"generation": _generation,
		"latest_serial": _latest_serial,
		"events": _events.duplicate(true),
	}
