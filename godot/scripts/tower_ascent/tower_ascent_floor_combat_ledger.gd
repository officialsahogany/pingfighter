extends RefCounted

const Tuning := preload("res://scripts/tower_ascent/tower_ascent_tuning.gd")


# One victory predicate for settlement and floor healing. Event visits and normal
# resolutions share node identity; graph lookup includes inactive realm phases.
# Called only on ledger mutations, restore or settlement, never by drawing.
static func collect(completed_nodes: Array, visits: Array, lookup: Callable) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var seen: Dictionary = {}
	for resolution: Dictionary in completed_nodes:
		if str(resolution.get("resolution_kind", "")) == "combat_victory":
			_append(result, seen, str(resolution.get("node_id", "")), {}, lookup)
	for visit: Dictionary in visits:
		var combat: Dictionary = visit.get("combat", {})
		if str(combat.get("status", "")) == "resolved" and str(combat.get("result", "")) == "victory":
			_append(result, seen, str(visit.get("node_id", "")), combat, lookup)
	return result


static func _append(result: Array[Dictionary], seen: Dictionary, node_id: String, combat: Dictionary, lookup: Callable) -> void:
	if node_id.is_empty() or seen.has(node_id):
		return
	seen[node_id] = true
	var node: Dictionary = lookup.call(node_id)
	result.append({"node": node, "node_id": node_id, "combat": combat,
		"floor": Tuning.ember_floor(node) if not node.is_empty() else 0})


static func count_floor(entries: Array[Dictionary], floor_number: int) -> int:
	var count := 0
	for entry: Dictionary in entries:
		if int(entry.floor) == floor_number:
			count += 1
	return count
