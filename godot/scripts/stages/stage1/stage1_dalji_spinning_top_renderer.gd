extends RefCounted

const Stage1ContextReader := preload("res://scripts/stages/stage1/stage1_context_reader.gd")
const ViperAirborneLod := preload("res://scripts/core/viper_airborne_lod.gd")
const Stage1DaljiHighframeRenderer := preload("res://scripts/stages/stage1/stage1_dalji_highframe_renderer.gd")
const ImpactFlareTextureCache := preload("res://scripts/effects/impact_flare_texture_cache.gd")

const TOP_SIZE := 50.0
const TOP_CENTER := TOP_SIZE * 0.5
const TOP_RADIUS := 18.0
const WHIP_SEGMENTS := 3
const BODY_LAYER_COUNT := 3
const GOLDEN_OUTER_GLOW_LAYERS := 2
const GOLDEN_INNER_GLOW_LAYERS := 2
const LOD_WHIP_SEGMENTS := 1
const LOD_BODY_LAYER_COUNT := 1
const LOD_GOLDEN_OUTER_GLOW_LAYERS := 1
const LOD_GOLDEN_INNER_GLOW_LAYERS := 1
const WHIP_COLOR := Color(0.545, 0.271, 0.075, 1.0)
const WOOD_COLOR := Color(0.627, 0.322, 0.176, 1.0)
const AXIS_COLOR := Color(0.235, 0.118, 0.059, 1.0)
const DEFAULT_BOSS_VISUAL_CENTER_Y_OFFSET := 25.0
const DEFAULT_BOSS_DRAW_SIZE := Vector2(96.0, 112.0)
const NORMAL_PATTERN_COLORS := [
	Color(0.392, 0.784, 0.784, 1.0),
	Color(0.863, 0.392, 0.392, 1.0),
	Color(1.000, 0.784, 0.196, 1.0),
]
const GOLDEN_PATTERN_COLORS := [
	Color(1.000, 0.843, 0.000, 1.0),
	Color(1.000, 0.875, 0.000, 1.0),
	Color(0.855, 0.647, 0.125, 1.0),
]
# 분노 팽이(2026-10-05): 붉게 달아오른 무늬, 맥동하는 붉은 기운, 강하게 날아가는 동안 속도 반대쪽으로 남는 잔광.
const ENRAGED_PATTERN_COLORS := [
	Color(0.890, 0.150, 0.130, 1.0),
	Color(1.000, 0.470, 0.120, 1.0),
	Color(1.000, 0.800, 0.260, 1.0),
]
# 구운 발광 텍스처는 눈에 보이는 반경이 지정 반경의 약 0.55배라(팽이 몸통 반경 18), 기운이 몸통 밖으로 보이게 크게 잡는다.
const ENRAGED_AURA_COLOR := Color(0.95, 0.10, 0.06, 1.0)
const ENRAGED_AURA_CORE_COLOR := Color(1.0, 0.40, 0.10, 1.0)
const ENRAGED_AURA_RADIUS := 72.0
const ENRAGED_AURA_CORE_RADIUS := 38.0
const ENRAGED_AURA_ALPHA_MIN := 0.55
const ENRAGED_AURA_ALPHA_MAX := 0.85
const ENRAGED_AURA_CORE_ALPHA := 0.55
const ENRAGED_AURA_PULSE_HZ := 2.4
const ENRAGED_AURA_PULSE_GROW := 0.18
# 잔광 = 속도 반대쪽으로 늘인 혜성 꼬리 두 겹(넓고 옅은 바깥 불길 + 좁고 뜨거운 속불). 길이는 속도에 비례하고(발사 직후 길고
# 감속하며 짧아진다), 꼬리 끝으로 좁아지며 투명해진다.
const ENRAGED_TRAIL_MIN_SPEED := 6.0
const ENRAGED_TRAIL_LENGTH_PER_SPEED := 2.2
const ENRAGED_TRAIL_MIN_LENGTH := 30.0
const ENRAGED_TRAIL_MAX_LENGTH := 96.0
const ENRAGED_TRAIL_OUTER_HALF_WIDTH := 40.0
const ENRAGED_TRAIL_OUTER_ALPHA := 0.50
const ENRAGED_TRAIL_INNER_HALF_WIDTH := 20.0
const ENRAGED_TRAIL_INNER_ALPHA := 0.90
const ENRAGED_TRAIL_INNER_LENGTH_RATIO := 0.75
const ENRAGED_TRAIL_TAIL_WIDTH_RATIO := 0.45

