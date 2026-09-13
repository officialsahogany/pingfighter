extends RefCounted

const VERSION := 1
const ScoreCheckpoint := preload("res://scripts/tower_ascent/tower_combat_score_checkpoint.gd")
const Owners := preload("res://scripts/tower_ascent/tower_combat_owner_checkpoint.gd")
const BinaryGuard := preload("res://scripts/tower_ascent/tower_ascent_run_save_binary_guard.gd")
const BossRegistry := preload("res://scripts/tower_ascent/tower_ascent_boss_registry.gd")
const EventEncounters := preload("res://scripts/tower_ascent/tower_event_encounter_catalog.gd")
const TYPES := {
	"version": TYPE_INT, "run_id": TYPE_STRING, "node_id": TYPE_STRING,
	"battle_attempt": TYPE_STRING, "generation": TYPE_INT, "base_generation": TYPE_INT,
	"base_sha256": TYPE_STRING, "sequence": TYPE_INT, "encounter": TYPE_DICTIONARY,
	"live_snapshot": TYPE_DICTIONARY, "score": TYPE_DICTIONARY, "owners": TYPE_DICTIONARY,
	"complete": TYPE_BOOL,
}


static func base_snapshot(envelope: Dictionary) -> Dictionary:
	var base := envelope.duplicate()
	base.erase("combat_checkpoint")
	return base.duplicate(true)


static func fingerprint(base: Dictionary) -> String:
	var hash_context := HashingContext.new()
	hash_context.start(HashingContext.HASH_SHA256)
	var fields := base.duplicate()
	fields.erase("combat_checkpoint")
	hash_context.update(var_to_bytes(fields))
	return hash_context.finish().hex_encode()


static func validate(envelope: Dictionary, generation: int = 0) -> String:
	if not envelope.has("combat_checkpoint"): return "" # v11 stable-only compatibility
	if not _safe_data(envelope, 0, [0]): return "combat_data_limits"
	var checkpoint: Variant = envelope.combat_checkpoint
	if not checkpoint is Dictionary: return "combat_type"
	for key: String in TYPES:
		if typeof(checkpoint.get(key)) != TYPES[key]: return "combat_field:" + key
	if checkpoint.version != VERSION or not checkpoint.complete: return "combat_incomplete"
	if checkpoint.run_id != envelope.get("run_id") or checkpoint.battle_attempt.is_empty(): return "combat_identity"
	if checkpoint.node_id.is_empty() or checkpoint.battle_attempt.length() != 32: return "combat_identity"
	if checkpoint.sequence < 1 or checkpoint.base_generation < 1: return "combat_sequence"
	if generation > 0 and checkpoint.generation != generation: return "combat_generation"
	if generation > 0 and checkpoint.base_generation >= generation: return "combat_base_generation"
	if checkpoint.base_sha256 != fingerprint(envelope): return "combat_base"
	var live: Dictionary = checkpoint.live_snapshot
	if live.has("combat_checkpoint"): return "combat_nested"
	if live.get("run_id") != checkpoint.run_id or live.get("current_node_id") != checkpoint.node_id: return "combat_live_identity"
	if live.get("phase") != 0 or not live.get("pending_rewards", []).is_empty(): return "combat_live_phase"
	if not Owners.validate_flow_snapshot_histories(live): return "combat_flow_history"
	if live.get("map_seed") != envelope.get("map_seed"): return "combat_map"
	if not ScoreCheckpoint.validate(checkpoint.score): return "combat_score"
	if not Owners.validate(checkpoint.owners) or checkpoint.encounter.is_empty(): return "combat_owners"
	if checkpoint.encounter.get("stage") != checkpoint.owners.stage: return "combat_encounter"
	var expected := resolve_encounter(live)
	if expected.is_empty(): return "combat_node_encounter"
	for field in ["stage", "variant", "boss_id", "encounter_id", "boss_ember"]:
		if checkpoint.encounter.get(field) != expected.get(field): return "combat_encounter_identity"
	return ""


static func resolve_encounter(live: Dictionary) -> Dictionary:
	var events: Variant = live.get("scripted_event_state", {})
	if events is Dictionary and events.get("visits") is Array:
		for visit: Variant in events.visits:
			if not visit is Dictionary or visit.get("node_id") != live.get("current_node_id"): continue
			var combat: Variant = visit.get("combat", {})
			if not combat is Dictionary or combat.get("status") != "in_combat": continue
			var event: Dictionary = EventEncounters.ENCOUNTERS.get(combat.get("encounter_id", ""), {}).duplicate(true)
			if event.is_empty(): return {}
			event["source_node_id"] = live.current_node_id
			event["node_resolution_id"] = combat.get("node_resolution_id", "")
			return event
	var gauntlet: Variant = live.get("gauntlet_state", {})
	if gauntlet is Dictionary and bool(gauntlet.get("active", false)):
		var opponents: Variant = gauntlet.get("sequence")
		var index: int = int(gauntlet.get("encounter_index", -1))
		if not opponents is Array or index < 0 or index >= opponents.size() or not opponents[index] is Dictionary: return {}
		var opponent: Dictionary = opponents[index]
		return _node_identity({"id": live.get("current_node_id", ""), "boss_slot_id": opponent.get("slot_id", ""), "standin": opponent.get("standin", {})})
	var graph: Variant = live.get("map_graph")
	var progress: Variant = live.get("run_progress")
	if not graph is Dictionary or not progress is Dictionary: return {}
	var phases: Variant = graph.get("phases")
	var active := int(progress.get("active_phase_index", -1))
	if not phases is Array or active < 0 or active >= phases.size() or not phases[active] is Dictionary: return {}
	var nodes: Variant = phases[active].get("nodes")
	if not nodes is Array: return {}
	for node: Variant in nodes:
		if node is Dictionary and node.get("id") == live.get("current_node_id"):
			return _node_identity(node)
	return {}


static func _node_identity(node: Dictionary) -> Dictionary:
	# Worker validation needs only authored data, never localized view models.
	var bosses := BossRegistry.new()
	var slot := str(node.get("boss_slot_id", ""))
	if bosses.get_slot(slot).is_empty(): return {}
	var route: Variant = node.get("standin", bosses.get_standin(slot))
	if not route is Dictionary or bosses.canonical_encounter_key(route).is_empty(): return {}
	return {"stage": route.get("stage"), "variant": route.get("variant"), "boss_id": route.get("boss_id"), "boss_slot_id": slot, "node_id": node.get("id", "")}


static func _safe_data(value: Variant, depth: int, budget: Array) -> bool:
	budget[0] += 1
	if depth > BinaryGuard.MAX_DEPTH or budget[0] > BinaryGuard.MAX_VALUES or typeof(value) not in BinaryGuard.DATA_TYPES: return false
	if value is float and not is_finite(value): return false
	if value is Array:
		for entry: Variant in value:
			if not _safe_data(entry, depth + 1, budget): return false
	elif value is Dictionary:
		for key: Variant in value:
			if not _safe_data(key, depth + 1, budget) or not _safe_data(value[key], depth + 1, budget): return false
	return true


# Only the disk writer knows the actual next generation. Binding occurs on the
# worker's private copy before encoding, never by guessing from admission.
static func bind_generation(envelope: Dictionary, generation: int) -> Dictionary:
	if not envelope.get("combat_checkpoint") is Dictionary: return envelope
	var result := envelope.duplicate(true)
	result.combat_checkpoint.generation = generation
	return result
