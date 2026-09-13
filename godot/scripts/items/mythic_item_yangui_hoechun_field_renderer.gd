extends RefCounted

const BattleRenderQuality := preload("res://scripts/core/battle_render_quality.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")

const CORE_LENGTH_PX := 276.0
const CRESCENT_COUNT := 3
const CRESCENT_SEGMENTS := 10
const APPROVED_WAVE_SHEET_PATH := (
	"res://assets/sprites/effects/yangui_hoechun_wave_right_facing_imagegen_v1.png"
)
const APPROVED_WAVE_SHEET_MANIFEST_PATH := (
	"res://assets/sprites/effects/"
	+ "yangui_hoechun_wave_right_facing_imagegen_v1_manifest.json"
)
const APPROVED_WAVE_SHEET_ENABLED := true
const APPROVED_WAVE_SHEET_SIZE := Vector2i(2364, 788)
const WAVE_SHEET_SOURCE_FACING := "right"
const WAVE_SHEET_LEFT_SIDE_MIRRORED := true
const WAVE_SHEET_COLUMNS := 1
const WAVE_SHEET_ROWS := 1
const WAVE_SHEET_FRAME_COUNT := 1
const WAVE_SHEET_SOURCE_RECT := Rect2(0.0, 0.0, 2364.0, 788.0)
const WAVE_SHEET_ALPHA_CONTENT_RECT := Rect2(183.0, 129.0, 1996.0, 534.0)
# The visible right tip ends at source x=2178 inclusive; the half-open anchor
# at x=2179 keeps that authored tip on the authoritative gameplay front while
# retaining the approved source's transparent padding and exact 3:1 aspect.
const WAVE_SHEET_FRONT_ANCHOR_UV := Vector2(2179.0 / 2364.0, 0.5)
const WAVE_SHEET_REFERENCE_HALF_HEIGHT := 92.0
const WAVE_SHEET_DRAW_LENGTH_PX := 320.0
# 발사 원점에서 크롭된 꼬리를 단면으로 두지 않고 이 길이만큼 알파 0→1 로
# 페더링한다(사용자 지적 2026-09-13 "단면이 잘려 보인다"). 몸통이 원점을 다
# 빠져나온 뒤(크롭 위치가 투명 여백)에는 적용하지 않는다.
const TAIL_FEATHER_LENGTH_PX := 72.0
const FALLBACK_MAX_BACK_LENGTH_PX := 340.0

const ROCK_SHADOW := Color("#5a4326")
const ROCK_DEEP := Color("#7b5a25")
const ROCK_GOLD := Color("#c9a227")
const ROCK_LIGHT := Color("#f2d98a")
const CRESCENT_CYAN := Color("#bfe9f0")
const CRESCENT_WHITE := Color("#ffffff")

var _rock_shadow_shape: PackedVector2Array = PackedVector2Array([
	Vector2(3.0, -1.0), Vector2(54.0, -15.0), Vector2(138.0, -42.0),
	Vector2(228.0, -61.0), Vector2(CORE_LENGTH_PX + 10.0, -47.0),
	Vector2(CORE_LENGTH_PX + 18.0, 8.0), Vector2(222.0, 25.0),
	Vector2(124.0, 27.0), Vector2(42.0, 14.0),
])
var _rock_body_shape: PackedVector2Array = PackedVector2Array([
	Vector2(0.0, -2.0), Vector2(62.0, -19.0), Vector2(144.0, -48.0),
	Vector2(222.0, -54.0), Vector2(CORE_LENGTH_PX, -35.0),
	Vector2(CORE_LENGTH_PX - 8.0, 2.0), Vector2(211.0, 17.0),
	Vector2(118.0, 20.0), Vector2(36.0, 10.0),
])
var _rock_stratum_a: PackedVector2Array = PackedVector2Array([
	Vector2(25.0, -4.0), Vector2(91.0, -23.0), Vector2(117.0, -16.0), Vector2(55.0, 1.0),
])
var _rock_stratum_b: PackedVector2Array = PackedVector2Array([
	Vector2(104.0, -29.0), Vector2(170.0, -48.0), Vector2(198.0, -40.0), Vector2(136.0, -19.0),
])
var _rock_stratum_c: PackedVector2Array = PackedVector2Array([
	Vector2(181.0, -48.0), Vector2(242.0, -48.0), Vector2(267.0, -31.0), Vector2(209.0, -25.0),
])
var _wave_sheet_texture: Texture2D = null
var _wave_sheet_columns := WAVE_SHEET_COLUMNS
var _wave_sheet_rows := WAVE_SHEET_ROWS
var _wave_sheet_frame_count := WAVE_SHEET_FRAME_COUNT
var _wave_sheet_test_override := false
var _prewarm_attempted := false
var _last_lod_reason := "normal"
var _last_draw_routes: Array[String] = []
var _last_sheet_mirror_by_side := {}
var _last_origin_guard_by_side := {}
var _last_tail_feather_by_side := {}
var _last_wall_wriggle_by_side := {}


