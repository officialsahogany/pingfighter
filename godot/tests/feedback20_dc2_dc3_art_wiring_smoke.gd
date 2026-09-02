extends SceneTree

const BattleResources := preload("res://scripts/resources/battle_resources.gd")
const BattleSkillIconPaths := preload("res://scripts/resources/battle_skill_icon_paths.gd")
const CharacterSelectData := preload("res://scripts/ui/character_select_data.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const RuntimePerkIconRenderer := preload("res://scripts/hud/runtime_perk_icon_renderer.gd")

const ICON_PATHS := {
	"shadow_step": "res://assets/sprites/skills/viper_shadow_step_skill_orb.png",
	"marshal_kick": "res://assets/sprites/skills/viper_marshal_kick_skill_orb.png",
	"blade_rush": "res://assets/sprites/skills/viper_blade_rush_skill_orb.png",
}
const ICON_HASHES := {
	"shadow_step": "27992d4fa977d780109b115f66c09db2fb23f5e7db64d5b6e1d3474380dd330e",
	"marshal_kick": "a9e1ce74f4645b7992ad1b2d6bd4a21a7131d022e2035c8cb6fe67d6c5553aad",
	"blade_rush": "3acc20abff4af09ec19d11731871feedc3aead7b24c3db03f5d1d46c6d69ffab",
}
const REDESIGN_ICON_PATHS := {
	"shadow_step": "../docs/art_candidates/feedback20_serin_chosik_icons/seonpunggak_skill_orb_imagegen_v1_candidate_256.png",
	"marshal_kick": "../docs/art_candidates/feedback20_serin_chosik_icons/deungbyeok_biryonggak_skill_orb_imagegen_v1_candidate_256.png",
	"blade_rush": "../docs/art_candidates/feedback20_serin_chosik_icons/jahagongin_skill_orb_imagegen_v1_candidate_256.png",
}
const RESTORED_PALETTE_SEALS := {
	"shadow_step": {"visible": 42661, "blue": 10908, "green": 1, "purple": 15070},
	"marshal_kick": {"visible": 47124, "blue": 703, "green": 5123, "purple": 18162},
	"blade_rush": {"visible": 45156, "blue": 1653, "green": 0, "purple": 35312},
}
const PALETTE_VISIBLE_ALPHA_MIN := 12.0 / 255.0
const PALETTE_BLUE_RED_GAP := 20.0 / 255.0
const PALETTE_CYAN_RED_GAP := 10.0 / 255.0
const PALETTE_GREEN_RED_GAP := 20.0 / 255.0
const PALETTE_GREEN_BLUE_GAP := 10.0 / 255.0

var _failures: Array[String] = []


func _initialize() -> void:
	_verify_icon_assets_and_catalogs()
	_verify_restored_icon_palettes()
	_verify_icon_prewarm_routes()
	if not _failures.is_empty():
		for failure in _failures:
			push_error(failure)
		quit(1)
		return
	print("feedback20_dc2_icon_art_wiring_smoke: icon_only")
	print("feedback20_dc2_dc3_art_wiring_smoke: ok")
	quit(0)


func _verify_icon_assets_and_catalogs() -> void:
	var expected_paths := ICON_PATHS.duplicate(true)
	if OS.get_environment("FEEDBACK20_DC2_ICON_REMOVED_ROUTE_RED") == "1":
		expected_paths["shadow_step"] = "res://assets/sprites/skills/removed_feedback20_shadow_step.png"
	for skill_id_value in ICON_PATHS.keys():
		var skill_id := str(skill_id_value)
		var path := str(ICON_PATHS[skill_id])
		_expect(FileAccess.get_sha256(path) == str(ICON_HASHES[skill_id]), "%s approved icon SHA-256 drifted" % skill_id)
		var image := Image.load_from_file(ProjectSettings.globalize_path(path))
		_expect(image != null and not image.is_empty(), "%s approved icon must decode" % skill_id)
		if image != null and not image.is_empty():
			_expect(image.get_size() == Vector2i(256, 256), "%s approved icon must remain 256x256" % skill_id)
			_expect(image.get_pixel(0, 0).a <= 0.01, "%s approved icon top-left corner must remain transparent" % skill_id)
			_expect(image.get_pixel(255, 255).a <= 0.01, "%s approved icon bottom-right corner must remain transparent" % skill_id)
		var texture := ProjectResourceLoader.load_texture(path)
		_expect(texture is Texture2D, "%s approved icon must load as Texture2D" % skill_id)
		_expect(_has_lossless_icon_import_policy(path), "%s approved icon must preserve the sibling lossless import policy" % skill_id)
		_expect(str(BattleSkillIconPaths.VIPER_SKILL_ICON_PATHS.get(skill_id, "")) == str(expected_paths[skill_id]), "%s battle catalog route drifted" % skill_id)
		_expect(str(RuntimePerkIconRenderer.SKILL_ICON_PATHS.get(skill_id, "")) == str(expected_paths[skill_id]), "%s HUD/TAB catalog route drifted" % skill_id)

	var viper_data := _find_viper_character_data()
	var select_paths: Array = viper_data.get("skill_icon_paths", [])
	var expected_select_paths := [
		str(expected_paths["shadow_step"]),
		str(expected_paths["marshal_kick"]),
		str(expected_paths["blade_rush"]),
	]
	_expect(select_paths == expected_select_paths, "character-select tooltip icon routes must match the three approved stable paths")


func _verify_restored_icon_palettes() -> void:
	var use_redesign_fixture := OS.get_environment("FEEDBACK20_DC2_REDESIGN_ICON_RED") == "1"
	var measurements := {}
	for skill_id_value in ICON_PATHS.keys():
		var skill_id := str(skill_id_value)
		var image_path := ProjectSettings.globalize_path(str(ICON_PATHS[skill_id]))
		if use_redesign_fixture:
			image_path = ProjectSettings.globalize_path("res://").path_join(str(REDESIGN_ICON_PATHS[skill_id])).simplify_path()
		var palette := _measure_palette(image_path)
		measurements[skill_id] = palette
		print(
			"feedback20_dc2_restored_palette: skill=%s visible=%d blue=%d green=%d purple=%d"
			% [skill_id, palette.visible, palette.blue, palette.green, palette.purple]
		)
		var expected: Dictionary = RESTORED_PALETTE_SEALS[skill_id]
		for metric_value in expected.keys():
			var metric := str(metric_value)
			_expect(
				int(palette.get(metric, -1)) == int(expected[metric]),
				"%s restored %s palette count must remain %d, got %d"
				% [skill_id, metric, int(expected[metric]), int(palette.get(metric, -1))]
			)

	if measurements.size() != ICON_PATHS.size():
		return
	var shadow_step: Dictionary = measurements["shadow_step"]
	var marshal_kick: Dictionary = measurements["marshal_kick"]
	var blade_rush: Dictionary = measurements["blade_rush"]
	_expect(
		int(shadow_step.blue) > int(marshal_kick.blue) + 10000,
		"Seonpunggak restored blue-arrow family must remain distinct from Muyeongbal"
	)
	_expect(
		int(marshal_kick.green) > int(shadow_step.green) + 5000
		and int(marshal_kick.green) > int(blade_rush.green) + 5000,
		"Muyeongbal restored green family must remain distinct from both neighbors"
	)
	_expect(
		int(blade_rush.purple) > int(shadow_step.purple) + 20000
		and int(blade_rush.purple) > int(marshal_kick.purple) + 17000,
		"Jahagongin restored purple family must remain distinct from both neighbors"
	)


func _measure_palette(image_path: String) -> Dictionary:
	var source_image := Image.load_from_file(image_path)
	_expect(source_image != null and not source_image.is_empty(), "Restored palette source must decode: %s" % image_path)
	if source_image == null or source_image.is_empty():
		return {"visible": -1, "blue": -1, "green": -1, "purple": -1}
	var image := source_image.duplicate()
	var visible_pixels := 0
	var blue_dominant_pixels := 0
	var green_dominant_pixels := 0
	var purple_magenta_dominant_pixels := 0
	for y in range(image.get_height()):
		for x in range(image.get_width()):
			var color: Color = image.get_pixel(x, y)
			if color.a <= PALETTE_VISIBLE_ALPHA_MIN:
				continue
			visible_pixels += 1
			if color.b >= color.r + PALETTE_BLUE_RED_GAP and color.g >= color.r + PALETTE_CYAN_RED_GAP:
				blue_dominant_pixels += 1
			if color.g >= color.r + PALETTE_GREEN_RED_GAP and color.g >= color.b + PALETTE_GREEN_BLUE_GAP:
				green_dominant_pixels += 1
			if color.r > color.g and color.b > color.g:
				purple_magenta_dominant_pixels += 1
	return {
		"visible": visible_pixels,
		"blue": blue_dominant_pixels,
		"green": green_dominant_pixels,
		"purple": purple_magenta_dominant_pixels,
	}


func _verify_icon_prewarm_routes() -> void:
	ProjectResourceLoader.clear_caches()
	var battle_resources := BattleResources.new()
	battle_resources._prewarm_skill_icon_paths(ICON_PATHS)
	for path_value in ICON_PATHS.values():
		var path := str(path_value)
		_expect(ProjectResourceLoader.get_cached_texture(path) is Texture2D, "battle transition prewarm must cache %s" % path)

	var renderer := RuntimePerkIconRenderer.new()
	var jobs: Array = renderer._build_prewarm_asset_jobs()
	for path_value in ICON_PATHS.values():
		var path := str(path_value)
		var found := false
		for job_value in jobs:
			if job_value is Dictionary and str(job_value.get("type", "")) == "texture" and str(job_value.get("path", "")) == path:
				found = true
				break
		_expect(found, "runtime perk/manual/TAB prewarm jobs must include %s" % path)


func _find_viper_character_data() -> Dictionary:
	for character_value in CharacterSelectData.get_characters():
		if character_value is Dictionary and str(character_value.get("id", "")) == "viper":
			return character_value
	return {}


func _has_lossless_icon_import_policy(path: String) -> bool:
	var source := FileAccess.get_file_as_string("%s.import" % path)
	return (
		source.find('importer="texture"') >= 0
		and source.find("compress/mode=0") >= 0
		and source.find("mipmaps/generate=false") >= 0
		and source.find('"vram_texture": false') >= 0
	)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
