extends RefCounted

const POWER_SMASHING_CUTIN_SHEET_PATH := "res://assets/ui/skill_cutin/smasher_cheolloegyeok_cutin_mika_v2.png"
const CUTIN_FRAME_COUNT := 16
const WIPE_COLOR := Color(0.04, 0.20, 0.72, 0.90)
const FLASH_COLOR := Color(0.76, 0.94, 1.0, 1.0)
const POWER_SMASHING_COLOR := Color(0.52, 0.92, 1.0)
const CHARGE_CORE_COLOR := Color(0.92, 0.99, 1.0, 1.0)
const CHARGE_HOT_COLOR := Color(0.18, 0.72, 1.0, 1.0)
const THUNDER_DEEP_BLUE := Color(0.06, 0.24, 0.92)
const THUNDER_WHITE := Color(0.92, 0.99, 1.0)
const THUNDER_GOLD := Color(1.0, 0.84, 0.30)
const DIM_ALPHA_MAX := 0.6
const SPEED_LINE_COUNT := 24
const SPEED_LINE_ALPHA := 0.2


static func draw(
	canvas: CanvasItem,
	view_size: Vector2,
	progress: float,
	phase: String,
	profile: Dictionary,
	texture_getter: Callable,
	grid_getter: Callable,
	title_getter: Callable,
	fit_title_font_size: Callable
) -> void:
	_draw_dim(canvas, view_size, progress, phase)
	_draw_wipe(canvas, view_size, progress, phase, profile)
	_draw_speed_lines(canvas, view_size, progress, phase, profile)
	_draw_meteor_streaks(canvas, view_size, progress, phase, profile)
	_draw_cutin_sheet(canvas, view_size, progress, phase, profile, texture_getter, grid_getter)
	_draw_thunder_storm_frame(canvas, view_size, progress, phase, profile)
	_draw_title_text(canvas, view_size, progress, phase, profile, title_getter, fit_title_font_size)
	_draw_flash(canvas, view_size, progress, phase, profile)


static func _draw_dim(canvas: CanvasItem, view_size: Vector2, progress: float, phase: String) -> void:
	var alpha: float = 0.0
	if phase == "wipe":
		alpha = lerpf(0.0, DIM_ALPHA_MAX, progress / 0.11)
	elif phase in ["main", "text"]:
		alpha = DIM_ALPHA_MAX
	elif phase == "flash":
		var flash_local: float = (progress - 0.82) / 0.18
		alpha = lerpf(DIM_ALPHA_MAX, 0.0, flash_local)
	if alpha <= 0.0:
		return
	canvas.draw_rect(Rect2(Vector2.ZERO, view_size), Color(0.0, 0.0, 0.0, alpha))


static func _draw_wipe(
	canvas: CanvasItem,
	view_size: Vector2,
	progress: float,
	phase: String,
	profile: Dictionary
) -> void:
	if phase != "wipe":
		return
	var wipe_progress: float = clampf(progress / 0.11, 0.0, 1.0)
	var width: float = view_size.x * 0.12
	var sweep_x: float = lerpf(-width, view_size.x + width, wipe_progress)

	var points: PackedVector2Array = PackedVector2Array([
		Vector2(sweep_x - width, 0.0),
		Vector2(sweep_x, 0.0),
		Vector2(sweep_x - width * 0.3, view_size.y),
		Vector2(sweep_x - width * 1.3, view_size.y),
	])
	var wipe_color: Color = profile.get("wipe_color", WIPE_COLOR)
	canvas.draw_colored_polygon(points, wipe_color)


static func _draw_speed_lines(
	canvas: CanvasItem,
	view_size: Vector2,
	progress: float,
	phase: String,
	profile: Dictionary
) -> void:
	if phase not in ["main", "text"]:
		return
	var center: Vector2 = view_size * 0.5
	var max_radius: float = view_size.length() * 0.55
	var phase_local: float = (progress - 0.11) / 0.62
	var alpha: float = SPEED_LINE_ALPHA * clampf(phase_local * 3.0, 0.0, 1.0)
	var line_color: Color = profile.get("speed_line_color", Color.WHITE)

	for i in SPEED_LINE_COUNT:
		var angle: float = (float(i) / float(SPEED_LINE_COUNT)) * TAU
		var inner_r: float = max_radius * 0.35
		var outer_r: float = max_radius * (0.7 + 0.3 * sin(angle * 3.0 + progress * 20.0))
		var p_inner: Vector2 = center + Vector2(cos(angle), sin(angle)) * inner_r
		var p_outer: Vector2 = center + Vector2(cos(angle), sin(angle)) * outer_r
		canvas.draw_line(p_inner, p_outer, Color(line_color.r, line_color.g, line_color.b, alpha), 1.5)


