extends RefCounted

# 세린 월영참/혈영참 검기 드로어. BF-FX-1(2026-09-20): 검기 본체는 부채꼴 실루엣과 꼬리 휨을
# 그대로 두고, 프리웜에서 구운 극좌표 조각(viper_blade_fan_texture_cache)을 원래 호의 삼각형 팬
# 위에 UV 로 펼친다(draw_primitive, GRT-066). 붓결 오버레이는 u 스크롤로 흐르고, 잔광은 draw_line
# 대신 띠 조각 쿼드, 불티는 점 조각 블릿이다. 조각이 아직 없으면(프리웜 전) 이전 평면 폴리곤
# 경로로 내려간다(GRT-003: 드로우에서 굽지 않는다).

const Pieces := preload("res://scripts/characters/viper_blade_fan_texture_cache.gd")
const ImpactFlareTextureCache := preload("res://scripts/effects/impact_flare_texture_cache.gd")

const FAN_ARC_START := PI * 1.15
const FAN_ARC_SPAN := PI * 0.70
const FAN_SEGMENTS := 16
const GHOST_SEGMENTS := 8
# 잔상 스미어: 트레일 머리 바로 뒤 GHOST_COUNT 점마다 점점 옅고 납작한 팬을 이어 그려 연속 잔상을 만든다.
const GHOST_COUNT := 3
const GHOST_BASE_ALPHA := 0.34
# 잔상 테는 정점 알파로 절반쯤 눌러 속도선처럼 또렷하되 본체 날보다 약하게 둔다(타격감 조정 2026-09-20).
const GHOST_RIM_ALPHA_SCALE := 0.45
# 잔광 띠는 머리 바로 뒤 몇 점만(긴 줄기 금지: 우산대처럼 읽힌다).
const WAKE_SEGMENTS := 8
# 붓결 오버레이 u 스크롤(1/msec). 조각은 두 주기를 이어 구웠으므로 오프셋은 [0, 0.5) 안에서만 돈다.
const STREAK_SCROLL_PER_MSEC := 0.00026

const AIR_WAKE_TINT := Color(0.64, 0.44, 0.97, 1.0)
const DARK_WAKE_TINT := Color(0.96, 0.24, 0.18, 1.0)
const AIR_CORE_TINT := Color(0.74, 0.52, 1.0, 1.0)
const DARK_CORE_TINT := Color(1.0, 0.36, 0.28, 1.0)
const AIR_SPARK_TINT := Color(0.92, 0.80, 1.0, 1.0)
const DARK_SPARK_TINT := Color(1.0, 0.56, 0.40, 1.0)

# 드로우 경로 무할당: 삼각형/쿼드 정점·색·UV 와 호 점 버퍼를 재사용한다.
var _tri_points := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _tri_colors := PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE])
var _tri_uvs := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _quad_points := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _quad_colors := PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
var _quad_uvs := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _arc_scratch := PackedVector2Array()
# 테스트 관측용: 마지막 검기 드로우가 텍스처 경로였는지.
var last_projectile_draw_textured := false


func get_draw_constants(
	base_width: float,
	hitbox_height: float,
	dark_hitbox_height: float,
	fadeout_frames: float,
	rest_frames: float,
	dark_rest_frames: float
) -> Dictionary:
	return {
		"base_width": base_width,
		"hitbox_height": hitbox_height,
		"dark_hitbox_height": dark_hitbox_height,
		"fadeout_frames": fadeout_frames,
		"rest_frames": rest_frames,
		"dark_rest_frames": dark_rest_frames,
	}


func draw_blade_effects(canvas: CanvasItem, shake_offset: Vector2, runtime: Object, constants: Dictionary) -> void:
	if runtime.blade_projectile_active:
		draw_blade_projectile(
			canvas,
			runtime.blade_projectile_pos,
			runtime.blade_projectile_width,
			runtime.blade_dark_mode,
			runtime.blade_projectile_trail,
			get_main_blade_alive(runtime, float(constants.get("fadeout_frames", 30.0))),
			shake_offset,
			constants
		)
	for projectile_value in runtime.blade_followup_projectiles:
		if not (projectile_value is Dictionary):
			continue
		var projectile: Dictionary = projectile_value
		var alive: float = 1.0
		if bool(projectile.get("fadeout", false)):
			alive = clamp(float(projectile.get("fadeout_frames", 0.0)) / float(constants.get("fadeout_frames", 30.0)), 0.0, 1.0)
		draw_blade_projectile(
			canvas,
			_get_vector2(projectile.get("pos", Vector2.ZERO), Vector2.ZERO),
			float(projectile.get("width", constants.get("base_width", 350.0))),
			bool(projectile.get("dark_mode", false)),
			projectile.get("trail", []),
			alive * 0.78,
			shake_offset,
			constants
		)
	if runtime.blade_motion_active:
		draw_blade_spin_afterimages(canvas, shake_offset, runtime, constants)


