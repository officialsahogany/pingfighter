extends SceneTree

const PerfLoggerScript := preload("res://scripts/core/battle_perf_logger.gd")
const Lifecycle := preload("res://scripts/core/battle_scene_stage_intro_flow_lifecycle.gd")
const CommandoSkills := preload("res://scripts/characters/commando_skill_config.gd")
const Snapshot := preload("res://scripts/core/battle_perf_loadout_snapshot.gd")
const ItemRuntime := preload("res://scripts/items/mythic_item_runtime.gd")
const MythicItemCatalog := preload("res://scripts/items/mythic_item_catalog.gd")
const PerkRuntime := preload("res://scripts/characters/runtime_perk_state.gd")
const GuardianRuntime := preload("res://scripts/lingpet/lingpet_egg_runtime.gd")

class CountingLogger extends PerfLoggerScript:
	var lines: Array[String] = []
	func _emit_loadout_line(line: String) -> void:
		lines.append(line)

class Flow extends RefCounted:
	var _battle_initialized := true
	var _ball_spawn_intro_started := false

class Owner extends RefCounted:
	var selected_character_type := "smasher"
	var current_stage := 5
	var active_item_slots := [{"name": "grenade", "count": 2}]

class Items extends RefCounted:
	var inventory_items := [{"name": "speedboots", "equipped": true, "_equipped_slot": "feet"}, {"name": "gravitybelt", "equipped": false}]

class Perks extends RefCounted:
	var tower_spring_prayer_count := 3
	var item_perk_level_bonus := 2
	func build_unlock_save_snapshot() -> Dictionary:
		return {"version": 3, "runtime_skill_levels": {"common_swiftness": 6}, "physique_training": {"level": 2}, "tower_bag_expansion_count": 1}
	func get_perk_fusion_snapshot() -> Dictionary:
		return {"records": [{"id": "fixture_fusion", "level": 3}]}
	func get_effective_runtime_skill_levels() -> Dictionary:
		return {"common_swiftness": 8}

class Guardian extends RefCounted:
	var reads := 0
	func get_save_snapshot() -> Dictionary:
		reads += 1
		return {"pet_id": "maribo", "loadouts": {"maribo": {"active_skill_id": "solar_bolt", "active_skill_level": 3, "passive_skill_id": "fixture_passive", "passive_skill_level": 2}}}

class Skills extends RefCounted:
	var equipped_skills := ["drive", "power_smashing"]

class Registry extends RefCounted:
	var modules: Dictionary = {}
	var reads := 0
	func get_cached_instance(key: String) -> Object:
		reads += 1
		return modules.get(key)
	func get_instance(_key: String) -> Object:
		assert(false, "loadout entry must never construct an uncached module")
		return null


func _init() -> void:
	var logger := CountingLogger.new()
	logger.log_checked = true
	logger.log_enabled = true
	var guardian := Guardian.new()
	var registry := Registry.new()
	registry.modules = {"battle_perf_logger": logger, "mythic_item_runtime": Items.new(), "runtime_perk_state": Perks.new(), "lingpet_egg_runtime": guardian, "smasher_skill_config": Skills.new()}
	var owner := Owner.new()
	var flow := Flow.new()
	var lifecycle := Lifecycle.new()
	var getter := Callable(registry, "get_cached_instance")
	lifecycle.begin_ball_spawn_intro(flow, owner, registry, getter)
	for _iteration in range(1000):
		lifecycle.begin_ball_spawn_intro(flow, owner, registry, getter)
		logger.record_value_sample("physics.update_driver.flow_update", 3000)
		logger.record_value_sample("draw.scene.playfield", 2900)
		logger.remember_context({"current_stage": 5})
	if logger.lines.size() != 1:
		push_error("M1_ENTRY_SEAL_FAILED: expected one entry, emitted %d lines" % logger.lines.size())
		quit(1)
		return
	assert(guardian.reads == 1, "steady frames must not build a guardian snapshot")
	var snapshot: Dictionary = JSON.parse_string(logger.lines[0].trim_prefix("[BattlePerf-Loadout] "))
	assert(snapshot.complete and snapshot.character == "smasher" and snapshot.stage == 5)
	assert(snapshot.inventory_count == 2 and snapshot.inventory[0].equipped and not snapshot.inventory[1].equipped)
	assert(snapshot.active_slots[0].count == 2 and snapshot.perks.runtime_skill_levels.common_swiftness == 6)
	assert(snapshot.fusion.records[0].level == 3 and snapshot.guardian.loadouts.maribo.active_skill_level == 3)
	assert(snapshot.growth.tower_spring_prayer_count == 3 and snapshot.perks.tower_bag_expansion_count == 1)
	# Re-enter the same stage: a stage-number-only latch would silently miss it.
	flow._ball_spawn_intro_started = false
	lifecycle.begin_ball_spawn_intro(flow, owner, registry, getter)
	assert(logger.lines.size() == 2 and logger.last_loadout_snapshot.entry_sequence == 2)
	# LOG OFF: not even a registry read from the snapshot logger.
	logger.log_enabled = false
	var before_reads := registry.reads
	logger.log_battle_entry_loadout(owner, registry)
	assert(registry.reads == before_reads and logger.lines.size() == 2)
	# Missing owners must be explicit rather than a fabricated empty loadout.
	registry.modules.erase("lingpet_egg_runtime")
	logger.log_enabled = true
	logger.log_battle_entry_loadout(owner, registry)
	assert(not logger.last_loadout_snapshot.complete)
	assert(logger.last_loadout_snapshot.missing_owners.has("lingpet_egg_runtime"))
	# Soldier uses the production Commando accessor, not an equipped_skills
	# property (which that owner deliberately does not expose).
	registry.modules["lingpet_egg_runtime"] = guardian
	registry.modules["commando_skill_config"] = CommandoSkills.new()
	owner.selected_character_type = "soldier"
	logger.log_battle_entry_loadout(owner, registry)
	assert(logger.last_loadout_snapshot.complete)
	assert(logger.last_loadout_snapshot.equipped_player_skills == registry.modules["commando_skill_config"].get_equipped_skills())
	_check_d2_runtime_state()
	print("battle_perf_loadout_entry_smoke: ok (one entry / repeat / same-stage reentry / disabled / missing-owner)")
	quit(0)