static func _draw_meteor_streaks(
	canvas: CanvasItem,
	view_size: Vector2,
	progress: float,
	phase: String,
	profile: Dictionary
) -> void:
	if not bool(profile.get("meteor_streaks", false)) or phase not in ["main", "text", "flash"]:
		return
	var appear: float = clampf((progress - 0.12) / 0.20, 0.0, 1.0)
	var fade: float = 1.0
	if phase == "flash":
		fade = 1.0 - clampf((progress - 0.82) / 0.18, 0.0, 1.0)
	var alpha: float = appear * fade
	if alpha <= 0.01:
		return
	var streak_color: Color = profile.get("meteor_streak_color", Color(0.48, 0.62, 1.0, 1.0))
	var gold_color: Color = profile.get("thunder_gold_color", THUNDER_GOLD)
	for streak_index in range(12):
		var lane: float = float(streak_index) / 11.0
		var phase_shift: float = fposmod(progress * 2.8 + lane * 1.37, 1.0)
		var start := Vector2(
			view_size.x * (1.18 - lane * 0.32 + phase_shift * 0.18),
			view_size.y * (-0.12 + lane * 1.10)
		)
		var length: float = view_size.x * (0.12 + 0.12 * (0.5 + 0.5 * sin(float(streak_index) * 2.17)))
		var end := start + Vector2(-length, length * 0.42)
		var line_alpha: float = alpha * (0.18 + 0.28 * (0.5 + 0.5 * sin(progress * 31.0 + float(streak_index))))
		var color: Color = gold_color if streak_index % 5 == 0 else streak_color
		canvas.draw_line(start, end, Color(color.r, color.g, color.b, line_alpha), 1.2 + float(streak_index % 3), true)


static func _draw_cutin_sheet(
	canvas: CanvasItem,
	view_size: Vector2,
	progress: float,
	phase: String,
	profile: Dictionary,
	texture_getter: Callable,
	grid_getter: Callable
) -> void:
	if phase not in ["main", "text", "flash"]:
		return
	var resolved_frame := _resolve_cutin_sheet_frame(progress, profile, texture_getter)
	var cutin_sheet_texture: Texture2D = resolved_frame.get("texture", null) as Texture2D
	if cutin_sheet_texture == null:
		return
	var sheet_path: String = str(resolved_frame.get("sheet_path", ""))
	var source: Rect2
	if bool(profile.get("static_illustration", false)):
		source = Rect2(Vector2.ZERO, cutin_sheet_texture.get_size())
	else:
		source = _cutin_source_rect_for_frame(
			cutin_sheet_texture,
			sheet_path,
			int(resolved_frame.get("frame_index", 0)),
			grid_getter
		)
	if source.size.x <= 1.0 or source.size.y <= 1.0:
		return
	var target_bounds: Rect2
	if bool(profile.get("fullscreen_fill", false)):
		target_bounds = Rect2(Vector2.ZERO, view_size)
	else:
		target_bounds = Rect2(
			Vector2(view_size.x * 0.05, view_size.y * 0.02),
			Vector2(view_size.x * 0.90, view_size.y * 0.74)
		)
	var draw_rect: Rect2
	if bool(profile.get("fullscreen_cover", false)):
		var cover_progress: float = clampf((progress - 0.11) / 0.71, 0.0, 1.0)
		var focus_y: float = lerpf(
			float(profile.get("fullscreen_focus_y_start", 0.0)),
			float(profile.get("fullscreen_focus_y_end", 0.46)),
			cover_progress
		)
		draw_rect = _cover_region_rect(source.size, target_bounds, Vector2(0.5, focus_y))
	else:
		draw_rect = _fit_region_rect(source.size, target_bounds)
	var main_local: float = clampf((progress - 0.11) / 0.16, 0.0, 1.0)
	var ease_in: float = 1.0 - pow(1.0 - main_local, 3.0)
	draw_rect.position.x += lerpf(view_size.x * 0.08, 0.0, ease_in)
	draw_rect.position.y += sin(progress * TAU * 2.0) * view_size.y * 0.004
	var alpha: float = clampf(main_local * 1.4, 0.0, 1.0)
	if phase == "flash":
		var flash_local: float = clampf((progress - 0.82) / 0.18, 0.0, 1.0)
		alpha = lerpf(1.0, 0.0, flash_local)
	var sheet_modulate: Color = profile.get("sheet_modulate", Color.WHITE)
	canvas.draw_texture_rect_region(
		cutin_sheet_texture,
		draw_rect,
		source,
		Color(sheet_modulate.r, sheet_modulate.g, sheet_modulate.b, alpha * sheet_modulate.a),
		false,
		true
	)
	if bool(profile.get("ghost_wisps", false)):
		_draw_ghost_cutin_wisps(canvas, draw_rect, progress, phase, alpha)
	_draw_skill_charge_aura(canvas, draw_rect, progress, phase, alpha, profile)