func _init() -> void:
	prewarm_assets()


func prewarm_assets() -> void:
	if _prewarm_attempted:
		return
	_prewarm_attempted = true
	_wave_sheet_texture = null
	if (
		not APPROVED_WAVE_SHEET_ENABLED
		or OS.get_environment("FEEDBACK13_V6_BITMAP_ROUTE_REVERSE") == "1"
	):
		return
	_wave_sheet_texture = ProjectResourceLoader.load_imported_texture(
		APPROVED_WAVE_SHEET_PATH,
		"Approved Yangui Hoechun golden qi wave missing: %s",
		"Approved Yangui Hoechun golden qi wave failed to load: %s"
	)
	if (
		_wave_sheet_texture != null
		and Vector2i(_wave_sheet_texture.get_size()) != APPROVED_WAVE_SHEET_SIZE
	):
		_wave_sheet_texture = null


func set_wave_sheet_for_test(
	texture: Texture2D,
	columns: int = 1,
	rows: int = 1,
	frame_count: int = 1
) -> void:
	_wave_sheet_texture = texture
	_wave_sheet_columns = maxi(1, columns)
	_wave_sheet_rows = maxi(1, rows)
	_wave_sheet_frame_count = clampi(
		frame_count,
		1,
		_wave_sheet_columns * _wave_sheet_rows
	)
	_wave_sheet_test_override = texture != null


func get_pipeline_status() -> Dictionary:
	var sheet_size := Vector2.ZERO
	if _wave_sheet_texture != null:
		sheet_size = _wave_sheet_texture.get_size()
	return {
		"prewarm_attempted": _prewarm_attempted,
		"approved_bitmap_promoted": _is_approved_wave_sheet_ready(),
		"approved_sheet_path": APPROVED_WAVE_SHEET_PATH,
		"approved_manifest_path": APPROVED_WAVE_SHEET_MANIFEST_PATH,
		"approved_sheet_enabled": APPROVED_WAVE_SHEET_ENABLED,
		"approved_sheet_size": APPROVED_WAVE_SHEET_SIZE,
		"sheet_ready": _is_wave_sheet_ready(),
		"sheet_size": sheet_size,
		"sheet_grid": Vector2i(_wave_sheet_columns, _wave_sheet_rows),
		"sheet_frame_count": _wave_sheet_frame_count,
		"source_rect": WAVE_SHEET_SOURCE_RECT,
		"alpha_content_rect": WAVE_SHEET_ALPHA_CONTENT_RECT,
		"front_anchor_uv": WAVE_SHEET_FRONT_ANCHOR_UV,
		"reference_half_height": WAVE_SHEET_REFERENCE_HALF_HEIGHT,
		"reference_draw_length": WAVE_SHEET_DRAW_LENGTH_PX,
		"placement": "aspect_fit_full_3_to_1_source_no_nonuniform_stretch",
		"source_facing": WAVE_SHEET_SOURCE_FACING,
		"left_side_mirrored": WAVE_SHEET_LEFT_SIDE_MIRRORED,
		"load_route": "ProjectResourceLoader.load_imported_texture",
		"bitmap_route_reverse": (
			OS.get_environment("FEEDBACK13_V6_BITMAP_ROUTE_REVERSE") == "1"
		),
		"test_sheet_override": _wave_sheet_test_override,
		"lod_reason": _last_lod_reason,
		"draw_routes": _last_draw_routes.duplicate(),
		"sheet_mirror_by_side": _last_sheet_mirror_by_side.duplicate(true),
		"origin_guard_by_side": _last_origin_guard_by_side.duplicate(true),
		"origin_guard": "crop_back_extent_at_emission_origin",
		"tail_feather_length": TAIL_FEATHER_LENGTH_PX,
		"tail_feather_by_side": _last_tail_feather_by_side.duplicate(true),
		"wall_wriggle_by_side": _last_wall_wriggle_by_side.duplicate(true),
		"wall_wriggle": "squash_tip_toward_fixed_inner_edge_plus_vertical_bulge",
		"draw_primitive": "two_textured_quads_feather_plus_solid",
		"fallback": (
			"filled_procedural_resource_load_fallback"
			if not _is_wave_sheet_ready()
			else "none"
		),
	}


