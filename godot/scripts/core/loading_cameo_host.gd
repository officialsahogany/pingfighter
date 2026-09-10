extends Node2D

const LoadingCameoCatalog := preload("res://scripts/core/loading_cameo_catalog.gd")

const HOST_NAME := "LoadingCameoHost"
const HOST_Z_INDEX := 3000
const GLOW_SCALES := [1.30, 1.15, 1.0]
const GLOW_ALPHAS := [0.05, 0.10, 1.0]
const CAMEO_TINT := LoadingCameoCatalog.CAMEO_SILHOUETTE_COLOR
const CAMEO_PRESENCE_ALPHA := 0.76
const LOADING_COPY_TEXT := "전장으로 향하는 중..."

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _sprites: Array[Sprite2D] = []
var _copy_label: Label = null
var _selected_entry: Dictionary = {}
var _session_pick_count := 0
var _resolved_view_size := Vector2.ZERO
var _cameo_center := Vector2.ZERO


static func prewarm_assets() -> void:
	LoadingCameoCatalog.prewarm_assets()


static func prewarm_assets_threaded_step() -> bool:
	return LoadingCameoCatalog.prewarm_assets_threaded_step()


func _init() -> void:
	name = HOST_NAME
	z_as_relative = false
	z_index = HOST_Z_INDEX
	# The project enables global physics interpolation, so a sprite spawned at
	# (0,0) and positioned to the lower-right corner on the same frame renders
	# partway along that path (near screen center) until physics ticks catch up
	# — and the loading screen's warmup-stalled first frames keep that artifact
	# on screen for ~0.5s. This host is a static overlay repositioned only at
	# discrete moments, so interpolation is disabled for it and its children.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	set_process(false)
	_rng.randomize()


func show_loading(
	view_size: Vector2,
	tick_seconds: float,
	font: Font = null,
	prefer_live_viewport: bool = false
) -> void:
	view_size = _resolve_view_size(view_size, prefer_live_viewport)
	_resolved_view_size = view_size
	if _selected_entry.is_empty():
		_select_entry_for_session()
	var texture := LoadingCameoCatalog.get_prewarmed_texture(_selected_entry)
	if texture == null:
		visible = false
		return
	_ensure_sprites()
	var cols := maxi(1, int(_selected_entry.get("cols", 1)))
	var rows := maxi(1, int(_selected_entry.get("rows", 1)))
	var frame_count := clampi(int(_selected_entry.get("frame_count", cols * rows)), 1, cols * rows)
	var fps := maxf(0.1, float(_selected_entry.get("fps", 1.0)))
	var frame_index := int(floor(maxf(0.0, tick_seconds) * fps)) % frame_count
	var cell_size := Vector2(texture.get_width() / float(cols), texture.get_height() / float(rows))
	if cell_size.y <= 1.0:
		visible = false
		return
	var target_height := view_size.y * float(_selected_entry.get("base_height_ratio", 0.09))
	var content_height := maxf(1.0, float(_selected_entry.get("content_height_px", cell_size.y)))
	var base_scale := target_height / content_height
	var center := LoadingCameoCatalog.get_cameo_center(view_size)
	_cameo_center = center
	var cameo_material := LoadingCameoCatalog.get_cameo_material()
	for index in range(_sprites.size()):
		var sprite := _sprites[index]
		sprite.texture = texture
		sprite.hframes = cols
		sprite.vframes = rows
		sprite.frame = frame_index
		sprite.position = center
		var layer_scale := base_scale * float(GLOW_SCALES[index])
		sprite.scale = Vector2(layer_scale, layer_scale)
		sprite.self_modulate = Color(
			CAMEO_TINT.r,
			CAMEO_TINT.g,
			CAMEO_TINT.b,
			float(GLOW_ALPHAS[index]) * CAMEO_PRESENCE_ALPHA
		)
		sprite.material = cameo_material
		sprite.visible = true
	_sync_copy_label(view_size, font)
	visible = true


func hide_loading() -> void:
	visible = false
	_selected_entry.clear()
	_session_pick_count = 0
	_resolved_view_size = Vector2.ZERO
	_cameo_center = Vector2.ZERO
	for sprite in _sprites:
		sprite.visible = false
	if _copy_label != null:
		_copy_label.visible = false


func tear_down() -> void:
	hide_loading()
	for sprite in _sprites:
		if sprite == null or not is_instance_valid(sprite):
			continue
		sprite.texture = null
		sprite.material = null
	_sprites.clear()
	if _copy_label != null and is_instance_valid(_copy_label):
		_copy_label.remove_theme_font_override("font")
	_copy_label = null
	_rng = null


func get_debug_state() -> Dictionary:
	return {
		"entry_id": str(_selected_entry.get("id", "")),
		"frame_count": int(_selected_entry.get("frame_count", 0)),
		"session_pick_count": _session_pick_count,
		"visible": visible,
		"sprite_count": _sprites.size(),
		"resolved_view_size": _resolved_view_size,
		"cameo_center": _cameo_center,
	}


func _select_entry_for_session() -> void:
	_selected_entry = LoadingCameoCatalog.pick_random_entry(_rng)
	_session_pick_count += 1


func _resolve_view_size(requested_view_size: Vector2, prefer_live_viewport: bool) -> Vector2:
	if prefer_live_viewport and is_inside_tree():
		var viewport := get_viewport()
		if viewport != null:
			var live_view_size: Vector2 = viewport.get_visible_rect().size
			if live_view_size.x > 1.0 and live_view_size.y > 1.0:
				return live_view_size
	if requested_view_size.x > 1.0 and requested_view_size.y > 1.0:
		return requested_view_size
	return LoadingCameoCatalog.REFERENCE_VIEW_SIZE


func _ensure_sprites() -> void:
	if _sprites.size() == GLOW_SCALES.size():
		return
	for child in get_children():
		if child is Sprite2D:
			remove_child(child)
			child.queue_free()
	_sprites.clear()
	for index in range(GLOW_SCALES.size()):
		var sprite := Sprite2D.new()
		sprite.name = "Glow%d" % index if index < GLOW_SCALES.size() - 1 else "Cameo"
		sprite.centered = true
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sprite.visible = false
		add_child(sprite)
		_sprites.append(sprite)


func _sync_copy_label(view_size: Vector2, font: Font) -> void:
	if font == null:
		return
	if _copy_label == null:
		_copy_label = Label.new()
		_copy_label.name = "LoadingCopy"
		_copy_label.text = LOADING_COPY_TEXT
		_copy_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_copy_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_copy_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_copy_label.z_index = 1
		add_child(_copy_label)
	var view_scale := LoadingCameoCatalog.get_view_scale(view_size)
	var label_size := Vector2(220.0, 40.0) * view_scale
	var label_center := Vector2(
		LoadingCameoCatalog.get_cameo_center(view_size).x,
		LoadingCameoCatalog.get_copy_band_y(view_size)
	)
	_copy_label.position = label_center - label_size * 0.5
	_copy_label.size = label_size
	_copy_label.add_theme_font_override("font", LoadingCameoCatalog.get_loading_copy_font(font))
	_copy_label.add_theme_font_size_override(
		"font_size",
		maxi(12, int(round(LoadingCameoCatalog.LOADING_COPY_FONT_SIZE * view_scale)))
	)
	_copy_label.add_theme_color_override("font_color", LoadingCameoCatalog.LOADING_COPY_COLOR)
	_copy_label.visible = true