static func _resolve_cutin_sheet_frame(
	progress: float,
	profile: Dictionary,
	texture_getter: Callable
) -> Dictionary:
	var global_frame_index: int = _cutin_frame_index_for_profile(progress, profile)
	var sheet_paths: PackedStringArray = _profile_sheet_paths(profile)
	if not sheet_paths.is_empty():
		var frames_per_sheet: int = maxi(1, int(profile.get("frames_per_sheet", CUTIN_FRAME_COUNT)))
		var page_index: int = clampi(
			int(floor(float(global_frame_index) / float(frames_per_sheet))),
			0,
			sheet_paths.size() - 1
		)
		var page_path: String = sheet_paths[page_index]
		var page_texture: Texture2D = _get_texture(texture_getter, page_path)
		if page_texture != null:
			return {
				"texture": page_texture,
				"sheet_path": page_path,
				"frame_index": global_frame_index % frames_per_sheet,
				"global_frame_index": global_frame_index,
				"page_index": page_index,
				"used_fallback": false,
			}

	var fallback_path: String = str(profile.get("sheet_path", POWER_SMASHING_CUTIN_SHEET_PATH))
	var fallback_texture: Texture2D = _get_texture(texture_getter, fallback_path)
	if fallback_texture == null:
		return {}
	var frame_count: int = _profile_frame_count(profile)
	var fallback_frame_count: int = maxi(1, int(profile.get("fallback_frame_count", CUTIN_FRAME_COUNT)))
	return {
		"texture": fallback_texture,
		"sheet_path": fallback_path,
		"frame_index": _map_frame_index(global_frame_index, frame_count, fallback_frame_count),
		"global_frame_index": global_frame_index,
		"page_index": -1,
		"used_fallback": true,
	}


static func _profile_sheet_paths(profile: Dictionary) -> PackedStringArray:
	var configured_paths: Variant = profile.get("sheet_paths", PackedStringArray())
	if configured_paths is PackedStringArray:
		return configured_paths
	var paths := PackedStringArray()
	if configured_paths is Array:
		for path_value in configured_paths:
			var path := str(path_value)
			if not path.is_empty():
				paths.append(path)
	return paths


static func _map_frame_index(frame_index: int, source_frame_count: int, target_frame_count: int) -> int:
	var safe_source_count: int = maxi(1, source_frame_count)
	var safe_target_count: int = maxi(1, target_frame_count)
	return clampi(
		int(floor(float(frame_index) * float(safe_target_count) / float(safe_source_count))),
		0,
		safe_target_count - 1
	)


static func _cutin_source_rect(
	texture: Texture2D,
	sheet_path: String,
	progress: float,
	grid_getter: Callable,
	profile: Dictionary = {}
) -> Rect2:
	if texture == null:
		return Rect2()
	var frame_index: int = _cutin_frame_index_for_profile(progress, profile)
	var sheet_paths: PackedStringArray = _profile_sheet_paths(profile)
	if not sheet_paths.is_empty():
		frame_index %= maxi(1, int(profile.get("frames_per_sheet", CUTIN_FRAME_COUNT)))
	return _cutin_source_rect_for_frame(texture, sheet_path, frame_index, grid_getter)


