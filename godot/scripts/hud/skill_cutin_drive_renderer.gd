extends RefCounted

const DRIVE_TITLE_FONT: Font = preload("res://assets/fonts/NanumSquareB.ttf")
const DRIVE_TITLE_TEXT := "벽력타"
const SHIELD_KITING_TITLE_TEXT := "회천비륜"
const MAGNUM_GRIP_TITLE_TEXT := "흡인장"
const HANRYEONGTAN_TITLE_TEXT := "한령탄"
const SMASHER_OVERDRIVE_TITLE_TEXT := "벽력유성"
const DRIVE_COLOR := Color(0.30, 0.72, 1.0)
const DRIVE_DEEP_BLUE := Color(0.05, 0.18, 0.62)
const DRIVE_VIOLET := Color(0.42, 0.28, 1.0)
const DRIVE_WHITE := Color(0.90, 0.98, 1.0)
const DRIVE_ACCENT_HOT := Color(1.0, 0.78, 0.24)
const DRIVE_CHARACTER_PATH := "res://assets/ui/skill_cutin/drive/drive_cutin_byeokryeok_mika_v1.png"
const SHIELD_KITING_CHARACTER_PATH := "res://assets/ui/skill_cutin/smasher_hoecheon_biryun_cutin_mika_v1.png"
const MAGNUM_GRIP_CHARACTER_PATH := "res://assets/ui/skill_cutin/smasher_magnum_grip_cutin_miryang_still_v1.png"
const HANRYEONGTAN_CHARACTER_PATH := "res://assets/ui/skill_cutin/smasher_hanryeongtan_cutin_miryang_still_v1.png"
const SMASHER_OVERDRIVE_CHARACTER_PATH := "res://assets/ui/skill_cutin/smasher_byeokryeok_yuseong_cutin_miryang_still_v1.png"
const DRIVE_BACKPLATE_PATH := "res://assets/ui/skill_cutin/drive/drive_cutin_backplate.png"
const DRIVE_ARC_PATH := "res://assets/ui/skill_cutin/drive/drive_cutin_arc.png"
const DRIVE_TRIANGLE_TOP_LEFT := Vector2(0.000, -0.045)
const DRIVE_TRIANGLE_TOP_RIGHT := Vector2(0.360, -0.030)
const DRIVE_TRIANGLE_BOTTOM_LEFT := Vector2(0.000, 0.485)
const DRIVE_BACKPLATE_SIZE_RATIO := 0.34
const DRIVE_BACKPLATE_CENTER_Y_RATIO := 0.15
const DRIVE_ARC_SIZE_RATIO := 0.30
const DRIVE_ARC_CENTER_Y_RATIO := 0.14
const DRIVE_ARC_SPIN_SPEED := 0.55
const DRIVE_SLIDE_DISTANCE_RATIO := 0.55
const SHIELD_KITING_CUTIN_ENTER_SECONDS := 0.20
const SHIELD_KITING_CUTIN_HOLD_SECONDS := 1.00
const SHIELD_KITING_CUTIN_EXIT_SECONDS := 0.50
const SHIELD_KITING_CUTIN_TOTAL_SECONDS := (
	SHIELD_KITING_CUTIN_ENTER_SECONDS
	+ SHIELD_KITING_CUTIN_HOLD_SECONDS
	+ SHIELD_KITING_CUTIN_EXIT_SECONDS
)
const SHIELD_KITING_CUTIN_ENTER_RATIO := SHIELD_KITING_CUTIN_ENTER_SECONDS / SHIELD_KITING_CUTIN_TOTAL_SECONDS
const SHIELD_KITING_CUTIN_EXIT_START_RATIO := (SHIELD_KITING_CUTIN_ENTER_SECONDS + SHIELD_KITING_CUTIN_HOLD_SECONDS) / SHIELD_KITING_CUTIN_TOTAL_SECONDS
const DRIVE_PORTRAIT_HEIGHT_RATIO := 0.30
const DRIVE_PORTRAIT_CENTER_X_RATIO := 0.075
const DRIVE_PORTRAIT_CENTER_Y_RATIO := 0.135
const DRIVE_PORTRAIT_CHAR_CENTER := Vector2(0.30, 0.26)
const SHIELD_KITING_CHARACTER_HEIGHT_RATIO := 0.40
const SHIELD_KITING_CHARACTER_CENTER_X_RATIO := 0.135
const SHIELD_KITING_CHARACTER_CENTER_Y_RATIO := 0.142
const SHIELD_KITING_CHARACTER_ANCHOR := Vector2(0.34, 0.324)
const MAGNUM_GRIP_PORTRAIT_HEIGHT_RATIO := 0.30
const MAGNUM_GRIP_PORTRAIT_CENTER_X_RATIO := 0.075
const MAGNUM_GRIP_PORTRAIT_CENTER_Y_RATIO := 0.135
const MAGNUM_GRIP_PORTRAIT_CHAR_CENTER := Vector2(0.30, 0.26)
const MAGNUM_GRIP_VFX_CENTER_X_RATIO := 0.17
const MAGNUM_GRIP_VFX_CENTER_Y_RATIO := 0.18
const MAGNUM_GRIP_ENTER_RATIO := 0.12
const MAGNUM_GRIP_EXIT_START_RATIO := 0.78
const HANRYEONGTAN_PORTRAIT_HEIGHT_RATIO := 0.40
const HANRYEONGTAN_PORTRAIT_CENTER_X_RATIO := 0.11
const HANRYEONGTAN_PORTRAIT_CENTER_Y_RATIO := 0.15
const HANRYEONGTAN_PORTRAIT_CHAR_CENTER := Vector2(0.34, 0.40)
const HANRYEONGTAN_VFX_CENTER_X_RATIO := 0.22
const HANRYEONGTAN_VFX_CENTER_Y_RATIO := 0.19
const HANRYEONGTAN_ENTER_RATIO := 0.10
const HANRYEONGTAN_EXIT_START_RATIO := 0.80
const SMASHER_OVERDRIVE_PORTRAIT_HEIGHT_RATIO := 0.32
const SMASHER_OVERDRIVE_PORTRAIT_CENTER_X_RATIO := 0.084
const SMASHER_OVERDRIVE_PORTRAIT_CENTER_Y_RATIO := 0.145
const SMASHER_OVERDRIVE_PORTRAIT_CHAR_CENTER := Vector2(0.31, 0.27)
const SMASHER_OVERDRIVE_VFX_CENTER_X_RATIO := 0.19
const SMASHER_OVERDRIVE_VFX_CENTER_Y_RATIO := 0.19
const SMASHER_OVERDRIVE_ENTER_RATIO := 0.10
const SMASHER_OVERDRIVE_EXIT_START_RATIO := 0.80
const DRIVE_VFX_CENTER_X_RATIO := 0.17
const SHIELD_KITING_SYMBOL_CENTER_X_RATIO := 0.165
const SHIELD_KITING_SYMBOL_CENTER_Y_RATIO := 0.178
const SKILL_DRIVE := "drive"
const SKILL_SHIELD_KITING := "shield_kiting"
const SKILL_MAGNUM_GRIP := "magnum_grip"
const SKILL_HANRYEONGTAN := "plasma"
const SKILL_SMASHER_OVERDRIVE := "smasher_overdrive"
const MAGNUM_GRIP_COLOR := Color(0.32, 0.88, 1.0)
const MAGNUM_GRIP_DEEP_COLOR := Color(0.015, 0.13, 0.28)
const HANRYEONGTAN_COLOR := Color(0.70, 0.94, 1.0)
const HANRYEONGTAN_DEEP_COLOR := Color(0.012, 0.075, 0.105)
const HANRYEONGTAN_INK_COLOR := Color(0.17, 0.30, 0.36)
const HANRYEONGTAN_BRONZE := Color(0.88, 0.63, 0.30)
const SMASHER_OVERDRIVE_COLOR := Color(0.36, 0.86, 1.0)
const SMASHER_OVERDRIVE_DEEP_COLOR := Color(0.025, 0.055, 0.22)
const SMASHER_OVERDRIVE_VIOLET := Color(0.58, 0.34, 1.0)
const SMASHER_OVERDRIVE_GOLD := Color(1.0, 0.80, 0.30)


