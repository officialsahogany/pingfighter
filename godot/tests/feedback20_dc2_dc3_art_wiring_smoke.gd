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
	"shadow_step": "0ecd9af8248b25e236428fcab5a53da6aa2f783c8f22cd37c5ad92a04be5ad5a",
	"marshal_kick": "3970154e9cb64cb2cb0943601bdaffb57eba15af4c46e7dd396c11cb6286897a",
	"blade_rush": "89ba58348400b15993943c0183b07329a0dd545b6beed4728a03a07f6d26a20d",
}
const SEONPUNGGAK_BLUE_DOMINANT_MIN_RATIO := 0.30
const PALETTE_VISIBLE_ALPHA_MIN := 12.0 / 255.0
const PALETTE_BLUE_RED_GAP := 20.0 / 255.0
const PALETTE_CYAN_RED_GAP := 10.0 / 255.0

var _failures: Array[String] = []


func _initialize() -> void:
	_verify_icon_assets_and_catalogs()
	_verify_seonpunggak_blue_palette()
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


func _verify_seonpunggak_blue_palette() -> void:
	var image_path := str(ICON_PATHS["shadow_step"])
	if OS.get_environment("FEEDBACK20_DC2_MUYEONGBAL_PALETTE_COPY_RED") == "1":
		image_path = str(ICON_PATHS["marshal_kick"])
	var source_image := Image.load_from_file(ProjectSettings.globalize_path(image_path))
	_expect(source_image != null and not source_image.is_empty(), "Seonpunggak palette source must decode")
	if source_image == null or source_image.is_empty():
		return
	var image := source_image.duplicate()
	var visible_pixels := 0
	var blue_dominant_pixels := 0
	var purple_magenta_dominant_pixels := 0
	for y in range(image.get_height()):
		for x in range(image.get_width()):
			var color: Color = image.get_pixel(x, y)
			if color.a <= PALETTE_VISIBLE_ALPHA_MIN:
				continue
			visible_pixels += 1
			if color.b >= color.r + PALETTE_BLUE_RED_GAP and color.g >= color.r + PALETTE_CYAN_RED_GAP:
				blue_dominant_pixels += 1
			if color.r > color.g and color.b > color.g:
				purple_magenta_dominant_pixels += 1
	var blue_ratio := float(blue_dominant_pixels) / float(maxi(1, visible_pixels))
	print("feedback20_dc2_seonpunggak_palette: blue_ratio=%.6f purple_magenta=%d visible=%d" % [blue_ratio, purple_magenta_dominant_pixels, visible_pixels])
	_expect(
		blue_ratio >= SEONPUNGGAK_BLUE_DOMINANT_MIN_RATIO,
		"Seonpunggak blue-dominant pixel ratio must remain at least %.0f%%, got %.2f%%" % [SEONPUNGGAK_BLUE_DOMINANT_MIN_RATIO * 100.0, blue_ratio * 100.0]
	)
	_expect(
		purple_magenta_dominant_pixels == 0,
		"Seonpunggak purple/magenta-dominant pixel count must remain zero, got %d" % purple_magenta_dominant_pixels
	)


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
