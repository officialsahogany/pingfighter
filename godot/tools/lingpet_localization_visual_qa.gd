extends SceneTree

const LS := preload("res://scripts/core/language_settings.gd")
const CATALOG := preload("res://scripts/lingpet/lingpet_catalog.gd")
const CARDS := preload("res://scripts/hud/character_info_overlay_lingpet_card_specs.gd")
const FIXTURE := preload("res://tests/lingpet_localization_fixture.gd")
const OVERLAY := preload("res://scripts/hud/character_info_overlay.gd")
const VALUES := preload("res://scripts/hud/character_info_overlay_value_utils.gd")
const TEXT_UTILS := preload("res://scripts/hud/character_info_overlay_text_utils.gd")
const GAME_SIZE := Vector2i(2020, 1246)
const VIEW_SIZE := Vector2(760, 750)


class CaptureCanvas:
	extends Node2D
	var overlay := OVERLAY.new()
	var data: Dictionary = {}
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(GAME_SIZE)), Color("18171c"))
		var scale_factor := float(GAME_SIZE.y) / VIEW_SIZE.y
		draw_set_transform(Vector2((float(GAME_SIZE.x) - VIEW_SIZE.x * scale_factor) * 0.5, 0), 0, Vector2.ONE * scale_factor)
		overlay._draw_tooltip(self, data, Vector2(115, 100), VIEW_SIZE, ThemeDB.fallback_font)
		draw_set_transform(Vector2.ZERO)


func _init() -> void:
	root.unfocusable = true
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless") or RenderingServer.get_rendering_device() == null:
		_fail("windowed Vulkan renderer required")
		return
	var output_dir := OS.get_environment("GUARDIAN_LOCALIZATION_QA_OUTPUT_DIR")
	var locale := OS.get_environment("GUARDIAN_LOCALIZATION_QA_LOCALE")
	if output_dir.is_empty() or locale not in LS.SUPPORTED_LANGUAGES:
		_fail("unique output directory and locale required")
		return
	LS.set_test_locale_override(locale)
	root.size = Vector2i(1280, 800)
	var viewport := SubViewport.new()
	viewport.size = GAME_SIZE
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var canvas := CaptureCanvas.new()
	viewport.add_child(canvas)
	var entries: Dictionary = {}
	for pet_id: String in CATALOG.get_pet_ids():
		var panel := FIXTURE.build_panel(pet_id)
		entries["pet_" + pet_id] = {"title": panel["title"], "subtitle": panel["subtitle"], "body": panel["body"]}
		for skill: Dictionary in CATALOG.get_active_skill_pool(pet_id):
			entries[str(skill["id"])] = CARDS.unlock_candidate_spec(pet_id, "active", str(skill["id"]), Color.GREEN, Color.CYAN)
			for card: Dictionary in CARDS.get_skill_specs(FIXTURE.build_panel(pet_id, str(skill["id"]), "", 5), Color.GREEN):
				entries["owned_" + str(card["id"])] = card
		for skill: Dictionary in CATALOG.get_passive_skill_pool(pet_id):
			entries[str(skill["id"])] = CARDS.unlock_candidate_spec(pet_id, "passive", str(skill["id"]), Color.GREEN, Color.CYAN)
			for card: Dictionary in CARDS.get_skill_specs(FIXTURE.build_panel(pet_id, "", str(skill["id"]), 5), Color.GREEN):
				entries["owned_" + str(card["id"])] = card
	var measurements: Dictionary = {}
	var ordered: Array[Dictionary] = []
	for id: String in entries:
		var layout := _measure(canvas.overlay, entries[id])
		measurements[id] = layout
		if not bool(layout["fits"]):
			_fail(locale + " " + id + " tooltip truncation: " + JSON.stringify(layout))
			return
		ordered.append({"id": id, "height": layout["height"]})
	ordered.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["height"]) > float(b["height"]))
	var capture_ids: Array[String] = ["lingpet_starlight_tracking"]
	for index in mini(4, ordered.size()):
		capture_ids.append(str(ordered[index]["id"]))
	for id: String in capture_ids:
		canvas.data = entries[id]
		canvas.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
		var capture := viewport.get_texture().get_image()
		if capture == null or capture.is_empty() or capture.save_png(output_dir.path_join(locale + "_" + id + ".png")) != OK:
			_fail("capture failed: " + id)
			return
	var evidence := FileAccess.open(output_dir.path_join(locale + "_layouts.json"), FileAccess.WRITE)
	evidence.store_string(JSON.stringify({"locale": locale, "entries": entries, "measurements": measurements, "captures": capture_ids}, "\t"))
	evidence.close()
	canvas.queue_free()
	viewport.queue_free()
	LS.set_test_locale_override("")
	await process_frame
	print("lingpet_localization_visual_qa: ok layouts=%d captures=%d resolution=2020x1246" % [entries.size(), capture_ids.size()])
	quit(0)


func _measure(overlay: RefCounted, data: Dictionary) -> Dictionary:
	var font := ThemeDB.fallback_font
	var title := str(data["title"])
	var subtitle := str(data["subtitle"])
	var body := str(data["body"])
	var width := VALUES.tooltip_width(font, title, subtitle, body, VIEW_SIZE, Callable(overlay, "_text_size"))
	var title_lines: Array = overlay._wrap_text_to_width(font, title, 15, width - 28, 512)
	var subtitle_lines: Array = overlay._wrap_text_to_width(font, subtitle, 12, width - 28, 512)
	var body_lines: Array = overlay._wrap_text_to_width(font, body, 13, width - 28, 512)
	var fixed_height := 38.0 + float(title_lines.size() + subtitle_lines.size()) * 20
	var body_limit := maxi(1, int(floor((VIEW_SIZE.y - 16 - fixed_height) / 20)))
	var drawn_body: Array = overlay._wrap_text_to_width(font, body, 13, width - 28, body_limit)
	var max_line_width := 0.0
	var prohibited_breaks := 0
	for pair: Array in [[title_lines, 15], [subtitle_lines, 12], [body_lines, 13]]:
		for line: String in pair[0]:
			max_line_width = maxf(max_line_width, overlay._text_size(font, line, int(pair[1])).x)
			if LS.get_language() in ["zh", "ja"] and not line.is_empty():
				if TEXT_UTILS.CJK_LINE_START_PROHIBITED.contains(line.left(1)) or TEXT_UTILS.CJK_LINE_END_PROHIBITED.contains(line.right(1)):
					prohibited_breaks += 1
	var height := fixed_height + body_lines.size() * 20
	return {
		"width": width, "height": height, "title_lines": title_lines.size(),
		"subtitle_lines": subtitle_lines.size(), "body_lines": body_lines.size(),
		"max_line_width": max_line_width,
		"prohibited_breaks": prohibited_breaks,
		"fits": title_lines.size() <= 2 and subtitle_lines.size() <= 2 and drawn_body == body_lines and max_line_width <= width - 27 and height <= VIEW_SIZE.y - 16 and prohibited_breaks == 0,
	}


func _fail(message: String) -> void:
	push_error("lingpet_localization_visual_qa: " + message)
	LS.set_test_locale_override("")
	quit(1)