static func draw_drive_cutin(
	canvas: CanvasItem,
	drive_cutin_state: Object,
	view_size: Vector2,
	texture_getter: Callable,
	material_getter: Callable,
	title_getter: Callable,
	fit_title_font_size: Callable
) -> void:
	if canvas == null:
		return
	if drive_cutin_state == null or not drive_cutin_state.has_method("is_active") or not bool(drive_cutin_state.is_active()):
		return
	if view_size.x <= 1.0 or view_size.y <= 1.0:
		return
	var progress: float = 0.0
	if drive_cutin_state.has_method("get_progress"):
		progress = clampf(float(drive_cutin_state.get_progress()), 0.0, 1.0)
	var alpha: float = drive_alpha(progress)
	if alpha <= 0.0:
		return
	var slide_px: float = compute_drive_slide_px(progress, view_size.x)
	var enraged: bool = drive_cutin_state.has_method("is_enraged") and bool(drive_cutin_state.is_enraged())
	_draw_drive_triangle_panel(canvas, view_size, progress, alpha, slide_px)
	_draw_drive_backplate(canvas, view_size, progress, alpha, slide_px, texture_getter, material_getter, enraged)
	_draw_drive_arc(canvas, view_size, alpha, slide_px, texture_getter, material_getter, enraged)
	_draw_drive_portrait(canvas, view_size, progress, alpha, slide_px, texture_getter)
	_draw_drive_title(canvas, view_size, progress, alpha, slide_px, title_getter, fit_title_font_size)


static func draw_shield_kiting_cutin(
	canvas: CanvasItem,
	cutin_state: Object,
	view_size: Vector2,
	texture_getter: Callable,
	material_getter: Callable,
	title_getter: Callable,
	fit_title_font_size: Callable,
	shield_symbol_drawer: Callable
) -> void:
	if canvas == null:
		return
	if cutin_state == null or not cutin_state.has_method("is_active") or not bool(cutin_state.is_active()):
		return
	if view_size.x <= 1.0 or view_size.y <= 1.0:
		return
	var progress: float = 0.0
	if cutin_state.has_method("get_progress"):
		progress = clampf(float(cutin_state.get_progress()), 0.0, 1.0)
	var alpha: float = shield_kiting_alpha(progress)
	if alpha <= 0.0:
		return
	var slide_px: float = compute_shield_kiting_slide_px(progress, view_size.x)
	_draw_drive_triangle_panel(canvas, view_size, progress, alpha, slide_px)
	_draw_drive_backplate(canvas, view_size, progress, alpha, slide_px, texture_getter, material_getter, false)
	_draw_drive_arc(canvas, view_size, alpha, slide_px, texture_getter, material_getter, false)
	_draw_shield_kiting_symbol(canvas, view_size, progress, alpha, slide_px, texture_getter, shield_symbol_drawer)
	_draw_shield_kiting_title(canvas, view_size, progress, alpha, slide_px, title_getter, fit_title_font_size)


static func draw_magnum_grip_cutin(
	canvas: CanvasItem,
	cutin_state: Object,
	view_size: Vector2,
	texture_getter: Callable,
	title_getter: Callable,
	fit_title_font_size: Callable
) -> void:
	if canvas == null:
		return
	if cutin_state == null or not cutin_state.has_method("is_active") or not bool(cutin_state.is_active()):
		return
	if view_size.x <= 1.0 or view_size.y <= 1.0:
		return
	var progress: float = 0.0
	if cutin_state.has_method("get_progress"):
		progress = clampf(float(cutin_state.get_progress()), 0.0, 1.0)
	var alpha: float = magnum_grip_alpha(progress)
	if alpha <= 0.0:
		return
	var slide_px: float = compute_magnum_grip_slide_px(progress, view_size.x)
	_draw_magnum_grip_triangle_panel(canvas, view_size, progress, alpha, slide_px)
	_draw_magnum_grip_portrait(canvas, view_size, progress, alpha, slide_px, texture_getter)
	_draw_magnum_grip_title(canvas, view_size, progress, alpha, slide_px, title_getter, fit_title_font_size)


static func draw_hanryeongtan_cutin(
	canvas: CanvasItem,
	cutin_state: Object,
	view_size: Vector2,
	texture_getter: Callable,
	title_getter: Callable,
	fit_title_font_size: Callable
) -> void:
	if canvas == null:
		return
	if cutin_state == null or not cutin_state.has_method("is_active") or not bool(cutin_state.is_active()):
		return
	if view_size.x <= 1.0 or view_size.y <= 1.0:
		return
	var progress: float = 0.0
	if cutin_state.has_method("get_progress"):
		progress = clampf(float(cutin_state.get_progress()), 0.0, 1.0)
	var alpha: float = hanryeongtan_alpha(progress)
	if alpha <= 0.0:
		return
	var slide_px: float = compute_hanryeongtan_slide_px(progress, view_size.x)
	_draw_hanryeongtan_triangle_panel(canvas, view_size, progress, alpha, slide_px)
	_draw_hanryeongtan_portrait(canvas, view_size, progress, alpha, slide_px, texture_getter)
	_draw_hanryeongtan_title(canvas, view_size, progress, alpha, slide_px, title_getter, fit_title_font_size)


static func draw_smasher_overdrive_cutin(
	canvas: CanvasItem,
	cutin_state: Object,
	view_size: Vector2,
	texture_getter: Callable,
	title_getter: Callable,
	fit_title_font_size: Callable
) -> void:
	if canvas == null:
		return
	if cutin_state == null or not cutin_state.has_method("is_active") or not bool(cutin_state.is_active()):
		return
	if view_size.x <= 1.0 or view_size.y <= 1.0:
		return
	var progress := 0.0
	if cutin_state.has_method("get_progress"):
		progress = clampf(float(cutin_state.get_progress()), 0.0, 1.0)
	var alpha: float = smasher_overdrive_alpha(progress)
	if alpha <= 0.0:
		return
	var slide_px := compute_smasher_overdrive_slide_px(progress, view_size.x)
	_draw_smasher_overdrive_triangle_panel(canvas, view_size, progress, alpha, slide_px)
	_draw_smasher_overdrive_portrait(canvas, view_size, progress, alpha, slide_px, texture_getter)
	_draw_smasher_overdrive_title(canvas, view_size, progress, alpha, slide_px, title_getter, fit_title_font_size)