func draw_effect(canvas: CanvasItem, shake_offset: Vector2, context: Dictionary) -> void:
	_last_lod_reason = _resolve_lod_reason()
	_last_draw_routes.clear()
	_last_sheet_mirror_by_side.clear()
	_last_origin_guard_by_side.clear()
	_last_tail_feather_by_side.clear()
	_last_wall_wriggle_by_side.clear()
	if canvas == null or not bool(context.get("visible", false)):
		return
	var wave_contexts: Array = context.get("waves", [])
	if wave_contexts.is_empty() and bool(context.get("wave_active", false)):
		wave_contexts = [context]
	for wave_value in wave_contexts:
		if not (wave_value is Dictionary):
			continue
		var wave: Dictionary = wave_value
		_draw_wave(canvas, shake_offset, wave)


func _draw_wave(canvas: CanvasItem, shake_offset: Vector2, wave: Dictionary) -> void:
	var origin: Vector2 = _as_vector2(wave.get("origin", Vector2.ZERO)) + shake_offset
	var phase := float(wave.get("phase", 0.0))
	var half_height := maxf(1.0, float(wave.get("half_height", 92.0)))
	var left_alpha := clampf(float(wave.get("left_alpha", wave.get("alpha", 0.0))), 0.0, 1.0)
	var right_alpha := clampf(float(wave.get("right_alpha", wave.get("alpha", 0.0))), 0.0, 1.0)
	if left_alpha > 0.001:
		_draw_wedge(
			canvas,
			Vector2(float(wave.get("left_front_x", origin.x)) + shake_offset.x, origin.y),
			-1,
			float(wave.get("left_origin_x", origin.x - shake_offset.x)) + shake_offset.x,
			half_height,
			phase,
			left_alpha,
			Vector2(float(wave.get("left_wriggle_recoil", 0.0)), float(wave.get("left_wriggle_bulge", 0.0)))
		)
	if right_alpha > 0.001:
		_draw_wedge(
			canvas,
			Vector2(float(wave.get("right_front_x", origin.x)) + shake_offset.x, origin.y),
			1,
			float(wave.get("right_origin_x", origin.x - shake_offset.x)) + shake_offset.x,
			half_height,
			phase,
			right_alpha,
			Vector2(float(wave.get("right_wriggle_recoil", 0.0)), float(wave.get("right_wriggle_bulge", 0.0)))
		)
	_draw_activation_breath(canvas, origin, float(wave.get("age_sec", 1.0)), maxf(left_alpha, right_alpha), phase)
	var hit_ratio := clampf(float(wave.get("hit_flash_ratio", 0.0)), 0.0, 1.0)
	if hit_ratio > 0.001:
		_draw_hit_flash(
			canvas,
			_as_vector2(wave.get("hit_position", origin)) + shake_offset,
			hit_ratio,
			phase
		)


