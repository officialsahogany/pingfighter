extends SceneTree

const Art := preload("res://scripts/tower_ascent/tower_sanjeok_portrait_art.gd")
const Catalog := preload("res://scripts/tower_ascent/tower_scripted_event_catalog.gd")
const Background := preload("res://scripts/tower_ascent/tower_noncombat_node_background_catalog.gd")
const Icons := preload("res://scripts/hud/runtime_perk_icon_renderer.gd")
const Renderer := preload("res://scripts/tower_ascent/tower_ascent_flow_renderer.gd")
var _failures: Array[String] = []

class IconCanvas:
	extends Node2D
	var icons: Object
	var drawn := false
	func _draw() -> void:
		drawn = icons.draw_icon(self, "tower_ember_capacity", Rect2(0, 0, 90, 90))


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var catalog := Catalog.new()
	_expect(catalog.validate_registry().accepted, "production catalog schema")
	var descriptor := catalog.get_descriptor("sanjeok")
	_expect(descriptor.presentation.portrait_kind == "sanjeok", "production portrait kind")
	var generic := descriptor.duplicate(true)
	generic.presentation.erase("portrait_kind")
	_expect(Catalog.validate_descriptor(generic).accepted, "missing kind preserves generic schema")
	var invalid := descriptor.duplicate(true)
	invalid.presentation.portrait_kind = "typo"
	_expect(not Catalog.validate_descriptor(invalid).accepted, "unknown kind rejected")
	var paths: Dictionary = Art.POSE_PATHS.duplicate()
	if OS.get_environment("FB24_C_BAD_PATH") == "1":
		paths["closed_sleeve"] = str(paths["closed_sleeve"]) + ".typo"
	for pose in paths:
		var path := str(paths[pose])
		_expect(ResourceLoader.exists(path, "Texture2D"), "registered portrait exists: " + path)
		if FileAccess.file_exists(path):
			var image := Image.new()
			image.load_png_from_buffer(FileAccess.get_file_as_bytes(path))
			_expect(image.get_size() == Art.PORTRAIT_SIZE, "portrait size 440x708")
	var art := Art.new()
	_expect(art.get_cached_texture("sanjeok", "closed_sleeve") == null, "cold lookup does not load")
	while not art.prewarm_step():
		pass
	for pose in Art.POSE_PATHS:
		_expect(art.get_cached_texture("sanjeok", pose) != null, "prewarm pose: " + str(pose))
	_expect(art.get_cached_texture("generic_npc", "closed_sleeve") == null, "generic uses procedural fallback")
	var frame := Rect2(42, 118, 220, 354)
	_expect(Art.contain_rect(frame, Vector2(440, 708)).is_equal_approx(frame), "contain keeps frame geometry")
	var renderer := Renderer.new(false)
	renderer.set("_boot_asset_step", 10)
	var calls := 0
	while not renderer.prewarm_boot_assets_step():
		calls += 1
		_expect(calls < 4, "bounded production prewarm phase")
		if calls >= 4:
			break
	var warmed: Object = renderer.get("_sanjeok_portrait_art")
	_expect(warmed.get_cached_texture("sanjeok", "sleeve_raised") != null, "production boot owns all portraits")
	var background := Background.new()
	var state := background.prewarm_node_kind("sanjeok")
	_expect(state.source == "bitmap" and state.texture != null, "production background bitmap")
	if state.texture != null:
		_expect(state.texture.get_width() * state.texture.get_height() <= Background.LOSSLESS_BACKGROUND_PIXEL_LIMIT, "background 1.6MP limit")
	var missing := Background.new(func(_path: String) -> bool: return false)
	var fallback := missing.prewarm_node_kind("sanjeok")
	_expect(fallback.source == "procedural" and fallback.ready, "missing background restores procedural route")
	_expect(fallback.fallback_path == "procedural://tower/noncombat/sanjeok", "original fallback path")
	var icons := Icons.new()
	var icon_path: String = Icons.PERK_ICON_PATHS.get("tower_ember_capacity", "")
	_expect(ResourceLoader.exists(icon_path), "registered ember icon exists")
	var jobs: Array = icons.call("_build_prewarm_asset_jobs")
	_expect(jobs.has({"type": "texture", "path": icon_path}), "real boot job table includes icon")
	_expect(jobs.has({"type": "source", "id": "tower_ember_capacity"}), "real boot job table includes source")
	icons.set("_prewarm_asset_jobs", [{"type": "texture", "path": icon_path}, {"type": "source", "id": "tower_ember_capacity"}])
	icons.prewarm_assets()
	_expect(icons.has_icon("tower_ember_capacity"), "warm has_icon true")
	var canvas := IconCanvas.new()
	canvas.icons = icons
	root.add_child(canvas)
	canvas.queue_redraw()
	for _i in range(3):
		await process_frame
	_expect(canvas.drawn, "production draw_icon returns true")
	canvas.queue_free()
	if _failures.is_empty():
		print("feedback24_c_art_wiring: bitmap=1 poses=3 boot_prewarm=1 contain=1 icon_draw=1 generic_fallback=1 missing_bitmap_fallback=1 schema_reverse=1")
		print("feedback24_c_art_wiring_smoke: ok")
	else:
		for failure in _failures:
			push_error(failure)
	quit(0 if _failures.is_empty() else 1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