func _check_d2_runtime_state() -> void:
	# Real production state/catalog/projection owners, not JSON fixture summaries.
	var items := ItemRuntime.new()
	# Direct construction skips the production helper-prewarm injection.
	# Install the same catalog owner before creating the inventory fixtures.
	items.catalog = MythicItemCatalog.new()
	var perks := PerkRuntime.new()
	var guardian := GuardianRuntime.new()
	var owner := Owner.new()
	var registry := Registry.new()
	registry.modules = {"mythic_item_runtime": items, "runtime_perk_state": perks,
		"lingpet_egg_runtime": guardian, "smasher_skill_config": Skills.new()}
	var mythic: Dictionary = items.catalog.build_item_by_name("megingjord")
	mythic["_equipped_slot"] = "belt"
	mythic["equipped"] = false  # Slot-only equipment is a production-supported state.
	var spare: Dictionary = items.catalog.build_item_by_name("sacred_laurel")
	spare["equipped"] = false
	spare["_equipped_slot"] = ""
	items.inventory_items = [mythic, spare, items.catalog.build_item_by_name("speedboots"), items.catalog.build_item_by_name("soul_burst")]
	perks.runtime_skill_levels = {"common_swiftness": 5}
	perks.item_perk_level_bonus = 2
	guardian._state = GuardianRuntime.STATE_COMPANION
	guardian._pet_id = "maribo"
	guardian._current_profile.set_pet_id("maribo")
	guardian._loadout_state.set_pet_loadout(null, "maribo", "maribo_hydro_sphere", "lingpet_ring_dash", 3, 2)
	guardian._current_profile.set_loadout_from_data(guardian._loadout_state.get_loadout("maribo"))
	guardian._guardian_run_state.set_duration_pool_for_tests(100.0, 100.0)
	var snapshot := Snapshot.build(owner, registry, 7)
	assert(snapshot.equipped_mythic_ids == ["megingjord"])
	assert(snapshot.owned_passive_ids == ["soul_burst", "speedboots"])
	assert(snapshot.effective_perk_levels.common_swiftness == 7, "raw Lv5 must not replace effective Lv7")
	assert(snapshot.guardian_summary.id == "maribo")
	assert(snapshot.guardian_summary.skills[0].id == "maribo_hydro_sphere")
	assert(snapshot.guardian_summary.skills[0].level == 3)
	assert(snapshot.guardian_summary.skills[1].level == 2)
	# Reverse the loadout in place: a cached previous summary must not survive.
	items.inventory_items.clear()
	perks.item_perk_level_bonus = 0
	guardian._state = GuardianRuntime.STATE_NONE
	var empty := Snapshot.build(owner, registry, 8)
	assert(empty.equipped_mythic_ids.is_empty() and empty.owned_passive_ids.is_empty())
	assert(empty.guardian_summary.id == "" and empty.guardian_summary.skills.is_empty())
	assert(empty.effective_perk_levels.common_swiftness == 5)
	assert(snapshot.equipped_mythic_ids == ["megingjord"], "previous receipt must stay detached")
