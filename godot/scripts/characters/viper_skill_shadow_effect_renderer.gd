extends RefCounted

const ImpactFlareTextureCache := preload("res://scripts/effects/impact_flare_texture_cache.gd")
const ImpactShockwaveTextureCache := preload("res://scripts/effects/impact_shockwave_texture_cache.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const ViperSkillGeometry := preload("res://scripts/characters/viper_skill_geometry.gd")


# 이번 발동의 선풍각 전개 길이(초식 소켓 강화가 줄일 수 있다). 필드가 없는 대역 객체는 상수로.
static func _get_windup_total_frames(runtime: Object) -> float:
	var value: Variant = runtime.get("shadow_windup_total_frames") if runtime != null else null
	if value == null:
		return ViperSkillGeometry.SHADOW_STEP_WINDUP_FRAMES
	return maxf(1.0, float(value))

# 각도 발차기 쿼드 버퍼. 드로우 경로에서 할당하지 않기 위해 인스턴스 생성 시점에
# 한 번만 잡고 이후에는 인덱스 대입으로만 갱신한다(GRT-003 지연 초기화 금지 —
# 소유자는 이 렌더러 인스턴스 자신이다).
var _quad_points := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _quad_uvs := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _quad_colors := PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])

# 드로우 영수증. 결함이 끄는 축과 같은 축의 값(쿼드 정점 좌표·잔상 오프셋 벡터·UV)을
# 노출한다 — 불리언 단언은 회전이 죽어도 참이라 공허 GREEN 이 된다.
# 좌표 배열 적재는 기본 꺼져 있고(hologram_capture_enabled) 씰에서만 켠다.
var last_hologram_draw_count: int = 0
var last_hologram_rotation: float = 0.0
var hologram_capture_enabled: bool = false
var last_hologram_quads: Array[PackedVector2Array] = []
var last_hologram_uvs: Array[PackedVector2Array] = []
var last_hologram_offsets: Array[Vector2] = []


func get_draw_constants(
	hologram_frames: float,
	base_visual_size: Vector2,
	base_paddle_width: float,
	feet_offset: float,
	starburst_frames: int
) -> Dictionary:
	return {
		"hologram_frames": hologram_frames,
		"base_visual_size": base_visual_size,
		"base_paddle_width": base_paddle_width,
		"feet_offset": feet_offset,
		"starburst_frames": starburst_frames,
	}


func draw_shadow_step_wave(canvas: CanvasItem, shake_offset: Vector2, runtime: Object) -> void:
	for i in range(runtime.shadow_wave_trail.size()):
		var pos: Vector2 = _get_vector2(runtime.shadow_wave_trail[i], Vector2.ZERO) + shake_offset
		var ratio: float = float(i + 1) / max(1.0, float(runtime.shadow_wave_trail.size()))
		var alpha: float = 0.08 + 0.26 * ratio
		var radius: float = 8.0 + 16.0 * ratio
		canvas.draw_circle(pos, radius, Color(0.42 + 0.18 * ratio, 0.18 * ratio, 0.96, alpha))
		canvas.draw_line(
			pos - Vector2(float(runtime.shadow_wave_dir) * radius * 1.5, 0.0),
			pos + Vector2(float(runtime.shadow_wave_dir) * radius * 1.5, 0.0),
			Color(0.70, 0.38, 1.0, alpha * 1.3),
			max(2.0, 5.0 * ratio),
			true
		)
	if not runtime.shadow_wave_active:
		return
	var center: Vector2 = runtime.shadow_wave_pos + shake_offset
	var dir := Vector2(float(runtime.shadow_wave_dir), 0.0)
	var perp := Vector2(0.0, 1.0)
	var pulse: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.035)
	canvas.draw_circle(center, 34.0 + pulse * 5.0, Color(0.35, 0.02, 0.70, 0.22))
	canvas.draw_circle(center, 20.0 + pulse * 4.0, Color(0.86, 0.40, 1.0, 0.40))
	canvas.draw_line(center - dir * 40.0, center + dir * 32.0, Color(0.78, 0.28, 1.0, 0.60), 16.0, true)
	canvas.draw_line(center - dir * 30.0 + perp * 7.0, center + dir * 24.0 - perp * 4.0, Color(1.0, 0.78, 1.0, 0.78), 3.0, true)
	for i in range(4):
		var offset: float = 12.0 + float(i) * 11.0
		var spark_pos: Vector2 = center + dir * offset + perp * sin(float(i) + Time.get_ticks_msec() * 0.02) * 12.0
		canvas.draw_circle(spark_pos, 2.0 + float(i % 2), Color(1.0, 0.78, 1.0, 0.78))


