extends RefCounted

const MetaPerf := preload("res://scripts/core/meta_screen_perf.gd")
const TextLayoutCache := preload("res://scripts/hud/meta_screen_text_layout_cache.gd")
var _text_layout_cache := TextLayoutCache.new()

const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const Catalog := preload("res://scripts/tower_ascent/tower_ascent_floor_title_catalog.gd")
const ROOT := "res://assets/ui/feedback23_d/"
const ASSETS := ["d3_nameplate", "d3_seal", "d3_cloud_1", "d3_cloud_2", "d3_cloud_3"]
const BITMAP_DRAW_BUDGET := 7 # Three plaque strips + seal + three clouds.
const CLOUD_ALPHA := 0.87
var _textures: Dictionary = {}
var _maximum_widths: Dictionary = {}
var last_receipt: Dictionary = {}
var remove_chrome_for_tests := false


func prewarm_assets() -> void:
	for key in ASSETS:
		if not _textures.has(key):
			var texture := Loader.load_texture(ROOT + key + "_imagegen_c01.png")
			if texture != null:
				var filtered := CanvasTexture.new()
				filtered.diffuse_texture = texture
				filtered.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
				_textures[key] = filtered
	if not _maximum_widths.is_empty():
		return
	var font := ThemeDB.fallback_font
	for floor_number in Catalog.FLOOR_TITLES:
		var width := font.get_string_size(str(Catalog.FLOOR_TITLES[floor_number]), HORIZONTAL_ALIGNMENT_LEFT, -1, 50).x
		for locale in Catalog.LOCALIZED_TITLES:
			var title := str(Catalog.LOCALIZED_TITLES[locale][int(floor_number) - 1])
			width = maxf(width, font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 50).x)
		_maximum_widths[floor_number] = width
	for locale in Catalog.FLOOR_LABELS:
		font.get_string_size(str(Catalog.FLOOR_LABELS[locale]) % 12, HORIZONTAL_ALIGNMENT_LEFT, -1, 19)


func build_layout(view: Rect2, floor_number: int) -> Dictionary:
	if not _maximum_widths.has(floor_number):
		return {}
	var scale := minf(view.size.x / 760.0, view.size.y / 750.0)
	var available := view.size.x - 40.0 * scale
	var width: float = _maximum_widths[floor_number]
	var font_size := maxi(12, int(floor(50.0 * minf(scale, (available - 156.0 * scale) / maxf(width, 1.0)))))
	var text_width := width * font_size / 50.0
	var plate_width := maxf(500.0 * scale, text_width + 156.0 * scale)
	var plate := Rect2(Vector2(view.get_center().x - plate_width * 0.5, view.position.y + view.size.y * 0.285), Vector2(plate_width, 132.0 * scale))
	var diameter := 98.0 * 0.85 * scale
	# Bottom one third of the seal overlaps the plaque's upper edge.
	var seal := Rect2(Vector2(view.get_center().x - diameter * 0.5, plate.position.y - diameter * 2.0 / 3.0), Vector2.ONE * diameter)
	return {"plate": plate, "seal": seal, "scale": scale, "title_font_size": font_size,
		"text_width": text_width, "maximum_locale_width_at_50": width,
		"title_center": plate.get_center(), "label_center": seal.get_center(),
		"batch_e_anchors": {"center": plate.get_center(), "seal_center": seal.get_center(), "plate_rect": plate}}


func prewarm_text_for_floor(view: Rect2, floor_number: int) -> void:
	# Called by the loading owner, one floor per step. Font's native canvas
	# submissions materialize the same glyph/outline cache used by CanvasItem.
	# This temporary RID never enters a visible canvas and is freed immediately.
	var layout := build_layout(view, floor_number)
	if layout.is_empty():
		return
	var font := ThemeDB.fallback_font
	var title := Catalog.floor_title(floor_number)
	var label := Catalog.floor_label(floor_number)
	var scale := float(layout.scale)
	var seal: Rect2 = layout.seal
	var label_size := _text_layout_cache.fit_size(font, label, maxi(9, int(19 * scale)), seal.size.x * 0.80, INF, 9)
	var title_size := int(layout.title_font_size)
	_text_layout_cache.measure(font, title, title_size)
	var canvas_rid := RenderingServer.canvas_item_create()
	font.draw_string(canvas_rid, Vector2.ZERO, label, HORIZONTAL_ALIGNMENT_LEFT, -1, label_size)
	font.draw_string_outline(canvas_rid, Vector2.ZERO, label, HORIZONTAL_ALIGNMENT_LEFT, -1, label_size, maxi(2, int(4 * scale)))
	font.draw_string(canvas_rid, Vector2.ZERO, title, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size)
	font.draw_string_outline(canvas_rid, Vector2.ZERO, title, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size, maxi(2, int(8 * scale)))
	RenderingServer.free_rid(canvas_rid)


