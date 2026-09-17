extends RefCounted

# Owns retained noncombat background models/draw receipts and common themed backdrops. Uses existing training, spring and event backdrop presenters; resource preparation remains external.

const TrainingPresentation := preload("res://scripts/tower_ascent/tower_training_presentation_renderer.gd")

var _training: TrainingPresentation

const SpringRenderer := preload("res://scripts/tower_ascent/tower_guardian_spring_renderer.gd")

var _spring: SpringRenderer

const EventPresentation := preload("res://scripts/tower_ascent/tower_event_presentation_renderer.gd")

var _events: EventPresentation
const MapPresentation := preload("res://scripts/tower_ascent/tower_map_presentation_renderer.gd")

const PlazaInteriorRoomRenderer := preload(
	"res://scripts/plaza/plaza_interior_room_renderer.gd"
)

const TowerScriptedEventCatalog := preload(
	"res://scripts/tower_ascent/tower_scripted_event_catalog.gd"
)

const GOLD = MapPresentation.GOLD

var _noncombat_bitmap_draw_count_by_kind: Dictionary = {}

var _noncombat_procedural_draw_count_by_kind: Dictionary = {}

var _scripted_event_catalog: Object = TowerScriptedEventCatalog.new()


func _init(training: TrainingPresentation, spring: SpringRenderer, events: EventPresentation) -> void:
	_training = training
	_spring = spring
	_events = events


func build_noncombat_node_background_model(
	flow: Object,
	viewport_rect: Rect2
) -> Dictionary:
	if (
		flow == null
		or viewport_rect.size.x <= 0.0
		or viewport_rect.size.y <= 0.0
		or not flow.has_method("get_retained_noncombat_node_background_resolution")
	):
		return {}
	var resolution: Dictionary = flow.get_retained_noncombat_node_background_resolution()
	if resolution.is_empty() or bool(resolution.get("fallback_to_stage_background", false)):
		return {}
	var kind := str(resolution.get("kind", ""))
	var source := str(resolution.get("source", ""))
	if source == "bitmap":
		var texture := resolution.get("texture", null) as Texture2D
		if texture == null:
			return {}
		var source_rect := _texture_cover_source_rect(texture, viewport_rect)
		if source_rect.size.x <= 0.0 or source_rect.size.y <= 0.0:
			return {}
		return {
			"kind": kind,
			"source": source,
			"texture": texture,
			"target_rect": viewport_rect,
			"source_rect": source_rect,
		}
	if source == "procedural":
		return {
			"kind": kind,
			"source": source,
			"target_rect": viewport_rect,
		}
	return {}


func _draw_noncombat_node_background_model(
	canvas: CanvasItem,
	model: Dictionary
) -> void:
	var target_rect: Rect2 = model.get("target_rect", Rect2())
	if str(model.get("source", "")) == "bitmap":
		var texture := model.get("texture", null) as Texture2D
		var source_rect: Rect2 = model.get("source_rect", Rect2())
		if texture != null and target_rect.size.x > 0.0 and target_rect.size.y > 0.0:
			_increment_draw_count(
				_noncombat_bitmap_draw_count_by_kind,
				str(model.get("kind", "unknown"))
			)
			canvas.draw_texture_rect_region(
				texture,
				target_rect,
				source_rect,
				Color.WHITE,
				false,
				true
			)
		return
	if str(model.get("source", "")) == "procedural":
		_increment_draw_count(
			_noncombat_procedural_draw_count_by_kind,
			str(model.get("kind", "unknown"))
		)
		_draw_node_modal_backdrop(
			canvas,
			target_rect,
			str(model.get("kind", "rest"))
		)


func build_node_modal_backdrop_model(
	node_kind: String,
	viewport_rect: Rect2
) -> Dictionary:
	var kind := node_kind.strip_edges().to_lower()
	var palettes := {
		"shop": [Color("100f1d"), Color("2b1937"), Color("d99532")],
		"training": [Color("20150f"), Color("503125"), Color("d49b48")],
		"fallen_monk": [Color("11151b"), Color("2c3035"), Color("9e352d")],
		"guardian_spring": [Color("071c24"), Color("164c55"), Color("65c7ba")],
		"rest": [Color("08101f"), Color("192544"), Color("e5a94f")],
		"taiji_elder": [Color("080b13"), Color("2d3540"), Color("d8c77f")],
		"common_shell": [Color("17120f"), Color("3b2d24"), GOLD],
	}
	var scripted_descriptor: Dictionary = _scripted_event_catalog.get_descriptor_for_background(kind)
	if not scripted_descriptor.is_empty():
		var scripted_presentation_value: Variant = scripted_descriptor.get("presentation", {})
		var scripted_presentation: Dictionary = (
			scripted_presentation_value as Dictionary
			if scripted_presentation_value is Dictionary
			else {}
		)
		palettes[kind] = [
			Color(str(scripted_presentation.get("backdrop_top", "0b1017"))),
			Color(str(scripted_presentation.get("backdrop_bottom", "302b2a"))),
			Color(str(scripted_presentation.get("backdrop_accent", "c7aa70"))),
		]
	if not palettes.has(kind):
		kind = "common_shell"
	var palette: Array = palettes[kind]
	return {
		"kind": kind,
		"scripted_event": not scripted_descriptor.is_empty(),
		"rect": viewport_rect,
		"top_color": palette[0],
		"bottom_color": palette[1],
		"accent": palette[2],
	}