func _draw_wedge(
	canvas: CanvasItem,
	front: Vector2,
	side: int,
	origin_x: float,
	half_height: float,
	phase: float,
	alpha: float,
	wriggle: Vector2 = Vector2.ZERO
) -> void:
	var baseline_y := front.y - half_height * 0.20
	var reduced_lod := _last_lod_reason != "normal"
	var back_distance := maxf(0.0, float(side) * (front.x - origin_x))
	if _is_wave_sheet_ready():
		_draw_wave_sheet(canvas, front, side, back_distance, half_height, phase, alpha, wriggle)
		_record_draw_route(
			"sheet_test_override"
			if _wave_sheet_test_override
			else "approved_right_facing_bitmap"
		)
		_last_sheet_mirror_by_side["left" if side < 0 else "right"] = side < 0
		return
	_record_draw_route("filled_procedural_resource_load_fallback")
	_draw_dust_tail(
		canvas,
		front.x,
		baseline_y,
		side,
		half_height,
		phase,
		alpha,
		reduced_lod,
		minf(1.0, back_distance / FALLBACK_MAX_BACK_LENGTH_PX)
	)
	var fallback_back_scale := minf(1.0, back_distance / FALLBACK_MAX_BACK_LENGTH_PX)

	canvas.draw_colored_polygon(
		_transform_polygon(
			_rock_shadow_shape,
			front.x,
			baseline_y,
			side,
			half_height / 92.0,
			fallback_back_scale
		),
		_alpha(ROCK_SHADOW, alpha * 0.72)
	)
	canvas.draw_colored_polygon(
		_transform_polygon(
			_rock_body_shape,
			front.x,
			baseline_y,
			side,
			half_height / 92.0,
			fallback_back_scale
		),
		_alpha(ROCK_GOLD, alpha * 0.86)
	)

	_draw_rock_strata(
		canvas,
		front.x,
		baseline_y,
		side,
		half_height,
		phase,
		alpha,
		fallback_back_scale
	)
	for crescent_index in range(CRESCENT_COUNT):
		_draw_crescent(
			canvas,
			front.x,
			baseline_y,
			side,
			half_height,
			phase,
			alpha,
			crescent_index,
			fallback_back_scale
		)