# 씰용: 마지막 그리기에서 분노 팽이 기운·잔광으로 그린 쿼드 수(합계).
var debug_enraged_aura_quads := 0
# 혜성 꼬리 쿼드의 재사용 정점 버퍼(GRT-066). 텍스처의 가운데 세로줄(u = 0.5)을 폭 방향(v)으로 써서 가장자리가 부드럽다.
var _trail_points := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _trail_colors := PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
var _trail_uvs := PackedVector2Array([Vector2(0.5, 0.0), Vector2(0.5, 1.0), Vector2(0.5, 1.0), Vector2(0.5, 0.0)])


func draw(canvas: CanvasItem, context: Dictionary, shake_offset: Vector2, perf_logger: Object = null) -> void:
	if canvas == null or not bool(context.get("stage1_spinning_top_active", false)):
		return
	var tops: Array = _get_array(context.get("stage1_spinning_top_tops", []))
	if tops.is_empty():
		return
	var lod_active: bool = ViperAirborneLod.is_any_lod_active(context)
	var sample_start: int = _perf_begin(perf_logger)
	var whip_target: int = int(context.get("stage1_spinning_top_whip_target_index", -1))
	if whip_target >= 0 and whip_target < tops.size() and (tops[whip_target] is Dictionary):
		_draw_whip_line(canvas, context, tops[whip_target], shake_offset, lod_active)
	_perf_end(perf_logger, "stage1.spinning_top.whip", sample_start)
	sample_start = _perf_begin(perf_logger)
	for top_value in tops:
		if top_value is Dictionary:
			_draw_top(canvas, top_value, shake_offset, lod_active)
	_perf_end(perf_logger, "stage1.spinning_top.tops", sample_start)


func _draw_whip_line(canvas: CanvasItem, context: Dictionary, top: Dictionary, shake_offset: Vector2, lod_active: bool) -> void:
	var start: Vector2 = _get_whip_start(context, shake_offset)
	var timer: float = float(context.get("stage1_spinning_top_whip_timer", 0.0))
	var segment_count: int = LOD_WHIP_SEGMENTS if lod_active else WHIP_SEGMENTS
	var end := Vector2(float(top.get("x", 0.0)), float(top.get("y", 0.0))) + shake_offset
	var control := Vector2(
		(start.x + end.x) * 0.5 + sin(timer * 0.5) * 30.0,
		(start.y + end.y) * 0.5 - 20.0
	)
	for i in range(segment_count):
		var t1: float = float(i) / float(segment_count)
		var t2: float = float(i + 1) / float(segment_count)
		var p1: Vector2 = _quadratic_point(start, control, end, t1)
		var p2: Vector2 = _quadratic_point(start, control, end, t2)
		var thickness: float = max(1.0, 3.0 - floor(float(i) * 0.3))
		canvas.draw_line(p1, p2, WHIP_COLOR, thickness, true)


func _get_whip_start(context: Dictionary, shake_offset: Vector2) -> Vector2:
	if bool(context.get("boss_paengi_top_whip_active", false)):
		# The high-frame renderer owns the per-cell switch tip, so the cord leaves
		# the switch drawn in the same paengi cell at the same scale and feet.
		return Stage1DaljiHighframeRenderer.paengi_stick_tip(context, _get_boss_visual_rect(context, shake_offset).get_center())

	var boss_pos: Vector2 = Stage1ContextReader.as_vector2(context.get("boss_pos", Vector2.ZERO), Vector2.ZERO)
	var boss_size: Vector2 = Stage1ContextReader.as_vector2(context.get("boss_paddle_size", Vector2(100.0, 40.0)), Vector2(100.0, 40.0))
	var boss_hitbox_height: float = float(context.get("boss_hitbox_height", boss_size.y))
	return Vector2(
		boss_pos.x + boss_size.x * 0.5,
		boss_pos.y + boss_hitbox_height * 0.5
	) + shake_offset