static func compute_drive_slide_px(progress: float, view_width: float) -> float:
	return -drive_slide_ratio(clampf(progress, 0.0, 1.0)) * view_width * DRIVE_SLIDE_DISTANCE_RATIO


static func compute_shield_kiting_slide_px(progress: float, view_width: float) -> float:
	return -shield_kiting_slide_ratio(clampf(progress, 0.0, 1.0)) * view_width * DRIVE_SLIDE_DISTANCE_RATIO


static func compute_magnum_grip_slide_px(progress: float, view_width: float) -> float:
	return -magnum_grip_slide_ratio(clampf(progress, 0.0, 1.0)) * view_width * DRIVE_SLIDE_DISTANCE_RATIO


static func compute_hanryeongtan_slide_px(progress: float, view_width: float) -> float:
	return -hanryeongtan_slide_ratio(clampf(progress, 0.0, 1.0)) * view_width * DRIVE_SLIDE_DISTANCE_RATIO


static func compute_smasher_overdrive_slide_px(progress: float, view_width: float) -> float:
	return -smasher_overdrive_slide_ratio(clampf(progress, 0.0, 1.0)) * view_width * DRIVE_SLIDE_DISTANCE_RATIO


static func drive_slide_ratio(progress: float) -> float:
	if progress < 0.12:
		return 1.0 - _ease_out_cubic(clampf(progress / 0.12, 0.0, 1.0))
	if progress < 0.58:
		return 0.0
	return _ease_in_out(clampf((progress - 0.58) / 0.42, 0.0, 1.0))


static func shield_kiting_slide_ratio(progress: float) -> float:
	var p: float = clampf(progress, 0.0, 1.0)
	if p < SHIELD_KITING_CUTIN_ENTER_RATIO:
		return 1.0 - _ease_out_cubic(p / SHIELD_KITING_CUTIN_ENTER_RATIO)
	if p < SHIELD_KITING_CUTIN_EXIT_START_RATIO:
		return 0.0
	return _ease_in_out((p - SHIELD_KITING_CUTIN_EXIT_START_RATIO) / (1.0 - SHIELD_KITING_CUTIN_EXIT_START_RATIO))


static func magnum_grip_slide_ratio(progress: float) -> float:
	var p: float = clampf(progress, 0.0, 1.0)
	if p < MAGNUM_GRIP_ENTER_RATIO:
		return 1.0 - _ease_out_cubic(p / MAGNUM_GRIP_ENTER_RATIO)
	if p < MAGNUM_GRIP_EXIT_START_RATIO:
		return 0.0
	return _ease_in_out((p - MAGNUM_GRIP_EXIT_START_RATIO) / (1.0 - MAGNUM_GRIP_EXIT_START_RATIO))


static func hanryeongtan_slide_ratio(progress: float) -> float:
	var p: float = clampf(progress, 0.0, 1.0)
	if p < HANRYEONGTAN_ENTER_RATIO:
		return 1.0 - _ease_out_cubic(p / HANRYEONGTAN_ENTER_RATIO)
	if p < HANRYEONGTAN_EXIT_START_RATIO:
		return 0.0
	return _ease_in_out((p - HANRYEONGTAN_EXIT_START_RATIO) / (1.0 - HANRYEONGTAN_EXIT_START_RATIO))


static func smasher_overdrive_slide_ratio(progress: float) -> float:
	var p := clampf(progress, 0.0, 1.0)
	if p < SMASHER_OVERDRIVE_ENTER_RATIO:
		return 1.0 - _ease_out_cubic(p / SMASHER_OVERDRIVE_ENTER_RATIO)
	if p < SMASHER_OVERDRIVE_EXIT_START_RATIO:
		return 0.0
	return _ease_in_out((p - SMASHER_OVERDRIVE_EXIT_START_RATIO) / (1.0 - SMASHER_OVERDRIVE_EXIT_START_RATIO))


static func drive_alpha(progress: float) -> float:
	if progress < 0.10:
		return clampf(progress / 0.10, 0.0, 1.0)
	if progress < 0.80:
		return 1.0
	return clampf((1.0 - progress) / 0.20, 0.0, 1.0)


static func shield_kiting_alpha(progress: float) -> float:
	var p: float = clampf(progress, 0.0, 1.0)
	var fade_in_ratio: float = minf(SHIELD_KITING_CUTIN_ENTER_RATIO, 0.08)
	if p < fade_in_ratio:
		return clampf(p / fade_in_ratio, 0.0, 1.0)
	if p < SHIELD_KITING_CUTIN_EXIT_START_RATIO:
		return 1.0
	return clampf((1.0 - p) / (1.0 - SHIELD_KITING_CUTIN_EXIT_START_RATIO), 0.0, 1.0)


static func magnum_grip_alpha(progress: float) -> float:
	var p: float = clampf(progress, 0.0, 1.0)
	if p < 0.08:
		return p / 0.08
	if p < MAGNUM_GRIP_EXIT_START_RATIO:
		return 1.0
	return clampf((1.0 - p) / (1.0 - MAGNUM_GRIP_EXIT_START_RATIO), 0.0, 1.0)


static func hanryeongtan_alpha(progress: float) -> float:
	var p: float = clampf(progress, 0.0, 1.0)
	if p < 0.06:
		return p / 0.06
	if p < HANRYEONGTAN_EXIT_START_RATIO:
		return 1.0
	return clampf((1.0 - p) / (1.0 - HANRYEONGTAN_EXIT_START_RATIO), 0.0, 1.0)


static func smasher_overdrive_alpha(progress: float) -> float:
	var p := clampf(progress, 0.0, 1.0)
	if p < 0.06:
		return p / 0.06
	if p < SMASHER_OVERDRIVE_EXIT_START_RATIO:
		return 1.0
	return clampf((1.0 - p) / (1.0 - SMASHER_OVERDRIVE_EXIT_START_RATIO), 0.0, 1.0)


static func drive_impact_punch(progress: float) -> float:
	var punch_in: float = _ease_out_cubic(clampf(progress / 0.12, 0.0, 1.0))
	var punch_out: float = 1.0 - _ease_out_cubic(clampf((progress - 0.12) / 0.18, 0.0, 1.0))
	return 1.0 + 0.06 * punch_in * punch_out


static func drive_triangle_points(view_size: Vector2, slide_px: float) -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(view_size.x * DRIVE_TRIANGLE_TOP_LEFT.x + slide_px, view_size.y * DRIVE_TRIANGLE_TOP_LEFT.y),
		Vector2(view_size.x * DRIVE_TRIANGLE_TOP_RIGHT.x + slide_px, view_size.y * DRIVE_TRIANGLE_TOP_RIGHT.y),
		Vector2(view_size.x * DRIVE_TRIANGLE_BOTTOM_LEFT.x + slide_px, view_size.y * DRIVE_TRIANGLE_BOTTOM_LEFT.y),
	])


static func expanded_drive_polygon(points: PackedVector2Array, amount: float) -> PackedVector2Array:
	if points.is_empty() or absf(amount) <= 0.01:
		return points
	var center := Vector2.ZERO
	for p in points:
		center += p
	center /= float(points.size())
	var expanded := PackedVector2Array()
	for p in points:
		var dir := p - center
		if dir.length_squared() <= 0.001:
			expanded.push_back(p)
		else:
			expanded.push_back(p + dir.normalized() * amount)
	return expanded


