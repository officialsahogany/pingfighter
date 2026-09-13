extends "res://tools/stutter_m7_viper_live_probe.gd"

# Reuse the established production input driver and shutdown/save contract.
# Every extra sample uses retained child references across normal logger flushes.
const HUD_LABELS := ["draw.scene.pillar_scene", "stage1.pillar.total", "draw.pillar.retained.total", "draw.pillar.retained.submit", "draw.pillar.retained.submit.producer", "draw.pillar.retained.static_redraw_frames", "draw.pillar.retained.inline_frames"]
var character := OS.get_environment("D1_CHARACTER")
var hud_rows := PackedInt64Array()
var hud_refs: Array[Dictionary] = []
var hud_last: Array[int] = []
var hud_count: Array[int] = []
var hud_windows := PackedInt64Array()
var probe_score: Object
var probe_ember: Object
var probe_tower: Object
var probe_ember_run: Object
var rearm_count := 0

func _entry_fixture() -> Dictionary:
	return {"map_seed": 549586487, "variant": "podo"}

func _start_initial_battle(_entry: Object) -> int:
	return change_scene_to_file("res://scenes/main.tscn")

func _run() -> void:
	if not output.contains("d1_rev6_") or not OS.get_user_data_dir().replace("\\", "/").begins_with(OS.get_environment("APPDATA").replace("\\", "/") + "/"):
		push_error("M7 isolated wrapper required")
		quit(1)
		return
	var duration := OS.get_environment("STUTTER_M7_SECONDS")
	if duration.is_valid_float(): seconds = clampf(duration.to_float(), 10.0, 300.0)
	rows.resize(CAPACITY * 12)
	hud_rows.resize(CAPACITY * HUD_LABELS.size() * 2)
	hud_windows.resize(CAPACITY)
	for _label in HUD_LABELS:
		hud_refs.append({})
		hud_last.append(0)
		hud_count.append(0)
	Engine.max_fps = 72
	Engine.physics_ticks_per_second = 72
	var entry_fixture := _entry_fixture()
	result["entry_fixture"] = entry_fixture
	seed(int(entry_fixture.map_seed))
	var selection: Node = root.get_node("GameSelectionState")
	selection.set_character({"id": character, "runtime_id": character, "name": character})
	selection.set_league_mode("champion")
	selection.request_tower_start_card_entry()
	selection.debug_set_tower_map_seed(int(entry_fixture.map_seed))
	selection.set_stage(1, str(entry_fixture.variant), true, str(entry_fixture.variant))
	selection.request_skip_battle_logo_once()
	var entry_script: Script = load("res://scripts/ui/battle_entry_background_prewarm.gd")
	var entry: Object = entry_script.new()
	entry.update(character, 1)
	entry.update_for_confirmed_loading(character, 1)
	var boot_started := Time.get_ticks_usec()
	if await _start_initial_battle(entry) != OK:
		await _finish("scene_load_failed")
		return
	while Time.get_ticks_usec() - boot_started < 600000000:
		await process_frame
		scene = current_scene
		if scene != null:
			var boot_registry: Object = scene.get("gameplay_modules")
			if boot_registry != null:
				var cards: Object = boot_registry.get_cached_instance("tower_start_card_state")
				if cards != null and cards.is_active(): cards.select_slot(0, false)
		if scene != null and scene.has_method("_is_mobile_touch_scene_ready") and bool(scene.call("_is_mobile_touch_scene_ready")): break
	if scene == null or not bool(scene.call("_is_mobile_touch_scene_ready")):
		await _finish("boot_timeout")
		return
	registry = scene.get("gameplay_modules")
	result["display_seal"] = await preload("res://tools/stutter_m1_display_profile.gd").apply(self, scene)
	if not bool(result.display_seal.ok):
		await _finish("display_mismatch")
		return
	logger = registry.get_instance("battle_perf_logger")
	round_state = registry.get_instance("round_flow_state")
	modal = registry.get_instance("battle_scene_modal_gate_controller")
	probe_score = registry.get_instance("match_score_state")
	probe_ember = registry.get_instance("ember_run_life_state")
	probe_tower = registry.get_instance("tower_ascent_flow_owner")
	probe_ember_run = probe_tower.get_ember_run_state()
	# A direct main.tscn diagnostic entry does not traverse the loading scene's
	# checkpoint-owner preparation. Use that production entry hook before play.
	var tower: Object = registry.get_instance("tower_ascent_flow_owner")
	result["checkpoint_owners_prepared"] = tower.combat_checkpoint_gate.prepare_owners(scene, registry)
	if not bool(result["checkpoint_owners_prepared"]):
		await _finish("checkpoint_owner_preparation_failed")
		return
	if not _install_loadout():
		await _finish("loadout_rejected")
		return
	preload("res://scripts/core/battle_perf_guardian_counters.gd").arm("orosha")
	result["loadout_start"] = Loadout.build(scene, registry, 1)
	result["baseline"] = OS.get_environment("STUTTER_M7_BASELINE")
	result["profile"] = OS.get_environment("STUTTER_M7_PROFILE")
	result["display"] = {"size": str(DisplayServer.window_get_size()), "mode": DisplayServer.window_get_mode(), "vsync": DisplayServer.window_get_vsync_mode(), "max_fps": Engine.max_fps, "physics_hz": Engine.physics_ticks_per_second, "renderer": RenderingServer.get_current_rendering_method(), "driver": RenderingServer.get_current_rendering_driver_name()}
	result["boot_usec"] = Time.get_ticks_usec() - boot_started
	result["fixture"] = "D1 S1 production input/loadout; run12 Orosha restore; mythic/active grants; natural spawns; established F repeated-serve score rearm only after durable release"
	monitor = Monitor.new()
	monitor.process_priority = 100
	monitor.callback = Callable(self, "_tick")
	root.add_child(monitor)
	started = Time.get_ticks_usec()
	var combat_deadline := started + 300000000
	while not (previous_active and diff_count[1] > 0 and diff_count[2] > 0) and Time.get_ticks_usec() < combat_deadline:
		await process_frame
	if Time.get_ticks_usec() >= combat_deadline:
		await _finish("first_combat_timeout")
		return
	started = Time.get_ticks_usec()
	while Time.get_ticks_usec() - started < 1000000:
		await process_frame
	await RenderingServer.frame_post_draw
	var capture := root.get_texture().get_image()
	result["capture_error"] = capture.save_png(output.path_join("warmup.png"))
	result["capture_size"] = str(capture.get_size())
	result["capture_active_combat"] = previous_active and diff_count[1] > 0 and diff_count[2] > 0
	# Capture readback is outside the measurement; drain another second.
	var drain_until := Time.get_ticks_usec() + 1000000
	while Time.get_ticks_usec() < drain_until: await process_frame
	started = Time.get_ticks_usec()
	measured = true
	result["measurement_begin_unix"] = Time.get_unix_time_from_system()
	print("D1_MEASURE_BEGIN baseline=", result["baseline"], " seconds=", seconds)
	while Time.get_ticks_usec() - started < int(seconds * 1000000.0) and row_count < CAPACITY and current_scene == scene:
		await process_frame
	measured = false
	result["measurement_end_unix"] = Time.get_unix_time_from_system()
	await _finish("complete" if current_scene == scene and row_count < CAPACITY else "scene_changed_or_capacity")