static func _cutin_source_rect_for_frame(
	texture: Texture2D,
	sheet_path: String,
	frame_index: int,
	grid_getter: Callable
) -> Rect2:
	if texture == null:
		return Rect2()
	var texture_size: Vector2 = texture.get_size()
	var grid: Vector2i = _get_grid(grid_getter, sheet_path)
	var columns: int = max(1, grid.x)
	var rows: int = max(1, grid.y)
	var cell_size := Vector2(texture_size.x / float(columns), texture_size.y / float(rows))
	if cell_size.x <= 1.0 or cell_size.y <= 1.0:
		return Rect2()
	var col: int = frame_index % columns
	var row: int = int(floor(float(frame_index) / float(columns)))
	return Rect2(Vector2(cell_size.x * float(col), cell_size.y * float(row)), cell_size)


static func _cutin_frame_index(progress: float, frame_count: int = CUTIN_FRAME_COUNT) -> int:
	var safe_frame_count: int = maxi(1, frame_count)
	var local: float = clampf((progress - 0.11) / 0.71, 0.0, 0.999)
	return clampi(int(floor(local * float(safe_frame_count))), 0, safe_frame_count - 1)


static func _profile_frame_count(profile: Dictionary) -> int:
	return maxi(1, int(profile.get("frame_count", CUTIN_FRAME_COUNT)))


static func _cutin_frame_index_for_profile(progress: float, profile: Dictionary) -> int:
	var frame_count: int = _profile_frame_count(profile)
	var frame_sequence: PackedInt32Array = profile.get("frame_sequence", PackedInt32Array())
	if frame_sequence.is_empty():
		return _cutin_frame_index(progress, frame_count)
	var timeline_index: int = _cutin_frame_index(progress, frame_sequence.size())
	var sequence_index: int = clampi(timeline_index, 0, frame_sequence.size() - 1)
	return clampi(frame_sequence[sequence_index], 0, frame_count - 1)


static func _draw_skill_charge_aura(
	canvas: CanvasItem,
	draw_rect: Rect2,
	progress: float,
	phase: String,
	base_alpha: float,
	profile: Dictionary
) -> void:
	if not bool(profile.get("charge_aura", true)):
		return
	if phase not in ["main", "text", "flash"]:
		return
	var frame_index: int = _cutin_frame_index_for_profile(progress, profile)
	var center: Vector2 = draw_rect.position + draw_rect.size * _charge_point_ratio(frame_index, profile)
	var charge: float = clampf((progress - 0.13) / 0.58, 0.0, 1.0)
	var release: float = clampf((progress - 0.72) / 0.16, 0.0, 1.0)
	var flash_fade: float = 1.0
	if phase == "flash":
		flash_fade = 1.0 - clampf((progress - 0.82) / 0.18, 0.0, 1.0)
	var alpha: float = base_alpha * flash_fade * (0.30 + charge * 0.70)
	if alpha <= 0.01:
		return
	var charge_core_color: Color = profile.get("charge_core_color", CHARGE_CORE_COLOR)
	var charge_hot_color: Color = profile.get("charge_hot_color", CHARGE_HOT_COLOR)
	var base_radius: float = maxf(18.0, minf(draw_rect.size.x, draw_rect.size.y) * 0.040)
	var pulse: float = sin(progress * TAU * 7.0)
	var radius_boost: float = 1.0 + release * 0.85
	for ring_index in 3:
		var ring_t: float = float(ring_index) / 2.0
		var radius: float = base_radius * (1.0 + ring_t * 0.72 + pulse * 0.08) * radius_boost
		var width: float = maxf(2.0, base_radius * (0.10 + ring_t * 0.04))
		var ring_alpha: float = alpha * (0.46 - ring_t * 0.10)
		var offset: float = progress * TAU * (1.7 + ring_t)
		var color: Color = charge_core_color.lerp(charge_hot_color, ring_t)
		canvas.draw_arc(center, radius, offset, offset + TAU * 0.72, 48, Color(color.r, color.g, color.b, ring_alpha), width, true)
		canvas.draw_arc(center, radius * 0.72, -offset * 0.8, -offset * 0.8 + TAU * 0.52, 40, Color(charge_hot_color.r, charge_hot_color.g, charge_hot_color.b, ring_alpha * 0.65), maxf(1.0, width * 0.55), true)
	for spark_index in 14:
		var spark_t: float = float(spark_index) / 14.0
		var angle: float = spark_t * TAU + progress * TAU * (2.2 + float(spark_index % 3) * 0.18)
		var outer: float = base_radius * lerpf(3.1, 1.45, charge) * (1.0 + 0.18 * sin(progress * 19.0 + float(spark_index)))
		var inner: float = base_radius * (0.48 + 0.14 * sin(progress * 11.0 + float(spark_index)))
		var from_pos: Vector2 = center + Vector2(cos(angle), sin(angle)) * outer
		var to_pos: Vector2 = center + Vector2(cos(angle + 0.25), sin(angle + 0.25)) * inner
		var spark_alpha: float = alpha * (0.25 + 0.35 * sin(spark_t * PI))
		canvas.draw_line(from_pos, to_pos, Color(charge_hot_color.r, charge_hot_color.g, charge_hot_color.b, spark_alpha), maxf(1.0, base_radius * 0.05), true)
	if bool(profile.get("thunder_bolts", false)):
		_draw_thunder_charge_bolts(canvas, center, base_radius, progress, alpha, release, profile)
	if bool(profile.get("void_phantom_split_orbs", false)):
		_draw_void_phantom_split_orbs(
			canvas,
			center,
			draw_rect,
			base_radius,
			progress,
			alpha,
			charge_core_color,
			charge_hot_color
		)
	canvas.draw_circle(center, base_radius * (0.42 + release * 0.25), Color(charge_core_color.r, charge_core_color.g, charge_core_color.b, alpha * 0.38))
	canvas.draw_circle(center, base_radius * (0.20 + release * 0.22), Color(charge_hot_color.r, charge_hot_color.g, charge_hot_color.b, alpha * 0.48))