func _draw_wave_sheet(
	canvas: CanvasItem,
	front: Vector2,
	side: int,
	max_back_distance: float,
	half_height: float,
	phase: float,
	alpha: float,
	wriggle: Vector2 = Vector2.ZERO
) -> void:
	var texture_size := _wave_sheet_texture.get_size()
	var frame_size := Vector2(
		texture_size.x / float(_wave_sheet_columns),
		texture_size.y / float(_wave_sheet_rows)
	)
	if frame_size.x <= 0.0 or frame_size.y <= 0.0:
		return
	var frame_index := clampi(
		int(floor(fposmod(phase, TAU) / TAU * float(_wave_sheet_frame_count))),
		0,
		_wave_sheet_frame_count - 1
	)
	var frame_column := frame_index % _wave_sheet_columns
	var frame_row: int = frame_index / _wave_sheet_columns
	var frame_rect := Rect2(
		Vector2(float(frame_column), float(frame_row)) * frame_size,
		frame_size
	)
	var source_rect := frame_rect
	if not _wave_sheet_test_override:
		source_rect = Rect2(
			frame_rect.position + WAVE_SHEET_SOURCE_RECT.position,
			WAVE_SHEET_SOURCE_RECT.size
		)
	var geometry_scale := maxf(0.001, half_height / WAVE_SHEET_REFERENCE_HALF_HEIGHT)
	var draw_length := WAVE_SHEET_DRAW_LENGTH_PX * geometry_scale
	var draw_height := draw_length * source_rect.size.y / source_rect.size.x
	var baseline_y := front.y - half_height * 0.20
	var draw_y := baseline_y - draw_height * WAVE_SHEET_FRONT_ANCHOR_UV.y
	var horizontal_anchor := (
		0.5
		if _wave_sheet_test_override
		else WAVE_SHEET_FRONT_ANCHOR_UV.x
	)
	var source_start_ratio := maxf(
		0.0,
		horizontal_anchor - maxf(0.0, max_back_distance) / draw_length
	)
	var clipped_draw_length := draw_length * (1.0 - source_start_ratio)
	var allowed_back_length := draw_length * (horizontal_anchor - source_start_ratio)
	if clipped_draw_length <= 0.001:
		return
	# 방향은 부호 하나로 통일한다: right=+1 은 x 증가, left=-1 은 x 감소(미러).
	# 텍스처 쿼드를 직접 점으로 놓으므로 음수 폭 rect 의 위치 함정이 없다.
	var direction := float(side)
	var inner_x := front.x - direction * allowed_back_length
	# 벽 꿈틀: 원점 쪽 끝(inner_x)은 고정하고 팁을 recoil 만큼 벽에서 물러나게
	# 가로로 누르며, 접촉 순간엔 baseline 기준으로 세로로 부푼다. 게임플레이
	# 전선(front)은 벽에 그대로라 판정은 흔들리지 않는다.
	var recoil := maxf(0.0, wriggle.x)
	var squash := 1.0
	if recoil > 0.0 and clipped_draw_length > 1.0:
		squash = clampf((clipped_draw_length - recoil) / clipped_draw_length, 0.5, 1.0)
	var span := clipped_draw_length * squash
	var outer_x := inner_x + direction * span
	var bulge := 1.0 + maxf(0.0, wriggle.y)
	var top_y := baseline_y - (baseline_y - draw_y) * bulge
	var bottom_y := baseline_y + (draw_y + draw_height - baseline_y) * bulge
	# UV 는 텍스처 전체 기준 0..1 로 정규화한다 (GRT-033).
	var u_start := (source_rect.position.x + source_rect.size.x * source_start_ratio) / texture_size.x
	var u_end := (source_rect.position.x + source_rect.size.x) / texture_size.x
	var v_top := source_rect.position.y / texture_size.y
	var v_bottom := (source_rect.position.y + source_rect.size.y) / texture_size.y
	# 원점 크롭이 실제 알파 몸통 안에 떨어질 때만 꼬리를 페더링한다. 몸통이
	# 다 빠져나와 크롭 위치가 투명 여백이면 단면이 없으므로 그대로 그린다.
	var content_start_ratio := (
		0.0
		if _wave_sheet_test_override
		else WAVE_SHEET_ALPHA_CONTENT_RECT.position.x / WAVE_SHEET_SOURCE_RECT.size.x
	)
	# 페더는 팁 뒤 몸통(allowed_back_length)에만 건다. 팁은 항상 알파 1 로
	# 또렷하고, 원점 쪽 꼬리만 0 으로 스며든다. 발사 직후처럼 몸통이 72px
	# 보다 짧으면 보이는 몸통 전체가 램프가 된다.
	var feather_length := 0.0
	if source_start_ratio > content_start_ratio + 0.0005:
		feather_length = minf(TAIL_FEATHER_LENGTH_PX * geometry_scale, maxf(0.0, allowed_back_length * squash))
	var solid := Color(1.0, 1.0, 1.0, alpha)
	var clear := Color(1.0, 1.0, 1.0, 0.0)
	var solid_start_x := inner_x
	var solid_start_u := u_start
	if feather_length > 0.0:
		var feather_t := feather_length / span
		solid_start_x = inner_x + direction * feather_length
		solid_start_u = lerpf(u_start, u_end, feather_t)
		canvas.draw_primitive(
			PackedVector2Array([
				Vector2(inner_x, top_y),
				Vector2(solid_start_x, top_y),
				Vector2(solid_start_x, bottom_y),
				Vector2(inner_x, bottom_y),
			]),
			PackedColorArray([clear, solid, solid, clear]),
			PackedVector2Array([
				Vector2(u_start, v_top),
				Vector2(solid_start_u, v_top),
				Vector2(solid_start_u, v_bottom),
				Vector2(u_start, v_bottom),
			]),
			_wave_sheet_texture
		)
	if absf(outer_x - solid_start_x) > 0.001:
		canvas.draw_primitive(
			PackedVector2Array([
				Vector2(solid_start_x, top_y),
				Vector2(outer_x, top_y),
				Vector2(outer_x, bottom_y),
				Vector2(solid_start_x, bottom_y),
			]),
			PackedColorArray([solid, solid, solid, solid]),
			PackedVector2Array([
				Vector2(solid_start_u, v_top),
				Vector2(u_end, v_top),
				Vector2(u_end, v_bottom),
				Vector2(solid_start_u, v_bottom),
			]),
			_wave_sheet_texture
		)
	var origin_x := front.x - direction * maxf(0.0, max_back_distance)
	var side_key := "left" if side < 0 else "right"
	_last_origin_guard_by_side[side_key] = {
		"front_x": front.x,
		"origin_x": origin_x,
		"inner_x": inner_x,
		"outer_x": outer_x,
		"back_length": allowed_back_length,
		"preserved": (
			inner_x <= origin_x + 0.001
			if side < 0
			else inner_x >= origin_x - 0.001
		),
	}
	_last_tail_feather_by_side[side_key] = {
		"cropped_in_body": feather_length > 0.0,
		"feather_length": feather_length,
		"inner_edge_alpha": 0.0 if feather_length > 0.0 else alpha,
	}
	_last_wall_wriggle_by_side[side_key] = {
		"recoil": recoil,
		"squash": squash,
		"bulge": bulge - 1.0,
		"drawn_tip_x": inner_x + direction * allowed_back_length * squash,
		"top_y": top_y,
		"bottom_y": bottom_y,
	}