func draw_shadow_step_hologram(canvas: CanvasItem, shake_offset: Vector2, runtime: Object, constants: Dictionary) -> void:
	# 영수증은 호출 단위다 — 조기 return 앞에서 0 으로 내려야 "안 그렸다"가 스테일
	# 값이 아니라 관측된 값이 된다.
	last_hologram_draw_count = 0
	if hologram_capture_enabled:
		last_hologram_quads.clear()
		last_hologram_uvs.clear()
		last_hologram_offsets.clear()
	if not runtime.shadow_hologram_active:
		return
	var t: float = clamp(runtime.shadow_hologram_frames / max(1.0, float(constants.get("hologram_frames", 30.0))), 0.0, 1.0)
	var ease_value: float = t * t * (3.0 - 2.0 * t)
	var paddle_scale: float = max(1.0, runtime.shadow_paddle_size.x / float(constants.get("base_paddle_width", 155.0)))
	var visual_size: Vector2 = _get_vector2(constants.get("base_visual_size", Vector2(160.0, 160.0)), Vector2(160.0, 160.0)) * paddle_scale
	var center_x: float = runtime.shadow_hologram_target.x
	var paddle_bottom_y: float = runtime.shadow_hologram_target.y + runtime.shadow_paddle_size.y * 0.5
	var visual_top_y: float = paddle_bottom_y + float(constants.get("feet_offset", 12.0)) - visual_size.y
	var attack_sheet: Texture2D = runtime._get_viper_hologram_attack_sheet(runtime.shadow_hologram_kick_dir)
	if attack_sheet == null:
		return
	var homing := bool(runtime.shadow_step_homing)
	var motion_progress := t
	if homing:
		var elapsed: float = runtime.shadow_hologram_frames
		var windup: float = _get_windup_total_frames(runtime)
		motion_progress = 0.5 * minf(1.0, elapsed / windup) if elapsed <= windup else 0.5 + 0.5 * clampf((elapsed - windup) / (30.0 - windup), 0.0, 1.0)
	var source_region: Rect2 = runtime._get_viper_hologram_attack_source_region(motion_progress)
	# 공을 향해 몸 전체를 기울여 다리를 뻗는다. 각도의 단일 진실 원천은 런타임이고
	# 필드가 없는 트리에서는 kick_dir 폴백으로 축 정렬이 된다.
	var kick_angle: float = get_shadow_step_kick_angle(runtime)
	var sprite_rotation: float = get_shadow_step_sprite_rotation(kick_angle, int(runtime.shadow_hologram_kick_dir))
	var kick_vector: Vector2 = get_shadow_step_kick_vector(kick_angle)
	fill_hologram_frame_uvs(_quad_uvs, source_region, attack_sheet.get_size())
	# 회전 피벗은 스프라이트 중심이다(발끝 고정이 아니다) — 레퍼런스 4장이
	# 몸 전체가 공 방향으로 기운 그림이다.
	var center_base := Vector2(center_x, visual_top_y + visual_size.y * 0.5)
	if homing:
		# Cell-4 hip (80,112) is the gameplay body pivot; cell center is 32px up.
		center_base = runtime.shadow_hologram_target - Vector2(0.0, 32.0 * paddle_scale).rotated(sprite_rotation)
	var now_ms: int = Time.get_ticks_msec()
	var shimmer: float = 1.0 - ease_value
	var shimmer_offset := Vector2(
		sin(float(now_ms) * 0.015) * 3.0 * shimmer,
		cos(float(now_ms) * 0.012) * 2.0 * shimmer
	)
	last_hologram_rotation = sprite_rotation

	if t > 0.15:
		for i in range(8):
			var g_delay: float = float(i) * 0.02
			var g_local_t: float = (t - 0.15 - g_delay) / 0.25
			if g_local_t <= 0.0 or g_local_t > 1.0:
				continue
			var g_ease: float = min(1.0, g_local_t * g_local_t * 4.0)
			# 잔상은 킥 방향 벡터를 따라 늘어선다. x 축 고정으로 되돌리면
			# 각도 발차기에서 잔상이 몸과 어긋난다.
			var g_offset: Vector2 = kick_vector * (g_ease * (8.0 + float(i) * 18.0))
			var g_fade: float = 1.0 - max(0.0, (g_local_t - 0.7) * 3.3)
			var g_alpha_byte: float = min(180.0, (120.0 - float(i) * 8.0) * min(1.0, g_local_t * 4.0) * g_fade)
			if g_alpha_byte <= 0.0:
				continue
			_draw_hologram_quad(
				canvas,
				attack_sheet,
				center_base + g_offset + shake_offset,
				visual_size,
				sprite_rotation,
				Color(1.0, 1.0, 1.0, g_alpha_byte / 255.0),
				g_offset
			)

	var main_alpha: float = ease_value
	if homing:
		main_alpha = 0.25 + 0.75 * minf(1.0, runtime.shadow_hologram_frames / _get_windup_total_frames(runtime))
	if main_alpha <= 0.0:
		return
	_draw_hologram_quad(
		canvas,
		attack_sheet,
		center_base + shimmer_offset + shake_offset,
		visual_size,
		sprite_rotation,
		Color(1.0, 1.0, 1.0, main_alpha),
		Vector2.ZERO
	)


