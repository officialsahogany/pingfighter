extends RefCounted

# Run-owned event counters; deliberately no registry, clocks, RNG or save requests.
const MAX_COUNT := 2147483647
const MAX_KINDS := 128
var player_ball_hits := 0
var active_item_uses: Dictionary = {}
var chosik_uses: Dictionary = {}


func reset() -> void:
	player_ball_hits = 0
	active_item_uses.clear()
	chosik_uses.clear()


func record_ball_hit() -> void:
	player_ball_hits = mini(MAX_COUNT, player_ball_hits + 1)


func record_item_use(item_id: String) -> void:
	_change(active_item_uses, item_id, 1)


func refund_item_use(item_id: String) -> void:
	_change(active_item_uses, item_id, -1)


func record_chosik_use(skill_name: String) -> void:
	_change(chosik_uses, skill_name, 1)


func refund_chosik_use(skill_name: String) -> void:
	_change(chosik_uses, skill_name, -1)


func export_state() -> Dictionary:
	return {"player_ball_hits": player_ball_hits,
		"active_item_uses": active_item_uses.duplicate(), "chosik_uses": chosik_uses.duplicate()}


func restore_state(value: Variant) -> bool:
	# Validate before mutation; old saves have no run_stats and restore as zero.
	if not value is Dictionary:
		return false
	if typeof(value.get("player_ball_hits", 0)) != TYPE_INT:
		return false
	for key in ["active_item_uses", "chosik_uses"]:
		var counts: Variant = value.get(key, {})
		if not counts is Dictionary or counts.size() > MAX_KINDS:
			return false
		for id: Variant in counts:
			if not id is String or id.strip_edges().is_empty() or id.length() > 128:
				return false
			if typeof(counts[id]) != TYPE_INT:
				return false
	player_ball_hits = clampi(value.get("player_ball_hits", 0), 0, MAX_COUNT)
	active_item_uses = _clamped(value.get("active_item_uses", {}))
	chosik_uses = _clamped(value.get("chosik_uses", {}))
	return true


func build_summary() -> Dictionary:
	return {"ball_hits": player_ball_hits, "item_uses": _sorted(active_item_uses),
		"chosik_uses": _sorted(chosik_uses)}


func _change(counts: Dictionary, raw_id: String, delta: int) -> void:
	var id := raw_id.strip_edges()
	if id.is_empty() or id.length() > 128 or (not counts.has(id) and counts.size() >= MAX_KINDS):
		return
	var count := clampi(int(counts.get(id, 0)) + delta, 0, MAX_COUNT)
	if count == 0:
		counts.erase(id)
	else:
		counts[id] = count


func _clamped(source: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for id: String in source:
		var count := clampi(int(source[id]), 0, MAX_COUNT)
		if count > 0:
			result[id] = count
	return result


func _sorted(source: Dictionary) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for id: String in source:
		if int(source[id]) > 0:
			rows.append({"id": id, "count": int(source[id])})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a.id) < str(b.id) if a.count == b.count else a.count > b.count)
	return rows