func _draw_rock_strata(
	canvas: CanvasItem,
	front_x: float,
	baseline_y: float,
	side: int,
	half_height: float,
	phase: float,
	alpha: float,
	back_scale: float
) -> void:
	var height_scale := half_height / 92.0
	var pulse := sin(phase * 0.55) * 2.0
	_draw_stratum(canvas, _rock_stratum_a, ROCK_LIGHT, 0.68, front_x, baseline_y, side, height_scale, pulse, alpha, back_scale)
	_draw_stratum(canvas, _rock_stratum_b, ROCK_LIGHT, 0.56, front_x, baseline_y, side, height_scale, pulse, alpha, back_scale)
	_draw_stratum(canvas, _rock_stratum_c, ROCK_DEEP, 0.52, front_x, baseline_y, side, height_scale, pulse, alpha, back_scale)


func _draw_stratum(
	canvas: CanvasItem,
	points: PackedVector2Array,
	color: Color,
	color_alpha: float,
	front_x: float,
	baseline_y: float,
	side: int,
	height_scale: float,
	pulse: float,
	alpha: float,
	back_scale: float
) -> void:
	var transformed := PackedVector2Array()
	transformed.resize(points.size())
	for point_index in range(points.size()):
		var point := points[point_index]
		transformed[point_index] = Vector2(
			front_x - float(side) * point.x * back_scale,
			baseline_y + (point.y + pulse * float(point_index % 2)) * height_scale
		)
	canvas.draw_colored_polygon(transformed, _alpha(color, alpha * color_alpha))


