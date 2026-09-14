extends RefCounted

const LazyScripts := preload("res://scripts/characters/runtime_perk_lazy_script_registry.gd")
const Queue := preload("res://scripts/resources/boot_script_request_queue.gd")
const Catalog := preload("res://scripts/resources/gameplay_module_catalog.gd")
const Plan := preload("res://scripts/core/battle_boot_warmup_plan.gd")
const UpdatePlan := preload("res://scripts/core/battle_scene_update_prewarm_plan.gd")
const UpdateKeys := preload("res://scripts/core/battle_scene_update_prewarm_key_sets.gd")
const ActiveHelpers := preload("res://scripts/items/active_item_runtime_helper_plan.gd")
const MythicHelpers := preload("res://scripts/items/mythic_item_helper_registry.gd")
const ResultServices := preload("res://scripts/core/stage_clear_result_handler_registry.gd")
const AudioManifest := preload("res://scripts/audio/game_audio_setup_manifest.gd")
const Resources := preload("res://scripts/resources/project_resource_loader.gd")
const RequestPump := preload("res://scripts/resources/boot_prewarm_request_pump.gd")
const Diagnostic := preload("res://scripts/core/stutter_g_loading_diagnostics.gd")

class Selection:
	extends RefCounted
	var selected_character_type := "smasher"
	var current_stage := 1


static func start(character: String, stage: int, tree: SceneTree = null) -> void:
	var registration_started := Diagnostic.begin()
	if tree != null:
		var pump: Node = tree.root.get_node_or_null("BootPrewarmRequestPump")
		if pump == null:
			pump = RequestPump.new()
			pump.name = "BootPrewarmRequestPump"
			tree.root.add_child(pump)
		pump.set_process(true)
	var metadata_started := Diagnostic.begin()
	if not OS.has_environment("STUTTER_H_REV1_DISABLE_EARLY_AUDIO_FIXTURE"):
		Resources.begin_boot_audio_requests(collect_audio_paths())
	Diagnostic.finish(Diagnostic.Phase.AUDIO_METADATA, metadata_started)
	if OS.has_environment("STUTTER_H_REV1_DISABLE_EARLY_SCRIPTS_FIXTURE"):
		Diagnostic.finish(Diagnostic.Phase.ENTRY_REGISTRATION, registration_started)
		return
	Queue.begin()
	metadata_started = Diagnostic.begin()
	for request in collect_script_requests(character, stage):
		Queue.enqueue(str(request["path"]), bool(request["use_sub_threads"]))
	Diagnostic.finish(Diagnostic.Phase.SCRIPT_METADATA, metadata_started)
	metadata_started = Diagnostic.begin()
	Resources.pump_boot_audio_requests()
	Diagnostic.finish(Diagnostic.Phase.AUDIO_PUMP, metadata_started)
	metadata_started = Diagnostic.begin()
	Queue.pump()
	Diagnostic.finish(Diagnostic.Phase.SCRIPT_PUMP, metadata_started)
	Diagnostic.finish(Diagnostic.Phase.ENTRY_REGISTRATION, registration_started)


static func collect_audio_paths() -> Array[String]:
	# Metadata only: shared by confirmed entry and the loading budget seal.
	var metadata := AudioManifest.new()
	var paths: Array[String] = []
	for step in range(7):
		paths.append_array(AudioManifest.get_stream_paths(metadata, step))
	return paths


class ScriptRequests:
	extends RefCounted
	var requests: Array[Dictionary] = []
	var seen: Dictionary = {}
	func enqueue(path: String, use_sub_threads: bool = true) -> void:
		if path.is_empty() or seen.has(path):
			return
		seen[path] = true
		requests.append({"path": path, "use_sub_threads": use_sub_threads})


