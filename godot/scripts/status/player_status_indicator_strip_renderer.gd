extends RefCounted

const PlayfieldWidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")

const STATUS_SPECS := [
	{
		"id": "stun",
		"active_key": "status_player_stun_active",
		"remaining_key": "status_player_stun_remaining_frames",
		"label": "기절",
		"color": Color("ffd85a"),
	},
	{
		"id": "confusion",
		"active_key": "status_player_confusion_active",
		"remaining_key": "status_player_confusion_remaining_frames",
		"label": "혼란",
		"color": Color("db87ff"),
	},
	{
		"id": "slow",
		"active_key": "status_player_slow_active",
		"remaining_key": "status_player_slow_remaining_frames",
		"label": "둔화",
		"color": Color("77d9ff"),
	},
	{
		"id": "reverse",
		"active_key": "status_player_reverse_active",
		"remaining_key": "status_player_reverse_remaining_frames",
		"label": "반전",
		"color": Color("ff8fd2"),
	},
	{
		"id": "burn",
		"active_key": "status_player_burn_active",
		"remaining_key": "status_player_burn_remaining_frames",
		"label": "화상",
		"color": Color("ff8754"),
	},
	{
		"id": "dash_block",
		"active_key": "status_player_dash_block_active",
		"remaining_key": "status_player_dash_block_remaining_frames",
		"label": "활주불가",
		"color": Color("91a3bd"),
	},
]

var _localized_label_cache: Dictionary = {}


func build_entries(context: Dictionary) -> Array:
	var entries: Array = []
	# Fixed semantic order, rebuilt without retained slot state. Removing an
	# effect therefore cannot leave the next status with stale slot animation.
	for spec_value: Variant in STATUS_SPECS:
		var spec: Dictionary = spec_value
		if not bool(context.get(str(spec.get("active_key", "")), false)):
			continue
		entries.append({
			"id": str(spec.get("id", "")),
			"label": _get_localized_label(str(spec.get("label", ""))),
			"remaining_frames": maxf(0.0, float(context.get(str(spec.get("remaining_key", "")), 0.0))),
			"color": spec.get("color", Color.WHITE),
		})
	return entries


func draw(canvas: CanvasItem, context: Dictionary, options: Dictionary = {}) -> void:
	if canvas == null or not _has_active_status(context):
		return
	var entries: Array = build_entries(context)
	if entries.is_empty():
		return
	var strip_rect := get_strip_rect(entries.size(), options, float(context.get("width", PlayfieldWidthPolicy.get_width(canvas))))
	var gap := float(options.get("status_strip_gap", 6.0))
	var card_width := (strip_rect.size.x - gap * float(entries.size() - 1)) / float(entries.size())
	for index in range(entries.size()):
		_draw_entry(canvas, Rect2(strip_rect.position + Vector2(float(index) * (card_width + gap), 0.0), Vector2(card_width, strip_rect.size.y)), entries[index])


func get_strip_rect(entry_count: int, options: Dictionary = {}, field_width: float = 760.0) -> Rect2:
	if entry_count <= 0:
		return Rect2()
	var gap := float(options.get("status_strip_gap", 6.0))
	var max_width := maxf(1.0, float(options.get("status_strip_max_width", 720.0)))
	var card_width := minf(132.0, maxf(1.0, (max_width - gap * float(entry_count - 1)) / float(entry_count)))
	var card_height := float(options.get("status_strip_card_height", 38.0))
	var total_width := card_width * float(entry_count) + gap * float(entry_count - 1)
	var center_x := float(options.get("status_strip_center_x", field_width * 0.5))
	# The boss hitbox occupies y=25..73 at home, while authored procedural boss
	# silhouettes extend below it. Keep the default strip clear of both.
	var top_y := float(options.get("status_strip_top_y", 128.0))
	return Rect2(center_x - total_width * 0.5, top_y, total_width, card_height)


func _has_active_status(context: Dictionary) -> bool:
	for spec_value: Variant in STATUS_SPECS:
		var spec: Dictionary = spec_value
		if bool(context.get(str(spec.get("active_key", "")), false)):
			return true
	return false


