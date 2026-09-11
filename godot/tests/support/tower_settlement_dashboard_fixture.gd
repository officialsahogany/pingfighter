extends RefCounted

const State := preload("res://scripts/tower_ascent/tower_ascent_settlement_state.gd")
const MUGONG := ["dash_amplification", "dash_acceleration", "item_luck", "item_gauge_mastery", "item_caffeine", "item_polish", "item_recycle"]
const ITEMS := ["gauge_charge", "dash_boost", "life_elixir", "grenade", "pandora_box", "molotov"]
const CHOSIK := ["drive", "power_smashing", "plasma", "recovery", "cleanse", "shield_kiting", "magnum_grip", "ghost_shot", "warp_gate"]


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


static func income() -> Dictionary:
	return State.build_persistent_income({"highest_floor": 7, "highest_floor_boss_name": "흑월검객"}, [])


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
