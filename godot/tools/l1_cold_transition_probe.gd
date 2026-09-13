extends "res://tools/d1_pillar_live_probe.gd"

# Fresh-process first S2/S3 entries with the exact live loadout.
# The entry frame gate includes loading finish and the first combat render.
const ProjectResources := preload("res://scripts/resources/project_resource_loader.gd")
var _transition_rows: Array[Dictionary] = []
var _in_transitions := false
var _entry_counts: Dictionary = {}
var _owner_refs: Dictionary = {}
var _owner_last: Dictionary = {}
var _owner_frame: Dictionary = {}
const OWNER_LABELS := [
	"process.frame.stage_transition_loading.step.4",
	"process.frame.stage_transition_loading.step.5",
	"process.frame.stage_transition_loading.step.6",
	"process.frame.stage_transition_loading.step.9",
]


func _is_owner_label(label: String) -> bool:
	return label.begins_with("process.frame.stage_transition_loading.") or label.begins_with("process.frame.stage_runtime_prewarm.")


func _entry_fixture() -> Dictionary:
	return {"map_seed": 133669520, "variant": "gaksi", "source": "20260913_000716 floor1_identity"}


func _start_initial_battle(entry: Object) -> int:
	# Use the same entry owner as character confirmation and saved-run resume.
	# The direct D1 scene switch omitted its retained script worker.
	var transition: Script = load("res://scripts/core/battle_scene_entry_transition.gd")
	transition.start(character, 1, self)
	var packed: PackedScene = await transition.prepare(root, "res://scenes/main.tscn", character, 1)
	entry.clear_runtime_state()
	result["production_entry_owner"] = "battle_scene_entry_transition.start/prepare/commit"
	return transition.commit(self, packed)


func _quit_after_probe(exit_code: int) -> void:
	# Shutdown incident has its own retained off08/native reproduction. This
	# transition-only probe uses the standard M7 deferred scene-release path.
	super._quit_after_probe(exit_code)


func _release_probe_scene() -> void:
	await super._release_probe_scene()


func _on_production_scene_released() -> void:
	var stages := {"scene_released": _native_requests_snapshot()}
	for _frame in range(3):
		await process_frame
	stages["after_three_frames"] = _native_requests_snapshot()
	var file := FileAccess.open(output.path_join("shutdown_requests.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(stages, "\t"))
	file.close()
	print("L1_PRODUCTION_SHUTDOWN_REQUESTS ", JSON.stringify(stages))


func _install_loadout() -> bool:
	var fixture: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("D1_LOADOUT")))
	var saved: Dictionary = fixture.snapshot
	result["loadout_source"] = fixture
	if str(saved.character) != character or not bool(saved.get("complete", false)):
		return false
	# This exact run has no guardian/passive/mythic. Reject unsupported fixtures
	# instead of silently reducing a real loadout to a lighter synthetic one.
	if not str(saved.guardian.get("active_pet_id", "")).is_empty() or not saved.get("owned_passive_ids", []).is_empty() or not saved.get("equipped_mythic_ids", []).is_empty():
		return false
	var perks: Object = registry.get_instance("runtime_perk_state")
	result["perk_restore"] = perks.apply_unlock_save_snapshot(saved.perks, scene, registry)
	var config: Object = registry.get_instance(character + "_skill_config")
	result["skill_restore"] = config.restore_save_snapshot({"equipped_skills": saved.equipped_player_skills})
	var active: Object = registry.get_instance("active_item_runtime")
	for slot: Dictionary in saved.active_slots:
		for _index in range(int(slot.get("count", 1))):
			if not active.grant_item_to_slot(str(slot.id), scene, registry, false):
				return false
	# Freeze presentation RNG only; authoritative gameplay RNG is untouched.
	var audio_owner: Object = registry.get_cached_instance("game_audio")
	if audio_owner != null:
		var bgm: Object = audio_owner.get("stage_bgm_playback_controller")
		var bgm_rng := RandomNumberGenerator.new()
		bgm_rng.seed = 9032026
		bgm.set_battle_bgm_rng(bgm_rng)
		bgm.set_battle_bgm_rng_ready(true)
	var applied: Dictionary = Loadout.build(scene, registry, 1)
	result["l1_loadout_applied"] = applied
	for key in ["growth", "inventory", "effective_perk_levels"]:
		if not _same_value(applied.get(key), saved.get(key)):
			return false
	var saved_fusion: Dictionary = saved.fusion.duplicate(true)
	# The base commit predates this optional flag. False has the same inactive
	# behavior as absence; an enabled flag remains an unsupported fixture.
	if not applied.fusion.has("next_fusion_dual_catalyst") and not bool(saved_fusion.get("next_fusion_dual_catalyst", false)):
		saved_fusion.erase("next_fusion_dual_catalyst")
	if not _same_value(applied.fusion, saved_fusion):
		return false
	return _same_value(applied.equipped_player_skills, saved.equipped_player_skills) and _same_value(applied.active_slots, saved.active_slots) and _same_value(applied.perks.runtime_skill_levels, saved.perks.runtime_skill_levels)