func get_main_blade_alive(runtime: Object, fadeout_frames: float) -> float:
	if not runtime.blade_projectile_active:
		return 0.0
	var travel: float = max(1.0, runtime.blade_projectile_start_y - runtime.blade_projectile_target_y)
	var progress: float = clamp(1.0 - ((runtime.blade_projectile_pos.y - runtime.blade_projectile_target_y) / travel), 0.0, 1.0)
	var fade_factor: float = 0.0
	if progress > 0.65:
		fade_factor = clamp((progress - 0.65) / 0.35, 0.0, 1.0)
	if runtime.blade_projectile_fadeout:
		var fadeout_factor: float = 1.0 - clamp(runtime.blade_projectile_fadeout_frames / fadeout_frames, 0.0, 1.0)
		fade_factor = max(fade_factor, fadeout_factor)
	return 1.0 - fade_factor


func draw_blade_projectile(
	canvas: CanvasItem,
	pos: Vector2,
	width: float,
	dark_mode: bool,
	trail_value: Variant,
	alive: float,
	shake_offset: Vector2,
	constants: Dictionary
) -> void:
	if alive <= 0.01:
		return
	var fan_texture: Texture2D = Pieces.get_texture("fan_dark" if dark_mode else "fan_air")
	var streak_texture: Texture2D = Pieces.get_texture("streak_dark" if dark_mode else "streak_air")
	var wake_texture: Texture2D = Pieces.get_texture("wake")
	var ember_texture: Texture2D = Pieces.get_texture("ember")
	if fan_texture == null or streak_texture == null or wake_texture == null or ember_texture == null:
		last_projectile_draw_textured = false
		draw_blade_projectile_legacy(canvas, pos, width, dark_mode, trail_value, alive, shake_offset, constants)
		return
	last_projectile_draw_textured = true
	var center: Vector2 = pos + shake_offset
	var half_w: float = max(24.0, width * 0.5)
	var height: float = float(constants.get("dark_hitbox_height", 83.0)) if dark_mode else float(constants.get("hitbox_height", 55.0))
	var trail: Array = trail_value if trail_value is Array else []
	var tail_shift: float = get_blade_tail_shift(pos, trail, height)
	var now_msec: int = Time.get_ticks_msec()
	var pulse: float = 0.5 + 0.5 * sin(float(now_msec) * (0.012 if dark_mode else 0.018))
	# 원래 부채꼴 실루엣(호 반지름 half_w×1.12 / height×1.08)을 히트박스 테로 두고, 조각은 그 테가
	# RIM_V 에 오도록 FAN_DRAW_SCALE 만큼 더 펼친다(테 바깥은 안개 후광).
	var radius_x: float = half_w * 1.12 * Pieces.FAN_DRAW_SCALE
	var radius_y: float = height * 1.08 * Pieces.FAN_DRAW_SCALE

	# 1. 잔광 띠(트레일을 따라 이어 붙인 쿼드, 머리로 갈수록 넓고 밝다).
	_draw_wake_ribbon(canvas, trail, pos, shake_offset, half_w, alive, DARK_WAKE_TINT if dark_mode else AIR_WAKE_TINT, wake_texture)

	# 2. 잔상 스미어(트레일 머리 뒤 연속 점, 뒤로 갈수록 옅고 납작하게).
	for back in range(1, GHOST_COUNT + 1):
		var trail_index: int = trail.size() - 1 - back
		if trail_index < 0:
			break
		var ghost_center: Vector2 = _get_vector2(trail[trail_index], pos) + shake_offset
		var fade: float = 1.0 - float(back) / float(GHOST_COUNT + 1)
		var ghost_scale: float = 1.0 - 0.025 * float(back)
		var ghost_squash: float = 1.0 - 0.10 * float(back)
		_draw_textured_fan(canvas, ghost_center, radius_x * ghost_scale, radius_y * ghost_scale * ghost_squash, tail_shift * ghost_scale, GHOST_SEGMENTS, fan_texture, alive * GHOST_BASE_ALPHA * fade * fade, 0.0, 1.0, 0.0, 0.0, false, GHOST_RIM_ALPHA_SCALE)

	# 3. 본체(달빛 초승달 테 + 붓결 워시). 호를 따라 흐르는 미세한 명멸.
	var shimmer_phase: float = float(now_msec) * 0.0045
	_draw_textured_fan(canvas, center, radius_x, radius_y, tail_shift, FAN_SEGMENTS, fan_texture, alive * (0.94 + 0.06 * pulse), 0.0, 1.0, shimmer_phase, 0.10, false)

	# 4. 붓결 오버레이(u 스크롤, 양끝 정점 페더).
	var u_offset: float = fmod(float(now_msec) * STREAK_SCROLL_PER_MSEC, 0.5)
	_draw_textured_fan(canvas, center, radius_x * 0.985, radius_y * 0.985, tail_shift, FAN_SEGMENTS, streak_texture, alive * (0.50 + 0.18 * pulse), u_offset, 0.5, shimmer_phase * 1.7, 0.16, true)

	# 5. 중심 발광(프리베이크 글로우 조회 전용; 보이는 반경은 요청의 ~0.55배).
	var glow_texture: Texture2D = ImpactFlareTextureCache.peek_glow_texture()
	if glow_texture != null:
		var glow_size: float = (56.0 if not dark_mode else 70.0) + 16.0 * pulse
		var glow_tint: Color = DARK_CORE_TINT if dark_mode else AIR_CORE_TINT
		glow_tint.a = (0.46 if not dark_mode else 0.52) * alive
		canvas.draw_texture_rect(glow_texture, Rect2(center - Vector2(glow_size, glow_size) * 0.5, Vector2(glow_size, glow_size)), false, glow_tint)
	# 중심 섬광(4점 별): 발사점에 또렷한 타격 포인트를 준다.
	var sparkle_texture: Texture2D = ImpactFlareTextureCache.peek_sparkle_texture()
	if sparkle_texture != null:
		var sparkle_size: float = (30.0 if not dark_mode else 38.0) + 14.0 * pulse
		var sparkle_tint: Color = DARK_SPARK_TINT if dark_mode else AIR_SPARK_TINT
		sparkle_tint.a = (0.70 + 0.30 * pulse) * alive
		canvas.draw_texture_rect(sparkle_texture, Rect2(center - Vector2(sparkle_size, sparkle_size) * 0.5, Vector2(sparkle_size, sparkle_size)), false, sparkle_tint)

	# 6. 날에서 바깥으로 튀는 불티 줄기(점 조각을 방사 방향으로 늘린 쿼드): 베는 순간의 파편감.
	var spark_count: int = 14 if dark_mode else 10
	var spark_tint: Color = DARK_SPARK_TINT if dark_mode else AIR_SPARK_TINT
	_quad_uvs[0] = Vector2(0.0, 0.0)
	_quad_uvs[1] = Vector2(1.0, 0.0)
	_quad_uvs[2] = Vector2(1.0, 1.0)
	_quad_uvs[3] = Vector2(0.0, 1.0)
	for i in range(spark_count):
		var t: float = float(i) / max(1.0, float(spark_count - 1))
		var angle: float = FAN_ARC_START + t * FAN_ARC_SPAN
		var rim: Vector2 = center + Vector2(cos(angle) * half_w * 1.12 + tail_shift * t, sin(angle) * height * 1.08)
		var outward: Vector2 = (rim - center)
		if outward.length_squared() < 0.01:
			continue
		outward = outward.normalized()
		var shimmer: float = 0.55 + 0.45 * sin(float(now_msec) * 0.02 + float(i) * 1.7)
		var streak_len: float = 14.0 + 24.0 * shimmer
		var streak_half_w: float = 2.2 + 1.8 * shimmer
		var side_vec: Vector2 = outward.orthogonal() * streak_half_w
		var head: Vector2 = rim + outward * streak_len
		_quad_points[0] = rim - side_vec
		_quad_points[1] = head - side_vec
		_quad_points[2] = head + side_vec
		_quad_points[3] = rim + side_vec
		var c_root := Color(spark_tint.r, spark_tint.g, spark_tint.b, 1.0 * alive * (0.5 + 0.5 * shimmer))
		var c_tip := Color(spark_tint.r, spark_tint.g, spark_tint.b, 0.0)
		_quad_colors[0] = c_root
		_quad_colors[1] = c_tip
		_quad_colors[2] = c_tip
		_quad_colors[3] = c_root
		canvas.draw_primitive(_quad_points, _quad_colors, _quad_uvs, ember_texture)


