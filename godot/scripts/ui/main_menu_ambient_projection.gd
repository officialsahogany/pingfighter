extends RefCounted

const BACKGROUND_SOURCE_SIZE := Vector2(1920.0, 1080.0)
const LOGO_GLINT_SOURCE_RECT := Rect2(Vector2(670.0, 40.0), Vector2(580.0, 265.0))
# Legacy orb geometry remains a compatibility facade. The approved hanji plate
# has no luminous gate seam: both classification and rendering default off.
const GATE_LIGHT_ENABLED := false
const LOGO_ORB_EFFECT_SOURCE_RECT := Rect2(Vector2(850.0, 300.0), Vector2(220.0, 780.0))
const LOGO_ORB_SOURCE_CENTER := Vector2(960.0, 650.0)
const LOGO_LETTER_MASK_RECT := Rect2i(670, 40, 580, 265)
const LOGO_ORB_MASK_RECT := Rect2i(850, 300, 220, 780)
const GATE_LIGHT_TOP_WEIGHT := 0.28
const GATE_LIGHT_BOTTOM_WEIGHT := 0.55
const LOGO_LETTER_DIFF_THRESHOLD := 40.0 / 255.0
const LOGO_LETTER_LUMA_THRESHOLD := 180.0 / 255.0
const LOGO_LETTER_CHROMA_MAX := 110.0 / 255.0
const LOGO_WORD_SOURCE_RECTS := [
	Rect2(Vector2(680.0, 50.0), Vector2(560.0, 245.0)),
]


static func fog_layer_draw_spec(layer_id: StringName, elapsed_time: float, view_size: Vector2) -> Dictionary:
	if view_size.x <= 1.0 or view_size.y <= 1.0:
		return {}
	var period_sec := 43.0
	var drift_source := Vector2(18.0, 7.0)
	var overscan := 1.045
	var base_alpha := 0.30
	var phase_offset := 0.0
	match layer_id:
		&"right":
			period_sec = 51.0
			drift_source = Vector2(-15.0, 6.0)
			overscan = 1.045
			base_alpha = 0.29
			phase_offset = 0.43
		&"lower":
			period_sec = 61.0
			drift_source = Vector2(22.0, 5.0)
			overscan = 1.055
			base_alpha = 0.36
			phase_offset = -0.31
		&"left":
			pass
		_:
			return {}
	var safe_time := maxf(elapsed_time, 0.0)
	var phase := fposmod(safe_time, period_sec) * TAU / period_sec
	var source_scale := background_source_scale(view_size)
	var offset := Vector2(
		sin(phase) * drift_source.x * source_scale.x,
		(cos(phase) - 1.0) * drift_source.y * source_scale.y
	)
	var rect_size := view_size * overscan
	var rect := Rect2((view_size - rect_size) * 0.5 + offset, rect_size)
	var alpha := base_alpha * (0.95 + 0.05 * sin(phase + phase_offset))
	return {"rect": rect, "alpha": alpha}


static func source_rect_to_screen(source_rect: Rect2, view_size: Vector2) -> Rect2:
	if view_size.x <= 1.0 or view_size.y <= 1.0:
		return Rect2()
	var rect := Rect2(source_to_screen(source_rect.position, view_size), source_rect.size * background_source_scale(view_size))
	return intersect_rect(rect, Rect2(Vector2.ZERO, view_size))


static func background_image_rect(view_size: Vector2) -> Rect2:
	return Rect2(Vector2.ZERO, view_size)


static func background_source_scale(view_size: Vector2) -> Vector2:
	if BACKGROUND_SOURCE_SIZE.x <= 1.0 or BACKGROUND_SOURCE_SIZE.y <= 1.0:
		return Vector2.ONE
	return Vector2(view_size.x / BACKGROUND_SOURCE_SIZE.x, view_size.y / BACKGROUND_SOURCE_SIZE.y)


static func source_to_screen(source_pos: Vector2, view_size: Vector2) -> Vector2:
	return background_image_rect(view_size).position + source_pos * background_source_scale(view_size)


static func screen_to_source(screen_pos: Vector2, view_size: Vector2) -> Vector2:
	var source_scale := background_source_scale(view_size)
	if source_scale.x <= 0.0 or source_scale.y <= 0.0:
		return Vector2.ZERO
	return (screen_pos - background_image_rect(view_size).position) / source_scale


static func intersect_rect(a: Rect2, b: Rect2) -> Rect2:
	var x0 := maxf(a.position.x, b.position.x)
	var y0 := maxf(a.position.y, b.position.y)
	var x1 := minf(a.end.x, b.end.x)
	var y1 := minf(a.end.y, b.end.y)
	if x1 <= x0 or y1 <= y0:
		return Rect2()
	return Rect2(Vector2(x0, y0), Vector2(x1 - x0, y1 - y0))