func draw_shadow_starburst(canvas: CanvasItem, shake_offset: Vector2, runtime: Object, constants: Dictionary) -> void:
	if not runtime.shadow_starburst_active:
		return
	var frame_count: int = int(constants.get("starburst_frames", 5))
	var progress: float = clamp(float(runtime.shadow_starburst_frame) / max(1.0, float(frame_count - 1)), 0.0, 1.0)
	var center: Vector2 = runtime.shadow_starburst_pos + shake_offset
	var alpha: float = [0.78, 1.0, 0.86, 0.55, 0.24][clamp(runtime.shadow_starburst_frame, 0, frame_count - 1)]
	var max_radius: float = (90.0 if runtime.shadow_starburst_is_double else 50.0) + 12.0 * progress
	var burst_color := Color(0.96, 0.16, 1.0) if runtime.shadow_starburst_is_double else Color(0.86, 0.20, 1.0)
	ImpactFlareTextureCache.draw_burst(canvas, center, max_radius, burst_color, alpha * (0.72 - progress * 0.16))
	ImpactFlareTextureCache.draw_glow(canvas, center, max_radius * 0.58, Color(0.70, 0.0, 1.0), alpha * 0.36)
	ImpactFlareTextureCache.draw_sparkle(canvas, center, max_radius * 0.30, Color(1.0, 0.86, 1.0), alpha * 0.86)
	ImpactShockwaveTextureCache.draw_full_ring(canvas, center, max_radius * 0.48, burst_color, alpha * 0.24)


func get_viper_hologram_attack_sheet(
	runtime: Object,
	kick_dir: int,
	left_sheet_path: String,
	right_sheet_path: String
) -> Texture2D:
	if kick_dir < 0:
		if runtime.viper_hologram_attack_left_sheet == null:
			runtime.viper_hologram_attack_left_sheet = ProjectResourceLoader.load_texture(
				left_sheet_path,
				"Missing Viper shadow-step hologram sheet at %s",
				"Failed to load Viper shadow-step hologram sheet at %s"
			)
		return runtime.viper_hologram_attack_left_sheet
	if runtime.viper_hologram_attack_right_sheet == null:
		runtime.viper_hologram_attack_right_sheet = ProjectResourceLoader.load_texture(
			right_sheet_path,
			"Missing Viper shadow-step hologram sheet at %s",
			"Failed to load Viper shadow-step hologram sheet at %s"
		)
	return runtime.viper_hologram_attack_right_sheet


func get_viper_hologram_attack_source_region(
	progress: float,
	frame_count: int,
	grid_columns: int,
	frame_size: Vector2
) -> Rect2:
	var frame: int = clamp(
		int(floor(clamp(progress, 0.0, 1.0) * float(frame_count))),
		0,
		frame_count - 1
	)
	var col: int = frame % grid_columns
	@warning_ignore("integer_division")
	var row: int = int(frame / grid_columns)
	return Rect2(
		float(col) * frame_size.x,
		float(row) * frame_size.y,
		frame_size.x,
		frame_size.y
	)


# 각도의 단일 진실 원천은 런타임의 shadow_kick_angle 이다(라디안, +x = 0, 화면 y 는
# 아래가 양수라 위쪽 공은 음수 각도, 원점 = 도착지 패들 중심). 배치 SW-A 가 신설한다.
# 여기서 필드를 선언하지 않는 것이 중요하다 — 상속 트리에서 부모 필드를 재선언하면
# "member already exists in parent class" 로 파싱이 죽는다. get() 폴백을 두면
# SW-A 착지 전에도 이 경로가 단독으로 컴파일·동작한다.
func get_shadow_step_kick_angle(runtime: Object) -> float:
	var supplied: Variant = runtime.get(&"shadow_kick_angle")
	if supplied is float or supplied is int:
		return float(supplied)
	return 0.0 if int(runtime.shadow_hologram_kick_dir) > 0 else PI


# 시트 기준 방향 보정. 우향 시트는 +x, 좌향 시트는 -x 를 향해 구워져 있다.
# 시트 선택 자체는 shadow_hologram_kick_dir 로 현행 유지한다.
func get_shadow_step_sprite_rotation(kick_angle: float, kick_dir: int) -> float:
	return kick_angle if kick_dir > 0 else kick_angle - PI


