extends SceneTree

const ChaosSpearFxHost := preload("res://scripts/characters/viper_chaos_spear_fx_host.gd")

const FX_HOST_SOURCE_PATH := "res://scripts/characters/viper_chaos_spear_fx_host.gd"
const REJECTED_GLYPH_PATH := "res://assets/sprites/characters/viper/chaos_spear/viper_chaos_glyph_imagegen_v3.png"
const APPROVED_ASSETS := [
	{
		"role": "glyph",
		"path": "res://assets/sprites/characters/viper/chaos_spear/viper_chaos_glyph_imagegen_v4.png",
		"sha256": "1ef94ea7b8eba2a53c488b2898328df1a6926f59e68edd551f1d2a3c8c9f7bbc",
		"sampled_lit_pixels": 9024,
		"legacy_path": "res://assets/sprites/characters/viper/chaos_spear/viper_chaos_glyph_imagegen_v1.png",
	},
	{
		"role": "impact_burst",
		"path": "res://assets/sprites/characters/viper/chaos_spear/viper_chaos_impact_burst_imagegen_v3.png",
		"sha256": "a9a465600a7018dbf3bb4134c532fa55da6898dd68770861a970e93e243a0e26",
		"legacy_path": "res://assets/sprites/characters/viper/chaos_spear/viper_chaos_impact_burst_imagegen_v1.png",
	},
	{
		"role": "spear",
		"path": "res://assets/sprites/characters/viper/chaos_spear/viper_chaos_spear_silhouette_imagegen_v2.png",
		"sha256": "fd9dca91acda9d8b97aefa8e01f54c29d124a285e78c3fc8be50ca0bd6db9dfb",
		"legacy_path": "res://assets/sprites/characters/viper/chaos_spear/viper_chaos_spear_silhouette_imagegen_v1.png",
	},
]

var _failures: Array[String] = []
var _sampled_lit_pixels := {}


func _initialize() -> void:
	_verify_approved_asset_bytes_and_pixels()
	_verify_runtime_paths()
	_verify_import_policy_and_v1_rollback()
	_verify_removed_route_reverse_red()
	if not _failures.is_empty():
		for failure in _failures:
			push_error(failure)
		quit(1)
		return
	print(
		"feedback21_chaos_spear_approved_art_wiring_smoke: hashes=3 geometry=1024x1024 paths=approved v1=preserved sampled_lit=%s reverse_red=ok"
		% str(_sampled_lit_pixels)
	)
	print("feedback21_chaos_spear_approved_art_wiring_smoke: ok")
	quit(0)


func _verify_approved_asset_bytes_and_pixels() -> void:
	for spec_value: Variant in APPROVED_ASSETS:
		var spec := spec_value as Dictionary
		var role := str(spec.get("role", ""))
		var path := str(spec.get("path", ""))
		var expected_sha := str(spec.get("sha256", ""))
		_expect(FileAccess.file_exists(path), "%s approved PNG must exist: %s" % [role, path])
		_expect(FileAccess.get_sha256(path) == expected_sha, "%s approved PNG SHA-256 must match its approved manifest" % role)
		var image := Image.new()
		var load_error := image.load(ProjectSettings.globalize_path(path))
		_expect(load_error == OK and not image.is_empty(), "%s approved PNG must decode" % role)
		if load_error != OK or image.is_empty():
			continue
		_expect(image.get_size() == Vector2i(1024, 1024), "%s approved PNG must remain 1024x1024" % role)
		var lit_pixels := _count_sampled_lit_pixels(image)
		_sampled_lit_pixels[role] = lit_pixels
		_expect(lit_pixels > 0, "%s approved PNG must retain visible pixels" % role)
		if spec.has("sampled_lit_pixels"):
			_expect(
				lit_pixels == int(spec.get("sampled_lit_pixels", -1)),
				"%s approved PNG sampled lit pixels must match the v4 approval pin" % role
			)