func draw(canvas: CanvasItem, view: Rect2, visual: Dictionary) -> void:
	last_receipt = {"plaque": 0, "seal": 0, "clouds": 0, "bitmap_draws": 0, "draw_loads": 0}
	if not bool(visual.get("active", false)):
		return
	var floor_number := int(visual.get("target_floor", 0))
	var title := Catalog.floor_title(floor_number)
	var alpha := Catalog.title_alpha(float(visual.get("progress", 0)))
	if title.is_empty() or alpha <= 0.001:
		return
	var layout := build_layout(view, floor_number)
	if layout.is_empty() or _textures.size() != ASSETS.size():
		return
	for key in ASSETS:
		if _textures[key] == null:
			return
	var plate: Rect2 = layout["plate"]
	var seal: Rect2 = layout["seal"]
	var scale: float = layout["scale"]
	last_receipt["layout"] = layout
	last_receipt["alpha"] = alpha
	last_receipt["cloud_alpha"] = CLOUD_ALPHA
	if not remove_chrome_for_tests:
		var chrome_start := MetaPerf.begin()
		# All clouds are behind the plaque, including the approved cloud_2 anchor.
		_cloud(canvas, "d3_cloud_1", Vector2(maxf(view.position.x + 16 * scale, plate.position.x - 85 * scale), plate.position.y - 50 * scale), 238 * scale, alpha)
		_cloud(canvas, "d3_cloud_2", Vector2(minf(view.end.x - 234 * scale, plate.end.x - 105 * scale), plate.position.y + 52 * scale), 218 * scale, alpha)
		_cloud(canvas, "d3_cloud_3", Vector2(plate.position.x + 30 * scale, plate.end.y - 20 * scale), 250 * scale, alpha)
		last_receipt["clouds"] = 3
		MetaPerf.finish("floor_title.cloud_blit", chrome_start)
		chrome_start = MetaPerf.begin()
		var texture: Texture2D = _textures["d3_nameplate"]
		var end_width := 570.0 * plate.size.y / 404.0
		canvas.draw_texture_rect_region(texture, Rect2(plate.position, Vector2(end_width, plate.size.y)), Rect2(0, 0, 570, 404), Color(1, 1, 1, alpha))
		canvas.draw_texture_rect_region(texture, Rect2(plate.position + Vector2(end_width, 0), Vector2(plate.size.x - 2 * end_width, plate.size.y)), Rect2(570, 0, 442, 404), Color(1, 1, 1, alpha))
		canvas.draw_texture_rect_region(texture, Rect2(Vector2(plate.end.x - end_width, plate.position.y), Vector2(end_width, plate.size.y)), Rect2(1012, 0, 570, 404), Color(1, 1, 1, alpha))
		MetaPerf.finish("floor_title.plaque_blit", chrome_start)
		chrome_start = MetaPerf.begin()
		canvas.draw_texture_rect(_textures["d3_seal"], seal, false, Color(1, 1, 1, alpha))
		MetaPerf.finish("floor_title.seal_blit", chrome_start)
		last_receipt["plaque"] = 1
		last_receipt["seal"] = 1
		last_receipt["bitmap_draws"] = BITMAP_DRAW_BUDGET
	var text_start := MetaPerf.begin()
	var font := ThemeDB.fallback_font
	var label := Catalog.floor_label(floor_number)
	var label_size := _text_layout_cache.fit_size(font, label, maxi(9, int(19 * scale)), seal.size.x * 0.80, INF, 9)
	last_receipt["label_fits"] = _text_layout_cache.measure(font, label, label_size).x <= seal.size.x * 0.80
	var title_size: int = layout["title_font_size"]
	last_receipt["title_fits"] = _text_layout_cache.measure(font, title, title_size).x <= plate.size.x - 140 * scale
	_text(canvas, label, seal.get_center(), seal.size.x, label_size, alpha, scale, 4)
	_text(canvas, title, plate.get_center(), plate.size.x - 140 * scale, title_size, alpha, scale, 8)
	MetaPerf.finish("floor_title.text", text_start)


func get_text_layout_cache_status() -> Dictionary:
	return _text_layout_cache.get_status()


func _cloud(canvas: CanvasItem, key: String, position: Vector2, width: float, alpha: float) -> void:
	var texture: Texture2D = _textures[key]
	canvas.draw_texture_rect(texture, Rect2(position, Vector2(width, width * texture.get_height() / texture.get_width())), false, Color(1, 1, 1, alpha * CLOUD_ALPHA))


func _text(canvas: CanvasItem, text: String, center: Vector2, width: float, size: int, alpha: float, scale: float, outline_size: int) -> void:
	var font := ThemeDB.fallback_font
	var baseline := center + Vector2(-width * 0.5, (font.get_ascent(size) - font.get_descent(size)) * 0.5)
	canvas.draw_string(font, baseline + Vector2(2, 3) * scale, text, HORIZONTAL_ALIGNMENT_CENTER, width, size, Color(0.03, 0.02, 0.012, 0.62 * alpha))
	canvas.draw_string_outline(font, baseline, text, HORIZONTAL_ALIGNMENT_CENTER, width, size, maxi(2, int(outline_size * scale)), Color(0.10, 0.066, 0.032, 0.9 * alpha))
	canvas.draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_CENTER, width, size, Color(0.97, 0.87, 0.58, alpha))