func _draw_node_modal_backdrop(
	canvas: CanvasItem,
	viewport_rect: Rect2,
	node_kind: String
) -> void:
	var model := build_node_modal_backdrop_model(node_kind, viewport_rect)
	var kind := str(model.get("kind", "common_shell"))
	var accent: Color = model.get("accent", GOLD)
	if kind == "shop" and viewport_rect.position == Vector2.ZERO:
		var room_scale := minf(
			viewport_rect.size.x / 1000.0,
			viewport_rect.size.y / 720.0
		)
		PlazaInteriorRoomRenderer.draw_room(
			canvas,
			ThemeDB.fallback_font,
			viewport_rect.size,
			maxf(0.1, room_scale),
			0.0,
			"shop",
			accent,
			null
		)
		return
	_draw_node_modal_gradient(canvas, model)
	if bool(model.get("scripted_event", false)):
		_events._draw_scripted_event_backdrop(canvas, viewport_rect, accent)
		return
	match kind:
		"training":
			_training._draw_training_backdrop(canvas, viewport_rect, accent)
		"fallen_monk":
			_draw_fallen_monk_backdrop(canvas, viewport_rect, accent)
		"guardian_spring":
			_spring._draw_guardian_spring_backdrop(canvas, viewport_rect, accent)
		"rest":
			_draw_rest_backdrop(canvas, viewport_rect, accent)
		"taiji_elder":
			_events._draw_taiji_elder_backdrop(canvas, viewport_rect, accent)
		_:
			_draw_common_node_backdrop(canvas, viewport_rect, accent)


func _draw_node_modal_gradient(canvas: CanvasItem, model: Dictionary) -> void:
	var rect: Rect2 = model.get("rect", Rect2())
	var top_color: Color = model.get("top_color", Color.BLACK)
	var bottom_color: Color = model.get("bottom_color", Color.BLACK)
	for band_index in range(18):
		var progress := float(band_index) / 17.0
		var band_rect := Rect2(
			rect.position + Vector2(0.0, rect.size.y * progress),
			Vector2(rect.size.x, rect.size.y / 17.0 + 2.0)
		)
		canvas.draw_rect(band_rect, top_color.lerp(bottom_color, progress), true)


func _draw_fallen_monk_backdrop(canvas: CanvasItem, rect: Rect2, accent: Color) -> void:
	canvas.draw_circle(
		rect.position + Vector2(rect.size.x * 0.23, rect.size.y * 0.22),
		rect.size.y * 0.09,
		Color("b8b2a4")
	)
	for index in range(6):
		var x := rect.position.x + rect.size.x * (0.12 + float(index) * 0.15)
		var height := rect.size.y * (0.28 + float(index % 3) * 0.07)
		var ruin := Rect2(Vector2(x, rect.end.y - height), Vector2(rect.size.x * 0.065, height))
		canvas.draw_rect(ruin, Color("25282b"), true)
		canvas.draw_rect(ruin, Color(accent, 0.28), false, 2.0)
	for index in range(9):
		var rubble_center := rect.position + Vector2(
			rect.size.x * (0.08 + float(index) * 0.105),
			rect.size.y * (0.82 + float(index % 2) * 0.05)
		)
		canvas.draw_circle(rubble_center, rect.size.y * 0.018, Color("343539"))


func _draw_rest_backdrop(canvas: CanvasItem, rect: Rect2, accent: Color) -> void:
	for index in range(36):
		var point := rect.position + Vector2(
			fposmod(float(index * 137), rect.size.x),
			fposmod(float(index * 71), rect.size.y * 0.56)
		)
		canvas.draw_circle(point, 1.5 + float(index % 3), Color(0.92, 0.88, 0.72, 0.34))
	var hill_points := PackedVector2Array([
		Vector2(rect.position.x, rect.end.y),
		rect.position + Vector2(0.0, rect.size.y * 0.70),
		rect.position + Vector2(rect.size.x * 0.28, rect.size.y * 0.58),
		rect.position + Vector2(rect.size.x * 0.52, rect.size.y * 0.74),
		rect.position + Vector2(rect.size.x * 0.76, rect.size.y * 0.61),
		Vector2(rect.end.x, rect.position.y + rect.size.y * 0.72),
		rect.end,
	])
	canvas.draw_colored_polygon(hill_points, Color("111a24"))
	var fire_center := rect.position + Vector2(rect.size.x * 0.5, rect.size.y * 0.42)
	canvas.draw_circle(fire_center, rect.size.y * 0.09, Color(accent, 0.08))
	canvas.draw_circle(fire_center, rect.size.y * 0.035, Color(accent, 0.92))
	canvas.draw_circle(fire_center - Vector2(0.0, rect.size.y * 0.02), rect.size.y * 0.016, Color("fff1a6"))


func _draw_common_node_backdrop(canvas: CanvasItem, rect: Rect2, accent: Color) -> void:
	for index in range(9):
		var inset := rect.size.y * (0.04 + float(index) * 0.035)
		canvas.draw_rect(rect.grow(-inset), Color(accent, 0.08), false, 2.0)


func _texture_cover_source_rect(texture: Texture2D, target_rect: Rect2) -> Rect2:
	var texture_size := texture.get_size()
	if (
		texture_size.x <= 0.0
		or texture_size.y <= 0.0
		or target_rect.size.x <= 0.0
		or target_rect.size.y <= 0.0
	):
		return Rect2()
	var scale := maxf(
		target_rect.size.x / texture_size.x,
		target_rect.size.y / texture_size.y
	)
	var source_size := target_rect.size / maxf(0.001, scale)
	return Rect2((texture_size - source_size) * 0.5, source_size)


func _increment_draw_count(counts: Dictionary, key: String) -> void:
	counts[key] = int(counts.get(key, 0)) + 1