func _get_boss_visual_rect(context: Dictionary, shake_offset: Vector2) -> Rect2:
	var boss_pos: Vector2 = Stage1ContextReader.as_vector2(context.get("boss_pos", Vector2.ZERO), Vector2.ZERO)
	var boss_size: Vector2 = Stage1ContextReader.as_vector2(context.get("boss_paddle_size", Vector2(100.0, 40.0)), Vector2(100.0, 40.0))
	var boss_hitbox_height: float = float(context.get("boss_hitbox_height", boss_size.y))
	var boss_draw_size: Vector2 = Stage1ContextReader.as_vector2(
		context.get("boss_sprite_draw_size", DEFAULT_BOSS_DRAW_SIZE),
		DEFAULT_BOSS_DRAW_SIZE
	)
	var boss_visual_center_y: float = (
		boss_pos.y
		+ boss_hitbox_height * 0.5
		+ float(context.get("boss_visual_center_y_offset", DEFAULT_BOSS_VISUAL_CENTER_Y_OFFSET))
		+ float(context.get("boss_whip_bob_offset", 0.0))
	)
	return Rect2(
		boss_pos.x + boss_size.x * 0.5 - boss_draw_size.x * 0.5 + shake_offset.x,
		boss_visual_center_y - boss_draw_size.y * 0.5 + shake_offset.y,
		boss_draw_size.x,
		boss_draw_size.y
	)


func _draw_top(canvas: CanvasItem, top: Dictionary, shake_offset: Vector2, lod_active: bool) -> void:
	var pos := Vector2(float(top.get("x", 0.0)), float(top.get("y", 0.0))) + shake_offset
	var alpha: float = clamp(float(top.get("alpha", 255.0)) / 255.0, 0.0, 1.0)
	var tilt: float = float(top.get("tilt", 0.0))
	var height_scale: float = 1.0 - clamp(tilt / 90.0, 0.0, 1.0) * 0.5
	if bool(top.get("enraged", false)):
		_draw_enraged_aura(canvas, top, pos, alpha, lod_active)
	if bool(top.get("is_golden", false)):
		_draw_golden_glow(canvas, pos, alpha, lod_active)
	_draw_shadow(canvas, pos, alpha, tilt)
	_draw_body(canvas, pos, alpha, height_scale, lod_active)
	_draw_disc(canvas, top, pos, alpha, height_scale)
	_draw_axis(canvas, pos, alpha, height_scale)


# 분노 팽이의 붉은 기운(맥동)과 발사 잔광. 구운 발광 텍스처만 쓴다(GRT-066: 호출마다 삼각분할하는 draw_circle 대신 텍스처
# 쿼드, GRT-003: 그리기 경로에서 굽지 않고 peek 하며 프리웜 전이면 그리지 않는다). 정적 LOD 에서는 바깥 기운 한 장만 그린다.
func _draw_enraged_aura(canvas: CanvasItem, top: Dictionary, pos: Vector2, alpha: float, lod_active: bool) -> void:
	var glow: Texture2D = ImpactFlareTextureCache.peek_glow_texture()
	if glow == null or alpha <= 0.0:
		return
	if not lod_active:
		_draw_enraged_trail(canvas, glow, top, pos, alpha)
	var pulse: float = 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.001 * TAU * ENRAGED_AURA_PULSE_HZ)
	_draw_glow_quad(canvas, glow, pos, ENRAGED_AURA_RADIUS * (1.0 - ENRAGED_AURA_PULSE_GROW * 0.5 + ENRAGED_AURA_PULSE_GROW * pulse), ENRAGED_AURA_COLOR, lerpf(ENRAGED_AURA_ALPHA_MIN, ENRAGED_AURA_ALPHA_MAX, pulse) * alpha)
	debug_enraged_aura_quads += 1
	if lod_active:
		return
	_draw_glow_quad(canvas, glow, pos, ENRAGED_AURA_CORE_RADIUS, ENRAGED_AURA_CORE_COLOR, ENRAGED_AURA_CORE_ALPHA * alpha)
	debug_enraged_aura_quads += 1