func _install_loadout() -> bool:
	var fixture: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("D1_LOADOUT")))
	result["loadout_source"] = fixture
	var saved: Dictionary = fixture.snapshot.guardian
	var guardian: Object = registry.get_instance("lingpet_egg_runtime")
	result["guardian_restore"] = guardian.restore_save_snapshot(saved, scene, registry)
	var pet := str(saved.active_pet_id)
	var skills: Dictionary = saved.lingpet_loadouts[pet]
	if not bool(result.guardian_restore.get("restored", false)): return false
	if not bool(guardian.call("_grant_and_activate_pet", pet, scene, false,
		str(skills.active_skill_id), str(skills.passive_skill_id), registry,
		int(skills.active_skill_level), int(skills.passive_skill_level),
		str(skills.second_active_skill_id), str(skills.second_passive_skill_id),
		int(skills.second_active_skill_level), int(skills.second_passive_skill_level), false)): return false
	var run_state: Object = guardian.get("_guardian_run_state")
	result["vitality_grant"] = run_state.apply_tower_spring_offer_vitality(200.0)
	var items: Object = registry.get_instance("mythic_item_runtime")
	result["mythic_grants"] = {}
	for item in ["megingjord", "hermes_shoes", "sacred_laurel"]:
		result.mythic_grants[item] = items.equip_item(item, scene, registry, {}, false)
		if not bool(result.mythic_grants[item]): return false
	var active: Object = registry.get_instance("active_item_runtime")
	for item in ["long_boost", "trampoline", "regeneration_potion"]:
		if not bool(active.grant_item_to_slot(item, scene, registry, false)): return false
	var config: Object = registry.get_instance(character + "_skill_config")
	if character == "viper":
		var perks: Object = registry.get_instance("runtime_perk_state")
		result["perk_restore"] = perks.apply_unlock_save_snapshot({"runtime_skill_levels": {"unlock_nerve_strike": 1}}, scene, registry)
		result["skill_restore"] = config.restore_save_snapshot({"equipped_skills": ["shadow_step", "marshal_kick", "blade_rush", "nerve_strike"]})
	result["guardian_active"] = guardian.is_companion_active(pet)
	var applied := Loadout.build(scene, registry, 1)
	return bool(result.guardian_active) and applied.equipped_mythic_ids.size() == 3 and applied.active_slots.size() == 3

