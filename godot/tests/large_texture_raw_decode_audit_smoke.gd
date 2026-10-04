extends SceneTree

var _failed := false


func _init() -> void:
	var character_prewarm_source := FileAccess.get_file_as_string("res://scripts/ui/character_select_prewarm.gd")
	var character_preview_source := FileAccess.get_file_as_string("res://scripts/ui/character_live_preview.gd")
	var character_select_source := FileAccess.get_file_as_string("res://scripts/ui/character_select_screen.gd")
	var skill_cutin_source := FileAccess.get_file_as_string("res://scripts/hud/skill_cutin_overlay_host.gd")
	var lingpet_cutin_source := FileAccess.get_file_as_string("res://scripts/hud/lingpet_acquire_cutin_overlay_host.gd")
	var battle_resources_source := FileAccess.get_file_as_string("res://scripts/resources/battle_resources.gd")
	var transition_prewarm_source := FileAccess.get_file_as_string(
		"res://scripts/resources/battle_transition_texture_prewarm_controller.gd"
	)
	var warmup_plan_source := FileAccess.get_file_as_string("res://scripts/core/battle_boot_warmup_plan.gd")
	var lingpet_cache_source := FileAccess.get_file_as_string("res://scripts/lingpet/lingpet_visual_texture_cache.gd")
	var lingpet_panel_source := FileAccess.get_file_as_string("res://scripts/hud/character_info_overlay_lingpet_texture_loader.gd")
	var lingpet_catalog_source := FileAccess.get_file_as_string("res://scripts/lingpet/lingpet_catalog.gd")
	var guardian_spring_catalog_source := FileAccess.get_file_as_string(
		"res://scripts/tower_ascent/tower_guardian_spring_presentation_asset_catalog.gd"
	)

	var character_sync_body := _function_body(character_prewarm_source, "func _load_job_synchronously(")
	_expect(
		character_sync_body.find("ProjectResourceLoader.load_imported_texture(path)") >= 0,
		"character-select sync fallback should not raw-decode large Live2D texture jobs"
	)
	var character_prewarm_path_exists_body := _function_body(character_prewarm_source, "func _path_exists(")
	_expect(
		character_prewarm_path_exists_body.find("ProjectResourceLoader.texture_resource_exists(path)") >= 0,
		"character-select texture job discovery should require import/ResourceLoader-visible textures, not raw PNG files"
	)
	_expect(
		character_prewarm_path_exists_body.find("FileAccess.file_exists(path)") < 0
			and character_prewarm_path_exists_body.find("FileAccess.file_exists(\"%s.import\" % path)") < 0,
		"character-select path discovery should not duplicate raw texture FileAccess gates"
	)

	var preview_threadable_body := _function_body(character_preview_source, "func _can_thread_load_texture(")
	_expect(
		preview_threadable_body.find("ProjectResourceLoader.can_thread_load_texture(path)") >= 0,
		"character live preview should delegate texture threadability to the central export-safe loader helper"
	)
	_expect(
		preview_threadable_body.find("FileAccess.file_exists") < 0,
		"character live preview should not duplicate raw FileAccess texture gates"
	)

	var preview_request_body := _function_body(character_preview_source, "func _request_next_fullframe_sheet(")
	_expect(
		preview_request_body.find("ProjectResourceLoader.load_imported_texture(candidate_path)") >= 0,
		"character live preview fallback should prefer imported textures for large full-frame sheets"
	)

	var preview_one_shot_body := _function_body(character_preview_source, "func play_fullframe_one_shot(")
	_expect(
		preview_one_shot_body.find("ResourceLoader.load_threaded_request(") >= 0
			and preview_one_shot_body.find("ProjectResourceLoader.get_cached_texture(") >= 0,
		"character preview one-shot cache misses should queue threaded loads instead of blocking the click call"
	)

	var preview_return_body := _function_body(character_preview_source, "func _start_configured_return_one_shot(")
	_expect(
		preview_return_body.find("ResourceLoader.load_threaded_request(") >= 0,
		"character preview return-sheet cache misses should queue threaded loads"
	)
	var preview_clear_body := _function_body(character_preview_source, "func clear_runtime_state(")
	_expect(
		preview_clear_body.find("_drain_fullframe_sheet_load(false)") >= 0
			and preview_clear_body.find("_drain_fullframe_sheet_load(true)") < 0,
		"character preview teardown must discard an in-progress sheet without blocking"
	)
	var portrait_load_body := _function_body(character_select_source, "func _load_portraits(")
	_expect(
		portrait_load_body.find("ProjectResourceLoader.load_texture(") < 0
			and portrait_load_body.find("_load_character_select_texture(") >= 0,
		"character-select portrait/icon/full-body cold misses should use the imported texture helper"
	)
	var imported_character_load_body := _function_body(character_select_source, "func _load_character_select_texture(")
	_expect(
		imported_character_load_body.find("ProjectResourceLoader.load_imported_texture(") >= 0,
		"character-select cold texture helper should prefer imported artifacts"
	)

	var cutin_load_body := _function_body(skill_cutin_source, "func _load_cutin_sheet_texture(")
	_expect(
		cutin_load_body.find("ProjectResourceLoader.load_imported_texture(") >= 0,
		"skill cut-in sheets should use imported textures instead of raw source PNG decode"
	)
	var cutin_step_body := _function_body(skill_cutin_source, "func _prewarm_cutin_sheet_texture_threaded_step(")
	_expect(
		cutin_step_body.find("ProjectResourceLoader.prewarm_texture_threaded_step(") >= 0
			and cutin_step_body.find("true") >= 0,
		"skill cut-in staged prewarm should request imported threaded texture loading"
	)
	_verify_skill_cutin_transition_prewarm(battle_resources_source, warmup_plan_source)

	var lingpet_portal_body := _function_body(lingpet_cutin_source, "func _get_portal_texture(")
	_expect(
		lingpet_portal_body.find("ProjectResourceLoader.load_imported_texture(RESONANCE_PORTAL_PATH") >= 0,
		"lingpet acquire cut-in portal should use imported texture loading instead of raw source PNG decode"
	)
	_verify_lingpet_portal_has_no_raw_loads()

	var lingpet_get_body := _function_body(lingpet_cache_source, "func get_texture(")
	_expect(
		lingpet_get_body.find("ProjectResourceLoader.load_imported_texture(") >= 0,
		"lingpet visual cache fallback should prefer imported textures for large optional sheets"
	)

	var lingpet_panel_body := _function_body(lingpet_panel_source, "static func get_art_texture(")
	_expect(
		lingpet_panel_body.find("ProjectResourceLoader.load_imported_texture(") >= 0,
		"character-info lingpet panel art should prefer imported textures for Live2D panel sheets"
	)
	var lingpet_panel_prewarm_body := _function_body(lingpet_panel_source, "static func _prewarm_texture_path_threaded_step(")
	_expect(
		lingpet_panel_prewarm_body.find("ProjectResourceLoader.prewarm_texture_threaded_step(") >= 0
			and lingpet_panel_prewarm_body.find("prefer_imported_fallback") >= 0,
		"character-info lingpet panel staged prewarm should use threaded imported texture loading"
	)
	var battle_threadable_body := _function_body(
		transition_prewarm_source,
		"func prewarm_texture_spec_step("
	)
	_expect(
		battle_threadable_body.find("ProjectResourceLoader.can_thread_load_texture(spec_path)") >= 0,
		"battle resource threaded texture prewarm should share the central export-safe texture gate"
	)
	var skill_cutin_load_body_for_gate := _function_body(skill_cutin_source, "func _load_cutin_sheet_texture(")
	_expect(
		skill_cutin_load_body_for_gate.find("ProjectResourceLoader.texture_resource_exists(path)") >= 0
			and skill_cutin_load_body_for_gate.find("FileAccess.file_exists") < 0,
		"skill cut-in sheet loading should not require raw PNG files in exported builds"
	)
	var lingpet_catalog_validate_body := _function_body(lingpet_catalog_source, "static func _validate_required_visuals(")
	_expect(
		lingpet_catalog_validate_body.find("_texture_resource_exists(path)") >= 0
			and lingpet_catalog_validate_body.find("FileAccess.file_exists(path)") < 0,
		"lingpet catalog visual validation should require import/ResourceLoader-visible textures, not raw PNG files"
	)
	var lingpet_catalog_active_skill_body := _function_body(lingpet_catalog_source, "static func _validate_active_skill_data(")
	_expect(
		lingpet_catalog_active_skill_body.find("_texture_resource_exists(card_path)") >= 0
			and lingpet_catalog_active_skill_body.find("_texture_resource_exists(icon_path)") >= 0
			and lingpet_catalog_active_skill_body.find("FileAccess.file_exists") < 0,
		"lingpet catalog active skill card/icon validation should require import/ResourceLoader-visible textures"
	)
	var lingpet_catalog_passive_icon_body := _function_body(lingpet_catalog_source, "static func _validate_passive_icons(")
	_expect(
		lingpet_catalog_passive_icon_body.find("_texture_resource_exists(path)") >= 0
			and lingpet_catalog_passive_icon_body.find("FileAccess.file_exists(path)") < 0,
		"lingpet catalog passive icon validation should require import/ResourceLoader-visible textures"
	)
	var lingpet_catalog_passive_pool_body := _function_body(lingpet_catalog_source, "static func _validate_passive_skill_pool(")
	_expect(
		lingpet_catalog_passive_pool_body.find("_texture_resource_exists(icon_path)") >= 0
			and lingpet_catalog_passive_pool_body.find("FileAccess.file_exists") < 0,
		"lingpet catalog passive skill pool icon validation should require import/ResourceLoader-visible textures"
	)
	var guardian_spring_load_body := _function_body(
		guardian_spring_catalog_source,
		"func _load_bitmap_once("
	)
	_expect(
		guardian_spring_load_body.find("ProjectResourceLoader.load_texture(path)") >= 0
			and guardian_spring_load_body.find("imported_texture.get_image()") >= 0
			and guardian_spring_load_body.find("Image.load_from_file(") < 0,
		"guardian spring source-pixel textures should decode through the export-safe central loader"
	)

	_verify_raw_source_decode_confined_to_central_loader()

	if _failed:
		quit(1)
		return
	print("large_texture_raw_decode_audit_smoke: ok")
	quit(0)