func _draw_crescent(
	canvas: CanvasItem,
	front_x: float,
	baseline_y: float,
	side: int,
	half_height: float,
	phase: float,
	alpha: float,
	index: int,
	back_scale: float
) -> void:
	var centers := [213.0, 132.0, 55.0]
	var heights := [55.0, 43.0, 30.0]
	var bulges := [34.0, 28.0, 22.0]
	var thicknesses := [13.0, 11.0, 9.0]
	var center_back := float(centers[index])
	var height := float(heights[index]) * half_height / 92.0
	var bulge := float(bulges[index])
	var thickness := float(thicknesses[index]) * half_height / 92.0
	var ripple := sin(phase + float(index) * 0.9) * 1.6
	var glow_points := _build_crescent_ribbon(
		front_x,
		baseline_y,
		side,
		center_back,
		height + 3.0,
		bulge + ripple + 4.0,
		thickness + 5.0,
		back_scale
	)
	canvas.draw_colored_polygon(glow_points, _alpha(CRESCENT_CYAN, alpha * 0.28))
	var cyan_points := _build_crescent_ribbon(
		front_x,
		baseline_y,
		side,
		center_back,
		height,
		bulge + ripple,
		thickness,
		back_scale
	)
	canvas.draw_colored_polygon(cyan_points, _alpha(CRESCENT_CYAN, alpha * 0.96))
	var core_points := _build_crescent_ribbon(
		front_x,
		baseline_y,
		side,
		center_back + 1.5,
		height * 0.88,
		bulge + ripple - 1.2,
		maxf(2.6, thickness * 0.34),
		back_scale
	)
	canvas.draw_colored_polygon(core_points, _alpha(CRESCENT_WHITE, alpha * 0.72))


func _build_crescent_ribbon(
	front_x: float,
	baseline_y: float,
	side: int,
	center_back: float,
	height: float,
	bulge: float,
	thickness: float,
	back_scale: float
) -> PackedVector2Array:
	var points := PackedVector2Array()
	for segment in range(CRESCENT_SEGMENTS + 1):
		var ratio := float(segment) / float(CRESCENT_SEGMENTS)
		var arc_ratio := sin(ratio * PI)
		var back := center_back - bulge * arc_ratio
		var vertical := lerpf(-height, height, ratio) - 6.0
		points.append(Vector2(front_x - float(side) * back * back_scale, baseline_y + vertical))
	for segment in range(CRESCENT_SEGMENTS, -1, -1):
		var ratio := float(segment) / float(CRESCENT_SEGMENTS)
		var arc_ratio := sin(ratio * PI)
		var back := center_back - maxf(0.0, bulge - thickness) * arc_ratio
		var vertical := lerpf(-height, height, ratio) - 6.0
		points.append(Vector2(front_x - float(side) * back * back_scale, baseline_y + vertical))
	return points


func _draw_dust_tail(
	canvas: CanvasItem,
	front_x: float,
	baseline_y: float,
	side: int,
	half_height: float,
	phase: float,
	alpha: float,
	reduced_lod: bool,
	back_scale: float
) -> void:
	var height_scale := half_height / 92.0
	var dust_count := 2 if reduced_lod else 4
	var shard_count := 0 if reduced_lod else 2
	for dust_index in range(dust_count):
		var back := CORE_LENGTH_PX + 12.0 + float(dust_index) * 17.0
		var y := baseline_y - 2.0 - float(dust_index % 3) * 8.0 * height_scale + sin(phase + float(dust_index)) * 2.0
		var position := Vector2(front_x - float(side) * back * back_scale, y)
		var radius := (10.0 - float(dust_index) * 1.25) * height_scale
		canvas.draw_circle(position, radius, _alpha(ROCK_GOLD, alpha * (0.15 - float(dust_index) * 0.022)))
	for shard_index in range(shard_count):
		var back := CORE_LENGTH_PX + 22.0 + float(shard_index) * 31.0
		var center := Vector2(
			front_x - float(side) * back * back_scale,
			baseline_y - 24.0 - float(shard_index % 2) * 13.0 + sin(phase * 0.7 + float(shard_index)) * 3.0
		)
		var shard := PackedVector2Array([
			center + Vector2(float(side) * 8.0, -3.0),
			center + Vector2(-float(side) * 5.0, -6.0),
			center + Vector2(-float(side) * 9.0, 5.0),
		])
		canvas.draw_colored_polygon(shard, _alpha(ROCK_LIGHT, alpha * 0.26))