func _same_value(left: Variant, right: Variant) -> bool:
	# JSON parses integral numbers as float; runtime snapshots retain int.
	if (left is int or left is float) and (right is int or right is float):
		return float(left) == float(right)
	if left is Dictionary and right is Dictionary:
		if left.size() != right.size(): return false
		for key: Variant in left:
			if not right.has(key) or not _same_value(left[key], right[key]): return false
		return true
	if left is Array and right is Array:
		if left.size() != right.size(): return false
		for index in range(left.size()):
			if not _same_value(left[index], right[index]): return false
		return true
	return left == right


func _tick(delta: float) -> void:
	super._tick(delta)
	if not _in_transitions or logger == null:
		return
	_owner_frame = {}
	var labels: Dictionary = {}
	for label: String in _owner_refs:
		labels[label] = true
	for label: String in logger.samples:
		if _is_owner_label(label):
			labels[label] = true
	for label: String in labels:
		var old: Dictionary = _owner_refs.get(label, {})
		var last: Dictionary = _owner_last.get(label, {})
		var count := int(old.get("count", 0)) - int(last.get("count", 0))
		var total := int(old.get("total_usec", 0)) - int(last.get("total_usec", 0))
		var current: Dictionary = logger.samples.get(label, {})
		if not is_same(old, current):
			count += int(current.get("count", 0))
			total += int(current.get("total_usec", 0))
			_owner_refs[label] = current
		_owner_last[label] = {"count": current.get("count", 0), "total_usec": current.get("total_usec", 0)}
		if count > 0:
			_owner_frame[label] = {"count": count, "total_usec": total}


func _finish(reason: String) -> void:
	if reason == "complete" and not _in_transitions:
		_in_transitions = true
		result["fixture"] = "L1 rev1-b exact live loadout; fresh process; S1 gaksi then S1 podo then first S2/S3"
		result["process_id"] = OS.get_process_id()
		result["l1_transitions"] = []
		for label: String in OWNER_LABELS:
			var current: Dictionary = logger.samples.get(label, {})
			_owner_refs[label] = current
			_owner_last[label] = {"count": current.get("count", 0), "total_usec": current.get("total_usec", 0)}
		for label: String in logger.samples:
			if _is_owner_label(label):
				var current: Dictionary = logger.samples[label]
				_owner_refs[label] = current
				_owner_last[label] = {"count": current.get("count", 0), "total_usec": current.get("total_usec", 0)}
		# A second S1 battle preserves the real route without warming S2/S3.
		for next_stage in [1, 2, 3]:
			if not await _transition(next_stage):
				reason = "l1_transition_failed"
				break
		var file := FileAccess.open(output.path_join("transition_frames.json"), FileAccess.WRITE)
		file.store_string(JSON.stringify(_transition_rows, "\t"))
		file.close()
		_owner_refs.clear()
		_owner_last.clear()
		_owner_frame.clear()
		result["shutdown_scope"] = "standard M7 deferred release; ObjectDB/Spring separate incident"
	await super._finish(reason)