# 극좌표 조각을 부채꼴 삼각형 팬(중심 + 호) 위에 펼친다. u 는 호 방향(u_offset + t×u_span), v 는
# 중심 0 → 호 1. 정점 알파로 양끝 페더와 호를 따라 흐르는 명멸을 준다.
func _draw_textured_fan(canvas: CanvasItem, center: Vector2, radius_x: float, radius_y: float, tail_shift: float, segments: int, texture: Texture2D, alpha: float, u_offset: float, u_span: float, shimmer_phase: float, shimmer_amp: float, side_feather: bool, rim_alpha_scale: float = 1.0) -> void:
	if alpha <= 0.003 or texture == null:
		return
	var segment_count: int = max(2, segments)
	_fill_arc_points(_arc_scratch, center, radius_x, radius_y, tail_shift, segment_count)
	_tri_points[0] = center
	_tri_colors[0] = Color(1.0, 1.0, 1.0, alpha)
	for i in range(1, segment_count):
		var t0: float = float(i - 1) / float(segment_count - 1)
		var t1: float = float(i) / float(segment_count - 1)
		var a0: float = alpha * rim_alpha_scale
		var a1: float = alpha * rim_alpha_scale
		if side_feather:
			a0 *= _side_feather(t0)
			a1 *= _side_feather(t1)
		if shimmer_amp > 0.0:
			a0 *= 1.0 - shimmer_amp * (0.5 + 0.5 * sin(shimmer_phase + t0 * TAU * 1.5))
			a1 *= 1.0 - shimmer_amp * (0.5 + 0.5 * sin(shimmer_phase + t1 * TAU * 1.5))
		_tri_points[1] = _arc_scratch[i - 1]
		_tri_points[2] = _arc_scratch[i]
		_tri_uvs[0] = Vector2(u_offset + (t0 + t1) * 0.5 * u_span, 0.0)
		_tri_uvs[1] = Vector2(u_offset + t0 * u_span, 1.0)
		_tri_uvs[2] = Vector2(u_offset + t1 * u_span, 1.0)
		_tri_colors[1] = Color(1.0, 1.0, 1.0, a0)
		_tri_colors[2] = Color(1.0, 1.0, 1.0, a1)
		canvas.draw_primitive(_tri_points, _tri_colors, _tri_uvs, texture)