static func should_draw_drive_edge_flames(from_point: Vector2, to_point: Vector2) -> bool:
	return absf(from_point.x - to_point.x) > 0.01


static func _draw_drive_triangle_panel(canvas: CanvasItem, view_size: Vector2, progress: float, alpha: float, slide_px: float) -> void:
	var points: PackedVector2Array = drive_triangle_points(view_size, slide_px)
	var pulse: float = 0.5 + 0.5 * sin(progress * TAU * 2.1 + float(Time.get_ticks_msec()) * 0.004)
	var fill_alpha: float = alpha * lerpf(0.44, 0.58, pulse)
	var glow_alpha: float = alpha * lerpf(0.16, 0.24, pulse)
	var shadow_points: PackedVector2Array = expanded_drive_polygon(points, view_size.y * 0.018)
	canvas.draw_colored_polygon(shadow_points, Color(DRIVE_COLOR.r, DRIVE_COLOR.g, DRIVE_COLOR.b, glow_alpha))
	canvas.draw_colored_polygon(points, Color(0.02, 0.10, 0.36, fill_alpha))
	var inner_points: PackedVector2Array = expanded_drive_polygon(points, -view_size.y * 0.018)
	canvas.draw_colored_polygon(inner_points, Color(DRIVE_VIOLET.r, DRIVE_VIOLET.g, DRIVE_VIOLET.b, alpha * 0.11))
	_draw_drive_triangle_edge_flames(canvas, points, progress, alpha)
	_draw_drive_panel_lightning_lashes(canvas, points, progress, alpha)


static func _draw_magnum_grip_triangle_panel(
	canvas: CanvasItem,
	view_size: Vector2,
	progress: float,
	alpha: float,
	slide_px: float
) -> void:
	var points: PackedVector2Array = drive_triangle_points(view_size, slide_px)
	var shadow_points: PackedVector2Array = expanded_drive_polygon(points, view_size.y * 0.018)
	canvas.draw_colored_polygon(shadow_points, Color(MAGNUM_GRIP_COLOR.r, MAGNUM_GRIP_COLOR.g, MAGNUM_GRIP_COLOR.b, alpha * 0.20))
	canvas.draw_colored_polygon(points, Color(MAGNUM_GRIP_DEEP_COLOR.r, MAGNUM_GRIP_DEEP_COLOR.g, MAGNUM_GRIP_DEEP_COLOR.b, alpha * 0.66))
	var center := Vector2(
		view_size.x * MAGNUM_GRIP_VFX_CENTER_X_RATIO + slide_px,
		view_size.y * MAGNUM_GRIP_VFX_CENTER_Y_RATIO
	)
	var base_radius: float = view_size.y * 0.055
	var contraction: float = fposmod(progress * 7.0, 1.0)
	for ring_index in 5:
		var ring_t: float = fposmod(float(ring_index) / 5.0 + contraction, 1.0)
		var radius: float = base_radius * lerpf(4.2, 0.9, ring_t)
		var ring_alpha: float = alpha * sin(ring_t * PI) * 0.26
		var start_angle: float = progress * TAU * (0.55 + float(ring_index) * 0.07)
		canvas.draw_arc(center, radius, start_angle, start_angle + TAU * 0.76, 48, Color(MAGNUM_GRIP_COLOR.r, MAGNUM_GRIP_COLOR.g, MAGNUM_GRIP_COLOR.b, ring_alpha), maxf(1.0, view_size.y * 0.0024), true)
	for edge_index in points.size():
		var from_point: Vector2 = points[edge_index]
		var to_point: Vector2 = points[(edge_index + 1) % points.size()]
		canvas.draw_line(from_point, to_point, Color(0.78, 0.98, 1.0, alpha * 0.54), maxf(1.0, view_size.y * 0.002), true)


static func _draw_hanryeongtan_triangle_panel(
	canvas: CanvasItem,
	view_size: Vector2,
	progress: float,
	alpha: float,
	slide_px: float
) -> void:
	var points: PackedVector2Array = drive_triangle_points(view_size, slide_px)
	var shadow_points: PackedVector2Array = expanded_drive_polygon(points, view_size.y * 0.020)
	canvas.draw_colored_polygon(
		shadow_points,
		Color(HANRYEONGTAN_COLOR.r, HANRYEONGTAN_COLOR.g, HANRYEONGTAN_COLOR.b, alpha * 0.18)
	)
	canvas.draw_colored_polygon(
		points,
		Color(HANRYEONGTAN_DEEP_COLOR.r, HANRYEONGTAN_DEEP_COLOR.g, HANRYEONGTAN_DEEP_COLOR.b, alpha * 0.74)
	)
	var center := Vector2(
		view_size.x * HANRYEONGTAN_VFX_CENTER_X_RATIO + slide_px,
		view_size.y * HANRYEONGTAN_VFX_CENTER_Y_RATIO
	)
	var time_sec: float = float(Time.get_ticks_msec()) / 1000.0
	var pulse: float = 0.5 + 0.5 * sin(time_sec * 3.4 + progress * TAU)
	for ring_index in range(3):
		var radius: float = view_size.y * (0.050 + float(ring_index) * 0.022 + pulse * 0.003)
		var start_angle: float = -2.45 + float(ring_index) * 0.42 - time_sec * (0.12 + float(ring_index) * 0.035)
		var ring_color: Color = HANRYEONGTAN_BRONZE if ring_index == 1 else HANRYEONGTAN_COLOR
		canvas.draw_arc(
			center,
			radius,
			start_angle,
			start_angle + TAU * (0.62 + float(ring_index) * 0.06),
			42,
			Color(ring_color.r, ring_color.g, ring_color.b, alpha * (0.34 - float(ring_index) * 0.06)),
			maxf(1.0, view_size.y * 0.0022),
			true
		)
	for wisp_index in range(3):
		var wisp_points := PackedVector2Array()
		for segment_index in range(7):
			var segment_t: float = float(segment_index) / 6.0
			var x_offset: float = view_size.x * lerpf(-0.03, 0.13, segment_t)
			var y_wave: float = sin(segment_t * PI * 1.45 + time_sec * 1.8 + float(wisp_index) * 1.9)
			var y_offset: float = view_size.y * (lerpf(0.055, -0.045, segment_t) + y_wave * 0.018)
			wisp_points.append(center + Vector2(x_offset, y_offset + view_size.y * 0.018 * float(wisp_index - 1)))
		canvas.draw_polyline(
			wisp_points,
			Color(HANRYEONGTAN_INK_COLOR.r, HANRYEONGTAN_INK_COLOR.g, HANRYEONGTAN_INK_COLOR.b, alpha * 0.46),
			maxf(1.0, view_size.y * (0.0042 - float(wisp_index) * 0.0007)),
			true
		)
		canvas.draw_polyline(
			wisp_points,
			Color(HANRYEONGTAN_COLOR.r, HANRYEONGTAN_COLOR.g, HANRYEONGTAN_COLOR.b, alpha * 0.28),
			maxf(1.0, view_size.y * 0.0014),
			true
		)
	for edge_index in points.size():
		var from_point: Vector2 = points[edge_index]
		var to_point: Vector2 = points[(edge_index + 1) % points.size()]
		var edge_color: Color = HANRYEONGTAN_BRONZE if edge_index == 1 else HANRYEONGTAN_COLOR
		canvas.draw_line(
			from_point,
			to_point,
			Color(edge_color.r, edge_color.g, edge_color.b, alpha * 0.48),
			maxf(1.0, view_size.y * 0.002),
			true
		)