static func _draw_void_phantom_split_orbs(
	canvas: CanvasItem,
	origin: Vector2,
	draw_rect: Rect2,
	base_radius: float,
	progress: float,
	base_alpha: float,
	core_color: Color,
	hot_color: Color
) -> void:
	var split: float = clampf((progress - 0.34) / 0.38, 0.0, 1.0)
	if split <= 0.01:
		return
	var eased_split: float = 1.0 - pow(1.0 - split, 3.0)
	var horizontal_offset: float = draw_rect.size.x * lerpf(0.025, 0.18, eased_split)
	var vertical_offset: float = draw_rect.size.y * 0.025 * eased_split
	var orb_radius: float = base_radius * lerpf(0.32, 0.78, eased_split)
	var orb_alpha: float = base_alpha * lerpf(0.20, 0.70, split)
	for side: float in [-1.0, 1.0]:
		var center := origin + Vector2(horizontal_offset * side, -vertical_offset)
		var tangent := Vector2(0.0, side)
		var trail_start := origin + Vector2(horizontal_offset * side * 0.18, 0.0)
		var trail_control := origin + Vector2(horizontal_offset * side * 0.55, vertical_offset * 0.9)
		canvas.draw_line(
			trail_start,
			trail_control,
			Color(core_color.r, core_color.g, core_color.b, orb_alpha * 0.34),
			maxf(1.0, orb_radius * 0.16),
			true
		)
		canvas.draw_line(
			trail_control,
			center,
			Color(hot_color.r, hot_color.g, hot_color.b, orb_alpha * 0.52),
			maxf(1.0, orb_radius * 0.09),
			true
		)
		canvas.draw_circle(center, orb_radius * 1.22, Color(0.16, 0.03, 0.30, orb_alpha * 0.34))
		canvas.draw_arc(
			center,
			orb_radius,
			progress * TAU * (1.7 + side * 0.15),
			progress * TAU * (1.7 + side * 0.15) + TAU * 0.82,
			36,
			Color(core_color.r, core_color.g, core_color.b, orb_alpha),
			maxf(1.0, orb_radius * 0.12),
			true
		)
		canvas.draw_arc(
			center + tangent * orb_radius * 0.08,
			orb_radius * 0.68,
			-progress * TAU * 2.1,
			-progress * TAU * 2.1 + TAU * 0.62,
			28,
			Color(hot_color.r, hot_color.g, hot_color.b, orb_alpha * 0.86),
			maxf(1.0, orb_radius * 0.075),
			true
		)
		canvas.draw_circle(center, orb_radius * 0.24, Color(hot_color.r, hot_color.g, hot_color.b, orb_alpha * 0.68))