func _side_feather(t: float) -> float:
	# 끝선 날카롭게(rev2): 붓결 오버레이의 양옆 정점 페더도 좁힌다.
	return smoothstep(0.0, 0.04, t) * (1.0 - smoothstep(0.96, 1.0, t))


# 잔광 띠: 트레일 점을 따라 쿼드를 이어 붙인다. u 는 트레일 전체(꼬리 0 → 머리 1), v 는 두께.
func _draw_wake_ribbon(canvas: CanvasItem, trail: Array, pos: Vector2, shake_offset: Vector2, half_w: float, alive: float, tint: Color, texture: Texture2D) -> void:
	var point_count: int = trail.size()
	if point_count < 2:
		return
	var width_scale: float = clampf(half_w / 175.0, 0.6, 1.6)
	var first: int = max(1, point_count - WAKE_SEGMENTS)
	var span: float = float(point_count - first)
	for i in range(first, point_count):
		var prev: Vector2 = _get_vector2(trail[i - 1], pos) + shake_offset
		var curr: Vector2 = _get_vector2(trail[i], pos) + shake_offset
		var along: Vector2 = curr - prev
		if along.length_squared() < 0.01:
			continue
		var normal: Vector2 = along.normalized().orthogonal()
		var r0: float = float(i - 1 - first + 1) / max(1.0, span)
		var r1: float = float(i - first + 1) / max(1.0, span)
		var hw0: float = (14.0 + 40.0 * r0) * width_scale
		var hw1: float = (14.0 + 40.0 * r1) * width_scale
		_quad_points[0] = prev - normal * hw0
		_quad_points[1] = curr - normal * hw1
		_quad_points[2] = curr + normal * hw1
		_quad_points[3] = prev + normal * hw0
		_quad_uvs[0] = Vector2(r0, 0.0)
		_quad_uvs[1] = Vector2(r1, 0.0)
		_quad_uvs[2] = Vector2(r1, 1.0)
		_quad_uvs[3] = Vector2(r0, 1.0)
		var c0 := Color(tint.r, tint.g, tint.b, 0.16 * r0 * r0 * alive)
		var c1 := Color(tint.r, tint.g, tint.b, 0.16 * r1 * r1 * alive)
		_quad_colors[0] = c0
		_quad_colors[1] = c1
		_quad_colors[2] = c1
		_quad_colors[3] = c0
		canvas.draw_primitive(_quad_points, _quad_colors, _quad_uvs, texture)


