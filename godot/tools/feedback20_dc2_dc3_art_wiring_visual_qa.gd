extends SceneTree

const CharacterSelectData := preload("res://scripts/ui/character_select_data.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const RuntimePerkIconRenderer := preload("res://scripts/hud/runtime_perk_icon_renderer.gd")

const VIEW_SIZE := Vector2i(1180, 680)
const OUTPUT_DIR := "res://.godot/codex_captures/feedback20_dc2_art_wiring"
const ICON_CAPTURE := "serin_approved_icons_character_select_manual_tab_1180x680.png"
const ICON_IDS: Array[String] = ["shadow_step", "marshal_kick", "blade_rush"]
const ICON_NAMES: Array[String] = ["ZANYEONG HOESINBO", "DEUNGBYEOK BIRYONGGAK", "JAHAGONGIN"]


class IconEvidenceCanvas:
	extends Node2D

	var icon_renderer := RuntimePerkIconRenderer.new()
	var character_select_paths: Array = []
	var draw_calls := 0
	var all_runtime_icons_drawn := false

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), Color("070b13"))
		draw_string(ThemeDB.fallback_font, Vector2(34.0, 44.0), "FEEDBACK20 DC-2 / APPROVED SERIN ICON WIRING", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 26, Color("f1d67b"))
		_draw_context_panel(Rect2(30.0, 72.0, 1120.0, 176.0), "CHARACTER SELECT TOOLTIP", "character_select_data.gd / skill_icon_paths")
		_draw_context_panel(Rect2(30.0, 258.0, 1120.0, 176.0), "MANUAL", "runtime_perk_icon_renderer.gd")
		_draw_context_panel(Rect2(30.0, 444.0, 1120.0, 206.0), "TAB", "runtime_perk_icon_renderer.gd")
		draw_calls = 0
		all_runtime_icons_drawn = true
		for index in range(ICON_IDS.size()):
			var center_x := 355.0 + float(index) * 300.0
			var select_rect := Rect2(Vector2(center_x - 54.0, 102.0), Vector2(108.0, 108.0))
			var select_texture := ProjectResourceLoader.load_texture(str(character_select_paths[index]))
			if select_texture != null:
				draw_texture_rect(select_texture, select_rect, false)
			var manual_rect := Rect2(Vector2(center_x - 50.0, 290.0), Vector2(100.0, 100.0))
			var tab_rect := Rect2(Vector2(center_x - 58.0, 480.0), Vector2(116.0, 116.0))
			var manual_drawn := icon_renderer.draw_icon(self, ICON_IDS[index], manual_rect, 1.0, true)
			var tab_drawn := icon_renderer.draw_icon(self, ICON_IDS[index], tab_rect, 1.0, true)
			draw_calls += 2
			all_runtime_icons_drawn = all_runtime_icons_drawn and manual_drawn and tab_drawn and select_texture != null
			_draw_centered(ICON_NAMES[index], center_x, 232.0, 14, Color("dce8f7"))
			_draw_centered(ICON_NAMES[index], center_x, 420.0, 14, Color("dce8f7"))
			_draw_centered(ICON_NAMES[index], center_x, 628.0, 14, Color("dce8f7"))

	func _draw_context_panel(rect: Rect2, title: String, owner: String) -> void:
		draw_rect(rect, Color(0.045, 0.068, 0.11, 0.98))
		draw_rect(rect, Color(0.38, 0.55, 0.78, 0.74), false, 2.0)
		draw_string(ThemeDB.fallback_font, rect.position + Vector2(16.0, 30.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 19, Color("f3f6fb"))
		draw_string(ThemeDB.fallback_font, rect.position + Vector2(16.0, 51.0), owner, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 11, Color("8da5bf"))

	func _draw_centered(text: String, center_x: float, y: float, size: int, color: Color) -> void:
		var width := ThemeDB.fallback_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size).x
		draw_string(ThemeDB.fallback_font, Vector2(center_x - width * 0.5, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size, color)


var _failed := false


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		_fail("requires a real window")
		return
	if RenderingServer.get_rendering_device() == null:
		_fail("requires Vulkan")
		return
	var output_dir := ProjectSettings.globalize_path(OUTPUT_DIR)
	if DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		_fail("capture directory creation failed")
		return
	if not await _capture_icons(output_dir.path_join(ICON_CAPTURE)):
		return
	print("feedback20_dc2_icon_art_wiring_visual_qa: icons=3 contexts=3")
	print("feedback20_dc2_icon_art_wiring_visual_qa: vulkan=ok")
	print("feedback20_dc2_icon_art_wiring_visual_qa: evidence_icons=%s" % output_dir.path_join(ICON_CAPTURE))
	print("feedback20_dc2_icon_art_wiring_visual_qa: ok")
	quit(0)


func _capture_icons(path: String) -> bool:
	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var canvas := IconEvidenceCanvas.new()
	canvas.character_select_paths = _viper_select_paths()
	if canvas.character_select_paths.size() != 3:
		_fail("character-select production data did not expose three approved paths")
		return false
	viewport.add_child(canvas)
	canvas.queue_redraw()
	for _frame in range(4):
		await process_frame
	await RenderingServer.frame_post_draw
	if canvas.draw_calls != 6 or not canvas.all_runtime_icons_drawn:
		_fail("three production icon routes did not draw across all three contexts")
		return false
	var image := viewport.get_texture().get_image()
	if image == null or image.is_empty():
		_fail("Vulkan capture was empty")
		return false
	if image.save_png(path) != OK:
		_fail("Vulkan capture save failed: %s" % path)
		return false
	viewport.free()
	return true


func _viper_select_paths() -> Array:
	for character_value in CharacterSelectData.get_characters():
		if character_value is Dictionary and str(character_value.get("id", "")) == "viper":
			return character_value.get("skill_icon_paths", [])
	return []


func _fail(message: String) -> void:
	if _failed:
		return
	_failed = true
	push_error(message)
	quit(1)