func _tick(delta: float) -> void:
	if finished or scene == null or current_scene != scene:
		return
	var before := row_count
	super._tick(delta)
	if bool(round_state.is_waiting_for_serve()) and preload("res://tools/stutter_f_ember_rules_fixture.gd").checkpoint_can_advance(probe_tower.combat_checkpoint_gate) and preload("res://tools/stutter_f_ember_rules_fixture.gd").should_rearm(probe_score):
		preload("res://tools/stutter_f_ember_rules_fixture.gd").rearm(probe_score, probe_ember, probe_ember_run)
		rearm_count += 1
	for index in range(HUD_LABELS.size()):
		var counter := index >= 5
		var total_key := "total" if counter else "total_usec"
		var old: Dictionary = hud_refs[index]
		var count := int(old.get("count", 0)) - hud_count[index]
		var total := int(old.get(total_key, 0)) - hud_last[index]
		var current: Dictionary = (logger.counters if counter else logger.samples).get(HUD_LABELS[index], {}) if logger != null else {}
		if index == 0 and row_count > before:
			hud_windows[before] = int(logger._content_window) + (0 if not is_same(old, current) else 1)
		if not is_same(old, current):
			count += int(current.get("count", 0))
			total += int(current.get(total_key, 0))
			hud_refs[index] = current
		hud_count[index] = int(current.get("count", 0))
		hud_last[index] = int(current.get(total_key, 0))
		if row_count > before:
			var at := before * HUD_LABELS.size() * 2 + index * 2
			hud_rows[at] = count
			hud_rows[at + 1] = total

func _finish(reason: String) -> void:
	var file := FileAccess.open(output.path_join("hud_frames.tsv"), FileAccess.WRITE)
	var header := PackedStringArray()
	for label in HUD_LABELS:
		header.append(label + ".n")
		header.append(label + ".total")
	header.append("window")
	file.store_line("\t".join(header))
	for row in range(row_count):
		var values := PackedStringArray()
		for column in range(HUD_LABELS.size() * 2):
			values.append(str(hud_rows[row * HUD_LABELS.size() * 2 + column]))
		values.append(str(hud_windows[row]))
		file.store_line("\t".join(values))
	file.close()
	result["score_rearms"] = rearm_count
	probe_score = null
	probe_ember = null
	probe_tower = null
	probe_ember_run = null
	await super._finish(reason)
