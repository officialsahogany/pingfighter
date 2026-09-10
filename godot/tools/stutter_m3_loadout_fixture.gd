extends RefCounted

const Counts := preload("res://scripts/core/battle_perf_guardian_counters.gd")
const Snapshot := preload("res://scripts/core/battle_perf_loadout_snapshot.gd")
const PREFIX := "[BattlePerf-Loadout] "

var arm := ""
var guardian: Object = null
var expected_pet_id := ""
var source: Dictionary = {}
var result: Dictionary = {}
var _installed := false
var _field_spawn: Object = null
var _spawn_scheduler: Object = null


func install(scene: Object, registry: Object, selected_arm: String, log_path: String, expected_row_sha256: String) -> bool:
	if _installed or selected_arm not in ["O", "G", "I", "GI"]:
		return _fail("invalid arm or repeated injection")
	_installed = true
	arm = selected_arm
	var file := FileAccess.open(log_path, FileAccess.READ)
	if file == null:
		return _fail("canonical log cannot be opened")
	var last_row := ""
	var source_line := 0
	var line_number := 0
	while not file.eof_reached():
		var line := file.get_line()
		line_number += 1
		if line.begins_with(PREFIX):
			last_row = line
			source_line = line_number
	file.close()
	if last_row.is_empty() or last_row.sha256_text() != expected_row_sha256.to_lower():
		return _fail("canonical last row differs from preregistered raw row")
	var parsed: Variant = JSON.parse_string(last_row.trim_prefix(PREFIX))
	if not parsed is Dictionary:
		return _fail("invalid canonical JSON")
	source = parsed
	if int(source.get("stage", 0)) != 7 or not bool(source.get("complete", false)) or str(source.get("character", "")) != str(scene.get("selected_character_type")):
		return _fail("canonical stage, completeness or character mismatch")
	result = {"arm": arm, "source_log": log_path, "source_line": source_line,
		"source_row_sha256": last_row.sha256_text(), "injection_count": 1,
		"production_grants": [], "overrides": [], "not_reproduced": [],
		"baseline": Snapshot.build(scene, registry, 0)}
	guardian = registry.get_cached_instance("lingpet_egg_runtime")
	if guardian == null or bool(guardian.is_companion_active()):
		return _fail("guardian owner missing or default control already summoned")
	if not (scene.get("active_item_slots") as Array).is_empty():
		return _fail("default active item control is not empty")
	var active_owner: Object = registry.get_cached_instance("active_item_runtime")
	_field_spawn = active_owner.get("field_spawn_controller") if active_owner != null else null
	if _field_spawn == null:
		return _fail("production field spawn owner missing")
	# One common entry-only setup keeps natural pickups from changing the two
	# assigned factors. The normal scheduler and slot update loops still run.
	_field_spawn.reset()
	_spawn_scheduler = _field_spawn.get("spawn_scheduler")
	var setup_now := Time.get_ticks_msec()
	_spawn_scheduler.shift_runtime_perk_modal_time(setup_now, setup_now + 300_000)
	result["field_spawn_anchor_msec"] = int(_spawn_scheduler.get("last_item_spawn_msec"))
	result["field_spawn_budget_before"] = _spawn_scheduler.get_regular_spawn_budget_state()
	result.overrides.append({"field": "natural_active_item_field_spawn", "fixture": "deferred beyond measurement", "route": "field_spawn.reset -> spawn_scheduler.shift_runtime_perk_modal_time", "shift_msec": 300_000, "reason": "common one-time setup prevents natural pickup from changing the assigned slot factor"})
	if arm in ["G", "GI"]:
		var saved: Dictionary = source.get("guardian", {})
		expected_pet_id = str(saved.get("active_pet_id", ""))
		var loadouts: Dictionary = saved.get("lingpet_loadouts", {})
		var loadout: Dictionary = loadouts.get(expected_pet_id, {})
		if expected_pet_id.is_empty() or loadout.is_empty():
			return _fail("canonical guardian or its skill loadout missing")
		# Restore run-owned enhancement/hatch/collection data through the same
		# save API used by production. Activation still goes through acquisition,
		# including position setup, loadout reconcile, skills and owner sync.
		var restored: Dictionary = guardian.restore_save_snapshot(saved, scene, registry)
		result["guardian_restore"] = restored
		if not bool(restored.get("restored", false)):
			return _fail("production guardian run-state restore rejected")
		if not bool(guardian.call("_grant_and_activate_pet", expected_pet_id, scene, false,
			str(loadout.get("active_skill_id", "")), str(loadout.get("passive_skill_id", "")), registry,
			int(loadout.get("active_skill_level", 0)), int(loadout.get("passive_skill_level", 0)),
			str(loadout.get("second_active_skill_id", "")), str(loadout.get("second_passive_skill_id", "")),
			int(loadout.get("second_active_skill_level", 0)), int(loadout.get("second_passive_skill_level", 0)), false)):
			return _fail("production guardian grant rejected")
		result.production_grants.append("lingpet_egg_runtime.restore_save_snapshot -> _grant_and_activate_pet(preserve_debug_loadout=false)")
		# A single production vitality grant sustains the requested 120 s summon.
		# No per-frame refill, respawn, timer pause or fabricated cost is installed.
		var run_state: Object = guardian.get("_guardian_run_state")
		var vitality: Dictionary = run_state.apply_tower_spring_offer_vitality(200.0)
		if not bool(vitality.get("accepted", false)):
			return _fail("production vitality grant rejected")
		result.overrides.append({"field": "guardian.guardian_stowed", "source": saved.get("guardian_stowed"), "fixture": false, "reason": "explicit continuously summoned arm"})
		result.overrides.append({"field": "guardian.guardian_run_state.duration_pool/max", "source_current": saved.get("guardian_run_state", {}).get("duration_pool"), "source_max": saved.get("guardian_run_state", {}).get("duration_pool_max"), "fixture": 200.0, "route": "apply_tower_spring_offer_vitality", "reason": "single pre-entry grant; maintain ordinary duration update path for 120 seconds"})
		result.not_reproduced.append("guardian movement/egg/transient timing: production acquisition initializes a fresh companion")
		if not bool(guardian.is_companion_active(expected_pet_id)):
			return _fail("guardian grant did not summon actual companion")
	if arm in ["I", "GI"]:
		var active: Object = registry.get_cached_instance("active_item_runtime")
		var slots: Array = source.get("active_slots", [])
		if active == null or slots.size() != 3:
			return _fail("active item owner or canonical three slots missing")
		for slot: Dictionary in slots:
			for _copy in range(int(slot.get("count", 1))):
				if not bool(active.grant_item_to_slot(str(slot.get("id", "")), scene, registry, false)):
					return _fail("production item grant rejected")
		result.production_grants.append("active_item_runtime.grant_item_to_slot -> active_item_slot_controller.append_item_data")
		var actual: Array = Snapshot.build(scene, registry, 0).get("active_slots", [])
		result["applied_active_slots"] = actual
		if not same_source_value(actual, slots):
			return _fail("production item slots differ from canonical slots")
	# These are outside the guardian/three-slot factorial and remain the same
	# current default in every arm. Explicitly retain this reproduction boundary.
	for field in ["perks", "fusion", "growth", "equipped_player_skills"]:
		if not same_source_value(source.get(field), result.baseline.get(field)):
			result.not_reproduced.append(field + ": current default background held constant in all four arms")
	result["applied"] = Snapshot.build(scene, registry, 0)
	if not expected_pet_id.is_empty():
		var expected_loadout: Dictionary = source.guardian.lingpet_loadouts[expected_pet_id]
		var applied_loadouts: Dictionary = result.applied.guardian.get("lingpet_loadouts", {})
		if not same_source_value(applied_loadouts.get(expected_pet_id, {}), expected_loadout):
			return _fail("production guardian skill loadout differs from canonical row")
	result["snapshot_differences"] = []
	_collect_differences(source, result.applied, "", result.snapshot_differences)
	result["ok"] = true
	return true