static func collect_script_requests(character: String, stage: int) -> Array[Dictionary]:
	var collector := ScriptRequests.new()
	var selection := Selection.new()
	selection.selected_character_type = character
	selection.current_stage = stage
	var catalog := Catalog.new()
	var update_plan := UpdatePlan.new()
	# These are consumed before warmup step zero on every battle entry. Put
	# them ahead of broad item/draw lookahead, at selection confirmation.
	var critical_keys: Array = []
	if OS.get_environment("STUTTER_F6_FRAME_COLD_REVERSE") != "1":
		critical_keys.append("battle_scene_frame_controller")
	if OS.get_environment("STUTTER_F6_INTRO_COLD_REVERSE") != "1":
		critical_keys.append("battle_boot_warmup_controller")
	if OS.get_environment("STUTTER_F6_RESOURCE_EARLY_REVERSE") != "1":
		critical_keys.append("battle_resources")
	for key in critical_keys:
		collector.enqueue(str(catalog.get_spec(str(key)).get("path", "")))
	# Item roots and helper registries establish the first independent cache lane.
	var menu_keys: Array = ["stage_clear_result_screen"]
	menu_keys.append_array(Plan.get_effective_module_group("item_runtime"))
	menu_keys.append_array(Plan.STAGE_RUNTIME_LOOKAHEAD_COMMON_MODULE_KEYS)
	menu_keys.append_array(Plan.CHARACTER_INFO_SKILL_TEXT_MODULE_KEYS)
	if OS.get_environment(Plan.DEBUG_MENU_PREWARM_REVERSE_FIXTURE_ENV) != "1":
		menu_keys.append_array(Plan.DEBUG_MENU_MODULE_KEYS)
	for key in menu_keys:
		var spec: Dictionary = catalog.get_spec(str(key))
		if not spec.is_empty():
			collector.enqueue(str(spec["path"]), false)
		if key == "active_item_runtime":
			for path in ActiveHelpers.HELPER_SCRIPT_PATHS.values():
				collector.enqueue(str(path), false)
		elif key == "mythic_item_runtime":
			for path in MythicHelpers.SCRIPT_PATHS.values():
				collector.enqueue(str(path), false)
	collector.enqueue("res://scripts/items/boot_item_helper_script_bundle.gd", false)
	# Load the roots of the two dynamic helper graphs before broad draw-only
	# consumers. Their cold dependencies dominate the item initialization lane.
	for path in ["res://scripts/resources/battle_resources.gd",
		"res://scripts/core/stage_clear_result_screen.gd"]:
		collector.enqueue(path, not path.ends_with("stage_clear_result_screen.gd") or OS.has_environment("STUTTER_H_REV1_RESULT_SUBTHREADS_FIXTURE"))
	for key in ["audio_router", "context_builder", "throw_bonus_runtime"]:
		collector.enqueue(MythicHelpers.get_script_path(key))
	for key in ["slot_controller", "effect_controller", "pickup_router"]:
		collector.enqueue(str(ActiveHelpers.HELPER_SCRIPT_PATHS[key]))
	var keys: Array = ["battle_resources", "stage_clear_result_screen", "game_audio",
		"battle_boot_resource_prewarm_controller", "tower_ascent_flow_owner", "tower_start_card_state",
		"stage_landing_intro", "stage_ball_spawn_intro", "character_info_overlay",
		"weather_event_renderer", "runtime_perk_overlay_renderer", "lingpet_overflow_choice_overlay_host"]
	for group_name in ["battle_startup", "item_runtime", "update_runtime"]:
		var group: Array = Plan.get_effective_module_group(group_name)
		for key_value in group:
			var key := str(key_value)
			if key.begins_with("stage") and key.length() > 6 and key[5].is_valid_int() and int(key[5]) != stage:
				continue
			keys.append(key)
	keys.append_array(UpdateKeys.UPDATE_MODULE_KEYS)
	keys.append(update_plan.character_runtime.get_player_controller_key(character))
	keys.append_array(update_plan.get_player_control_context_keys(character))
	keys.append_array(update_plan.get_effects_context_keys(selection))
	keys.append_array(update_plan.get_match_flow_context_keys(selection))
	for group_name in ["ball_runtime", "draw_runtime"]:
		for key_value in Plan.get_effective_module_group(group_name):
			var key := str(key_value)
			if key.begins_with("stage") and key.length() > 6 and key[5].is_valid_int() and int(key[5]) != stage:
				continue
			keys.append(key)
	keys.append_array(Plan.get_selected_character_runtime_module_keys(character))
	keys.append_array(Plan.STAGE_RUNTIME_LOOKAHEAD_COMMON_MODULE_KEYS)
	keys.append_array(Plan.STAGE_RUNTIME_LOOKAHEAD_MODULE_KEYS_BY_STAGE.get(stage, []))
	keys.append("active_item_hud_visuals")
	for key_value in keys:
		var key := str(key_value)
		# These character-only presentation consumers are absent from a Smasher boot.
		if character != "viper" and key in ["viper_skill_runtime", "viper_jetpack_state"]:
			continue
		var spec: Dictionary = catalog.get_spec(key)
		if not spec.is_empty():
			collector.enqueue(str(spec["path"]), key != "stage_clear_result_screen" or OS.has_environment("STUTTER_H_REV1_RESULT_SUBTHREADS_FIXTURE"))
	for path in ActiveHelpers.HELPER_SCRIPT_PATHS.values():
		collector.enqueue(str(path))
	for path in MythicHelpers.SCRIPT_PATHS.values():
		collector.enqueue(str(path))
	if not OS.has_environment("STUTTER_H_REV2_DISABLE_CONSUMER_SCRIPTS_FIXTURE"):
		for key in collect_registered_consumer_keys(character, stage):
			collector.enqueue(str(catalog.get_spec(key)["path"]), false)
		for path in LazyScripts.PATHS.values():
			collector.enqueue(str(path), false)
	collector.enqueue(Plan.BATTLE_PSO_PREWARMER_SCRIPT_PATH, false)
	for path in ResultServices.SERVICE_SCRIPT_PATH_BY_FIELD.values():
		collector.enqueue(str(path), false)
	return collector.requests


static func collect_registered_consumer_keys(character: String, stage: int) -> Array[String]:
	# Catalog membership is authoritative. Never grow a second list of cold
	# paths from a single measurement; retain the plan's explicit cross-role deps.
	var keys: Array[String] = []
	var selected_prefix := "commando" if character == "soldier" else character
	for modules in [Catalog.HudCatalog.MODULES, Catalog.ActorCatalog.MODULES,
		Catalog.StageCatalog.MODULES, Catalog.LingpetCatalog.MODULES, Catalog.CoreCatalog.MODULES]:
		for key_value in modules:
			var key := str(key_value)
			# NR-3: the assetless Nimbus state remains a runtime module, but must
			# not re-enter asset prewarm through the catalog-wide consumer lane.
			if key == "smasher_nimbus_ride_state":
				continue
			if modules == Catalog.CoreCatalog.MODULES and not key.begins_with("victory_highlight_") and not key.begins_with("tower_"):
				continue
			if key.begins_with("stage") and key.length() > 6 and key[5].is_valid_int() and int(key[5]) != stage:
				continue
			var selected := true
			for prefix in ["smasher", "viper", "commando", "blacksmith", "optimus"]:
				if key.begins_with(prefix + "_") and prefix != selected_prefix:
					selected = false
			if selected:
				keys.append(key)
	return keys
