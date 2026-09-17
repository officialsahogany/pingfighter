extends RefCounted

const Identity := preload("res://scripts/tower_ascent/tower_sanjeok_combat_identity.gd")
const ROOT := "res://assets/sprites/tower/combat/sanjeok/map/"
const PATHS := {
	"sanjeok_map_outer_texture": ROOT + "sanjeok_stockade_outer_v1.png",
	"sanjeok_map_border_texture": ROOT + "sanjeok_stockade_border_v1.png",
}
# Fit to opaque timber, not the smaller all-transparent rectangle. Crop away
# everything inside this opening so corner knots never cover playable pixels.
const FRAME_WINDOW := Rect2(114, 110, 1030, 1008)
const FRAME_REGIONS := [
	Rect2(0, 0, 114, 1254), Rect2(1144, 0, 110, 1254),
	Rect2(114, 0, 1030, 110), Rect2(114, 1118, 1030, 136),
]
const FLOOR_COLOR := Color("5b4d3b")
const PLANK_LIGHT := Color("63533d")
const PLANK_DARK := Color("534633")
const PLANK_COLORS := [FLOOR_COLOR, PLANK_LIGHT, PLANK_DARK]
const BRAND_AXES := [Vector2(-0.6, -0.8), Vector2(0.6, -0.8)]
const COURT_LINE := Color(0.76, 0.66, 0.48, 0.32)
const CLUB_SCARS := [Vector3(90, 160, -0.45), Vector3(661, 275, 0.3), Vector3(96, 544, -0.2), Vector3(640, 639, 0.45)]
# Fixed marks stay in the narrow edge strip; the ball's central travel lane is quiet.
const EDGE_STONES := [
	Vector3(19, 96, 3), Vector3(31, 182, 2), Vector3(16, 297, 3),
	Vector3(25, 464, 2), Vector3(18, 598, 3), Vector3(37, 684, 2),
	Vector3(739, 127, 3), Vector3(727, 232, 2), Vector3(742, 408, 3),
	Vector3(730, 550, 2), Vector3(741, 652, 3),
	Vector3(127, 20, 2), Vector3(588, 24, 3),
	Vector3(167, 729, 3), Vector3(633, 732, 2),
]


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


static func draw_floor(canvas: CanvasItem, width: float, height: float) -> void:
	if canvas == null or width <= 0.0 or height <= 0.0: return
	# Direct, static geometry: no source image, cache construction, I/O or RNG.
	canvas.draw_rect(Rect2(0, 0, width, height), FLOOR_COLOR)
	_draw_planks(canvas, width, height)
	# Broad, quiet edge bands blend the deck into the retained timber frame.
	for index in range(5):
		var inset := float(index) * 5.0
		canvas.draw_rect(Rect2(inset, inset, width - inset * 2.0, height - inset * 2.0), Color(0.16, 0.14, 0.10, 0.10), false, 10.0)
	var center := Vector2(width, height) * 0.5
	var radius := minf(width, height) * 0.14
	var scale := Vector2(width / 760.0, height / 750.0)
	_draw_club_brand(canvas, center, minf(scale.x, scale.y))
	for scar: Vector3 in CLUB_SCARS:
		_draw_club_scar(canvas, Vector2(scar.x, scar.y) * scale, scar.z, minf(scale.x, scale.y))
	canvas.draw_line(Vector2(25, center.y), Vector2(width - 25, center.y), COURT_LINE, 1.25, true)
	canvas.draw_arc(center, radius, 0.0, TAU, 80, COURT_LINE, 1.25, true)
	canvas.draw_circle(center, 2.25, COURT_LINE, true, -1.0, true)
	# Sparse, small pebbles and worn strokes only along the edge of the court.
	for stone: Vector3 in EDGE_STONES:
		var at := Vector2(stone.x, stone.y) * scale
		canvas.draw_circle(at + Vector2(0, 1.5), stone.z + 0.8, Color(0.13, 0.12, 0.09, 0.25), true, -1.0, true)
		canvas.draw_circle(at, stone.z, Color("716955"), true, -1.0, true)
		canvas.draw_line(at + Vector2(-stone.z * 0.5, -1), at + Vector2(stone.z * 0.4, -1), Color(0.63, 0.58, 0.45, 0.45), 1.0, true)