static func _draw_smasher_overdrive_triangle_panel(
	canvas: CanvasItem,
	view_size: Vector2,
	progress: float,
	alpha: float,
	slide_px: float
) -> void:
	var points := drive_triangle_points(view_size, slide_px)
	var shadow_points := expanded_drive_polygon(points, view_size.y * 0.020)
	canvas.draw_colored_polygon(
		shadow_points,
		Color(SMASHER_OVERDRIVE_VIOLET.r, SMASHER_OVERDRIVE_VIOLET.g, SMASHER_OVERDRIVE_VIOLET.b, alpha * 0.22)
	)
	canvas.draw_colored_polygon(
		points,
		Color(SMASHER_OVERDRIVE_DEEP_COLOR.r, SMASHER_OVERDRIVE_DEEP_COLOR.g, SMASHER_OVERDRIVE_DEEP_COLOR.b, alpha * 0.72)
	)
	var center := Vector2(
		view_size.x * SMASHER_OVERDRIVE_VFX_CENTER_X_RATIO + slide_px,
		view_size.y * SMASHER_OVERDRIVE_VFX_CENTER_Y_RATIO
	)
	var pulse := 0.5 + 0.5 * sin(progress * TAU * 2.4 + float(Time.get_ticks_msec()) * 0.006)
	for ring_index in range(3):
		var radius := view_size.y * (0.038 + float(ring_index) * 0.018 + pulse * 0.004)
		canvas.draw_arc(
			center,
			radius,
			-2.7,
			2.0,
			36,
			Color(SMASHER_OVERDRIVE_COLOR.r, SMASHER_OVERDRIVE_COLOR.g, SMASHER_OVERDRIVE_COLOR.b, alpha * (0.34 - float(ring_index) * 0.07)),
			maxf(1.0, view_size.y * 0.0024),
			true
		)
	var trail_points := PackedVector2Array([
		center + Vector2(view_size.x * 0.13, view_size.y * 0.04),
		center + Vector2(view_size.x * 0.045, -view_size.y * 0.035),
		center + Vector2(-view_size.x * 0.015, view_size.y * 0.020),
		center + Vector2(-view_size.x * 0.105, -view_size.y * 0.055),
	])
	canvas.draw_polyline(
		trail_points,
		Color(SMASHER_OVERDRIVE_VIOLET.r, SMASHER_OVERDRIVE_VIOLET.g, SMASHER_OVERDRIVE_VIOLET.b, alpha * 0.62),
		maxf(2.0, view_size.y * 0.006),
		true
	)
	canvas.draw_polyline(trail_points, Color(0.92, 0.99, 1.0, alpha * 0.82), maxf(1.0, view_size.y * 0.002), true)
	for edge_index in points.size():
		var from_point: Vector2 = points[edge_index]
		var to_point: Vector2 = points[(edge_index + 1) % points.size()]
		var edge_color := SMASHER_OVERDRIVE_GOLD if edge_index == 1 else SMASHER_OVERDRIVE_COLOR
		canvas.draw_line(
			from_point,
			to_point,
			Color(edge_color.r, edge_color.g, edge_color.b, alpha * 0.48),
			maxf(1.0, view_size.y * 0.002),
			true
		)


static func _draw_drive_triangle_edge_flames(canvas: CanvasItem, points: PackedVector2Array, progress: float, alpha: float) -> void:
	if points.size() < 3:
		return
	var center := Vector2.ZERO
	for p in points:
		center += p
	center /= float(points.size())
	var time_sec: float = float(Time.get_ticks_msec()) / 1000.0
	for i in points.size():
		var from_point: Vector2 = points[i]
		var to_point: Vector2 = points[(i + 1) % points.size()]
		_draw_drive_flame_edge(canvas, from_point, to_point, center, time_sec, progress, alpha, i)


static func _draw_drive_flame_edge(
	canvas: CanvasItem,
	from_point: Vector2,
	to_point: Vector2,
	center: Vector2,
	time_sec: float,
	progress: float,
	alpha: float,
	edge_index: int
) -> void:
	var edge := to_point - from_point
	var edge_len: float = edge.length()
	if edge_len <= 1.0:
		return
	if not should_draw_drive_edge_flames(from_point, to_point):
		canvas.draw_line(from_point, to_point, Color(1.0, 1.0, 1.0, alpha * 0.20), 1.2, true)
		return
	var tangent: Vector2 = edge / edge_len
	var normal := Vector2(tangent.y, -tangent.x)
	var midpoint := (from_point + to_point) * 0.5
	if normal.dot(midpoint - center) < 0.0:
		normal = -normal
	var segment_count := 12
	var bolt_points := PackedVector2Array()
	var base_push: float = minf(7.0, edge_len * 0.018)
	for s in segment_count + 1:
		var t: float = float(s) / float(segment_count)
		var envelope: float = sin(t * PI)
		var jitter: float = sin(time_sec * 19.0 + float(s) * 2.31 + float(edge_index) * 4.7) * minf(9.0, edge_len * 0.020) * envelope
		var offset: float = base_push + jitter
		var along_jitter: float = sin(time_sec * 13.0 + float(s) * 3.9 + float(edge_index)) * edge_len * 0.003
		var base_point: Vector2 = from_point.lerp(to_point, t) + tangent * along_jitter
		var bolt_point: Vector2 = base_point + normal * offset
		bolt_points.push_back(bolt_point)
		if s > 0 and s < segment_count and s % 4 == (edge_index + 1) % 4:
			var fork_len: float = minf(13.0, edge_len * 0.030) * (0.75 + envelope * 0.35)
			canvas.draw_line(
				bolt_point,
				bolt_point + normal * fork_len + tangent * fork_len * 0.35,
				Color(DRIVE_ACCENT_HOT.r, DRIVE_ACCENT_HOT.g, DRIVE_ACCENT_HOT.b, alpha * 0.34),
				1.25,
				true
			)
	canvas.draw_polyline(bolt_points, Color(DRIVE_DEEP_BLUE.r, DRIVE_DEEP_BLUE.g, DRIVE_DEEP_BLUE.b, alpha * 0.62), 3.6, true)
	canvas.draw_polyline(bolt_points, Color(DRIVE_WHITE.r, DRIVE_WHITE.g, DRIVE_WHITE.b, alpha * 0.78), 1.05, true)
	canvas.draw_line(from_point, to_point, Color(DRIVE_COLOR.r, DRIVE_COLOR.g, DRIVE_COLOR.b, alpha * 0.22), 1.1, true)