func _draw_activation_breath(
	canvas: CanvasItem,
	origin: Vector2,
	age_sec: float,
	alpha: float,
	phase: float
) -> void:
	var ratio := clampf(1.0 - age_sec / 0.24, 0.0, 1.0)
	if ratio <= 0.001 or alpha <= 0.001:
		return
	for shard_index in range(6):
		var angle := phase * 0.18 + TAU * float(shard_index) / 6.0
		var direction := Vector2.from_angle(angle)
		var tangent := direction.orthogonal()
		var inner := origin + direction * 16.0
		var outer := origin + direction * lerpf(38.0, 82.0, 1.0 - ratio)
		canvas.draw_colored_polygon(PackedVector2Array([
			inner - tangent * 5.0,
			outer,
			inner + tangent * 5.0,
		]), _alpha(ROCK_LIGHT, alpha * ratio * 0.34))
	canvas.draw_circle(origin, 16.0 + (1.0 - ratio) * 17.0, _alpha(CRESCENT_WHITE, alpha * ratio * 0.20))


func _draw_hit_flash(canvas: CanvasItem, position: Vector2, ratio: float, phase: float) -> void:
	var expand := 1.0 - ratio
	canvas.draw_circle(position, 13.0 + expand * 24.0, _alpha(ROCK_GOLD, ratio * 0.22))
	canvas.draw_circle(position, 7.0 + expand * 10.0, _alpha(CRESCENT_WHITE, ratio * 0.78))
	for ray_index in range(8):
		var angle := phase + TAU * float(ray_index) / 8.0
		var direction := Vector2.from_angle(angle)
		var tangent := direction.orthogonal()
		var inner := position + direction * (10.0 + expand * 5.0)
		var outer := position + direction * (24.0 + expand * 25.0)
		canvas.draw_colored_polygon(PackedVector2Array([
			inner - tangent * 2.2,
			outer,
			inner + tangent * 2.2,
		]), _alpha(CRESCENT_WHITE, ratio * 0.74))


func _transform_polygon(
	points: PackedVector2Array,
	front_x: float,
	baseline_y: float,
	side: int,
	height_scale: float,
	back_scale: float
) -> PackedVector2Array:
	var transformed := PackedVector2Array()
	transformed.resize(points.size())
	for point_index in range(points.size()):
		var point := points[point_index]
		transformed[point_index] = Vector2(
			front_x - float(side) * point.x * back_scale,
			baseline_y + point.y * height_scale
		)
	return transformed


func _alpha(color: Color, alpha: float) -> Color:
	return Color(color.r, color.g, color.b, clampf(alpha, 0.0, 1.0))


func _is_wave_sheet_ready() -> bool:
	if _wave_sheet_test_override:
		return _wave_sheet_texture != null
	return _is_approved_wave_sheet_ready()


func _is_approved_wave_sheet_ready() -> bool:
	return (
		APPROVED_WAVE_SHEET_ENABLED
		and not _wave_sheet_test_override
		and _wave_sheet_texture != null
		and Vector2i(_wave_sheet_texture.get_size()) == APPROVED_WAVE_SHEET_SIZE
	)


func _record_draw_route(route: String) -> void:
	if not _last_draw_routes.has(route):
		_last_draw_routes.append(route)


func _resolve_lod_reason() -> String:
	if BattleRenderQuality.is_fps_cap_lod_active():
		return "fps_cap"
	if BattleRenderQuality.is_high_refresh_lod_active():
		return "high_refresh"
	return "normal"


func _as_vector2(value: Variant) -> Vector2:
	if value is Vector2:
		return value
	return Vector2.ZERO
