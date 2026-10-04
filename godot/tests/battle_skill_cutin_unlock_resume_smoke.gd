extends SceneTree

const PrivateProject := preload("res://tests/support/tower_ascent_resume_private_project.gd")
const Ports := preload("res://tests/support/tower_combat_checkpoint_fixture.gd")
const SaveFixture := preload("res://tests/support/tower_ascent_run_save_fixture.gd")
const Arrival := preload("res://tests/tower_ascent_node_arrival_test_fixture.gd")
const Flow := preload("res://scripts/tower_ascent/tower_ascent_flow_owner.gd")
const Store := preload("res://scripts/tower_ascent/tower_ascent_run_save_store.gd")
const Entry := preload("res://scripts/tower_ascent/tower_ascent_resume_entry.gd")
const Owners := preload("res://scripts/tower_ascent/tower_combat_owner_checkpoint.gd")
const Flags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const Unlock := preload("res://scripts/characters/runtime_perk_unlock_choice_apply.gd")
const LevelEffects := preload("res://scripts/characters/runtime_perk_level_side_effects.gd")
const Prewarm := preload("res://scripts/resources/battle_skill_cutin_prewarm.gd")
const Paths := preload("res://scripts/resources/battle_skill_cutin_paths.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const Boot := preload("res://scripts/core/battle_boot_resource_prewarm_controller.gd")

class ResumeOwner:
	extends Ports.Owner
	var gameplay_modules: Object

var failures: Array[String] = []
var assertions := 0
var mode := ""
var token := ""
var owner: Node2D
var registry: Object
var flow: Object
var config: Object
var runtime: Object
var host: Object
var character := ""


func _initialize() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--cutin-mode="): mode = argument.trim_prefix("--cutin-mode=")
		if argument.begins_with("--cutin-token="): token = argument.trim_prefix("--cutin-token=")
	_run.call_deferred()


func _run() -> void:
	if mode.is_empty():
		await supervise()
	else:
		check(token.begins_with("cutin_equipped_") and OS.get_user_data_dir().replace("\\", "/").ends_with("/" + token), "private save directory")
		if failures.is_empty():
			Flags.debug_set_vertical_slice_enabled(true)
			for id: String in ["smasher", "viper"]:
				character = id
				prepare()
				if mode == "write": await write_character()
				elif mode == "read": await read_character()
				else: check(false, "known child mode")
				cleanup()
				await process_frame
		print("CUTIN_CHILD_DONE mode=%s assertions=%d failures=%s" % [mode, assertions, JSON.stringify(failures)])
	print("CUTIN_UNLOCK_RESUME assertions=%d failures=%s" % [assertions, JSON.stringify(failures)])
	if failures.is_empty(): print("battle_skill_cutin_unlock_resume_smoke: ok")
	quit(0 if failures.is_empty() else 1)


func supervise() -> void:
	token = "cutin_equipped_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	var project := PrivateProject.create(token)
	check(bool(project.ok), "private child project")
	if not bool(project.ok): return
	var class_cache := ProjectSettings.globalize_path("res://.godot/global_script_class_cache.cfg")
	if FileAccess.file_exists(class_cache):
		check(DirAccess.copy_absolute(class_cache, str(project.path).path_join(".godot/global_script_class_cache.cfg")) == OK, "private class cache copy")
	for child_mode: String in ["write", "read"]:
		if not PrivateProject.child_launch_allowed():
			check(false, "measurement lane unavailable")
			break
		var log := str(project.path).path_join("%s_%d.log" % [child_mode, OS.get_process_id()])
		var pid := OS.create_process(OS.get_executable_path(), PackedStringArray([
			"--headless", "--path", str(project.path), "--log-file", log,
			"--script", "res://tests/battle_skill_cutin_unlock_resume_smoke.gd", "--",
			"--cutin-mode=" + child_mode, "--cutin-token=" + token]), false)
		check(pid > 0, "fresh process " + child_mode)
		if pid <= 0: break
		if not verify_child_below_normal(pid):
			if OS.is_process_running(pid): OS.kill(pid)
			check(false, "child BelowNormal " + child_mode)
			break
		var deadline := Time.get_ticks_msec() + 360000
		while OS.is_process_running(pid) and Time.get_ticks_msec() < deadline:
			await create_timer(0.05).timeout
		if OS.is_process_running(pid):
			OS.kill(pid) # This supervisor's exact child only.
			check(false, "child timeout " + child_mode)
			break
		var code: int = int(OS.call("get_process_exit_code", pid))
		var output := FileAccess.get_file_as_string(log) if FileAccess.file_exists(log) else ""
		print(output)
		print("CUTIN_CHILD_EXIT mode=%s pid=%d exit=%d log=%s" % [child_mode, pid, code, log])
		check(code == 0, "actual child exit " + child_mode)
		check(output.contains("CUTIN_CHILD_DONE mode=" + child_mode) and output.contains("failures=[]"), "child terminal " + child_mode)
		check(not output.contains("SCRIPT ERROR:") and not output.contains("ERROR:"), "no child engine errors " + child_mode)
		if not failures.is_empty(): break


func prepare() -> void:
	owner = ResumeOwner.new()
	root.add_child(owner)
	current_scene = owner
	owner.set("selected_character_type", character)
	owner.set("current_stage", 1)
	registry = Ports.Registry.new()
	owner.set("gameplay_modules", registry)
	flow = Flow.new()
	registry.tower = flow
	flow.set_record_store_path_for_tests(OS.get_user_data_dir().path_join(character + "_records.cfg"))
	check(Owners.prepare(registry, 1, character), "production owners prepared")
	config = registry.get_instance(character + "_skill_config")
	runtime = registry.get_instance("runtime_perk_state")
	host = registry.get_instance("skill_cutin_overlay_host")
	registry.get_instance("ember_run_life_state")


func cleanup() -> void:
	current_scene = null
	flow.call("_reset_runtime_state")
	registry.tower = null
	registry.clear_all()
	owner.set("gameplay_modules", null)
	owner.free()


func choice(id: String) -> Dictionary:
	return registry.get_instance("runtime_perk_catalog").get_perk_data(id)


func apply_choice(id: String) -> Dictionary:
	return Unlock.new().apply_choice_from_runtime_state(runtime, choice(id), owner, registry)


func queued(skill: String) -> bool:
	var pending: Array = Prewarm.get_request_snapshot().pending
	for path: String in Paths.get_skill_sheet_paths(skill):
		if not pending.has(path) and Loader.get_cached_texture(path) == null: return false
	return true


func finish_loading(skill: String) -> void:
	var boot := Boot.new()
	# This is the production same-character fast path used by subsequent
	# loading visits. A stale character-only latch must not bypass new equips.
	boot.battle_selected_character_runtime_prewarmed = true
	boot.battle_selected_character_runtime_prewarmed_for = character
	var deadline := Time.get_ticks_msec() + 120000
	while not boot.prewarm_selected_character_runtime_resources_step(owner, Callable(registry, "get_instance")) and Time.get_ticks_msec() < deadline:
		await process_frame
	check(host.is_cutin_ready_for_skill(skill), "next loading visit ready " + skill)
	check(Time.get_ticks_msec() < deadline, "loading bounded " + skill)


func write_character() -> void:
	check(flow.begin_vertical_slice(null, Callable(), {"run_id": token + "-" + character, "map_seed": Arrival.find_initial_route_seed("guardian_spring")}), "production run begins")
	check(Arrival.advance_to_node_modal(flow, "guardian_spring"), "real stable save boundary")
	flow.set("_active_owner", owner)
	flow.set("_active_registry", registry)
	var pending_before: Array = Prewarm.get_request_snapshot().pending.duplicate()
	var rejected := Unlock.new().apply_choice_from_runtime_state(runtime, {"id": "invalid", "unlocks_skill": "missing_skill", "character_restriction": character}, owner, registry)
	check(not bool(rejected.get("accepted", false)) and Prewarm.get_request_snapshot().pending == pending_before, "rejected unlock requests nothing")
	if character == "smasher":
		check(bool(apply_choice("unlock_ghost_shot").get("accepted", false)), "choice route accepts ghost")
		check(config.is_skill_equipped("ghost_shot") and queued("ghost_shot"), "choice success immediately queues all ghost pages")
		await finish_loading("ghost_shot")
		LevelEffects.new().apply_from_runtime_state(runtime, choice("unlock_void_phantom"), owner, registry)
		check(config.is_skill_equipped("void_phantom") and queued("void_phantom"), "level-side-effect route immediately queues all void pages")
		await finish_loading("void_phantom")
		check(bool(apply_choice("unlock_shield_kiting").get("accepted", false)) and config.is_shared_slot_full(), "real acquisition fills last slot")
		var swap := apply_choice("unlock_smasher_wheel")
		check(not bool(swap.get("accepted", false)) and bool(swap.get("pending_swap_started", false)) and runtime.has_pending_unlock_swap(), "full loadout opens swap before acceptance")
		check(not config.is_skill_equipped("smasher_wheel") and not queued("smasher_wheel"), "pending swap does not request wheel pages")
		runtime.call("_select_unlock_swap_index", 0)
		check(runtime.confirm_pending_unlock_swap(owner, registry), "production swap confirms")
		check(config.is_skill_equipped("smasher_wheel") and queued("smasher_wheel"), "swap success immediately queues all wheel pages")
		await finish_loading("smasher_wheel")
	else:
		check(bool(apply_choice("double_marshal_kick").get("accepted", false)), "Serin real unlock")
		check(config.is_skill_equipped("phantom_kick") and queued("phantom_kick"), "Serin queues four pages")
		await finish_loading("phantom_kick")
	var snapshot: Dictionary = flow.export_persistable_snapshot()
	check(not snapshot.is_empty(), "production snapshot export")
	var session := SaveFixture.new().session(snapshot)
	session.runtime_character_id = character
	var store := Store.new()
	store.set_save_path(OS.get_user_data_dir().path_join(character + ".cfg"))
	check(bool(store.save(session, snapshot).get("ok", false)), "durable production save")
	print("CUTIN_DISK_WRITE character=%s equipped=%s" % [character, JSON.stringify(config.equipped_skills)])


func read_character() -> void:
	var entry := Entry.new()
	check(bool(entry.inspect_slot(OS.get_user_data_dir().path_join(character + ".cfg")).get("found", false)), "real disk inspection")
	var selection: Object = root.get_node("GameSelectionState")
	check(entry.install(selection), "real entry installation")
	var saved := Prewarm.entry_equipped(character)
	var skill := "ghost_shot" if character == "smasher" else "phantom_kick"
	check(saved.has(skill) and not config.is_skill_equipped(skill), "step 17 sees saved loadout before restore")
	check(Prewarm.loading_equipped(character, Callable(registry, "get_instance")) == saved, "pre-bootstrap loading uses inspected save")
	var boot := Boot.new()
	var deadline := Time.get_ticks_msec() + 120000
	# The real boot initializes audio before step 17 / resume preparation.
	# Keep the production audio owner and streams rather than accepting a
	# fake BGM-ready result that would hide a failed Entry preparation.
	var game_audio: Object = registry.get_instance("game_audio")
	var audio_ready := false
	while Time.get_ticks_msec() < deadline:
		audio_ready = bool(game_audio.setup_step(owner))
		if audio_ready: break
		await process_frame
	check(audio_ready, "production boot audio setup completes before resume")
	deadline = Time.get_ticks_msec() + 120000
	while not boot._prewarm_equipped_skill_cutins_step(owner, Callable(registry, "get_instance")) and Time.get_ticks_msec() < deadline:
		await process_frame
	check(host.is_cutin_ready_for_skill(skill) and not config.is_skill_equipped(skill), "pre-restore asset barrier completes without replaying unlock")
	deadline = Time.get_ticks_msec() + 120000
	while not boot.prewarm_tower_resume_after_bootstrap(owner, Callable(registry, "get_instance")) and Time.get_ticks_msec() < deadline:
		await process_frame
	check(entry.state == "ready", "real resume bootstrap ready: " + entry.failure_reason)
	check(config.equipped_skills == saved, "restored equipment matches inspected disk image")
	for equipped: String in saved:
		if not Paths.get_skill_sheet_paths(equipped).is_empty():
			check(host.is_cutin_ready_for_skill(equipped), "all restored cutins ready before first cast " + equipped)
	var driver: Object = registry.get_instance("battle_scene_match_flow_driver")
	check(driver.try_start_tower_resume(registry, owner), "production resume activation dispatch")
	check(entry.state == "active" and entry.activation_count == 1 and selection.tower_resume_entry == null, "resume handoff consumed once")
	print("CUTIN_DISK_READ character=%s state=%s equipped=%s" % [character, entry.state, JSON.stringify(config.equipped_skills)])


func verify_child_below_normal(pid: int) -> bool:
	if pid <= 0 or not OS.is_process_running(pid): return false
	if OS.get_name() != "Windows": return true
	# OS.create_process does not preserve BelowNormal on this Windows build.
	# This PID is the exact child just created by the supervisor above.
	var command := "$ErrorActionPreference='Stop'; $cutinChild=Get-Process -Id %d; $cutinChild.PriorityClass='BelowNormal'; $cutinChild.Refresh(); if($cutinChild.PriorityClass -ne 'BelowNormal'){exit 1}" % pid
	var code := OS.execute("powershell.exe", PackedStringArray(["-NoProfile", "-NonInteractive", "-Command", command]), [], true, false)
	print("CUTIN_CHILD_PRIORITY pid=%d verified=%s" % [pid, code == 0])
	return code == 0


func check(condition: bool, message: String) -> void:
	assertions += 1
	if not condition: failures.append(message)