static func _draw_drive_panel_lightning_lashes(
	canvas: CanvasItem,
	points: PackedVector2Array,
	progress: float,
	alpha: float
) -> void:
	if points.size() < 3:
		return
	var time_sec: float = float(Time.get_ticks_msec()) / 1000.0
	var target: Vector2 = points[0].lerp(points[2], 0.36).lerp(points[1], 0.42)
	for lash_index in range(2):
		var start: Vector2 = points[0].lerp(points[1], 0.28 + float(lash_index) * 0.30)
		var direction: Vector2 = target - start
		var line_length: float = direction.length()
		if line_length <= 1.0:
			continue
		var normal := Vector2(-direction.y, direction.x) / line_length
		var lash_points := PackedVector2Array()
		for segment_index in range(6):
			var segment_t: float = float(segment_index) / 5.0
			var jitter: float = sin(time_sec * 16.0 + float(lash_index) * 3.7 + float(segment_index) * 2.9 + progress * TAU) * minf(8.0, line_length * 0.045) * sin(segment_t * PI)
			lash_points.append(start.lerp(target, segment_t) + normal * jitter)
		canvas.draw_polyline(lash_points, Color(DRIVE_VIOLET.r, DRIVE_VIOLET.g, DRIVE_VIOLET.b, alpha * 0.38), 2.8, true)
		canvas.draw_polyline(lash_points, Color(DRIVE_WHITE.r, DRIVE_WHITE.g, DRIVE_WHITE.b, alpha * 0.56), 0.9, true)


static func _draw_drive_backplate(
	canvas: CanvasItem,
	view_size: Vector2,
	progress: float,
	alpha: float,
	slide_px: float,
	texture_getter: Callable,
	material_getter: Callable,
	enraged: bool = false
) -> void:
	var texture: Texture2D = _get_texture(texture_getter, DRIVE_BACKPLATE_PATH)
	if texture == null:
		return
	var a: float = alpha * 0.9
	if a <= 0.01:
		return
	var size: float = view_size.y * DRIVE_BACKPLATE_SIZE_RATIO
	var center := Vector2(view_size.x * DRIVE_VFX_CENTER_X_RATIO + slide_px, view_size.y * DRIVE_BACKPLATE_CENTER_Y_RATIO)
	var rect := Rect2(center - Vector2(size, size) * 0.5, Vector2(size, size))
	_draw_drive_shaded_texture(canvas, texture, rect, a, 1.0 + 0.12 * sin(progress * TAU * 1.3), material_getter, enraged)


static func _draw_drive_arc(
	canvas: CanvasItem,
	view_size: Vector2,
	alpha: float,
	slide_px: float,
	texture_getter: Callable,
	material_getter: Callable,
	enraged: bool = false
) -> void:
	var texture: Texture2D = _get_texture(texture_getter, DRIVE_ARC_PATH)
	if texture == null:
		return
	var a: float = alpha * 0.82
	if a <= 0.01:
		return
	var size: float = view_size.y * DRIVE_ARC_SIZE_RATIO
	var center := Vector2(view_size.x * DRIVE_VFX_CENTER_X_RATIO + slide_px, view_size.y * DRIVE_ARC_CENTER_Y_RATIO)
	var angle: float = float(Time.get_ticks_msec()) / 1000.0 * DRIVE_ARC_SPIN_SPEED
	var h: float = size * 0.5
	var ca: float = cos(angle)
	var sa: float = sin(angle)
	var corners := [Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(-h, h)]
	var pts := PackedVector2Array()
	for c in corners:
		pts.push_back(center + Vector2(c.x * ca - c.y * sa, c.x * sa + c.y * ca))
	var uvs := PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	var mat: ShaderMaterial = _get_material(material_getter, enraged)
	if mat != null:
		mat.set_shader_parameter("elapsed", float(Time.get_ticks_msec()) / 1000.0)
		mat.set_shader_parameter("intensity", 1.0)
		var prev: Material = canvas.material
		canvas.material = mat
		canvas.draw_colored_polygon(pts, Color(1.0, 1.0, 1.0, a), uvs, texture)
		canvas.material = prev
	else:
		canvas.draw_colored_polygon(pts, Color(1.0, 1.0, 1.0, a), uvs, texture)


static func _draw_drive_shaded_texture(
	canvas: CanvasItem,
	texture: Texture2D,
	rect: Rect2,
	alpha: float,
	intensity: float,
	material_getter: Callable,
	enraged: bool = false
) -> void:
	var mat: ShaderMaterial = _get_material(material_getter, enraged)
	if mat == null:
		canvas.draw_texture_rect(texture, rect, false, Color(1.0, 1.0, 1.0, alpha))
		return
	mat.set_shader_parameter("elapsed", float(Time.get_ticks_msec()) / 1000.0)
	mat.set_shader_parameter("intensity", intensity)
	var prev: Material = canvas.material
	canvas.material = mat
	canvas.draw_texture_rect(texture, rect, false, Color(1.0, 1.0, 1.0, alpha))
	canvas.material = prev


static func _draw_drive_portrait(
	canvas: CanvasItem,
	view_size: Vector2,
	progress: float,
	alpha: float,
	slide_px: float,
	texture_getter: Callable
) -> void:
	var texture: Texture2D = _get_texture(texture_getter, DRIVE_CHARACTER_PATH)
	if texture == null:
		return
	var tex_size: Vector2 = texture.get_size()
	if tex_size.x <= 1.0 or tex_size.y <= 1.0:
		return
	var draw_h: float = view_size.y * DRIVE_PORTRAIT_HEIGHT_RATIO * drive_impact_punch(progress)
	var scale: float = draw_h / tex_size.y
	var draw_size := Vector2(tex_size.x * scale, draw_h)
	var char_center := Vector2(
		view_size.x * DRIVE_PORTRAIT_CENTER_X_RATIO + slide_px,
		view_size.y * DRIVE_PORTRAIT_CENTER_Y_RATIO + sin(progress * TAU * 1.5) * view_size.y * 0.006
	)
	var pos: Vector2 = char_center - DRIVE_PORTRAIT_CHAR_CENTER * draw_size
	canvas.draw_texture_rect(texture, Rect2(pos, draw_size), false, Color(1.0, 1.0, 1.0, alpha))


static func _draw_drive_title(
	canvas: CanvasItem,
	view_size: Vector2,
	progress: float,
	alpha: float,
	slide_px: float,
	title_getter: Callable,
	fit_title_font_size: Callable
) -> void:
	var reveal: float = clampf((progress - 0.14) / 0.12, 0.0, 1.0)
	var title_alpha: float = alpha * reveal
	if title_alpha <= 0.01:
		return
	var title_text: String = str(title_getter.call(SKILL_DRIVE, DRIVE_TITLE_TEXT))
	var size_px: int = int(fit_title_font_size.call(DRIVE_TITLE_FONT, title_text, max(12, int(view_size.y * 0.056)), view_size.x * 0.42))
	var text_dim: Vector2 = DRIVE_TITLE_FONT.get_string_size(title_text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px)
	var slide_in: float = lerpf(view_size.x * 0.05, 0.0, _ease_out_cubic(reveal))
	var base := Vector2(view_size.x * 0.04 + slide_px + slide_in, view_size.y * 0.385)
	var bar_rect := Rect2(
		base.x - view_size.x * 0.012,
		base.y + view_size.y * 0.012,
		text_dim.x + view_size.x * 0.024,
		maxf(3.0, view_size.y * 0.008)
	)
	canvas.draw_rect(bar_rect, Color(DRIVE_COLOR.r, DRIVE_COLOR.g, DRIVE_COLOR.b, title_alpha))
	canvas.draw_string(DRIVE_TITLE_FONT, base + Vector2(3, 3), title_text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, Color(0.0, 0.0, 0.0, 0.55 * title_alpha))
	canvas.draw_string(DRIVE_TITLE_FONT, base, title_text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, Color(1.0, 1.0, 1.0, title_alpha))