# 발사 잔광: 속도 반대쪽 혜성 꼬리 두 겹(바깥 불길은 붉게, 속불은 뜨거운 주황으로, 꼬리 끝은 투명).
func _draw_enraged_trail(canvas: CanvasItem, glow: Texture2D, top: Dictionary, pos: Vector2, alpha: float) -> void:
	var velocity := Vector2(float(top.get("vx", 0.0)), float(top.get("vy", 0.0)))
	var speed := velocity.length()
	if speed < ENRAGED_TRAIL_MIN_SPEED:
		return
	var back := -velocity / speed
	var length := clampf(speed * ENRAGED_TRAIL_LENGTH_PER_SPEED, ENRAGED_TRAIL_MIN_LENGTH, ENRAGED_TRAIL_MAX_LENGTH)
	_draw_comet(canvas, glow, pos, back, length, ENRAGED_TRAIL_OUTER_HALF_WIDTH, ENRAGED_AURA_COLOR, ENRAGED_TRAIL_OUTER_ALPHA * alpha)
	_draw_comet(canvas, glow, pos, back, length * ENRAGED_TRAIL_INNER_LENGTH_RATIO, ENRAGED_TRAIL_INNER_HALF_WIDTH, ENRAGED_AURA_CORE_COLOR, ENRAGED_TRAIL_INNER_ALPHA * alpha)


# 혜성 꼬리 쿼드 한 장: 머리(pos)는 color·head_alpha, 꼬리 끝은 바깥 기운 색으로 투명하고 폭이 좁아진다.
func _draw_comet(canvas: CanvasItem, glow: Texture2D, pos: Vector2, back: Vector2, length: float, half_width: float, color: Color, head_alpha: float) -> void:
	var side := Vector2(-back.y, back.x)
	var tail := pos + back * length
	var tail_half := half_width * ENRAGED_TRAIL_TAIL_WIDTH_RATIO
	_trail_points[0] = pos + side * half_width
	_trail_points[1] = pos - side * half_width
	_trail_points[2] = tail - side * tail_half
	_trail_points[3] = tail + side * tail_half
	var head := Color(color.r, color.g, color.b, head_alpha)
	var tail_color := Color(ENRAGED_AURA_COLOR.r, ENRAGED_AURA_COLOR.g, ENRAGED_AURA_COLOR.b, 0.0)
	_trail_colors[0] = head
	_trail_colors[1] = head
	_trail_colors[2] = tail_color
	_trail_colors[3] = tail_color
	canvas.draw_primitive(_trail_points, _trail_colors, _trail_uvs, glow)
	debug_enraged_aura_quads += 1


func _draw_glow_quad(canvas: CanvasItem, texture: Texture2D, center: Vector2, radius: float, color: Color, alpha: float) -> void:
	var size := Vector2(radius * 2.0, radius * 2.0)
	canvas.draw_texture_rect(texture, Rect2(center - size * 0.5, size), false, Color(color.r, color.g, color.b, alpha))


func _draw_golden_glow(canvas: CanvasItem, pos: Vector2, alpha: float, lod_active: bool) -> void:
	var ticks: float = float(Time.get_ticks_msec()) / 1000.0
	var intensity: float = (sin(ticks * 2.0) + 1.0) * 0.3 + 0.4
	var outer_layers: int = LOD_GOLDEN_OUTER_GLOW_LAYERS if lod_active else GOLDEN_OUTER_GLOW_LAYERS
	var inner_layers: int = LOD_GOLDEN_INNER_GLOW_LAYERS if lod_active else GOLDEN_INNER_GLOW_LAYERS
	for i in range(outer_layers):
		var radius: float = 60.0 - float(i) * 10.0
		var glow_alpha: float = 0.06 * (1.0 - float(i) / float(outer_layers)) * intensity * alpha
		canvas.draw_circle(pos, radius, Color(1.0, 0.84, 0.0, glow_alpha))
	for i in range(inner_layers):
		var radius: float = 34.0 - float(i) * 7.0
		var glow_alpha: float = 0.10 * (1.0 - float(i) / float(inner_layers)) * intensity * alpha
		canvas.draw_circle(pos, radius, Color(1.0, 0.90, 0.0, glow_alpha))


func _draw_shadow(canvas: CanvasItem, pos: Vector2, alpha: float, tilt: float) -> void:
	var shadow_width: float = 30.0 + int(tilt / 4.0)
	var shadow_alpha: float = alpha * 0.25
	if tilt > 0.0:
		shadow_alpha *= 1.0 - clamp(tilt / 90.0, 0.0, 1.0)
	var rect := Rect2(
		pos + Vector2(-shadow_width * 0.5, 25.0),
		Vector2(shadow_width, 12.0)
	)
	canvas.draw_circle(rect.position + rect.size * 0.5, min(rect.size.x, rect.size.y) * 0.5, Color(0.0, 0.0, 0.0, shadow_alpha))