func _threaded_shutdown_snapshot() -> Dictionary:
	# Observation only, after both measurements. Never harvest another owner's
	# request here or hide a shutdown warning with a test-only resource drain.
	var native := _native_requests_snapshot()
	var script_cache: Object = registry.get("cache")
	return {"native_pending": native.pending, "checked_paths": native.checked_paths,
		"script_requests": script_cache.get("threaded_script_requests").keys(),
		"texture_batch": ProjectResources._threaded_texture_batch_requests.keys(),
		"texture_owner": ProjectResources._threaded_texture_prewarm_path,
		"detached_textures": ProjectResources._detached_threaded_texture_paths.keys(),
		"audio_batch": ProjectResources._threaded_audio_batch_requests.keys(),
		"audio_owner": ProjectResources._threaded_audio_prewarm_path}


func _native_requests_snapshot() -> Dictionary:
	var paths: Dictionary = {}
	var records: Variant = JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("L1_IMPORT_RECORDS")))
	if records is Array:
		for row: Dictionary in records:
			paths["res://" + str(row.source)] = true
	var runtime_records: Variant = JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("L1_RUNTIME_RECORDS")))
	if runtime_records is Array:
		for path: String in runtime_records:
			paths[path] = true
	if registry != null:
		var script_cache: Object = registry.get("cache")
		for group in ["script_cache", "threaded_script_requests", "boot_requested_paths"]:
			for path: String in script_cache.get(group):
				paths[path] = true
	var pending: Dictionary = {}
	for path: String in paths:
		var status := ResourceLoader.load_threaded_get_status(path)
		if status != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			pending[path] = status
	return {"pending": pending, "checked_paths": paths.size()}


func _cold_snapshot(next_stage: int) -> Dictionary:
	var state := {"entries_before": _entry_counts.get(next_stage, 0), "owners": {}, "texture_jobs": [], "bgm": _bgm_snapshot()}
	for key in ["stage%d_actor_renderer" % next_stage, "stage%d_boss_skill_hud_renderer" % next_stage]:
		state.owners[key] = registry.get_cached_instance(key) != null
	var boot: Object = registry.get_cached_instance("battle_boot_resource_prewarm_controller")
	state["playfield_prewarmed"] = boot.get("battle_stage%d_playfield_resources_prewarmed" % next_stage) if boot != null else false
	var resources: Object = registry.get_cached_instance("battle_resources")
	if resources != null:
		for job: Dictionary in resources.get_transition_texture_prewarm_jobs({
			"selected_character_type": character, "current_stage": next_stage,
			"stage1_boss_variant": _entry_fixture().variant, "include_result_sheets": true,
			"include_all_characters": false, "include_all_stages": false,
		}):
			var path := str(job.path)
			state.texture_jobs.append({"path": path, "project_cached": ProjectResources.get_cached_texture(path) != null,
				"engine_cached": ResourceLoader.has_cached(path)})
	return state


func _bgm_snapshot() -> Dictionary:
	var audio_owner: Object = registry.get_cached_instance("game_audio")
	if audio_owner == null:
		return {}
	var bgm: Object = audio_owner.get("stage_bgm_playback_controller")
	var bgm_rng: RandomNumberGenerator = bgm.get_battle_bgm_rng()
	return {"current": bgm.get_current_bgm_name(), "prepared": bgm.get_prepared_bgm_name(),
		"prepared_stage": bgm.get_prepared_stage(), "rng_state": str(bgm_rng.state)}


