extends RefCounted

const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const Chrome := preload("res://scripts/items/pandora_casket_chrome_drawer.gd")
const Layout := preload("res://scripts/items/pandora_casket_layout.gd")
const OpenFxHost := preload("res://scripts/effects/pandora_casket_open_fx_host.gd")
const RenderQuality := preload("res://scripts/core/battle_render_quality.gd")
var chrome := Chrome.new()
# 개함 연출 호스트(피드백25 E2). 장착 런의 C 크롬 프리웜 게이트에서만 만들어 배틀 캔버스에 붙이고,
# 이 렌더러가 소유한다(캔버스가 먼저 해제되면 다음 프리웜이 새로 만든다).
var open_fx: Node2D = null

const LanguageSettings := preload("res://scripts/core/language_settings.gd")


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(open_fx):
		open_fx.tear_down()
		if open_fx.get_parent() != null:
			open_fx.get_parent().remove_child(open_fx)
		open_fx.free()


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
	# E2 pass after C's immediate draw: the top_level host renders above the casket.
	if is_instance_valid(open_fx):
		if open_fx.get_parent() == null and canvas.is_inside_tree():
			open_fx.attach(canvas)
		open_fx.sync(selection_state, chrome.textures[0], view_size,
			RenderQuality.is_fps_cap_lod_active() or RenderQuality.is_high_refresh_lod_active())


# Same equipped-only gate as the chrome textures. Unequipped runs never create the host.
func prewarm_open_fx_step(equipped: bool, owner: Object) -> bool:
	if not equipped or not (owner is Node):
		return true
	if not is_instance_valid(open_fx):
		open_fx = OpenFxHost.new()
	if open_fx.get_parent() == null:
		open_fx.attach(owner)
	return bool(open_fx.prewarm())


func is_open_fx_prewarm_pending(equipped: bool) -> bool:
	return equipped and (not is_instance_valid(open_fx) or not bool(open_fx.is_prewarmed()))


func retire_open_fx() -> void:
	if is_instance_valid(open_fx) and open_fx.playing:
		open_fx.tear_down()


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