static func clipped_line_to_rect(line_start: Vector2, line_end: Vector2, rect: Rect2) -> PackedVector2Array:
	var delta := line_end - line_start
	var t_min := 0.0
	var t_max := 1.0
	var clip_edges := [
		Vector2(-delta.x, line_start.x - rect.position.x),
		Vector2(delta.x, rect.end.x - line_start.x),
		Vector2(-delta.y, line_start.y - rect.position.y),
		Vector2(delta.y, rect.end.y - line_start.y),
	]
	for edge in clip_edges:
		var p: float = edge.x
		var q: float = edge.y
		if is_zero_approx(p):
			if q < 0.0:
				return PackedVector2Array()
			continue
		var ratio := q / p
		if p < 0.0:
			if ratio > t_max:
				return PackedVector2Array()
			t_min = maxf(t_min, ratio)
		else:
			if ratio < t_min:
				return PackedVector2Array()
			t_max = minf(t_max, ratio)
	return PackedVector2Array([line_start + delta * t_min, line_start + delta * t_max])


static func sweep_x_at_y(screen_y: float, rect: Rect2, center_x: float, tilt_x: float) -> float:
	if rect.size.y <= 1.0:
		return center_x
	return center_x + tilt_x * ((screen_y - rect.position.y) / rect.size.y)


static func orb_sweep_x_at_y(screen_y: float, orb_center_y: float, center_x: float, tilt_x: float, orb_rect: Rect2) -> float:
	if orb_rect.size.y <= 1.0:
		return center_x
	return center_x + tilt_x * ((screen_y - orb_center_y) / orb_rect.size.y)


static func sparkle_fade_curve(raw_amount: float) -> float:
	var amount := clampf(raw_amount, 0.0, 1.0)
	return amount * amount * amount * (amount * (amount * 6.0 - 15.0) + 10.0)


static func hash01(value: float) -> float:
	return fposmod(sin(value) * 43758.5453, 1.0)


static func is_source_point_inside_logo_word(source_pos: Vector2) -> bool:
	for word_rect in LOGO_WORD_SOURCE_RECTS:
		if word_rect.has_point(source_pos):
			return true
	return false


static func is_logo_letter_color(logo_color: Color, base_color: Color) -> bool:
	var diff := _max3(absf(logo_color.r - base_color.r), absf(logo_color.g - base_color.g), absf(logo_color.b - base_color.b))
	if diff < LOGO_LETTER_DIFF_THRESHOLD:
		return false
	var luma := logo_color.r * 0.2126 + logo_color.g * 0.7152 + logo_color.b * 0.0722
	if luma < LOGO_LETTER_LUMA_THRESHOLD:
		return false
	var chroma := _max3(logo_color.r, logo_color.g, logo_color.b) - _min3(logo_color.r, logo_color.g, logo_color.b)
	return chroma <= LOGO_LETTER_CHROMA_MAX


static func is_logo_orb_effect_color(logo_color: Color, base_color: Color, source_pos: Vector2) -> bool:
	if not is_gate_light_enabled():
		return false
	var source_color := base_color if base_color.a > 0.0 else logo_color
	var luma := source_color.r * 0.2126 + source_color.g * 0.7152 + source_color.b * 0.0722
	var chroma := _max3(source_color.r, source_color.g, source_color.b) - _min3(source_color.r, source_color.g, source_color.b)
	var cyan_bias := minf(source_color.g, source_color.b) - source_color.r
	var center_distance_x := absf(source_pos.x - LOGO_ORB_SOURCE_CENTER.x)
	var inside_vertical_seam := (
		source_pos.y >= LOGO_ORB_EFFECT_SOURCE_RECT.position.y
		and source_pos.y <= LOGO_ORB_EFFECT_SOURCE_RECT.end.y
	)
	if not inside_vertical_seam:
		return false
	var bright_neutral_core := center_distance_x <= 18.0 and luma >= 0.62 and chroma <= 0.24
	var cyan_core := center_distance_x <= 32.0 and luma >= 0.24 and cyan_bias >= 0.035
	var cyan_aura := center_distance_x <= 105.0 and luma >= 0.16 and cyan_bias >= 0.085
	return bright_neutral_core or cyan_core or cyan_aura


static func is_gate_light_enabled() -> bool:
	return GATE_LIGHT_ENABLED


static func gate_light_vertical_weight(source_y: float) -> float:
	var top_y := LOGO_ORB_EFFECT_SOURCE_RECT.position.y
	var peak_y := LOGO_ORB_SOURCE_CENTER.y
	var bottom_y := LOGO_ORB_EFFECT_SOURCE_RECT.end.y
	if source_y <= peak_y:
		var upper_progress := _smoothstep01((source_y - top_y) / maxf(peak_y - top_y, 1.0))
		return lerpf(GATE_LIGHT_TOP_WEIGHT, 1.0, upper_progress)
	var lower_progress := _smoothstep01((source_y - peak_y) / maxf(bottom_y - peak_y, 1.0))
	return lerpf(1.0, GATE_LIGHT_BOTTOM_WEIGHT, lower_progress)


static func _max3(a: float, b: float, c: float) -> float:
	return maxf(maxf(a, b), c)


static func _min3(a: float, b: float, c: float) -> float:
	return minf(minf(a, b), c)


static func _smoothstep01(value: float) -> float:
	var amount := clampf(value, 0.0, 1.0)
	return amount * amount * (3.0 - 2.0 * amount)