static func _draw_thunder_charge_bolts(
	canvas: CanvasItem,
	center: Vector2,
	base_radius: float,
	progress: float,
	alpha: float,
	release: float,
	profile: Dictionary
) -> void:
	var gold_color: Color = profile.get("thunder_gold_color", THUNDER_GOLD)
	var branch_alpha: float = alpha * (0.52 + release * 0.38)
	var outer_radius: float = base_radius * (7.0 + release * 4.0)
	for branch_index in range(7):
		var angle: float = TAU * float(branch_index) / 7.0 - progress * 1.35
		var direction := Vector2(cos(angle), sin(angle))
		var perpendicular := Vector2(-direction.y, direction.x)
		var points := PackedVector2Array()
		for point_index in range(5):
			var point_t: float = float(point_index) / 4.0
			var radius: float = lerpf(outer_radius, base_radius * 0.34, point_t)
			var jitter: float = sin(
				progress * 46.0
				+ float(branch_index) * 3.91
				+ float(point_index) * 5.27
			) * base_radius * 0.28 * sin(point_t * PI)
			points.append(center + direction * radius + perpendicular * jitter)
		canvas.draw_polyline(points, Color(THUNDER_DEEP_BLUE, branch_alpha * 0.48), maxf(3.0, base_radius * 0.20), true)
		canvas.draw_polyline(points, Color(THUNDER_WHITE, branch_alpha), maxf(1.1, base_radius * 0.065), true)
		if branch_index % 2 == 0:
			var fork_origin: Vector2 = points[1]
			var fork_direction: Vector2 = (direction + perpendicular * (-0.42 if branch_index % 4 == 0 else 0.42)).normalized()
			canvas.draw_line(fork_origin, fork_origin + fork_direction * base_radius * 0.85, Color(gold_color, branch_alpha * 0.74), maxf(1.0, base_radius * 0.055), true)


static func _draw_thunder_storm_frame(
	canvas: CanvasItem,
	view_size: Vector2,
	progress: float,
	phase: String,
	profile: Dictionary
) -> void:
	if not bool(profile.get("thunder_bolts", false)) or phase not in ["main", "text", "flash"]:
		return
	var appear: float = clampf((progress - 0.16) / 0.18, 0.0, 1.0)
	var flash_fade: float = 1.0
	if phase == "flash":
		flash_fade = 1.0 - clampf((progress - 0.82) / 0.18, 0.0, 1.0)
	var bolt_alpha: float = appear * flash_fade * (0.58 + 0.18 * sin(progress * 71.0))
	if bolt_alpha <= 0.02:
		return
	var strike_center := Vector2(view_size.x * 0.50, view_size.y * 0.53)
	var starts := PackedVector2Array([
		Vector2(view_size.x * 0.08, -8.0),
		Vector2(view_size.x * 0.36, -8.0),
		Vector2(view_size.x * 0.68, -8.0),
		Vector2(view_size.x + 8.0, view_size.y * 0.20),
		Vector2(view_size.x + 8.0, view_size.y * 0.66),
		Vector2(-8.0, view_size.y * 0.42),
	])
	var gold_color: Color = profile.get("thunder_gold_color", THUNDER_GOLD)
	for bolt_index in range(starts.size()):
		var start: Vector2 = starts[bolt_index]
		var target_offset := Vector2(
			sin(float(bolt_index) * 2.4 + progress * 15.0) * view_size.x * 0.045,
			cos(float(bolt_index) * 1.9 + progress * 12.0) * view_size.y * 0.035
		)
		var target: Vector2 = strike_center + target_offset
		var link: Vector2 = target - start
		var distance: float = link.length()
		if distance <= 1.0:
			continue
		var direction: Vector2 = link / distance
		var perpendicular := Vector2(-direction.y, direction.x)
		var points := PackedVector2Array([start])
		for point_index in range(1, 7):
			var point_t: float = float(point_index) / 6.0
			var jitter: float = sin(
				progress * 53.0
				+ float(bolt_index) * 5.31
				+ float(point_index) * 4.77
			) * view_size.y * 0.030 * sin(point_t * PI)
			points.append(start.lerp(target, point_t) + perpendicular * jitter)
		canvas.draw_polyline(points, Color(THUNDER_DEEP_BLUE, bolt_alpha * 0.46), maxf(5.0, view_size.y * 0.009), true)
		canvas.draw_polyline(points, Color(0.28, 0.86, 1.0, bolt_alpha * 0.82), maxf(2.4, view_size.y * 0.0045), true)
		canvas.draw_polyline(points, Color(THUNDER_WHITE, bolt_alpha), maxf(1.0, view_size.y * 0.0018), true)
		if bolt_index % 2 == 0:
			var fork_origin: Vector2 = points[4]
			var fork_direction: Vector2 = (direction + perpendicular * (0.42 if bolt_index % 4 == 0 else -0.42)).normalized()
			canvas.draw_line(fork_origin, fork_origin + fork_direction * view_size.y * 0.075, Color(gold_color, bolt_alpha * 0.76), maxf(1.0, view_size.y * 0.002), true)