func _transition(next_stage: int) -> bool:
	var driver: Object = registry.get_instance("battle_scene_match_event_driver")
	var from_stage := maxi(1, next_stage - 1)
	if int(scene.get("current_stage")) != from_stage:
		return false
	var cold := _cold_snapshot(next_stage)
	if int(cold.entries_before) != 0:
		return false
	_entry_counts[next_stage] = 1
	var before: Dictionary = Loadout.build(scene, registry, from_stage)
	var begin_wall := Time.get_unix_time_from_system()
	print("[L1-Transition] wall=%.6f phase=begin from=%d to=%d" % [begin_wall, from_stage, next_stage])
	var begin := Time.get_ticks_usec()
	var last := begin
	var loading_end := 0
	var loading_end_wall := 0.0
	var loading_max := 0
	var entry_max := 0
	var active_frames := 0
	var sample_count := 0
	var accepted: bool = driver.begin_tower_boss_transition(scene, registry, {
		"stage": next_stage, "variant": "podo" if next_stage == 1 else ("cheongringwi" if next_stage == 2 else "yeonmyo"),
		"node_id": "l1_rev1_transition_%d" % next_stage, "kind": "boss",
	})
	if not accepted:
		return false
	while true:
		var step := int(driver.get("_stage_transition_loading_work_step"))
		var phase := "loading" if loading_end == 0 else "first_combat"
		await process_frame
		var now := Time.get_ticks_usec()
		var gap := now - last
		entry_max = maxi(entry_max, gap)
		if loading_end == 0:
			loading_max = maxi(loading_max, gap)
		_transition_rows.append({"to_stage": next_stage, "frame": Engine.get_process_frames(),
			"wall": Time.get_unix_time_from_system(), "elapsed_usec": now - begin,
			"gap_usec": gap, "work_step": step, "phase": phase,
			"owners": _owner_frame.duplicate(true)})
		sample_count += 1
		last = now
		if loading_end == 0 and not driver.is_stage_transition_loading_active():
			loading_end = now
			loading_end_wall = Time.get_unix_time_from_system()
			print("[L1-Transition] wall=%.6f phase=loading_end from=%d to=%d" % [loading_end_wall, from_stage, next_stage])
		if loading_end > 0 and previous_active and diff_count[1] > 0 and diff_count[2] > 0 and diff_count[3] > 0:
			active_frames += 1
		else:
			active_frames = 0
		# Two consecutive active monitor frames include the first actual combat
		# draw in the next process-frame boundary. No capture readback is timed.
		if active_frames >= 2:
			break
		if now - begin > 270000000:
			return false
	var entry := {"from_stage": from_stage, "to_stage": next_stage,
		"begin_wall": begin_wall, "loading_end_wall": loading_end_wall,
		"end_wall": Time.get_unix_time_from_system(), "total_usec": loading_end - begin,
		"entry_total_usec": last - begin, "max_frame_usec": entry_max,
		"loading_max_frame_usec": loading_max, "frames": sample_count,
		"cold_before": cold, "bgm_after": _bgm_snapshot(), "first_combat_frames": active_frames,
		"reverse": OS.get_environment("L1_REV1_REVERSE") == "1",
		"loadout_before": before, "loadout_after": Loadout.build(scene, registry, next_stage)}
	result.l1_transitions.append(entry)
	print("[L1-Transition] wall=%.6f phase=end from=%d to=%d" % [entry.end_wall, from_stage, next_stage])
	print("L1_TRANSITION ", JSON.stringify(entry))
	await RenderingServer.frame_post_draw
	var capture := root.get_texture().get_image()
	entry["capture_error"] = capture.save_png(output.path_join("stage%d.png" % next_stage))
	entry["capture_size"] = str(capture.get_size())
	var settle := Time.get_ticks_usec() + 1000000
	while Time.get_ticks_usec() < settle:
		await process_frame
	return int(scene.get("current_stage")) == next_stage