func _verify_skill_cutin_transition_prewarm(battle_resources_source: String, warmup_plan_source: String) -> void:
	var texture_store_source := FileAccess.get_file_as_string(
		"res://scripts/resources/battle_texture_spec_store.gd"
	)
	var core_specs := _function_body(battle_resources_source, "func _get_core_texture_specs(")
	var smasher_specs := _function_body(battle_resources_source, "func _get_smasher_player_texture_specs(")
	var viper_specs := _function_body(battle_resources_source, "func _get_viper_player_texture_specs(")
	var imported_spec_body := _function_body(texture_store_source, "func imported_texture_spec(")
	var load_spec_body := _function_body(texture_store_source, "func load_texture_spec(")
	var load_core_body := _function_body(battle_resources_source, "func _load_core_textures(")
	_expect(
		core_specs.find("LINGPET_ACQUIRE_RESONANCE_PORTAL_PATH") >= 0
			and core_specs.find("_imported_texture_spec") >= 0
			and load_core_body.find("_load_texture_specs(_get_core_texture_specs())") >= 0,
		"lingpet acquire portal should be warmed through the character-common imported texture spec path"
	)
	_expect(
		smasher_specs.find("SMASHER_DRIVE_CUTIN_BACKPLATE_PATH") >= 0
			and smasher_specs.find("SMASHER_DRIVE_CUTIN_PARTICLE_PATH") >= 0
			and smasher_specs.find("SMASHER_SHIELD_KITING_CUTIN_CHARACTER_PATH") >= 0,
		"selected Smasher transition texture prewarm should warm the always-used drive/shield cut-in VFX before the cut-in host stage"
	)
	# Paged skill cut-ins are loadout-scoped (2026-10-04): the cut-in host stage
	# loads only equipped pages. A sheet or page list here reloads unequipped art
	# on every entry (docs/entry_loading_cutin_equipped_prewarm_result.md).
	_expect(
		smasher_specs.find("_CUTIN_SHEET_PATH") < 0
			and smasher_specs.find("_CUTIN_SHEET_PAGE_PATHS") < 0
			and viper_specs.find("_CUTIN_SHEET_PATH") < 0
			and viper_specs.find("_CUTIN_SHEET_PAGE_PATHS") < 0,
		"selected character transition specs must not warm paged skill cut-in sheets; the cut-in host owns equipped pages"
	)
	var skill_cutin_steps := _function_body(
		FileAccess.get_file_as_string("res://scripts/hud/skill_cutin_overlay_host.gd"),
		"func _build_asset_prewarm_steps("
	)
	_expect(
		skill_cutin_steps.find("BattleSkillCutinPaths.get_equipped_sheet_paths(") >= 0,
		"the cut-in host asset stage should warm the equipped skill pages"
	)
	_expect(
		imported_spec_body.find("\"prefer_imported\"") >= 0
			and load_spec_body.find("load_imported_texture_resource(path") >= 0,
		"large cut-in transition specs should use imported fallback instead of raw source decode"
	)
	_expect(
		warmup_plan_source.find("\"skill_cutin_overlay_host\"") >= 0,
		"boot draw-runtime warmup should instantiate the skill cut-in host before selected-character asset prewarm"
	)
	_expect(
		warmup_plan_source.find("\"lingpet_acquire_cutin_overlay_host\"") >= 0,
		"boot draw-runtime warmup should instantiate the lingpet acquire cut-in host before selected-character asset prewarm"
	)