func _get_localized_label(source_label: String) -> String:
	var cache_key := "%s|%s" % [LanguageSettings.get_language(), source_label]
	if not _localized_label_cache.has(cache_key):
		_localized_label_cache[cache_key] = LanguageSettings.translate_text(source_label)
	return str(_localized_label_cache.get(cache_key, source_label))


func _draw_entry(canvas: CanvasItem, rect: Rect2, entry: Dictionary) -> void:
	var accent: Color = entry.get("color", Color.WHITE)
	canvas.draw_rect(rect, Color(0.025, 0.035, 0.055, 0.88), true)
	canvas.draw_rect(rect, Color(accent.r, accent.g, accent.b, 0.88), false, 1.5)
	canvas.draw_rect(Rect2(rect.position, Vector2(3.0, rect.size.y)), Color(accent.r, accent.g, accent.b, 0.95), true)
	var icon_center := rect.position + Vector2(18.0, rect.size.y * 0.5)
	_draw_icon(canvas, str(entry.get("id", "")), icon_center, accent)
	var font: Font = ThemeDB.fallback_font
	var text_x := rect.position.x + 33.0
	var text_width := maxf(1.0, rect.end.x - text_x - 3.0)
	canvas.draw_string(font, Vector2(text_x, rect.position.y + 16.0), str(entry.get("label", "")), HORIZONTAL_ALIGNMENT_LEFT, text_width, 12, Color(0.96, 0.98, 1.0))
	var remaining_frames := float(entry.get("remaining_frames", 0.0))
	var duration_text := "∞" if remaining_frames <= 0.0 else "%.1fs" % (remaining_frames / 60.0)
	canvas.draw_string(font, Vector2(text_x, rect.position.y + 31.0), duration_text, HORIZONTAL_ALIGNMENT_LEFT, text_width, 11, Color(accent.r, accent.g, accent.b, 0.92))


func _draw_icon(canvas: CanvasItem, status_id: String, center: Vector2, color: Color) -> void:
	# StatusEffectOverlayRenderer already owns this family as procedural geometry;
	# keep the compact strip icons in the same runtime visual vocabulary.
	match status_id:
		"stun":
			var points := PackedVector2Array()
			for index in range(10):
				var radius := 8.0 if index % 2 == 0 else 3.5
				var angle := -PI * 0.5 + float(index) * PI / 5.0
				points.append(center + Vector2(cos(angle), sin(angle)) * radius)
			canvas.draw_colored_polygon(points, color)
		"confusion":
			canvas.draw_string(ThemeDB.fallback_font, center + Vector2(-4.0, 6.0), "?", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 17, color)
		"slow":
			for row in range(3):
				var y := center.y - 5.0 + float(row) * 5.0
				canvas.draw_polyline(PackedVector2Array([Vector2(center.x - 8.0, y), Vector2(center.x - 2.0, y - 2.0), Vector2(center.x + 4.0, y + 2.0), Vector2(center.x + 8.0, y)]), color, 1.5)
		"reverse":
			canvas.draw_line(center + Vector2(-8.0, -3.0), center + Vector2(8.0, -3.0), color, 2.0)
			canvas.draw_line(center + Vector2(-8.0, -3.0), center + Vector2(-3.0, -7.0), color, 2.0)
			canvas.draw_line(center + Vector2(-8.0, 4.0), center + Vector2(8.0, 4.0), color, 2.0)
			canvas.draw_line(center + Vector2(8.0, 4.0), center + Vector2(3.0, 8.0), color, 2.0)
		"burn":
			canvas.draw_colored_polygon(PackedVector2Array([center + Vector2(0.0, -9.0), center + Vector2(7.0, 1.0), center + Vector2(3.0, 9.0), center + Vector2(-5.0, 8.0), center + Vector2(-7.0, 1.0)]), color)
		"dash_block":
			canvas.draw_polyline(PackedVector2Array([center + Vector2(-8.0, -5.0), center + Vector2(0.0, 0.0), center + Vector2(-8.0, 5.0)]), color, 2.0)
			canvas.draw_polyline(PackedVector2Array([center + Vector2(0.0, -5.0), center + Vector2(8.0, 0.0), center + Vector2(0.0, 5.0)]), color, 2.0)
			canvas.draw_line(center + Vector2(-8.0, 9.0), center + Vector2(8.0, -9.0), Color("ff6d78"), 2.4)