func _verify_runtime_paths() -> void:
	var glyph_path := str(APPROVED_ASSETS[0].get("path", ""))
	var impact_path := str(APPROVED_ASSETS[1].get("path", ""))
	var spear_path := str(APPROVED_ASSETS[2].get("path", ""))
	_expect(ChaosSpearFxHost.GLYPH_TEXTURE_PATH == glyph_path, "GLYPH_TEXTURE_PATH must use approved v4")
	_expect(ChaosSpearFxHost.IMPACT_BURST_TEXTURE_PATH == impact_path, "IMPACT_BURST_TEXTURE_PATH must use approved v3")
	_expect(ChaosSpearFxHost.SPEAR_TEXTURE_PATH == spear_path, "SPEAR_TEXTURE_PATH must use approved v2")

	var pipeline: Dictionary = ChaosSpearFxHost.build_pipeline_status()
	_expect(bool(pipeline.get("chaos_spear_texture_pieces_ready", false)), "approved Chaos Spear texture bundle must prewarm atomically")
	_expect(bool(pipeline.get("chaos_spear_glyph_png_slot", false)), "approved glyph slot must load")
	_expect(bool(pipeline.get("chaos_spear_impact_burst_png_slot", false)), "approved impact slot must load")
	_expect(bool(pipeline.get("chaos_spear_silhouette_png_slot", false)), "approved spear slot must load")
	_expect(str(pipeline.get("chaos_spear_glyph_texture_path", "")) == glyph_path, "pipeline must report approved glyph path")
	_expect(str(pipeline.get("chaos_spear_impact_burst_texture_path", "")) == impact_path, "pipeline must report approved impact path")
	_expect(str(pipeline.get("chaos_spear_silhouette_texture_path", "")) == spear_path, "pipeline must report approved spear path")


func _verify_import_policy_and_v1_rollback() -> void:
	for spec_value: Variant in APPROVED_ASSETS:
		var spec := spec_value as Dictionary
		var role := str(spec.get("role", ""))
		var path := str(spec.get("path", ""))
		var import_path := path + ".import"
		_expect(FileAccess.file_exists(import_path), "%s approved PNG must keep tracked import metadata" % role)
		var import_text := FileAccess.get_file_as_string(import_path).replace("\r", "")
		var import_config := ConfigFile.new()
		_expect(import_config.load(import_path) == OK, "%s import metadata must parse" % role)
		var uid_text := str(import_config.get_value("remap", "uid", ""))
		_expect(ResourceUID.text_to_id(uid_text) != ResourceUID.INVALID_ID, "%s import UID must be valid" % role)
		_expect(import_text.find('importer="texture"') >= 0, "%s import must use texture importer" % role)
		_expect(import_text.find("compress/mode=0") >= 0, "%s import must clone the v1 lossless policy" % role)
		_expect(import_text.find("mipmaps/generate=false") >= 0, "%s import must keep v1 mipmap policy" % role)
		_expect(import_text.find('source_file="%s"' % path) >= 0, "%s import source must match approved path" % role)
		var legacy_path := str(spec.get("legacy_path", ""))
		_expect(FileAccess.file_exists(legacy_path), "%s v1 PNG must remain for zero-cost rollback" % role)
		_expect(FileAccess.file_exists(legacy_path + ".import"), "%s v1 import metadata must remain for rollback" % role)


func _verify_removed_route_reverse_red() -> void:
	var source := FileAccess.get_file_as_string(FX_HOST_SOURCE_PATH).replace("\r", "")
	_expect(_source_has_all_approved_paths(source), "production FX host source must contain all three approved paths")
	var removed_route_copy := source.replace(
		str(APPROVED_ASSETS[0].get("path", "")),
		REJECTED_GLYPH_PATH
	)
	_expect(
		not _source_has_all_approved_paths(removed_route_copy),
		"deliberate v3 glyph-route copy must turn the approved-path seal RED"
	)


func _source_has_all_approved_paths(source: String) -> bool:
	for spec_value: Variant in APPROVED_ASSETS:
		var spec := spec_value as Dictionary
		if source.find(str(spec.get("path", ""))) < 0:
			return false
	return true


func _count_sampled_lit_pixels(image: Image) -> int:
	if image.get_format() != Image.FORMAT_RGBA8:
		image.convert(Image.FORMAT_RGBA8)
	var lit_pixels := 0
	for y in range(0, image.get_height(), 8):
		for x in range(0, image.get_width(), 8):
			var color := image.get_pixel(x, y)
			if color.a > 0.01 and maxf(color.r, maxf(color.g, color.b)) > 0.02:
				lit_pixels += 1
	return lit_pixels


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