static func _draw_shield_kiting_symbol(
	canvas: CanvasItem,
	view_size: Vector2,
	progress: float,
	alpha: float,
	slide_px: float,
	texture_getter: Callable,
	shield_symbol_drawer: Callable
) -> void:
	if _draw_shield_kiting_character(canvas, view_size, progress, alpha, slide_px, texture_getter):
		return
	if not shield_symbol_drawer.is_valid():
		return
	var center := Vector2(
		view_size.x * SHIELD_KITING_SYMBOL_CENTER_X_RATIO + slide_px,
		view_size.y * SHIELD_KITING_SYMBOL_CENTER_Y_RATIO
	)
	shield_symbol_drawer.call(canvas, center, progress, alpha, view_size)


static func _draw_shield_kiting_character(
	canvas: CanvasItem,
	view_size: Vector2,
	progress: float,
	alpha: float,
	slide_px: float,
	texture_getter: Callable
) -> bool:
	var texture: Texture2D = _get_texture(texture_getter, SHIELD_KITING_CHARACTER_PATH)
	if texture == null:
		return false
	var tex_size: Vector2 = texture.get_size()
	if tex_size.x <= 1.0 or tex_size.y <= 1.0:
		return false
	var draw_h: float = view_size.y * SHIELD_KITING_CHARACTER_HEIGHT_RATIO * drive_impact_punch(progress)
	var scale: float = draw_h / tex_size.y
	var draw_size := Vector2(tex_size.x * scale, draw_h)
	var char_center := Vector2(
		view_size.x * SHIELD_KITING_CHARACTER_CENTER_X_RATIO + slide_px,
		view_size.y * SHIELD_KITING_CHARACTER_CENTER_Y_RATIO + sin(progress * TAU * 1.45) * view_size.y * 0.005
	)
	var pos: Vector2 = char_center - SHIELD_KITING_CHARACTER_ANCHOR * draw_size
	canvas.draw_texture_rect(texture, Rect2(pos, draw_size), false, Color(1.0, 1.0, 1.0, alpha))
	return true


static func _draw_shield_kiting_title(
	canvas: CanvasItem,
	view_size: Vector2,
	progress: float,
	alpha: float,
	slide_px: float,
	title_getter: Callable,
	fit_title_font_size: Callable
) -> void:
	var reveal: float = clampf((progress - 0.14) / 0.12, 0.0, 1.0)
	var title_alpha: float = alpha * reveal
	if title_alpha <= 0.01:
		return
	var title_text: String = str(title_getter.call(SKILL_SHIELD_KITING, SHIELD_KITING_TITLE_TEXT))
	var size_px: int = int(fit_title_font_size.call(DRIVE_TITLE_FONT, title_text, max(12, int(view_size.y * 0.052)), view_size.x * 0.46))
	var text_dim: Vector2 = DRIVE_TITLE_FONT.get_string_size(title_text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px)
	var slide_in: float = lerpf(view_size.x * 0.05, 0.0, _ease_out_cubic(reveal))
	var base := Vector2(view_size.x * 0.035 + slide_px + slide_in, view_size.y * 0.385)
	var bar_rect := Rect2(
		base.x - view_size.x * 0.010,
		base.y + view_size.y * 0.012,
		text_dim.x + view_size.x * 0.022,
		maxf(3.0, view_size.y * 0.008)
	)
	canvas.draw_rect(bar_rect, Color(DRIVE_COLOR.r, DRIVE_COLOR.g, DRIVE_COLOR.b, title_alpha))
	canvas.draw_string(DRIVE_TITLE_FONT, base + Vector2(3, 3), title_text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, Color(0.0, 0.0, 0.0, 0.55 * title_alpha))
	canvas.draw_string(DRIVE_TITLE_FONT, base, title_text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, Color(1.0, 1.0, 1.0, title_alpha))


static func _draw_magnum_grip_portrait(
	canvas: CanvasItem,
	view_size: Vector2,
	progress: float,
	alpha: float,
	slide_px: float,
	texture_getter: Callable
) -> void:
	var texture: Texture2D = _get_texture(texture_getter, MAGNUM_GRIP_CHARACTER_PATH)
	if texture == null:
		return
	var texture_size: Vector2 = texture.get_size()
	if texture_size.x <= 1.0 or texture_size.y <= 1.0:
		return
	var draw_h: float = view_size.y * MAGNUM_GRIP_PORTRAIT_HEIGHT_RATIO * drive_impact_punch(progress)
	var scale: float = draw_h / texture_size.y
	var draw_size := Vector2(texture_size.x * scale, draw_h)
	var character_center := Vector2(
		view_size.x * MAGNUM_GRIP_PORTRAIT_CENTER_X_RATIO + slide_px,
		view_size.y * MAGNUM_GRIP_PORTRAIT_CENTER_Y_RATIO + sin(progress * TAU * 1.35) * view_size.y * 0.004
	)
	var position: Vector2 = character_center - MAGNUM_GRIP_PORTRAIT_CHAR_CENTER * draw_size
	canvas.draw_texture_rect(texture, Rect2(position, draw_size), false, Color(1.0, 1.0, 1.0, alpha))


static func _draw_magnum_grip_title(
	canvas: CanvasItem,
	view_size: Vector2,
	progress: float,
	alpha: float,
	slide_px: float,
	title_getter: Callable,
	fit_title_font_size: Callable
) -> void:
	var reveal: float = clampf((progress - 0.14) / 0.12, 0.0, 1.0)
	var title_alpha: float = alpha * reveal
	if title_alpha <= 0.01:
		return
	var title_text: String = str(title_getter.call(SKILL_MAGNUM_GRIP, MAGNUM_GRIP_TITLE_TEXT))
	var size_px: int = int(fit_title_font_size.call(DRIVE_TITLE_FONT, title_text, max(12, int(view_size.y * 0.052)), view_size.x * 0.42))
	var text_dim: Vector2 = DRIVE_TITLE_FONT.get_string_size(title_text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px)
	var slide_in: float = lerpf(view_size.x * 0.05, 0.0, _ease_out_cubic(reveal))
	var base := Vector2(view_size.x * 0.035 + slide_px + slide_in, view_size.y * 0.385)
	var bar_rect := Rect2(base.x - view_size.x * 0.010, base.y + view_size.y * 0.012, text_dim.x + view_size.x * 0.022, maxf(3.0, view_size.y * 0.008))
	canvas.draw_rect(bar_rect, Color(MAGNUM_GRIP_COLOR.r, MAGNUM_GRIP_COLOR.g, MAGNUM_GRIP_COLOR.b, title_alpha))
	canvas.draw_string(DRIVE_TITLE_FONT, base + Vector2(3, 3), title_text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, Color(0.0, 0.0, 0.0, 0.55 * title_alpha))
	canvas.draw_string(DRIVE_TITLE_FONT, base, title_text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, Color(1.0, 1.0, 1.0, title_alpha))