# 잔상이 늘어서는 방향. 축 정렬(0 / ±PI)에서는 개정 전 x 축 고정 오프셋과
# 부동소수점까지 같아야 하므로 cos/sin 의 잔차(sin PI ≈ 8.7e-8) 대신 정확한
# 단위 벡터를 돌려준다.
func get_shadow_step_kick_vector(kick_angle: float) -> Vector2:
	if is_zero_approx(kick_angle):
		return Vector2.RIGHT
	if is_equal_approx(absf(kick_angle), PI):
		return Vector2.LEFT
	return Vector2(cos(kick_angle), sin(kick_angle))


# GRT-033: draw_primitive 의 UV 는 정규화 좌표여야 한다. 픽셀 좌표를 넘기면 쿼드가
# 통째로 보이지 않는다. 640x320 시트의 4열 2행 셀은 (0.25, 0.5) 단위가 된다.
func fill_hologram_frame_uvs(out: PackedVector2Array, source_region: Rect2, sheet_size: Vector2) -> void:
	var inv_x: float = 1.0 / max(1.0, sheet_size.x)
	var inv_y: float = 1.0 / max(1.0, sheet_size.y)
	var u0: float = source_region.position.x * inv_x
	var v0: float = source_region.position.y * inv_y
	var u1: float = (source_region.position.x + source_region.size.x) * inv_x
	var v1: float = (source_region.position.y + source_region.size.y) * inv_y
	out[0] = Vector2(u0, v0)
	out[1] = Vector2(u1, v0)
	out[2] = Vector2(u1, v1)
	out[3] = Vector2(u0, v1)


func build_hologram_frame_uvs(source_region: Rect2, sheet_size: Vector2) -> PackedVector2Array:
	var uvs := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
	fill_hologram_frame_uvs(uvs, source_region, sheet_size)
	return uvs


# 중심 회전 쿼드. 시계 방향 TL/TR/BR/BL 이고 회전 0 에서는 개정 전 축 정렬 rect 의
# 네 모서리와 부동소수점까지 같다(비유도 발동 픽셀 동일 요구).
func fill_hologram_quad_points(out: PackedVector2Array, center: Vector2, size: Vector2, rotation_rad: float) -> void:
	var half: Vector2 = size * 0.5
	if is_zero_approx(rotation_rad):
		out[0] = Vector2(center.x - half.x, center.y - half.y)
		out[1] = Vector2(center.x + half.x, center.y - half.y)
		out[2] = Vector2(center.x + half.x, center.y + half.y)
		out[3] = Vector2(center.x - half.x, center.y + half.y)
		return
	var basis_x := Vector2(cos(rotation_rad), sin(rotation_rad))
	var extent_x: Vector2 = basis_x * half.x
	var extent_y: Vector2 = Vector2(-basis_x.y, basis_x.x) * half.y
	out[0] = center - extent_x - extent_y
	out[1] = center + extent_x - extent_y
	out[2] = center + extent_x + extent_y
	out[3] = center - extent_x + extent_y


func build_hologram_quad_points(center: Vector2, size: Vector2, rotation_rad: float) -> PackedVector2Array:
	var points := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
	fill_hologram_quad_points(points, center, size, rotation_rad)
	return points


# GRT-066: 4점 텍스처 쿼드는 draw_colored_polygon(호출마다 삼각분할, 볼록 쿼드도
# +461%)이 아니라 draw_primitive 로 낸다. draw_texture_rect_region 은 회전을 못 한다.
#
# draw_primitive 에는 draw_texture_rect_region 의 clip_uv 가 없다. 프로젝트 기본
# 필터가 linear 라 셀 경계에서 이웃 프레임이 반 텍셀 새어 나올 수 있는데,
# 두 시트의 내부 셀 이음매는 양쪽 다 alpha 0 으로 실측되어(4x2 / 160px, 2026-09-09)
# 샘플링이 끌어올 색이 없다. 시트를 다시 구울 때 셀 여백을 비워 두는 계약이
# 깨지면 여기서 가장자리 프린지로 드러난다.
func _draw_hologram_quad(
	canvas: CanvasItem,
	sheet: Texture2D,
	center: Vector2,
	size: Vector2,
	rotation_rad: float,
	color: Color,
	offset: Vector2
) -> void:
	fill_hologram_quad_points(_quad_points, center, size, rotation_rad)
	_quad_colors[0] = color
	_quad_colors[1] = color
	_quad_colors[2] = color
	_quad_colors[3] = color
	canvas.draw_primitive(_quad_points, _quad_colors, _quad_uvs, sheet)
	last_hologram_draw_count += 1
	if hologram_capture_enabled:
		# 재사용 버퍼를 그대로 담으면 9장이 전부 마지막 쿼드를 가리킨다 — 복사한다.
		last_hologram_quads.append(_quad_points.duplicate())
		last_hologram_uvs.append(_quad_uvs.duplicate())
		last_hologram_offsets.append(offset)


func _get_vector2(value: Variant, fallback: Vector2) -> Vector2:
	if value is Vector2:
		return value
	return fallback
