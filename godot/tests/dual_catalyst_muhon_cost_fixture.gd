extends RefCounted

const RuntimePerkState := preload("res://scripts/characters/runtime_perk_state.gd")
const RuntimePerkCatalog := preload("res://scripts/characters/runtime_perk_catalog.gd")
const SmasherSkillConfig := preload("res://scripts/characters/smasher_skill_config.gd")
const TowerAscentFlowOwner := preload("res://scripts/tower_ascent/tower_ascent_flow_owner.gd")
const TowerRewardPickState := preload("res://scripts/tower_ascent/tower_reward_pick_state.gd")
const TowerAscentUnlockFilter := preload("res://scripts/tower_ascent/tower_ascent_unlock_filter.gd")


class Registry:
	extends RefCounted
	var instances: Dictionary = {}
	func get_instance(key: String) -> Object:
		return instances.get(key, null)
	func get_cached_instance(key: String) -> Object:
		return instances.get(key, null)


class Owner:
	extends RefCounted
	var values: Dictionary = {
		"selected_character_type": "smasher", "current_stage": 1,
		"special_gauge_max": 500.0, "starting_dash_tokens": 1,
		"player_paddle_width": 155.0, "player_paddle_height": 50.0,
		"player_pos": Vector2(302.5, 700.0),
	}
	func _get(property: StringName) -> Variant:
		return values.get(str(property), null)
	func _set(property: StringName, value: Variant) -> bool:
		values[str(property)] = value
		return true
	func request_battle_redraw() -> void:
		pass


class UnlockStore:
	extends RefCounted
	func is_unlocked(_kind: String, _id: String) -> bool:
		return true


class MythicRuntime:
	extends RefCounted
	func refresh_runtime_perk_scaling(_owner: Object = null, _registry: Object = null) -> void:
		pass


var runtime: Object = RuntimePerkState.new()
var catalog: Object = RuntimePerkCatalog.new()
var owner: Object = Owner.new()
var registry: Object = Registry.new()
var flow: Object = TowerAscentFlowOwner.new()
var reward: Object = TowerRewardPickState.new()


func setup(owned: bool, muhon: int = 20) -> void:
	runtime.runtime_skill_levels = {"common_swiftness": 1, "common_bulk_up": 5, "common_training": 5}
	registry.instances = {
		"runtime_perk_state": runtime,
		"runtime_perk_catalog": catalog,
		"smasher_skill_config": SmasherSkillConfig.new(),
		"mythic_item_runtime": MythicRuntime.new(),
		TowerAscentUnlockFilter.STORE_KEY: UnlockStore.new(),
	}
	flow.set("_prepared", true)
	flow.set("_prepared_resolution_id", "dc1:reward")
	flow.set("_current_node_id", "dc1-node")
	flow.set("_map_seed", 731)
	flow.set("_active_owner", owner)
	flow.set("_active_registry", registry)
	flow.get("_run_state").begin("dc1-run", {"muhon": muhon})
	reward.set("_flow_owner", flow)
	reward.set("_runtime_state", runtime)
	reward.set("_registry", registry)
	reward.set("_owner", owner)
	reward.set("_catalog", catalog)
	reward.set("_upgrade_perk_id", "common_swiftness")
	if owned:
		acquire()


func acquire() -> Dictionary:
	return runtime.commit_perk_fusion(
		["common_bulk_up", "common_training"],
		{"outcome": "byproduct", "byproducts": ["dual_catalyst"]},
		catalog
	)


func balance() -> int:
	return int(flow.get_run_state_snapshot().get("muhon", -1))


func configure_training() -> Array:
	flow.set("_active", true)
	flow.set("_phase", 1)
	flow.set("_node_modal_kind", "training")
	flow.set("_prepared_resolution_id", "dc1:training")
	return flow.call("_build_training_actions")
