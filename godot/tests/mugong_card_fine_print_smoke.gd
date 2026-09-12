extends SceneTree

const Catalog := preload("res://scripts/characters/runtime_perk_catalog.gd")
const Renderer := preload("res://scripts/hud/runtime_perk_overlay_renderer.gd")
const Copy := preload("res://scripts/hud/runtime_perk_tooltip_copy.gd")
const Info := preload("res://scripts/hud/character_info_overlay_support.gd")
const Presenter := preload("res://scripts/hud/character_info_overlay_perk_presenter.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")

var _failures: Array[String] = []


class TooltipCanvas:
	extends Node2D
	var renderer := Renderer.new()
	var info := Info.new()
	var skill: Dictionary = {}
	var hover_data: Dictionary = {}
	var painted := false

	func _draw() -> void:
		renderer._draw_perk_status_tooltip(self, skill, Rect2(900, 1000, 50, 50), Vector2(2020, 1246))
		info._draw_tooltip(self, hover_data, Vector2(600, 800), Vector2(2020, 1246), renderer._get_font())
		painted = true


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	LanguageSettings.set_test_locale_override("ko")
	root.size = Vector2i(2020, 1246)
	var skill := Catalog.new().get_perk_data("item_recycle")
	skill["level"] = 1
	skill["description"] = str((skill["descriptions"] as Dictionary)[1])
	var ids: Array[String] = []
	var colors: Array[Color] = []
	var borders: Array[Color] = []
	var hover_borders: Array[Color] = []
	var levels: Array[String] = []
	var level_colors: Array[Color] = []
	var titles: Array[String] = []
	var bodies: Array[String] = []
	var details: Array[String] = []
	Presenter.refresh_draw_arrays([skill], ids, colors, borders, hover_borders, levels, level_colors, titles, bodies, details, Color.WHITE, func(_data: Dictionary) -> String: return "1성", func(_data: Dictionary) -> Color: return Color.WHITE)
	var unpacked := Copy.unpack_detail(details[0])
	_expect(str(unpacked["detail"]) == str(skill["detail"]), "character-info cache must retain the approved detail")
	_expect(str(unpacked["fine_print"]) == str(skill["fine_print"]), "character-info cache must carry fine_print separately")
	var canvas := TooltipCanvas.new()
	canvas.skill = skill
	canvas.hover_data = {
		"title": titles[0], "subtitle": "1성", "body": unpacked["detail"],
		"fine_print": unpacked["fine_print"], "tooltip_kind": "perk",
		"roll_options": Presenter.build_perk_stat_entries(bodies[0], str(unpacked["detail"])),
		"right_header": Presenter.PERK_STAT_HEADER,
	}
	root.add_child(canvas)
	canvas.queue_redraw()
	for _index in 4:
		await process_frame
	_expect(canvas.painted, "production tooltip draw must execute")
	_verify_receipt(canvas.renderer._last_perk_tooltip_copy_rows, "status tooltip")
	_verify_receipt(canvas.hover_data.get("_mugong_copy_rows", {}), "character-info dual tooltip")
	canvas.hover_data.erase("roll_options")
	canvas.queue_redraw()
	for _index in 3:
		await process_frame
	_verify_receipt(canvas.hover_data.get("_mugong_copy_rows", {}), "character-info single tooltip")
	var omitted: Dictionary = canvas.renderer._perk_tooltip_body_rows(str(skill["detail"]), str(skill["fine_print"]).repeat(40), 276.0, 6)
	_expect(bool(omitted.get("fine_print_omitted", false)), "over-budget fine_print must be omitted as a whole")
	_expect(int(omitted.get("fine_print_appended_line_count", -1)) == 0, "over-budget fine_print must append zero rows")
	var empty: Dictionary = canvas.renderer._perk_tooltip_body_rows(str(skill["detail"]), "", 276.0, 6)
	_expect(omitted["lines"] == empty["lines"], "omission must preserve the entire original detail and add no gap")
	canvas.queue_free()
	await process_frame
	LanguageSettings.set_test_locale_override("")
	ProjectResourceLoader.clear_caches()
	if _failures.is_empty():
		print("mugong_card_fine_print_smoke: ok")
		quit(0)
	else:
		for failure: String in _failures:
			push_error(failure)
		quit(1)


func _verify_receipt(receipt: Dictionary, label: String) -> void:
	var source := int(receipt.get("fine_print_source_line_count", 0))
	_expect(source > 0, label + " must wrap fine_print")
	_expect(int(receipt.get("fine_print_appended_line_count", -1)) == source, label + " must append all fine_print rows")
	_expect(int(receipt.get("drawn_line_count", -1)) == int(receipt.get("appended_line_count", -2)), label + " must draw the actual appended rows")
	_expect(int(receipt.get("appended_line_count", 999)) <= int(receipt.get("line_limit", 0)), label + " must fit the row budget")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