static func _draw_ghost_cutin_wisps(
	canvas: CanvasItem,
	draw_rect: Rect2,
	progress: float,
	phase: String,
	base_alpha: float
) -> void:
	if phase not in ["main", "text", "flash"]:
		return
	var flash_fade: float = 1.0
	if phase == "flash":
		flash_fade = 1.0 - clampf((progress - 0.82) / 0.18, 0.0, 1.0)
	var alpha: float = base_alpha * flash_fade * clampf((progress - 0.13) / 0.22, 0.0, 1.0)
	if alpha <= 0.01:
		return
	var center: Vector2 = draw_rect.get_center()
	var base_radius: float = minf(draw_rect.size.x, draw_rect.size.y) * 0.08
	for wisp_index in 9:
		var t: float = float(wisp_index) / 9.0
		var angle: float = t * TAU + progress * TAU * 1.35
		var orbit: Vector2 = Vector2(cos(angle), sin(angle * 1.4)) * draw_rect.size * Vector2(0.36, 0.20)
		var pos: Vector2 = center + orbit + Vector2(0.0, sin(progress * TAU * 4.0 + t * TAU) * draw_rect.size.y * 0.035)
		var local_radius: float = base_radius * (0.45 + 0.25 * sin(progress * TAU * 5.0 + t * TAU))
		var local_alpha: float = alpha * (0.12 + 0.13 * sin(t * PI))
		canvas.draw_circle(pos, local_radius * 1.25, Color(0.18, 0.02, 0.28, local_alpha * 0.75))
		canvas.draw_arc(
			pos,
			local_radius,
			angle + PI * 0.2,
			angle + PI * 1.25,
			24,
			Color(0.72, 0.42, 1.0, local_alpha),
			maxf(1.0, local_radius * 0.08),
			true
		)


static func _charge_point_ratio(frame_index: int, profile: Dictionary = {}) -> Vector2:
	var profile_points: Variant = profile.get("charge_points", [])
	if profile_points is Array and not profile_points.is_empty():
		var points: Array = profile_points
		var frame_count: int = _profile_frame_count(profile)
		var index: int = 0
		if points.size() > 1 and frame_count > 1:
			index = clampi(
				int(round(float(frame_index) * float(points.size() - 1) / float(frame_count - 1))),
				0,
				points.size() - 1
			)
		var point: Variant = points[index]
		if point is Vector2:
			return point
	match clampi(frame_index, 0, CUTIN_FRAME_COUNT - 1):
		0:
			return Vector2(0.39, 0.51)
		1:
			return Vector2(0.40, 0.51)
		2:
			return Vector2(0.40, 0.50)
		3:
			return Vector2(0.40, 0.50)
		4:
			return Vector2(0.41, 0.50)
		5:
			return Vector2(0.41, 0.50)
		6:
			return Vector2(0.41, 0.49)
		7:
			return Vector2(0.41, 0.45)
		8:
			return Vector2(0.53, 0.48)
		9:
			return Vector2(0.55, 0.54)
		10:
			return Vector2(0.48, 0.60)
		11:
			return Vector2(0.46, 0.63)
		12:
			return Vector2(0.47, 0.63)
		13:
			return Vector2(0.47, 0.63)
		14:
			return Vector2(0.47, 0.63)
	return Vector2(0.48, 0.63)


