extends RefCounted

# 조준 게이지(부채꼴 + 화살표) 공용 드로어. 탑 경로 선택 게이지와 같은 imagegen 텍스처와
# 치수를 쓴다(tower_route_presentation_renderer 의 게이지 그리기와 동일한 배치). 투척류
# 포인터 조준(active_item_throw_renderer)이 첫 소비자다. 게임 좌표로 그리며 호출자 변환을
# 건드리지 않는다(GRT-061).

const FAN_TEXTURE: Texture2D = preload("res://assets/sprites/tower/route_aim_gauge_fan_imagegen_v1.png")
const ARROW_TEXTURE: Texture2D = preload("res://assets/sprites/tower/route_aim_gauge_arrow_imagegen_v1.png")

const DEFAULT_RADIUS := 58.0
const MIN_DEGREES := -55.0
const MAX_DEGREES := 55.0
# 부채꼴 텍스처(256x192)의 축 위치와 그림 반경(px). 축은 아래쪽 장식 매듭.
const FAN_PIVOT_RATIO := Vector2(0.5, 0.875)
const TEXTURE_RADIUS_PX := 88.0
# 화살표 스프라이트 중심이 도는 반경 비율.
const ARROW_ORBIT_RATIO := 0.72

const CINNABAR := Color("b93a26")
const CINNABAR_DARK := Color("7d2418")
const GOLD := Color("d9a441")
const PAPER := Color("f4e6c8")

# draw_polygon 정점/UV/색은 호출마다 새로 만들지 않는다(핫 패스 무할당).
static var _quad_points := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
static var _quad_uvs := PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)])
static var _quad_colors := PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])


# origin = 게이지 축(게임 좌표), angle_degrees = 화살표 각(0 = 위, + = 오른쪽).
static func draw(
	canvas: CanvasItem,
	origin: Vector2,
	angle_degrees: float,
	radius: float = DEFAULT_RADIUS,
	fan_texture: Variant = FAN_TEXTURE,
	arrow_texture: Variant = ARROW_TEXTURE,
	modulate: Color = Color.WHITE
) -> void:
	if canvas == null:
		return
	var angle: float = deg_to_rad(clampf(angle_degrees, MIN_DEGREES, MAX_DEGREES))
	if not (fan_texture is Texture2D) or not (arrow_texture is Texture2D):
		draw_procedural(canvas, origin, angle, radius, modulate)
		return
	var fan: Texture2D = fan_texture
	var arrow: Texture2D = arrow_texture
	var texture_scale: float = radius / TEXTURE_RADIUS_PX
	var fan_size: Vector2 = fan.get_size() * texture_scale
	var fan_pivot: Vector2 = fan_size * FAN_PIVOT_RATIO
	canvas.draw_texture_rect(fan, Rect2(origin - fan_pivot, fan_size), false, modulate, false)
	var arrow_direction := Vector2(sin(angle), -cos(angle))
	var arrow_center: Vector2 = origin + arrow_direction * radius * ARROW_ORBIT_RATIO
	var arrow_half_size: Vector2 = arrow.get_size() * texture_scale * 0.5
	var axis_x := Vector2(cos(angle), sin(angle))
	var axis_y := Vector2(-axis_x.y, axis_x.x)
	_quad_points[0] = arrow_center - axis_x * arrow_half_size.x - axis_y * arrow_half_size.y
	_quad_points[1] = arrow_center + axis_x * arrow_half_size.x - axis_y * arrow_half_size.y
	_quad_points[2] = arrow_center + axis_x * arrow_half_size.x + axis_y * arrow_half_size.y
	_quad_points[3] = arrow_center - axis_x * arrow_half_size.x + axis_y * arrow_half_size.y
	for index in range(4):
		_quad_colors[index] = modulate
	canvas.draw_primitive(_quad_points, _quad_colors, _quad_uvs, arrow)


# 텍스처 없는 픽스처용 절차 폴백(탑 게이지 폴백과 같은 형태).
static func draw_procedural(canvas: CanvasItem, origin: Vector2, angle: float, radius: float, modulate: Color = Color.WHITE) -> void:
	var min_angle: float = deg_to_rad(MIN_DEGREES)
	var max_angle: float = deg_to_rad(MAX_DEGREES)
	var outer_fan := _build_fan(origin, radius, min_angle, max_angle, 28)
	var inner_fan := _build_fan(origin, radius - 8.0, min_angle, max_angle, 28)
	canvas.draw_colored_polygon(outer_fan, Color(CINNABAR_DARK, 0.42) * modulate)
	canvas.draw_colored_polygon(inner_fan, Color(GOLD, 0.18) * modulate)
	canvas.draw_arc(origin, radius, -PI * 0.5 + min_angle, -PI * 0.5 + max_angle, 28, Color(GOLD, 0.88) * modulate, 3.0, true)
	var arrow_direction := Vector2(sin(angle), -cos(angle))
	var arrow_end: Vector2 = origin + arrow_direction * (radius - 6.0)
	canvas.draw_line(origin, arrow_end, Color(CINNABAR, 0.25) * modulate, 10.0, true)
	canvas.draw_line(origin, arrow_end, Color("ffcf59") * modulate, 4.0, true)
	var perpendicular := Vector2(-arrow_direction.y, arrow_direction.x)
	var arrow_head := PackedVector2Array([
		arrow_end + arrow_direction * 7.0,
		arrow_end - arrow_direction * 5.0 + perpendicular * 5.0,
		arrow_end - arrow_direction * 5.0 - perpendicular * 5.0,
	])
	canvas.draw_colored_polygon(arrow_head, Color("fff1a6") * modulate)
	canvas.draw_circle(origin, 6.0, Color(CINNABAR, 0.28) * modulate)
	canvas.draw_circle(origin, 3.0, Color("fff1a6") * modulate)


static func _build_fan(origin: Vector2, radius: float, min_angle: float, max_angle: float, segments: int) -> PackedVector2Array:
	var points := PackedVector2Array([origin])
	for index in range(segments + 1):
		var ratio: float = float(index) / float(segments)
		var fan_angle: float = lerpf(min_angle, max_angle, ratio)
		points.append(origin + Vector2(sin(fan_angle), -cos(fan_angle)) * radius)
	return points