func _fill_arc_points(out: PackedVector2Array, center: Vector2, half_w: float, height: float, tail_shift: float, segments: int) -> void:
	var segment_count: int = max(2, segments)
	if out.size() != segment_count:
		out.resize(segment_count)
	for i in range(segment_count):
		var t: float = float(i) / float(segment_count - 1)
		var angle: float = FAN_ARC_START + t * FAN_ARC_SPAN
		var curve_shift: float = tail_shift * t * t * (3.0 - 2.0 * t)
		out[i] = center + Vector2(cos(angle) * half_w + curve_shift, sin(angle) * height)


# 프리웜 전 폴백(BF-FX-1 이전의 평면 폴리곤 검기). 조각이 준비되면 쓰이지 않는다.
func draw_blade_projectile_legacy(
	canvas: CanvasItem,
	pos: Vector2,
	width: float,
	dark_mode: bool,
	trail_value: Variant,
	alive: float,
	shake_offset: Vector2,
	constants: Dictionary
) -> void:
	if alive <= 0.01:
		return
	var center: Vector2 = pos + shake_offset
	var half_w: float = max(24.0, width * 0.5)
	var height: float = float(constants.get("dark_hitbox_height", 83.0)) if dark_mode else float(constants.get("hitbox_height", 55.0))
	var trail: Array = trail_value if trail_value is Array else []
	var tail_shift: float = get_blade_tail_shift(pos, trail, height)
	var pulse: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() * (0.012 if dark_mode else 0.018))
	for i in range(1, trail.size()):
		var prev: Vector2 = _get_vector2(trail[i - 1], pos) + shake_offset
		var curr: Vector2 = _get_vector2(trail[i], pos) + shake_offset
		var ratio: float = float(i) / max(1.0, float(trail.size() - 1))
		var trail_alpha: float = (0.12 + 0.30 * ratio) * alive
		var trail_color := Color(0.82, 0.05, 0.08, trail_alpha) if dark_mode else Color(0.54, 0.38, 0.88, trail_alpha)
		canvas.draw_line(prev, curr, trail_color, 2.0 + 4.0 * ratio, true)

	var layer_data: Array = [
		[1.00, Color(0.22, 0.10, 0.36, 0.18 * alive)],
		[0.82, Color(0.42, 0.24, 0.64, 0.30 * alive)],
		[0.62, Color(0.62, 0.40, 0.82, 0.43 * alive)],
		[0.36, Color(0.86, 0.72, 1.0, 0.58 * alive)],
	]
	if dark_mode:
		layer_data = [
			[1.08, Color(0.05, 0.0, 0.01, 0.26 * alive)],
			[0.92, Color(0.25, 0.02, 0.04, 0.42 * alive)],
			[0.70, Color(0.58, 0.04, 0.08, 0.55 * alive)],
			[0.48, Color(0.92, 0.20, 0.16, 0.62 * alive)],
			[0.22, Color(1.0, 0.66, 0.48, 0.70 * alive)],
		]
	for layer in layer_data:
		var scale: float = float(layer[0])
		var color: Color = layer[1]
		draw_blade_fan_polygon(canvas, center, half_w * scale, height * scale, tail_shift, color)

	var edge_color := Color(1.0, 0.34, 0.32, 0.88 * alive) if dark_mode else Color(0.86, 0.70, 1.0, 0.78 * alive)
	var edge_pts: PackedVector2Array = build_blade_arc_points(center, half_w * 1.15, height * 1.08, tail_shift, 18)
	for i in range(1, edge_pts.size()):
		canvas.draw_line(edge_pts[i - 1], edge_pts[i], edge_color, 3.2 if dark_mode else 2.2, true)
	var spine_top: Vector2 = center + Vector2(tail_shift, -height * 0.92)
	canvas.draw_line(center, spine_top, Color(1.0, 0.88, 0.72, 0.74 * alive) if dark_mode else Color(0.88, 0.82, 1.0, 0.70 * alive), 3.0, true)
	canvas.draw_circle(center, 10.0 + 5.0 * pulse, Color(1.0, 0.20, 0.16, 0.20 * alive) if dark_mode else Color(0.60, 0.32, 1.0, 0.18 * alive))
	for i in range(8 if not dark_mode else 14):
		var t: float = float(i) / max(1.0, float((8 if not dark_mode else 14) - 1))
		var angle: float = PI * 1.15 + t * PI * 0.70
		var spark: Vector2 = center + Vector2(cos(angle) * half_w * 1.05 + tail_shift * t, sin(angle) * height * 1.05)
		var shimmer: float = 0.55 + 0.45 * sin(Time.get_ticks_msec() * 0.02 + float(i) * 1.7)
		canvas.draw_circle(spark, 1.5 + shimmer * 1.8, Color(1.0, 0.42, 0.32, 0.72 * alive * shimmer) if dark_mode else Color(0.90, 0.72, 1.0, 0.62 * alive * shimmer))


