extends RefCounted

const RetainedHud := preload("res://scripts/hud/pillar_hud_retained_host.gd")
const KEY_FIELDS := ["rect", "texture"]

const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const Spec := preload("res://scripts/stages/common/boss_skill_card_hud_spec.gd")
const PATH := "res://assets/ui/hud/fb24_d/boss_skill_card_tray_imagegen_v1.png"
static var _texture: Texture2D


static func prewarm() -> void:
	if _texture == null:
		_texture = Loader.load_imported_texture(PATH)


static func prewarm_step() -> bool:
	if _texture != null:
		return true
	var result: Dictionary = Loader.prewarm_texture_threaded_step(PATH)
	if not bool(result.get("done", false)):
		return false
	_texture = result.get("texture") as Texture2D
	return true


static func draw_stack(canvas: CanvasItem, context: Dictionary, stack: Rect2) -> Rect2:
	var rect := Spec.get_tray_rect(stack, context)
	if _texture == null or not rect.has_area():
		return rect
	if RetainedHud.is_active(canvas):
		var slot := RetainedHud.take_boss_slots(canvas, 1, "tray")
		var key: Array = [rect, _texture]
		if not RetainedHud.reuse(canvas, slot, key, KEY_FIELDS):
			RetainedHud.dispatch(canvas, slot, draw_stack, [context, stack], key)
		return rect
	var scale := rect.size.x / 761.0
	var top := minf(444.0 * scale, rect.size.y * 0.52)
	var bottom := minf(410.0 * scale, rect.size.y - top)
	canvas.draw_texture_rect_region(_texture, Rect2(rect.position, Vector2(rect.size.x, top)), Rect2(0, 0, 761, 444))
	var middle := rect.size.y - top - bottom
	if middle > 0.0:
		canvas.draw_texture_rect_region(_texture, Rect2(rect.position + Vector2(0, top), Vector2(rect.size.x, middle)), Rect2(0, 444, 761, 500))
	canvas.draw_texture_rect_region(_texture, Rect2(Vector2(rect.position.x, rect.end.y - bottom), Vector2(rect.size.x, bottom)), Rect2(0, 944, 761, 410))
	return rect


static func draw_state_fill(canvas: CanvasItem, rect: Rect2, color: Color, strength: float = 0.16) -> void:
	canvas.draw_rect(rect, Color(color.r, color.g, color.b, color.a * strength), true)