func _draw_body(canvas: CanvasItem, pos: Vector2, alpha: float, height_scale: float, lod_active: bool) -> void:
	var layer_count: int = LOD_BODY_LAYER_COUNT if lod_active else BODY_LAYER_COUNT
	for i in range(layer_count):
		var y_offset: float = float(i) * height_scale * 1.5
		if TOP_CENTER + y_offset >= TOP_SIZE - 3.0:
			continue
		var radius: float = 18.0 - float(i) * 2.4
		if radius > 0.0:
			canvas.draw_circle(pos + Vector2(0.0, y_offset), radius, _with_alpha(WOOD_COLOR, alpha))


func _draw_disc(canvas: CanvasItem, top: Dictionary, pos: Vector2, alpha: float, height_scale: float) -> void:
	var colors: Array = NORMAL_PATTERN_COLORS
	if bool(top.get("is_golden", false)):
		colors = GOLDEN_PATTERN_COLORS
	elif bool(top.get("enraged", false)):
		colors = ENRAGED_PATTERN_COLORS
	# 분노 팽이는 맞은 순간의 흰 번쩍임 대신 붉은 무늬를 유지한다(기운·잔광이 세기를 맡는다, 흰 분홍으로 바래면 약해 보인다).
	if float(top.get("boost_timer", 0.0)) > 0.0 and not bool(top.get("enraged", false)):
		colors = _boost_colors(colors, float(top.get("boost_timer", 0.0)))
	var rotation_phase: float = fposmod(float(top.get("rotation", 0.0)) / 10.0, 3.0)
	var color_index: int = int(rotation_phase)
	var next_color_index: int = (color_index + 1) % 3
	var blend_factor: float = rotation_phase - float(color_index)
	var current_color: Color = colors[color_index]
	var next_color: Color = colors[next_color_index]
	var blended := current_color.lerp(next_color, blend_factor)
	var disc_center := pos + Vector2(0.0, TOP_CENTER * height_scale - 5.0 - TOP_CENTER)
	canvas.draw_circle(disc_center, TOP_RADIUS, _with_alpha(blended, alpha))
	canvas.draw_circle(disc_center, 12.0, _with_alpha(colors[(color_index + 2) % 3], alpha))
	canvas.draw_circle(disc_center, 6.0, _with_alpha(colors[color_index], alpha))


func _draw_axis(canvas: CanvasItem, pos: Vector2, alpha: float, height_scale: float) -> void:
	var start := pos + Vector2(0.0, TOP_CENTER * height_scale - 5.0 - TOP_CENTER)
	var end := pos + Vector2(0.0, TOP_CENTER + 30.0 * height_scale - TOP_CENTER)
	canvas.draw_line(start, end, _with_alpha(AXIS_COLOR, alpha), 3.0, true)


func _boost_colors(colors: Array, boost_timer: float) -> Array:
	var glow: float = 0.5 * clamp(boost_timer / 18.0, 0.0, 1.0)
	var boosted: Array = []
	for color_value in colors:
		var color: Color = color_value
		boosted.append(Color(
			min(1.0, color.r + glow),
			min(1.0, color.g + glow),
			min(1.0, color.b + glow),
			color.a
		))
	return boosted


func _quadratic_point(start: Vector2, control: Vector2, end: Vector2, t: float) -> Vector2:
	var inv: float = 1.0 - t
	return start * inv * inv + control * 2.0 * t * inv + end * t * t


func _with_alpha(color: Color, alpha: float) -> Color:
	return Color(color.r, color.g, color.b, color.a * alpha)


func _perf_begin(perf_logger: Object) -> int:
	if perf_logger != null and perf_logger.has_method("begin_sample"):
		return int(perf_logger.begin_sample())
	return 0


func _perf_end(perf_logger: Object, label: String, start_usec: int) -> void:
	if perf_logger != null and perf_logger.has_method("finish_sample"):
		perf_logger.finish_sample(label, start_usec)


func _get_array(value: Variant) -> Array:
	if value is Array:
		return value
	return []