func draw_blade_fan_polygon(canvas: CanvasItem, center: Vector2, half_w: float, height: float, tail_shift: float, color: Color) -> void:
	var points := PackedVector2Array()
	points.append(center)
	var arc_points: PackedVector2Array = build_blade_arc_points(center, half_w * 1.12, height * 1.08, tail_shift, 15)
	for point in arc_points:
		points.append(point)
	if points.size() >= 3:
		var colors := PackedColorArray()
		for _i in range(points.size()):
			colors.append(color)
		canvas.draw_polygon(points, colors)


func build_blade_arc_points(center: Vector2, half_w: float, height: float, tail_shift: float, segments: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in range(max(2, segments)):
		var t: float = float(i) / max(1.0, float(segments - 1))
		var angle: float = PI * 1.15 + t * PI * 0.70
		var curve_shift: float = tail_shift * t * t * (3.0 - 2.0 * t)
		points.append(center + Vector2(cos(angle) * half_w + curve_shift, sin(angle) * height))
	return points


func get_blade_tail_shift(pos: Vector2, trail: Array, height: float) -> float:
	if trail.size() < 2:
		return 0.0
	var oldest: Vector2 = _get_vector2(trail[0], pos)
	var shift: float = oldest.x - pos.x
	return clamp(shift, -height * 1.2, height * 1.2)


func draw_blade_spin_afterimages(canvas: CanvasItem, shake_offset: Vector2, runtime: Object, constants: Dictionary) -> void:
	var center: Vector2 = runtime.blade_motion_pos + runtime.blade_paddle_size * 0.5 + shake_offset
	var phase_alpha: float = 0.42 if runtime.blade_motion_phase < 2 else max(0.0, 1.0 - runtime.blade_motion_frames / max(1.0, float(constants.get("dark_rest_frames", 90.0)) if runtime.blade_dark_mode else float(constants.get("rest_frames", 66.0)))) * 0.32
	if phase_alpha <= 0.01:
		return
	var radius: float = 34.0 if not runtime.blade_dark_mode else 48.0
	var color := Color(0.92, 0.20, 0.18, phase_alpha) if runtime.blade_dark_mode else Color(0.70, 0.35, 1.0, phase_alpha)
	for i in range(3):
		var angle: float = runtime.blade_spin_angle + float(i) * TAU / 3.0
		var p0: Vector2 = center + Vector2(cos(angle), sin(angle) * 0.45) * radius
		var p1: Vector2 = center + Vector2(cos(angle + 0.9), sin(angle + 0.9) * 0.45) * radius
		canvas.draw_line(p0, p1, color, 5.0, true)
	canvas.draw_circle(center, radius * 0.45, Color(color.r, color.g, color.b, phase_alpha * 0.30))


func _get_vector2(value: Variant, fallback: Vector2) -> Vector2:
	if value is Vector2:
		return value
	return fallback
