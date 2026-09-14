extends SceneTree

const Pixel := preload("res://scripts/resources/smasher_pixel_textures.gd")
const Insets := preload("res://scripts/resources/player_sprite_body_insets.gd")
const Resources := preload("res://scripts/resources/battle_resources.gd")
const Wall := preload("res://scripts/characters/player_sprite_wall_slide.gd")
var _failures: Array[String] = []


func _init() -> void:
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/sprites/smasher/hanmiryang_pixel_cloud_v2_manifest.json"))
	var specs: Array = Resources.new()._get_smasher_player_texture_specs(false)
	var spec_paths: Array[String] = []
	for spec: Dictionary in specs:
		spec_paths.append(str(spec.get("path", "")))
	var total := 0
	for sheet: Dictionary in manifest.sheets:
		var path: String = sheet.path
		_expect(FileAccess.file_exists(path) and path in spec_paths and Pixel.is_pixel_path(path), "prewarm file_exists/route: " + path)
		_expect(FileAccess.get_sha256(path) == sheet.sha256, "approved bytes: " + path)
		var grid: Array = sheet.grid
		var frames := int(grid[2])
		var source := Image.load_from_file(path)
		_expect(source != null and source.get_size() == Vector2i(640, 640 if frames == 16 else 320), "declared grid: " + path)
		var horizontal := Vector2(1, 1)
		var vertical := Vector2(1, 1)
		var texture: Texture2D = Pixel.prepare(path, load(path))
		_expect(texture is CanvasTexture and texture.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "nearest sampling: " + path)
		for frame in range(frames):
			@warning_ignore("integer_division")
			var region := Rect2i((frame % 4) * 160, (frame / 4) * 160, 160, 160)
			var bounds := source.get_region(region).get_used_rect()
			var h := Vector2(bounds.position.x, 160 - bounds.end.x) / 160.0
			var v := Vector2(bounds.position.y, 160 - bounds.end.y) / 160.0
			horizontal = Vector2(minf(horizontal.x, h.x), minf(horizontal.y, h.y))
			vertical = Vector2(minf(vertical.x, v.x), minf(vertical.y, v.y))
			_expect(minf(minf(h.x, h.y), minf(v.x, v.y)) * 160.0 >= 4.0, "cell margin: %s frame=%d" % [path, frame])
			if frames == 8:
				_expect(Wall.get_sheet_inset_ratios(texture, false, Rect2(region)).is_equal_approx(h), "per-frame measured inset: " + path)
			total += 1
		_expect(Insets.SHEET_BODY_INSET_RATIOS[path].is_equal_approx(horizontal), "measured horizontal inset: " + path)
		_expect(Insets.SHEET_VERTICAL_INSET_RATIOS[path].is_equal_approx(vertical), "measured vertical inset: " + path)
	_expect(total == 56, "five sheets / 56 frames")
	if not _failures.is_empty():
		for failure in _failures:
			push_error(failure)
		quit(1)
		return
	print("smasher_cloud_promotion_smoke: ok sheets=5 frames=56 alpha_insets=measured prewarm=file_exists nearest=true")
	quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