# Raw source-file decodes (Image.load_from_file / AudioStream*.load_from_file /
# FontFile.load_dynamic_font on globalize_path(res://...)) only work in the
# editor: exported builds pack the imported .ctex/.sample artifacts, not the
# original source files, so every such caller outside the central loader
# returns null in the shipped build while looking correct in dev runs.
# Reference failures: the main-menu logo glint mask and the stage2 monkey
# trunk-path alpha scan were silently dead in every exported build. Route the
# load through ProjectResourceLoader and read pixels via texture.get_image().
func _verify_raw_source_decode_confined_to_central_loader() -> void:
	var allowed_scripts: Array[String] = [
		"res://scripts/resources/project_resource_loader.gd",
	]
	var forbidden_calls := [
		"Image.load_from_file(",
		"AudioStreamWAV.load_from_file(",
		"AudioStreamMP3.load_from_file(",
		"AudioStreamOggVorbis.load_from_file(",
		".load_dynamic_font(",
	]
	for script_path in _collect_gd_files("res://scripts"):
		if allowed_scripts.has(script_path):
			continue
		var source := FileAccess.get_file_as_string(script_path)
		for pattern in forbidden_calls:
			_expect(
				source.find(pattern) < 0,
				"raw source-file decode (%s) outside the central loader is export-dead; load via ProjectResourceLoader + get_image() in %s" % [pattern, script_path]
			)