static func _draw_title_text(
	canvas: CanvasItem,
	view_size: Vector2,
	progress: float,
	phase: String,
	profile: Dictionary,
	title_getter: Callable,
	fit_title_font_size: Callable
) -> void:
	if phase not in ["text", "flash"]:
		return
	var text_alpha: float = 1.0
	if phase == "text":
		var text_local: float = (progress - 0.73) / 0.09
		text_alpha = clampf(text_local, 0.0, 1.0)
	elif phase == "flash":
		var flash_local: float = (progress - 0.82) / 0.18
		text_alpha = lerpf(1.0, 0.0, flash_local)
	if text_alpha <= 0.0:
		return

	var font: Font = ThemeDB.fallback_font
	var text: String = _get_title(title_getter, profile)
	var target_size := int(view_size.y * 0.065)
	var font_size: int = _fit_title_size(fit_title_font_size, font, text, target_size, view_size.x * 0.88)
	var text_size: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size)
	var text_pos: Vector2 = Vector2(
		(view_size.x - text_size.x) * 0.5,
		view_size.y * float(profile.get("title_y_ratio", 0.78))
	)

	var shadow_color := Color(0.0, 0.0, 0.0, 0.5 * text_alpha)
	canvas.draw_string(font, text_pos + Vector2(2, 2), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, shadow_color)

	var title_color: Color = profile.get("title_color", POWER_SMASHING_COLOR)
	var text_color := Color(title_color.r, title_color.g, title_color.b, text_alpha)
	canvas.draw_string(font, text_pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, text_color)


static func _draw_flash(
	canvas: CanvasItem,
	view_size: Vector2,
	progress: float,
	phase: String,
	profile: Dictionary
) -> void:
	if phase != "flash":
		return
	var flash_local: float = (progress - 0.82) / 0.18
	var flash_alpha: float = lerpf(0.7, 0.0, flash_local)
	if flash_alpha <= 0.0:
		return
	var flash_color: Color = profile.get("flash_color", FLASH_COLOR)
	canvas.draw_rect(Rect2(Vector2.ZERO, view_size), Color(flash_color, flash_alpha))


static func _fit_region_rect(source_size: Vector2, target: Rect2) -> Rect2:
	if source_size.x <= 1.0 or source_size.y <= 1.0 or target.size.x <= 1.0 or target.size.y <= 1.0:
		return Rect2(target.position, Vector2.ZERO)
	var scale_factor: float = minf(target.size.x / source_size.x, target.size.y / source_size.y)
	var draw_size: Vector2 = source_size * scale_factor
	return Rect2(target.position + (target.size - draw_size) * 0.5, draw_size)


static func _cover_region_rect(source_size: Vector2, target: Rect2, focus: Vector2) -> Rect2:
	if source_size.x <= 1.0 or source_size.y <= 1.0 or target.size.x <= 1.0 or target.size.y <= 1.0:
		return Rect2(target.position, Vector2.ZERO)
	var scale_factor: float = maxf(target.size.x / source_size.x, target.size.y / source_size.y)
	var draw_size: Vector2 = source_size * scale_factor
	var clamped_focus := Vector2(clampf(focus.x, 0.0, 1.0), clampf(focus.y, 0.0, 1.0))
	return Rect2(target.position + (target.size - draw_size) * clamped_focus, draw_size)


static func _get_texture(texture_getter: Callable, path: String) -> Texture2D:
	if not texture_getter.is_valid():
		return null
	var value: Variant = texture_getter.call(path)
	if value is Texture2D:
		return value
	return null


static func _get_grid(grid_getter: Callable, path: String) -> Vector2i:
	if not grid_getter.is_valid():
		return Vector2i(4, 4)
	var value: Variant = grid_getter.call(path)
	if value is Vector2i:
		return value
	return Vector2i(4, 4)


static func _get_title(title_getter: Callable, profile: Dictionary) -> String:
	if not title_getter.is_valid():
		return str(profile.get("title", ""))
	return str(title_getter.call(profile))


static func _fit_title_size(
	fit_title_font_size: Callable,
	font: Font,
	text: String,
	target_size: int,
	max_width: float
) -> int:
	if not fit_title_font_size.is_valid():
		return max(12, target_size)
	return int(fit_title_font_size.call(font, text, target_size, max_width))
