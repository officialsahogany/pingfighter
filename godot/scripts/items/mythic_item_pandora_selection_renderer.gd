extends RefCounted

const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const Chrome := preload("res://scripts/items/pandora_casket_chrome_drawer.gd")
const Layout := preload("res://scripts/items/pandora_casket_layout.gd")
var chrome := Chrome.new()

const LanguageSettings := preload("res://scripts/core/language_settings.gd")


func draw_selection_overlay(
	canvas: CanvasItem,
	selection_state: Object,
	_icon_texture_cache: Dictionary,
	view_size: Vector2,
	_active_item_korean_names: Dictionary,
	card_count: int
) -> void:
	if canvas == null or selection_state == null or not selection_state.is_active():
		return
	chrome.draw(canvas, selection_state, view_size, card_count)


func get_choice_source_label(item_data: Dictionary) -> String:
	match str(item_data.get("pandora_source", item_data.get("type", "active"))):
		"mythic":
			return LanguageSettings.translate_text("신화")
		"passive":
			return LanguageSettings.translate_text("패시브")
		_:
			return LanguageSettings.translate_text("액티브")


func get_choice_source_color(item_data: Dictionary) -> Color:
	match str(item_data.get("pandora_source", item_data.get("type", "active"))):
		"mythic":
			return Color(1.0, 0.72, 0.24, 1.0)
		"passive":
			return Color(0.38, 0.82, 1.0, 1.0)
		_:
			return Color(0.74, 0.55, 1.0, 1.0)


func get_choice_title(item_data: Dictionary, active_item_korean_names: Dictionary) -> String:
	var item_name: String = str(item_data.get("name", ""))
	if active_item_korean_names.has(item_name):
		return LanguageSettings.translate_text(str(active_item_korean_names[item_name]))
	for key in ["korean_name", "display_name", "name"]:
		var value: String = str(item_data.get(key, ""))
		if value != "":
			return LanguageSettings.translate_text(value)
	return "???"


func get_choice_icon_texture(item_data: Dictionary, icon_texture_cache: Dictionary) -> Texture2D:
	var path: String = str(item_data.get("icon_path", ""))
	if path == "":
		return null
	if icon_texture_cache.has(path):
		var cached: Variant = icon_texture_cache[path]
		return cached if cached is Texture2D else null
	var texture: Texture2D = ProjectResourceLoader.load_texture(path)
	icon_texture_cache[path] = texture
	return texture


func get_card_rect(index: int, view_size: Vector2, card_count: int) -> Rect2:
	return Layout.card_rect(index, view_size, card_count)


func get_card_index_at(position: Vector2, view_size: Vector2, card_count: int) -> int:
	for i in range(card_count):
		if get_card_rect(i, view_size, card_count).has_point(position):
			return i
	return -1


func _get_dict(value: Variant) -> Dictionary:
	return value if value is Dictionary else {}
