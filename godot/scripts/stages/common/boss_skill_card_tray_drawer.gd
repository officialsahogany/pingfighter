extends RefCounted

const RetainedHud := preload("res://scripts/hud/pillar_hud_retained_host.gd")
const KEY_FIELDS := ["rect", "texture"]

const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const Spec := preload("res://scripts/stages/common/boss_skill_card_hud_spec.gd")
const PATH := "res://assets/ui/hud/boss_skill_card_tray_painterly_imagegen_v2.png"
# Original 1254px RGBA source; exclude transparent padding without rewriting it.
# Caps include both lotus ornaments and corner keys; only quiet rails stretch.
const SOURCE_X := [112.0, 208.0, 1050.0, 1142.0]
const SOURCE_Y := [66.0, 305.0, 944.0, 1214.0]
static var _texture: Texture2D


static func prewarm() -> void:
	if _texture == null:
		_texture = Loader.load_imported_texture(PATH)


static func prewarm_step() -> bool:
	if _texture != null:
		return true
	var result: Dictionary = Loader.prewarm_texture_threaded_step(PATH, "", "", Loader.THREADED_TEXTURE_PREWARM_MAX_MSEC, Loader.THREADED_TEXTURE_PREWARM_MAX_POLLS, false, true)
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
	# Source-measured 9-patch: quiet spans stretch, caps keep their height.
	var xs := [rect.position.x, stack.position.x, stack.end.x, rect.end.x]
	var ys := [rect.position.y, stack.position.y, stack.end.y, rect.end.y]
	for row in range(3):
		for col in range(3):
			var target := Rect2(xs[col], ys[row], xs[col + 1] - xs[col], ys[row + 1] - ys[row])
			var source := Rect2(SOURCE_X[col], SOURCE_Y[row], SOURCE_X[col + 1] - SOURCE_X[col], SOURCE_Y[row + 1] - SOURCE_Y[row])
			if target.has_area():
				canvas.draw_texture_rect_region(_texture, target, source)
	return rect


static func draw_state_fill(canvas: CanvasItem, rect: Rect2, color: Color, strength: float = 0.16) -> void:
	canvas.draw_rect(rect, Color(color.r, color.g, color.b, color.a * strength), true)