func _verify_lingpet_portal_has_no_raw_loads() -> void:
	const PORTAL_PATH := "res://assets/sprites/lingpet/effects/lingpet_acquire_resonance_backplate_imagegen_v1.png"
	var forbidden_patterns := [
		"load_texture(RESONANCE_PORTAL_PATH",
		"load_texture(\"%s" % PORTAL_PATH,
		"_load_texture_resource(LINGPET_ACQUIRE_RESONANCE_PORTAL_PATH",
	]
	for script_path in _collect_gd_files("res://scripts"):
		var source := FileAccess.get_file_as_string(script_path)
		for pattern in forbidden_patterns:
			_expect(
				source.find(pattern) < 0,
				"lingpet acquire portal should not use raw texture loading in %s" % script_path
			)


func _collect_gd_files(root_path: String) -> Array[String]:
	var results: Array[String] = []
	var dir := DirAccess.open(root_path)
	if dir == null:
		return results
	dir.list_dir_begin()
	var entry := dir.get_next()
	while entry != "":
		if entry.begins_with("."):
			entry = dir.get_next()
			continue
		var path := "%s/%s" % [root_path, entry]
		if dir.current_is_dir():
			results.append_array(_collect_gd_files(path))
		elif entry.ends_with(".gd"):
			results.append(path)
		entry = dir.get_next()
	dir.list_dir_end()
	return results


func _function_body(source: String, signature: String) -> String:
	var start := source.find(signature)
	if start < 0:
		return ""
	var next_func := source.find("\nfunc ", start + signature.length())
	var next_static_func := source.find("\nstatic func ", start + signature.length())
	if next_func < 0 or (next_static_func >= 0 and next_static_func < next_func):
		next_func = next_static_func
	if next_func < 0:
		return source.substr(start)
	return source.substr(start, next_func - start)


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	push_error(message)
	_failed = true
	quit(1)
