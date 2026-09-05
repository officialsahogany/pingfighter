extends RefCounted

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

class Selection:
	extends RefCounted
	var selected_character_type := "smasher"
	var current_stage := 1


static func start(character: String, stage: int, tree: SceneTree = null) -> void:
	if tree != null:
		var pump: Node = tree.root.get_node_or_null("BootPrewarmRequestPump")
		if pump == null:
			pump = RequestPump.new()
			pump.name = "BootPrewarmRequestPump"
			tree.root.add_child(pump)
		pump.set_process(true)
	if not OS.has_environment("STUTTER_H_REV1_DISABLE_EARLY_AUDIO_FIXTURE"):
		var audio_metadata := AudioManifest.new()
		var streams: Array[String] = []
		for step in range(7):
			streams.append_array(AudioManifest.get_stream_paths(audio_metadata, step))
		Resources.begin_boot_audio_requests(streams)
	if OS.has_environment("STUTTER_H_REV1_DISABLE_EARLY_SCRIPTS_FIXTURE"):
		return
	Queue.begin()
	var selection := Selection.new()
	selection.selected_character_type = character
	selection.current_stage = stage
	var catalog := Catalog.new()
	var update_plan := UpdatePlan.new()
	Queue.enqueue("res://scripts/items/boot_item_helper_script_bundle.gd", false)
	# Load the roots of the two dynamic helper graphs before broad draw-only
	# consumers. Their cold dependencies dominate the item initialization lane.
	for path in ["res://scripts/resources/battle_resources.gd",
		"res://scripts/core/stage_clear_result_screen.gd"]:
		Queue.enqueue(path, not path.ends_with("stage_clear_result_screen.gd") or OS.has_environment("STUTTER_H_REV1_RESULT_SUBTHREADS_FIXTURE"))
	for key in ["audio_router", "context_builder", "throw_bonus_runtime"]:
		Queue.enqueue(MythicHelpers.get_script_path(key))
	for key in ["slot_controller", "effect_controller", "pickup_router"]:
		Queue.enqueue(str(ActiveHelpers.HELPER_SCRIPT_PATHS[key]))
	var keys: Array = ["battle_resources", "stage_clear_result_screen", "game_audio",
		"battle_boot_resource_prewarm_controller", "tower_ascent_flow_owner", "tower_start_card_state",
		"stage_landing_intro", "stage_ball_spawn_intro", "character_info_overlay",
		"weather_event_renderer", "runtime_perk_overlay_renderer", "lingpet_overflow_choice_overlay_host"]
	for group in Plan.MODULE_GROUPS.values():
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
			Queue.enqueue(str(spec["path"]), key != "stage_clear_result_screen" or OS.has_environment("STUTTER_H_REV1_RESULT_SUBTHREADS_FIXTURE"))
	for path in ActiveHelpers.HELPER_SCRIPT_PATHS.values():
		Queue.enqueue(str(path))
	for path in MythicHelpers.SCRIPT_PATHS.values():
		Queue.enqueue(str(path))
	for path in ResultServices.SERVICE_SCRIPT_PATH_BY_FIELD.values():
		Queue.enqueue(str(path), false)
	Queue.pump()
	Resources.pump_boot_audio_requests()