func begin_observation() -> void:
	Counts.arm(expected_pet_id)


func finish(scene: Object, registry: Object) -> bool:
	result["observation"] = Counts.snapshot()
	result["final"] = Snapshot.build(scene, registry, 0)
	result["slots_unchanged"] = same_source_value(result.applied.active_slots, result.final.active_slots)
	result["field_spawn_budget_after"] = _spawn_scheduler.get_regular_spawn_budget_state()
	result["natural_spawn_deferred_verified"] = (
		int(_spawn_scheduler.get("last_item_spawn_msec")) == int(result.field_spawn_anchor_msec)
		and Time.get_ticks_msec() < int(result.field_spawn_anchor_msec)
		and result.field_spawn_budget_before == result.field_spawn_budget_after
		and (_field_spawn.get_spawned_items() as Array).is_empty()
		and (_field_spawn.get_pending_spawn_items() as Array).is_empty()
		and (_field_spawn.get_item_spawn_portals() as Array).is_empty()
	)
	var actual_active: bool = bool(guardian.is_companion_active(expected_pet_id))
	var okay := Counts.update_calls > 0 and Counts.wrong_pet_calls == 0
	if expected_pet_id.is_empty():
		okay = okay and not actual_active and Counts.summoned_calls == 0
	else:
		okay = okay and actual_active and Counts.summoned_calls == Counts.update_calls and Counts.visible_calls == Counts.update_calls
	result["continuous_summon_verified"] = okay
	return okay and bool(result.slots_unchanged) and bool(result.natural_spawn_deferred_verified)


func _fail(message: String) -> bool:
	result["ok"] = false
	result["error"] = message
	return false


# Complete field-level reproduction boundary, serialized only at entry.
func _collect_differences(expected: Variant, actual: Variant, path: String, output: Array) -> void:
	if expected is Dictionary and actual is Dictionary:
		for key: Variant in expected.keys():
			var field := str(key) if path.is_empty() else path + "." + str(key)
			_collect_differences(expected[key], actual.get(key), field, output)
	elif not same_source_value(expected, actual):
		output.append({"field": path, "source": expected, "applied": actual})


# JSON numbers are FLOAT; production snapshots also contain INT. Containers
# compare those types strictly even when scalar 1 == 1.0. Preserve every key,
# array order and exact value, allowing only equivalent numeric representation.
static func same_source_value(expected: Variant, actual: Variant) -> bool:
	if expected is Dictionary and actual is Dictionary:
		if expected.size() != actual.size():
			return false
		for key: Variant in expected:
			if not actual.has(key) or not same_source_value(expected[key], actual[key]):
				return false
		return true
	if expected is Array and actual is Array:
		if expected.size() != actual.size():
			return false
		for index in range(expected.size()):
			if not same_source_value(expected[index], actual[index]):
				return false
		return true
	if typeof(expected) in [TYPE_INT, TYPE_FLOAT] and typeof(actual) in [TYPE_INT, TYPE_FLOAT]:
		return expected == actual
	return typeof(expected) == typeof(actual) and expected == actual
