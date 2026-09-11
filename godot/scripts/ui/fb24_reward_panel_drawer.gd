extends RefCounted

const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const PATH := "res://assets/ui/hud/fb24_d/reward_upgrade_panel_imagegen_v1.png"
const SOURCE_SIZE := Vector2(2142, 302)
const TITLE_SOURCE := Rect2(188, 14, 370, 58)
const INFO_SOURCE := Rect2(1636, 110, 340, 120)
const SLOT_SOURCE := Rect2(161, 94, 1410, 150)
var texture: Texture2D


func prewarm() -> void:
	if texture == null:
		texture = Loader.load_imported_texture(PATH)


func prewarm_step() -> bool:
	if texture != null:
		return true
	var result: Dictionary = Loader.prewarm_texture_threaded_step(PATH)
	if not bool(result.get("done", false)):
		return false
	texture = result.get("texture") as Texture2D
	return true


func draw(canvas: CanvasItem, rect: Rect2) -> bool:
	if texture == null:
		return false
	var scale := minf(rect.size.y / SOURCE_SIZE.y, rect.size.x / 1180.0)
	var left := 630.0 * scale
	var right := 550.0 * scale
	canvas.draw_texture_rect_region(texture, Rect2(rect.position, Vector2(left, rect.size.y)), Rect2(0, 0, 630, 302))
	canvas.draw_texture_rect_region(texture, Rect2(rect.position + Vector2(left, 0), Vector2(rect.size.x - left - right, rect.size.y)), Rect2(630, 0, 962, 302))
	canvas.draw_texture_rect_region(texture, Rect2(Vector2(rect.end.x - right, rect.position.y), Vector2(right, rect.size.y)), Rect2(1592, 0, 550, 302))
	return true


func title_rect(rect: Rect2) -> Rect2:
	var scale := minf(rect.size.y / SOURCE_SIZE.y, rect.size.x / 1180.0)
	return Rect2(rect.position + TITLE_SOURCE.position * scale, TITLE_SOURCE.size * scale)


func information_rect(rect: Rect2) -> Rect2:
	var scale := minf(rect.size.y / SOURCE_SIZE.y, rect.size.x / 1180.0)
	return Rect2(Vector2(rect.end.x - (SOURCE_SIZE.x - INFO_SOURCE.position.x) * scale, rect.position.y + INFO_SOURCE.position.y * scale), INFO_SOURCE.size * scale)
