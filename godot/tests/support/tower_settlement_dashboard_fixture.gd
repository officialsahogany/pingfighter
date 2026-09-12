extends RefCounted

const State := preload("res://scripts/tower_ascent/tower_ascent_settlement_state.gd")
const MUGONG := ["dash_amplification", "dash_acceleration", "item_luck", "item_gauge_mastery", "item_caffeine", "item_polish", "item_recycle"]
const ITEMS := ["gauge_charge", "dash_boost", "life_elixir", "grenade", "pandora_box", "molotov"]
const CHOSIK := ["drive", "power_smashing", "plasma", "recovery", "cleanse", "shield_kiting", "magnum_grip", "ghost_shot", "warp_gate"]

class GuardianRuntime:
	extends RefCounted
	var snapshot: Dictionary = {}
	func build_save_snapshot() -> Dictionary:
		return snapshot.duplicate(true)
	func build_tower_spring_replace_rollback_snapshot() -> Dictionary:
		return {"save_snapshot": snapshot.duplicate(true)}
	func restore_tower_spring_replace_rollback_snapshot(value: Dictionary, _owner: Object, _registry: Object) -> bool:
		snapshot = value.save_snapshot.duplicate(true)
		return true
	func apply_save_snapshot(value: Dictionary, _owner: Object, _registry: Object) -> Dictionary:
		snapshot = value.duplicate(true)
		return {"restored": true}


static func lost(mugong_count: int = 5, item_count: int = 4, chosik_count: int = 6) -> Dictionary:
	var items: Array[Dictionary] = []
	var skills: Array[Dictionary] = []
	for index in range(item_count):
		items.append({"id": ITEMS[index], "count": index + 1})
	for index in range(chosik_count):
		skills.append({"id": CHOSIK[index], "count": index + 2})
	return State.build_lost_build_summary(
		{"gold_gained_total": 1957, "muhon_gained_total": 8},
		{"mugong": MUGONG.slice(0, mugong_count), "stats_character_type": "smasher"}, {},
		{"ball_hits": 128, "item_uses": items, "chosik_uses": skills})


static func guardian_source() -> Dictionary:
	var id := "rabi"
	var run := {"hatch_stat_rolls": {id: {"guardian_offer_profile": {"guardian_star_rating": 3}}}}
	var loadout := {"active_skill_ids": ["rabi_soul_clone", "rabi_ghost_summon"], "active_slot_count": 2,
		"active_skill_levels": {"rabi_soul_clone": 1, "rabi_ghost_summon": 2},
		"passive_skill_ids": ["lingpet_resonance_boost"], "passive_slot_count": 1,
		"passive_skill_levels": {"lingpet_resonance_boost": 1}}
	return {"active_guardian": {"pet_id": id, "display_name": "stale saved name", "guardian_run_state": run},
		"runtime_snapshot": {"pet_id": id, "state": "companion", "guardian_run_state": run, "lingpet_loadouts": {id: loadout}}}


static func income() -> Dictionary:
	return State.build_persistent_income({"highest_floor": 7, "highest_floor_boss_name": "흑월검객"}, [])


static func defeated(count: int) -> Array[Dictionary]:
	var registry := preload("res://scripts/tower_ascent/tower_ascent_boss_registry.gd").new()
	var result: Array[Dictionary] = []
	for index in range(count):
		var floor_number := index % 8 + 1
		var slot: Dictionary = registry.get_floor_slots(floor_number)[0]
		var node := {"boss_slot_id": slot.slot_id}
		var encounter := registry.resolve_battle_encounter_for_node(node)
		result.append({"floor": floor_number, "boss_id": encounter.boss_id,
			"display_name": encounter.display_name, "icon_id": registry.resolve_boss_icon_id_for_node(node)})
	return result


static func seed_record_victories(flow: Object, count: int) -> void:
	# Explicit historical fixture nodes. Production collector resolves these IDs;
	# settlement resume uses the captured history, never the live graph cache.
	# begin_vertical_slice is the post-victory entry; replace that fixture history.
	flow._completed_nodes.clear()
	var registry := preload("res://scripts/tower_ascent/tower_ascent_boss_registry.gd").new()
	for index in range(count):
		var floor_number := index + 1
		var slot: Dictionary = registry.get_floor_slots(floor_number)[0]
		var id := "qa_record_%d" % floor_number
		flow._graph_all_phase_node_by_id[id] = {"id": id, "floor": floor_number,
			"kind": "boss", "boss_slot_id": slot.slot_id}
		flow.call("_commit_node_resolution", id, "combat_victory", {})


static func seed_flow(flow: Object) -> void:
	# Only QA fixtures supply these values. Settlement still assembles production data.
	flow._run_state.apply_reward_bundle({"gold": 1957, "muhon": 8})
	flow._build_state["runtime_perk_snapshot"] = {"runtime_skill_levels": {}}
	flow._build_state["stats_character_type"] = "smasher"
	for id: String in MUGONG.slice(0, 5):
		flow._build_state.runtime_perk_snapshot.runtime_skill_levels[id] = 1
	for _index in range(128):
		flow.record_player_ball_hit()
	for index in range(4):
		for _use in range(index + 1):
			flow.record_active_item_use(ITEMS[index])
	for index in range(6):
		for _use in range(index + 2):
			flow.record_chosik_use(CHOSIK[index])
