extends "res://tests/lingpet_egg_runtime_smoke.gd"

# Diagnostic production-owner profile. Formal performance acceptance still uses
# the unchanged S7 D/GI wrapper and is opened only by the control tower.
class M4Logger:
	extends RefCounted
	var totals: Dictionary = {}
	var counts: Dictionary = {}
	func begin_sample() -> int:
		return Time.get_ticks_usec()
	func finish_sample(label: String, started: int) -> void:
		var elapsed := Time.get_ticks_usec() - started
		totals[label] = int(totals.get(label, 0)) + elapsed
		counts[label] = int(counts.get(label, 0)) + 1
	func record_counter_sample(_label: String, _value: float) -> void:
		pass


func _init() -> void:
	call_deferred("_run_m4_profile")


func _run_m4_profile() -> void:
	_expect(OS.get_environment("STUTTER_M4_PROFILE") == "1", "diagnostic sublabels must be explicitly enabled")
	var source_file := FileAccess.open("D:/tmp/live_play_20260910_loadout/run5_s7.log", FileAccess.READ)
	_expect(source_file != null, "canonical M3 source log must be available")
	if not _failures.is_empty():
		quit(1)
		return
	var source: Dictionary = {}
	var source_hash := ""
	while not source_file.eof_reached():
		var line := source_file.get_line()
		if line.begins_with("[BattlePerf-Loadout] "):
			source_hash = line.sha256_text()
			source = JSON.parse_string(line.trim_prefix("[BattlePerf-Loadout] ")) as Dictionary
	source_file.close()
	_expect(source_hash == "948f3105b23ceaa356a84d7d6a5b325e58d5d5a17631d0d734cc1f74432cacd8", "fixed M3 canonical source row")
	if not _failures.is_empty():
		quit(1)
		return
	var saved: Dictionary = source.guardian
	var loadout: Dictionary = saved.lingpet_loadouts[saved.active_pet_id]
	var legs: Array = []
	for leg in range(3):
		seed(17041)
		var owner := FakeOwner.new()
		owner.ai_mode = "champion league"
		owner.current_stage = 7
		var logger := M4Logger.new()
		var registry := FakeRegistry.new({"battle_perf_logger": logger})
		var runtime: Object = LingpetEggRuntime.new()
		_seed_m4_rngs(runtime, "guardian", {})
		var restored: Dictionary = runtime.restore_save_snapshot(saved, owner, registry)
		_expect(bool(restored.get("restored", false)), "M3 source guardian restore")
		_expect(bool(runtime.call("_grant_and_activate_pet", str(saved.active_pet_id), owner, false,
			str(loadout.active_skill_id), str(loadout.passive_skill_id), registry,
			int(loadout.active_skill_level), int(loadout.passive_skill_level),
			str(loadout.get("second_active_skill_id", "")), str(loadout.get("second_passive_skill_id", "")),
			int(loadout.get("second_active_skill_level", 0)), int(loadout.get("second_passive_skill_level", 0)), false)), "M3 production grant")
		runtime.get("_guardian_run_state").apply_tower_spring_offer_vitality(200.0)
		for tick in range(100):
			runtime.update(1.0 / 72.0, owner, registry)
		logger.totals.clear()
		logger.counts.clear()
		var update_usec := 0
		for tick in range(720):
			owner.player_pos.x = 200.0 + float(tick % 240)
			var started := Time.get_ticks_usec()
			runtime.update(1.0 / 72.0, owner, registry)
			update_usec += Time.get_ticks_usec() - started
		var row := {"leg": leg + 1, "ticks": 720, "update_ms": float(update_usec) / 720000.0, "labels_ms": {}}
		for label in logger.totals:
			row.labels_ms[label] = float(logger.totals[label]) / float(logger.counts[label]) / 1000.0
		legs.append(row)
		runtime.reset_round({"owner": owner, "registry": registry})
	print("M4_PROFILE_JSON " + JSON.stringify({"purpose": "headless_owner_diagnostic_only", "optimized": preload("res://scripts/lingpet/lingpet_cost_policy.gd").optimized, "legs": legs}))
	print("stutter_m4_guardian_profile: failures=%d" % _failures.size())
	if _failures.is_empty():
		print("stutter_m4_guardian_profile: ok")
	quit(0 if _failures.is_empty() else 1)


func _seed_m4_rngs(value: Object, path: String, seen: Dictionary) -> void:
	if value == null or value is Script or value is Resource or seen.has(value.get_instance_id()):
		return
	seen[value.get_instance_id()] = true
	if value is RandomNumberGenerator:
		(value as RandomNumberGenerator).seed = absi(path.hash())
		return
	for property in value.get_property_list():
		if int(property.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE == 0:
			continue
		var child: Variant = value.get(property.name)
		if child is Object:
			_seed_m4_rngs(child, path + "." + str(property.name), seen)