static func _draw_hanryeongtan_portrait(
	canvas: CanvasItem,
	view_size: Vector2,
	progress: float,
	alpha: float,
	slide_px: float,
	texture_getter: Callable
) -> void:
	var texture: Texture2D = _get_texture(texture_getter, HANRYEONGTAN_CHARACTER_PATH)
	if texture == null:
		return
	var texture_size: Vector2 = texture.get_size()
	if texture_size.x <= 1.0 or texture_size.y <= 1.0:
		return
	var draw_h: float = view_size.y * HANRYEONGTAN_PORTRAIT_HEIGHT_RATIO * drive_impact_punch(progress)
	var scale: float = draw_h / texture_size.y
	var draw_size := Vector2(texture_size.x * scale, draw_h)
	var character_center := Vector2(
		view_size.x * HANRYEONGTAN_PORTRAIT_CENTER_X_RATIO + slide_px,
		view_size.y * HANRYEONGTAN_PORTRAIT_CENTER_Y_RATIO + sin(progress * TAU * 1.15) * view_size.y * 0.0035
	)
	var position: Vector2 = character_center - HANRYEONGTAN_PORTRAIT_CHAR_CENTER * draw_size
	canvas.draw_texture_rect(texture, Rect2(position, draw_size), false, Color(1.0, 1.0, 1.0, alpha))


static func _draw_hanryeongtan_title(
	canvas: CanvasItem,
	view_size: Vector2,
	progress: float,
	alpha: float,
	slide_px: float,
	title_getter: Callable,
	fit_title_font_size: Callable
) -> void:
	var reveal: float = clampf((progress - 0.11) / 0.11, 0.0, 1.0)
	var title_alpha: float = alpha * reveal
	if title_alpha <= 0.01:
		return
	var title_text: String = str(title_getter.call(SKILL_HANRYEONGTAN, HANRYEONGTAN_TITLE_TEXT))
	var size_px: int = int(fit_title_font_size.call(DRIVE_TITLE_FONT, title_text, max(12, int(view_size.y * 0.054)), view_size.x * 0.42))
	var text_dim: Vector2 = DRIVE_TITLE_FONT.get_string_size(title_text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px)
	var slide_in: float = lerpf(view_size.x * 0.05, 0.0, _ease_out_cubic(reveal))
	var base := Vector2(view_size.x * 0.035 + slide_px + slide_in, view_size.y * 0.385)
	var bar_rect := Rect2(
		base.x - view_size.x * 0.010,
		base.y + view_size.y * 0.012,
		text_dim.x + view_size.x * 0.022,
		maxf(3.0, view_size.y * 0.008)
	)
	canvas.draw_rect(bar_rect, Color(HANRYEONGTAN_BRONZE.r, HANRYEONGTAN_BRONZE.g, HANRYEONGTAN_BRONZE.b, title_alpha))
	canvas.draw_string(DRIVE_TITLE_FONT, base + Vector2(3, 3), title_text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, Color(0.0, 0.0, 0.0, 0.55 * title_alpha))
	canvas.draw_string(DRIVE_TITLE_FONT, base, title_text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, Color(0.92, 0.99, 1.0, title_alpha))


static func _draw_smasher_overdrive_portrait(
	canvas: CanvasItem,
	view_size: Vector2,
	progress: float,
	alpha: float,
	slide_px: float,
	texture_getter: Callable
) -> void:
	var texture := _get_texture(texture_getter, SMASHER_OVERDRIVE_CHARACTER_PATH)
	if texture == null:
		return
	var texture_size := texture.get_size()
	if texture_size.x <= 1.0 or texture_size.y <= 1.0:
		return
	var draw_h := view_size.y * SMASHER_OVERDRIVE_PORTRAIT_HEIGHT_RATIO * drive_impact_punch(progress)
	var scale := draw_h / texture_size.y
	var draw_size := Vector2(texture_size.x * scale, draw_h)
	var character_center := Vector2(
		view_size.x * SMASHER_OVERDRIVE_PORTRAIT_CENTER_X_RATIO + slide_px,
		view_size.y * SMASHER_OVERDRIVE_PORTRAIT_CENTER_Y_RATIO + sin(progress * TAU * 1.7) * view_size.y * 0.004
	)
	var position := character_center - SMASHER_OVERDRIVE_PORTRAIT_CHAR_CENTER * draw_size
	canvas.draw_texture_rect(texture, Rect2(position, draw_size), false, Color(1.0, 1.0, 1.0, alpha))


static func _draw_smasher_overdrive_title(
	canvas: CanvasItem,
	view_size: Vector2,
	progress: float,
	alpha: float,
	slide_px: float,
	title_getter: Callable,
	fit_title_font_size: Callable
) -> void:
	var reveal := clampf((progress - 0.12) / 0.11, 0.0, 1.0)
	var title_alpha := alpha * reveal
	if title_alpha <= 0.01:
		return
	var title_text := str(title_getter.call(SKILL_SMASHER_OVERDRIVE, SMASHER_OVERDRIVE_TITLE_TEXT))
	var size_px := int(fit_title_font_size.call(DRIVE_TITLE_FONT, title_text, max(12, int(view_size.y * 0.054)), view_size.x * 0.44))
	var text_dim := DRIVE_TITLE_FONT.get_string_size(title_text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px)
	var slide_in := lerpf(view_size.x * 0.05, 0.0, _ease_out_cubic(reveal))
	var base := Vector2(view_size.x * 0.035 + slide_px + slide_in, view_size.y * 0.385)
	var bar_rect := Rect2(
		base.x - view_size.x * 0.010,
		base.y + view_size.y * 0.012,
		text_dim.x + view_size.x * 0.022,
		maxf(3.0, view_size.y * 0.008)
	)
	canvas.draw_rect(bar_rect, Color(SMASHER_OVERDRIVE_GOLD.r, SMASHER_OVERDRIVE_GOLD.g, SMASHER_OVERDRIVE_GOLD.b, title_alpha))
	canvas.draw_string(DRIVE_TITLE_FONT, base + Vector2(3, 3), title_text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, Color(0.0, 0.0, 0.0, 0.55 * title_alpha))
	canvas.draw_string(DRIVE_TITLE_FONT, base, title_text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, Color(1.0, 1.0, 1.0, title_alpha))


static func _get_texture(texture_getter: Callable, path: String) -> Texture2D:
	if not texture_getter.is_valid():
		return null
	var value: Variant = texture_getter.call(path)
	if value is Texture2D:
		return value
	return null


static func _get_material(material_getter: Callable, enraged: bool) -> ShaderMaterial:
	if not material_getter.is_valid():
		return null
	var value: Variant = material_getter.call(enraged)
	if value is ShaderMaterial:
		return value
	return null


static func _ease_out_cubic(t: float) -> float:
	var c: float = clampf(t, 0.0, 1.0)
	return 1.0 - pow(1.0 - c, 3.0)


static func _ease_in_out(t: float) -> float:
	var c: float = clampf(t, 0.0, 1.0)
	return c * c * (3.0 - 2.0 * c)
