extends RefCounted

const Identity := preload("res://scripts/tower_ascent/tower_sanjeok_combat_identity.gd")
const ROOT := "res://assets/sprites/tower/combat/sanjeok/map/"
const PATHS := {
	"sanjeok_map_floor_texture": ROOT + "sanjeok_stockade_floor_v1.png",
	"sanjeok_map_outer_texture": ROOT + "sanjeok_stockade_outer_v1.png",
	"sanjeok_map_border_texture": ROOT + "sanjeok_stockade_border_v1.png",
}
# Source-space opening, measured from the accepted transparent timber frame.
const FRAME_WINDOW := Rect2(150, 150, 954, 954)


static func texture_specs() -> Array:
	var specs: Array = []
	for key: String in PATHS:
		specs.append({"keys": [key], "path": PATHS[key], "optional": false, "prefer_imported": true})
	return specs


static func ready(textures: Dictionary) -> bool:
	for key: String in PATHS:
		if not textures.get(key) is Texture2D: return false
	return true


static func apply(context: Dictionary, textures: Dictionary, encounter_id: String) -> void:
	if encounter_id != "sanjeok" or int(context.get("current_stage", 0)) != 1 or str(context.get("stage1_boss_variant", "")) != "podo" or not ready(textures):
		return
	context["sanjeok_map_active"] = true
	context["stage1_center_background_texture"] = textures["sanjeok_map_floor_texture"]


static func selected(context: Dictionary, registry: Object) -> bool:
	return Identity.skill_variant(registry, int(context.get("current_stage", 0)), str(context.get("stage1_boss_variant", ""))) == "sanjeok" and ready(context.get("textures", {}))


static func draw_outer(canvas: CanvasItem, context: Dictionary, registry: Object) -> bool:
	if not selected(context, registry): return false
	var textures: Dictionary = context["textures"]
	var outer: Texture2D = textures["sanjeok_map_outer_texture"]
	var view: Vector2 = context.get("view_size", Vector2.ZERO)
	var game := Rect2(context.get("game_offset", Vector2.ZERO), context.get("game_size", Vector2.ZERO))
	var half := Vector2(outer.get_width() * 0.5, outer.get_height())
	_draw_cover(canvas, outer, Rect2(0, 0, maxf(0, game.position.x), view.y), Rect2(Vector2.ZERO, half))
	_draw_cover(canvas, outer, Rect2(game.end.x, 0, maxf(0, view.x - game.end.x), view.y), Rect2(Vector2(half.x, 0), half))
	_draw_cover(canvas, outer, Rect2(game.position.x, 0, game.size.x, maxf(0, game.position.y)), Rect2(Vector2.ZERO, outer.get_size()))
	_draw_cover(canvas, outer, Rect2(game.position.x, game.end.y, game.size.x, maxf(0, view.y - game.end.y)), Rect2(Vector2.ZERO, outer.get_size()))
	return true


static func draw_border(canvas: CanvasItem, context: Dictionary, registry: Object) -> bool:
	if not selected(context, registry): return false
	var textures: Dictionary = context["textures"]
	var border: Texture2D = textures["sanjeok_map_border_texture"]
	var game := Rect2(context.get("game_offset", Vector2.ZERO), context.get("game_size", Vector2.ZERO))
	var scale := game.size / FRAME_WINDOW.size
	canvas.draw_texture_rect(border, Rect2(game.position - FRAME_WINDOW.position * scale, border.get_size() * scale), false)
	return true


static func _draw_cover(canvas: CanvasItem, texture: Texture2D, target: Rect2, source: Rect2) -> void:
	if not target.has_area(): return
	var scale := maxf(target.size.x / source.size.x, target.size.y / source.size.y)
	var crop := target.size / scale
	canvas.draw_texture_rect_region(texture, target, Rect2(source.position + (source.size - crop) * 0.5, crop))