static func _draw_planks(canvas: CanvasItem, width: float, height: float) -> void:
	var board_width := width / 5.0
	var board_height := height / 15.0
	var seam := Color(0.15, 0.12, 0.08, 0.34)
	var grain := Color(0.78, 0.63, 0.40, 0.075)
	for row in range(15):
		var y := float(row) * board_height
		var stagger := board_width * 0.5 if row % 2 == 1 else 0.0
		for column in range(6):
			var left := maxf(0.0, float(column) * board_width - stagger)
			var right := minf(width, float(column + 1) * board_width - stagger)
			if right <= left: continue
			canvas.draw_rect(Rect2(left, y, right - left, board_height), PLANK_COLORS[(row + column * 2) % 3])
			if left > 0.0:
				canvas.draw_line(Vector2(left, y), Vector2(left, y + board_height), seam, 1.0)
			var grain_y := y + board_height * (0.3 if (row + column) % 2 == 0 else 0.7)
			canvas.draw_line(Vector2(left + 9, grain_y), Vector2(right - 12, grain_y + 1.5), grain, 1.0, true)
			if (row * 3 + column) % 7 == 0:
				var knot := Vector2(lerpf(left, right, 0.66), y + board_height * 0.5)
				canvas.draw_arc(knot, 3.5, 0.2, 2.9, 8, seam, 1.0, true)
		canvas.draw_line(Vector2(0, y), Vector2(width, y), seam, 1.0)


static func _draw_club_brand(canvas: CanvasItem, center: Vector2, scale: float) -> void:
	var burn := Color(0.15, 0.11, 0.06, 0.48)
	var binding := Color(0.64, 0.51, 0.31, 0.22)
	for direction: Vector2 in BRAND_AXES:
		var axis := direction * scale
		var cross_axis := Vector2(-axis.y, axis.x)
		canvas.draw_line(center - axis * 35, center + axis * 14, burn, 5.0 * scale, true)
		canvas.draw_line(center + axis * 12, center + axis * 40, burn, 13.0 * scale, true)
		canvas.draw_circle(center + axis * 40, 6.5 * scale, burn, true, -1.0, true)
		canvas.draw_circle(center - axis * 35, 3.8 * scale, burn, true, -1.0, true)
		for grip in range(3):
			var at := center - axis * (20.0 + float(grip) * 5.0)
			canvas.draw_line(at - cross_axis * 3, at + cross_axis * 3, binding, 1.0, true)


static func _draw_club_scar(canvas: CanvasItem, at: Vector2, angle: float, scale: float) -> void:
	var axis := Vector2(0, 1).rotated(angle) * scale
	var cross_axis := Vector2(-axis.y, axis.x)
	for cut in range(3):
		var start := at + cross_axis * (float(cut) - 1.0) * 6.0
		var finish := start + axis * (20.0 + float(cut % 2) * 9.0) + cross_axis * 4.0
		canvas.draw_line(start, finish, Color(0.16, 0.12, 0.07, 0.40), 2.0 * scale, true)
		canvas.draw_line(start + cross_axis * 1.5, finish + cross_axis * 1.5, Color(0.75, 0.57, 0.33, 0.14), 1.0, true)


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
	for source: Rect2 in FRAME_REGIONS:
		canvas.draw_texture_rect_region(border, frame_region_rect(game, source), source)
	return true


static func frame_region_rect(game: Rect2, source: Rect2) -> Rect2:
	var scale := game.size / FRAME_WINDOW.size
	return Rect2(game.position + (source.position - FRAME_WINDOW.position) * scale, source.size * scale)


static func _draw_cover(canvas: CanvasItem, texture: Texture2D, target: Rect2, source: Rect2) -> void:
	if not target.has_area(): return
	var scale := maxf(target.size.x / source.size.x, target.size.y / source.size.y)
	var crop := target.size / scale
	canvas.draw_texture_rect_region(texture, target, Rect2(source.position + (source.size - crop) * 0.5, crop))
