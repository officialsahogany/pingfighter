extends RefCounted

## 벼리 화차 그림(2026-10-06): 원본 PingFighter 발토르 1레벨 포탑(pingfighter.py 58959-59515),
## 청사진(58788-58957), 일반 미사일(ui/blacksmith_missile.png 64x24 를 도형으로 옮김),
## 건설 HUD(60227-60301)를 절차 도형으로 그린다. 고정 부품은 처음 한 번 ArrayMesh 로 구워
## 매 프레임 다각형 삼각분할을 하지 않는다(GRT-066). 머리는 원본처럼 표면 중심을 회전 중심으로
## 두고 rotozoom(-각도 + 90) 와 같은 방향(Godot 회전 = 조준각 - 90도)으로 돌린다.

const DESIGN_SIZE := Vector2(37.0, 43.0)
const TURRET_SIZE := Vector2(44.0, 51.0)
const SX := TURRET_SIZE.x / DESIGN_SIZE.x
const SY := TURRET_SIZE.y / DESIGN_SIZE.y
const BLUEPRINT_SIZE := Vector2(46.0, 26.0)
const BLUEPRINT_STEPS := 10
const HEAD_PIVOT_OFFSET := 22.0
const MUZZLE_LENGTH := 21.0
# 원본 머리 표면(127x134) 안에서 피벗(머리 좌표 원점)이 표면 중심보다 (0.5, 23.3) 아래에 있다.
# 표면 중심이 회전 중심(= 화면의 피벗 점)이므로 머리 좌표에 이 값을 더해 굽는다.
const HEAD_LOCAL_OFFSET := Vector2(0.5, 23.3)
const BUILD_ICON_SIZE := Vector2(42.0, 42.0)
const MISSILE_LENGTH := 64.0
const MISSILE_HEIGHT := 24.0

static var _body_mesh: ArrayMesh = null
static var _head_mesh: ArrayMesh = null
static var _missile_mesh: ArrayMesh = null
static var _icon_mesh: ArrayMesh = null
static var _blueprint_meshes: Array[ArrayMesh] = []
static var _soft_disc: Texture2D = null
static var _menu_panel_style: StyleBoxFlat = null
static var _menu_glow_style: StyleBoxFlat = null
static var _menu_border_style: StyleBoxFlat = null
static var _menu_border_hover_style: StyleBoxFlat = null
static var _menu_border_dim_style: StyleBoxFlat = null


class MeshBuilder:
	extends RefCounted

	var verts := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var offset := Vector2.ZERO
	var clip_rect := Rect2()

	func add_polygon(points: PackedVector2Array, color: Color) -> void:
		var shifted := PackedVector2Array()
		for point: Vector2 in points:
			shifted.append(point + offset)
		if clip_rect.has_area():
			var clip := PackedVector2Array([
				clip_rect.position,
				Vector2(clip_rect.end.x, clip_rect.position.y),
				clip_rect.end,
				Vector2(clip_rect.position.x, clip_rect.end.y),
			])
			for piece: PackedVector2Array in Geometry2D.intersect_polygons(shifted, clip):
				_append_polygon(piece, color)
			return
		_append_polygon(shifted, color)

	func _append_polygon(points: PackedVector2Array, color: Color) -> void:
		if points.size() < 3:
			return
		var triangles := Geometry2D.triangulate_polygon(points)
		if triangles.is_empty():
			return
		var base := verts.size()
		for point: Vector2 in points:
			verts.append(point)
			colors.append(color)
		for index: int in triangles:
			indices.append(base + index)

	func add_quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2, color: Color) -> void:
		add_polygon(PackedVector2Array([a, b, c, d]), color)

	func add_rect(rect: Rect2, color: Color) -> void:
		add_quad(rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y), color)

	func add_rounded_rect(rect: Rect2, radius: float, color: Color) -> void:
		var r := minf(radius, minf(rect.size.x, rect.size.y) * 0.5)
		if r <= 0.5:
			add_rect(rect, color)
			return
		var points := PackedVector2Array()
		var corners := [
			[rect.position + Vector2(rect.size.x - r, r), -PI * 0.5],
			[rect.end - Vector2(r, r), 0.0],
			[rect.position + Vector2(r, rect.size.y - r), PI * 0.5],
			[rect.position + Vector2(r, r), PI],
		]
		for corner: Array in corners:
			var center: Vector2 = corner[0]
			var start_angle: float = corner[1]
			for step in range(4):
				var angle := start_angle + PI * 0.5 * float(step) / 3.0
				points.append(center + Vector2(cos(angle), sin(angle)) * r)
		add_polygon(points, color)

	func add_rect_outline(rect: Rect2, width: float, color: Color) -> void:
		# pygame.draw.rect(width) 처럼 테두리가 사각형 안쪽으로 들어간다.
		var w := minf(width, minf(rect.size.x, rect.size.y) * 0.5)
		add_rect(Rect2(rect.position, Vector2(rect.size.x, w)), color)
		add_rect(Rect2(Vector2(rect.position.x, rect.end.y - w), Vector2(rect.size.x, w)), color)
		add_rect(Rect2(Vector2(rect.position.x, rect.position.y + w), Vector2(w, rect.size.y - w * 2.0)), color)
		add_rect(Rect2(Vector2(rect.end.x - w, rect.position.y + w), Vector2(w, rect.size.y - w * 2.0)), color)

	func add_polyline(points: PackedVector2Array, closed: bool, width: float, color: Color) -> void:
		var count := points.size()
		if count < 2:
			return
		var segment_count := count if closed else count - 1
		for index in range(segment_count):
			add_segment(points[index], points[(index + 1) % count], width, color)

	func add_segment(a: Vector2, b: Vector2, width: float, color: Color) -> void:
		var direction := b - a
		if direction.length_squared() <= 0.000001:
			return
		var unit := direction.normalized()
		var normal := Vector2(-unit.y, unit.x) * width * 0.5
		var extend := unit * width * 0.5
		add_quad(a - extend + normal, b + extend + normal, b + extend - normal, a - extend - normal, color)

	func add_circle(center: Vector2, radius: float, color: Color, segments: int = 20) -> void:
		var points := PackedVector2Array()
		for index in range(segments):
			var angle := TAU * float(index) / float(segments)
			points.append(center + Vector2(cos(angle), sin(angle)) * radius)
		add_polygon(points, color)

	func is_empty() -> bool:
		return indices.is_empty()

	func build() -> ArrayMesh:
		var mesh := ArrayMesh.new()
		if indices.is_empty():
			return mesh
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_INDEX] = indices
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return mesh


static func prewarm() -> void:
	if _body_mesh == null:
		_body_mesh = _build_body_mesh()
	if _head_mesh == null:
		_head_mesh = _build_head_mesh()
	if _missile_mesh == null:
		_missile_mesh = _build_missile_mesh()
	if _icon_mesh == null:
		_icon_mesh = _build_icon_mesh()
	if _blueprint_meshes.is_empty():
		for step in range(BLUEPRINT_STEPS + 1):
			_blueprint_meshes.append(_build_blueprint_mesh(float(step) / float(BLUEPRINT_STEPS)))
	if _soft_disc == null:
		_soft_disc = _build_soft_disc()
	if _menu_panel_style == null:
		_menu_panel_style = _make_style(Color8(15, 20, 30, 180), 12, 0, Color.TRANSPARENT)
		_menu_glow_style = _make_style(Color8(255, 220, 120, 60), 16, 0, Color.TRANSPARENT)
		_menu_border_style = _make_style(Color.TRANSPARENT, 14, 2, Color8(90, 150, 240, 220))
		_menu_border_hover_style = _make_style(Color.TRANSPARENT, 14, 4, Color8(255, 230, 120, 255))
		_menu_border_dim_style = _make_style(Color.TRANSPARENT, 14, 2, Color8(60, 70, 90, 160))


static func is_prewarmed() -> bool:
	return _body_mesh != null and _head_mesh != null and _missile_mesh != null and not _blueprint_meshes.is_empty()


static func get_blueprint_step(progress_ratio: float) -> int:
	return clampi(int(clampf(progress_ratio, 0.0, 1.0) * float(BLUEPRINT_STEPS)), 0, BLUEPRINT_STEPS)


# 완성된 화차: 플레이어 스프라이트 바로 앞 슬롯(링펫 몸통 훅)에서 그려 벼리가 그 앞에 선다.
static func draw_ground(canvas: Object, view: Dictionary, shake_offset: Vector2) -> void:
	if canvas == null or not is_prewarmed():
		return
	if bool(view.get("turret_active", false)):
		_draw_turret(canvas, view, shake_offset)


static func _draw_blueprint(canvas: Object, view: Dictionary, shake_offset: Vector2) -> void:
	var rect: Rect2 = view.get("blueprint_rect", Rect2())
	var ratio := clampf(float(view.get("build_ratio", 0.0)), 0.0, 1.0)
	var origin := rect.position + shake_offset
	var mesh: ArrayMesh = _blueprint_meshes[get_blueprint_step(ratio)]
	canvas.draw_mesh(mesh, null, Transform2D(0.0, origin))
	if ratio >= 0.80 and bool(view.get("weld_spark_on", false)):
		var spark_color := Color8(255, 220, 120, 160)
		var head_h := int(10.0 * minf(1.0, (ratio - 0.80) / 0.15))
		var spark_y := 4.0 + 8.0 + float(head_h) + 2.0
		var reveal_top := BLUEPRINT_SIZE.y - float(int(BLUEPRINT_SIZE.y * ratio))
		if spark_y >= reveal_top:
			for dx: float in [-6.0, 0.0, 6.0]:
				var start := origin + Vector2(23.0 + dx, spark_y)
				canvas.draw_line(start, start + Vector2(2.0, -4.0), spark_color, 1.0)
	# 진행 게이지(원본 6px 막대, 청사진 위 6px).
	var gauge := Rect2(rect.position.x, rect.position.y - 12.0, rect.size.x, 6.0)
	gauge.position += shake_offset
	canvas.draw_rect(gauge.grow(2.0), Color8(40, 50, 70))
	if ratio > 0.0:
		canvas.draw_rect(Rect2(gauge.position, Vector2(float(int(gauge.size.x * ratio)), gauge.size.y)), Color8(220, 180, 80))
	canvas.draw_rect(gauge, Color8(110, 120, 140), false, 1.0)


static func _draw_turret(canvas: Object, view: Dictionary, shake_offset: Vector2) -> void:
	var rect: Rect2 = view.get("turret_rect", Rect2())
	var midbottom := Vector2(rect.get_center().x, rect.end.y) + shake_offset
	canvas.draw_mesh(_body_mesh, null, Transform2D(0.0, midbottom))
	var angle := float(view.get("display_angle", -PI * 0.5))
	var pivot := get_head_pivot(rect, angle, float(view.get("recoil_offset", 0.0))) + shake_offset
	# 원본 rotozoom(-deg + 90): 화면에서 반시계 (90 - deg)도 = Godot 회전 (deg - 90)도.
	canvas.draw_mesh(_head_mesh, null, Transform2D(angle - PI * 0.5, pivot))
	var flash := float(view.get("hit_flash", 0.0))
	if flash > 0.0:
		canvas.draw_rect(Rect2(rect.position + shake_offset, rect.size), Color(1.0, 1.0, 1.0, 0.45 * flash))


static func get_head_pivot(turret_rect: Rect2, display_angle: float, recoil_offset: float) -> Vector2:
	var forward := Vector2(cos(display_angle), sin(display_angle))
	return Vector2(turret_rect.get_center().x, turret_rect.position.y + HEAD_PIVOT_OFFSET * SY) - forward * recoil_offset


# 초식 툴팁 미리보기: 같은 구운 메시를 축소해 그린다(미리보기 창 좌표, scale = 축소 배율).
static func draw_preview_turret(canvas: Object, midbottom: Vector2, aim_angle: float, scale: float) -> void:
	if canvas == null or not is_prewarmed():
		return
	canvas.draw_mesh(_body_mesh, null, Transform2D(0.0, Vector2(scale, scale), 0.0, midbottom))
	var pivot := Vector2(midbottom.x, midbottom.y - (TURRET_SIZE.y - HEAD_PIVOT_OFFSET * SY) * scale)
	canvas.draw_mesh(_head_mesh, null, Transform2D(aim_angle - PI * 0.5, Vector2(scale, scale), 0.0, pivot))


static func get_preview_muzzle(midbottom: Vector2, aim_angle: float, scale: float) -> Vector2:
	var pivot := Vector2(midbottom.x, midbottom.y - (TURRET_SIZE.y - HEAD_PIVOT_OFFSET * SY) * scale)
	return pivot + Vector2(cos(aim_angle), sin(aim_angle)) * MUZZLE_LENGTH * SX * scale


static func draw_preview_blueprint(canvas: Object, midbottom: Vector2, ratio: float, scale: float) -> void:
	if canvas == null or not is_prewarmed():
		return
	var origin := midbottom - Vector2(BLUEPRINT_SIZE.x * 0.5, BLUEPRINT_SIZE.y) * scale
	canvas.draw_mesh(_blueprint_meshes[get_blueprint_step(ratio)], null, Transform2D(0.0, Vector2(scale, scale), 0.0, origin))
	var gauge := Rect2(origin + Vector2(0.0, -12.0 * scale), Vector2(BLUEPRINT_SIZE.x, 6.0) * scale)
	canvas.draw_rect(gauge.grow(2.0 * scale), Color8(40, 50, 70))
	canvas.draw_rect(Rect2(gauge.position, Vector2(gauge.size.x * clampf(ratio, 0.0, 1.0), gauge.size.y)), Color8(220, 180, 80))


static func draw_preview_missile(canvas: Object, pos: Vector2, angle: float, scale: float) -> void:
	if canvas == null or not is_prewarmed():
		return
	canvas.draw_mesh(_missile_mesh, null, Transform2D(angle, Vector2(scale, scale), 0.0, pos))


static func get_muzzle_point(turret_rect: Rect2, display_angle: float, recoil_offset: float) -> Vector2:
	var forward := Vector2(cos(display_angle), sin(display_angle))
	return get_head_pivot(turret_rect, display_angle, recoil_offset) + forward * MUZZLE_LENGTH * SX


# 앞 레이어: 청사진·연기·미사일·건설 HUD. 청사진은 벼리 발밑에 놓이므로 벼리 앞에 그려야 망치질하는 동안
# 진행이 보인다(뒤에 두면 몸에 가려진다).
static func draw_overlay(canvas: Object, view: Dictionary, shake_offset: Vector2) -> void:
	if canvas == null or not is_prewarmed():
		return
	if bool(view.get("blueprint_active", false)):
		_draw_blueprint(canvas, view, shake_offset)
	var puffs: Array = view.get("smoke_puffs", [])
	for puff_value: Variant in puffs:
		var puff: Dictionary = puff_value
		var life := float(puff.get("life", 0.0))
		var max_life := maxf(0.001, float(puff.get("max_life", 1.0)))
		var fade := clampf(life / max_life, 0.0, 1.0)
		var size := float(puff.get("size", 10.0)) * (1.6 - 0.6 * fade)
		var tint: Color = puff.get("color", Color8(150, 145, 140))
		tint.a *= 0.75 * fade
		var pos: Vector2 = puff.get("pos", Vector2.ZERO)
		canvas.draw_texture_rect(_soft_disc, Rect2(pos + shake_offset - Vector2(size, size), Vector2(size, size) * 2.0), false, tint)
	var missiles: Array = view.get("missiles", [])
	for missile_value: Variant in missiles:
		var missile: Dictionary = missile_value
		var pos: Vector2 = missile.get("pos", Vector2.ZERO)
		var vel: Vector2 = missile.get("vel", Vector2.RIGHT)
		var angle := vel.angle() if vel.length_squared() > 0.0001 else 0.0
		canvas.draw_mesh(_missile_mesh, null, Transform2D(angle, pos + shake_offset))
	if bool(view.get("menu_open", false)):
		_draw_build_menu(canvas, view)


static func get_menu_icon_rect(player_center_x: float, player_top: float) -> Rect2:
	var center := Vector2(player_center_x, maxf(60.0, player_top - 60.0))
	return Rect2(center - BUILD_ICON_SIZE * 0.5, BUILD_ICON_SIZE)


static func _draw_build_menu(canvas: Object, view: Dictionary) -> void:
	var icon_rect: Rect2 = view.get("menu_icon_rect", Rect2())
	if not icon_rect.has_area():
		return
	var available := bool(view.get("menu_turret_available", true))
	var hovered := available and bool(view.get("menu_hovered", false))
	canvas.draw_style_box(_menu_panel_style, icon_rect.grow(9.0))
	if hovered:
		canvas.draw_style_box(_menu_glow_style, icon_rect.grow(14.0))
		canvas.draw_style_box(_menu_border_hover_style, icon_rect.grow(11.0))
	else:
		var border := _menu_border_style if available else _menu_border_dim_style
		canvas.draw_style_box(border, icon_rect.grow(11.0))
	var icon_center := icon_rect.get_center()
	canvas.draw_mesh(_icon_mesh, null, Transform2D(0.0, icon_center), Color(1.0, 1.0, 1.0, 1.0) if available else Color(0.42, 0.42, 0.42, 1.0))
	var font: Font = ThemeDB.fallback_font
	if font != null:
		# 아이콘 속 "1"(원본 _create_turret_icon 의 cy-24 자리).
		_draw_centered_text(canvas, font, "1", icon_center + Vector2(0.0, -20.0), 11, Color.WHITE)
		# 좌상단 숫자 배지: 흰 원 + 검은 테 + 검은 숫자.
		var badge := icon_rect.position + Vector2(6.0, 6.0)
		canvas.draw_circle(badge, 8.0, Color.WHITE)
		canvas.draw_arc(badge, 7.0, 0.0, TAU, 20, Color.BLACK, 2.0)
		_draw_centered_text(canvas, font, "1", badge, 11, Color.BLACK)
		# 이름표: 원본은 마지막 옵션 이름만 그리는 버그가 있었다. 화차 하나를 아이콘 위 12px 에 그린다.
		var label := str(view.get("menu_label", "화차"))
		var label_size := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 14)
		var label_pos := Vector2(icon_center.x - label_size.x * 0.5, icon_rect.position.y - 12.0 - 2.0)
		canvas.draw_string_outline(font, label_pos, label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 14, 4, Color(0.0, 0.0, 0.0, 0.75))
		canvas.draw_string(font, label_pos, label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 14, Color.WHITE if available else Color8(150, 150, 150))


static func _draw_centered_text(canvas: Object, font: Font, text: String, center: Vector2, font_size: int, color: Color) -> void:
	var text_size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size)
	var ascent := font.get_ascent(font_size)
	var descent := font.get_descent(font_size)
	var baseline := center.y + (ascent - descent) * 0.5
	canvas.draw_string(font, Vector2(center.x - text_size.x * 0.5, baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, color)


static func _make_style(fill: Color, radius: int, border: int, border_color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.draw_center = fill.a > 0.0
	style.set_corner_radius_all(radius)
	style.set_border_width_all(border)
	style.border_color = border_color
	style.anti_aliasing = true
	return style


static func _build_soft_disc() -> Texture2D:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
	gradient.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	gradient.add_point(0.55, Color(1.0, 1.0, 1.0, 0.55))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 32
	texture.height = 32
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture


# 몸체(받침대·다리·발톱·몸통·기둥): 포탑 rect 의 아래 가운데를 원점으로 굽는다.
static func _build_body_mesh() -> ArrayMesh:
	var builder := MeshBuilder.new()
	var top := -TURRET_SIZE.y
	var left := -TURRET_SIZE.x * 0.5
	var right := TURRET_SIZE.x * 0.5
	var border_width := 2.0
	var base := _points([[-36.0 * SX, -6.0 * SY], [36.0 * SX, -6.0 * SY], [24.0 * SX, 8.0 * SY], [-24.0 * SX, 8.0 * SY]])
	builder.add_polygon(base, Color8(66, 60, 92))
	builder.add_polyline(base, true, border_width, Color8(130, 122, 170))
	var left_leg := _points([[left + 2.0 * SX, -12.0 * SY], [left - 12.0 * SX, -42.0 * SY], [left - 6.0 * SX, -60.0 * SY], [left + 10.0 * SX, -34.0 * SY]])
	var right_leg := _points([[right - 2.0 * SX, -12.0 * SY], [right + 12.0 * SX, -42.0 * SY], [right + 6.0 * SX, -60.0 * SY], [right - 10.0 * SX, -34.0 * SY]])
	builder.add_polygon(left_leg, Color8(178, 182, 206))
	builder.add_polygon(right_leg, Color8(178, 182, 206))
	builder.add_polyline(left_leg, false, border_width, Color8(82, 86, 120))
	builder.add_polyline(right_leg, false, border_width, Color8(82, 86, 120))
	var left_claw := _points([[-18.0 * SX, -26.0 * SY], [-40.0 * SX, -8.0 * SY], [-26.0 * SX, 4.0 * SY], [-10.0 * SX, -14.0 * SY]])
	var right_claw := _mirror(left_claw)
	builder.add_polygon(left_claw, Color8(204, 68, 76))
	builder.add_polygon(right_claw, Color8(204, 68, 76))
	builder.add_polyline(left_claw, true, border_width, Color8(255, 220, 130))
	builder.add_polyline(right_claw, true, border_width, Color8(255, 220, 130))
	var torso := _symmetric([[-18.0 * SX, -46.0 * SY], [-28.0 * SX, top + 48.0 * SY], [-14.0 * SX, top + 22.0 * SY], [-6.0 * SX, top + 12.0 * SY]])
	var inner_torso := _symmetric([[-12.0 * SX, -44.0 * SY], [-20.0 * SX, top + 46.0 * SY], [-10.0 * SX, top + 26.0 * SY], [-2.0 * SX, top + 16.0 * SY]])
	builder.add_polygon(torso, Color8(228, 238, 255))
	builder.add_polygon(inner_torso, Color8(210, 70, 78))
	builder.add_polyline(torso, true, border_width, Color8(70, 40, 60))
	var column := Rect2(-8.0, float(int(top + 26.0 * SY)), 16.0, 28.0)
	builder.add_rounded_rect(column, 4.0, Color8(86, 96, 138))
	builder.add_rounded_rect(Rect2(column.position + Vector2(3.0, 4.0), Vector2(9.0, 19.0)), 3.0, Color8(158, 198, 255))
	return builder.build()


# 머리: 원본 머리 표면에 그리는 순서 그대로(몸통 → 코어 판 → 테두리 → 클로 → 포신 → 코어 원
# → 총구 → 방열구) + 화면 쪽 총구 선·광채(전방 = 머리 좌표 +y).
static func _build_head_mesh() -> ArrayMesh:
	var builder := MeshBuilder.new()
	builder.offset = HEAD_LOCAL_OFFSET
	var body := _points([[-12.0 * SX, 12.0 * SY], [-24.0 * SX, -10.0 * SY], [-10.0 * SX, -34.0 * SY], [-4.0 * SX, -48.0 * SY], [0.0, -54.0 * SY], [4.0 * SX, -48.0 * SY], [10.0 * SX, -34.0 * SY], [24.0 * SX, -10.0 * SY], [12.0 * SX, 12.0 * SY]])
	var core := _points([[-10.0 * SX, 10.0 * SY], [-18.0 * SX, -8.0 * SY], [-6.0 * SX, -30.0 * SY], [0.0, -40.0 * SY], [6.0 * SX, -30.0 * SY], [18.0 * SX, -8.0 * SY], [10.0 * SX, 10.0 * SY]])
	builder.add_polygon(body, Color8(228, 238, 255))
	builder.add_polygon(core, Color8(210, 70, 78))
	builder.add_polyline(body, true, 2.0, Color8(70, 40, 60))
	var left_claw := _points([[-18.0 * SX, 8.0 * SY], [-36.0 * SX, 18.0 * SY], [-28.0 * SX, 30.0 * SY], [-12.0 * SX, 20.0 * SY]])
	var right_claw := _mirror(left_claw)
	builder.add_polygon(left_claw, Color8(204, 68, 76))
	builder.add_polygon(right_claw, Color8(204, 68, 76))
	builder.add_polyline(left_claw, true, 2.0, Color8(255, 220, 130))
	builder.add_polyline(right_claw, true, 2.0, Color8(255, 220, 130))
	var left_cannon := _points([[-16.0 * SX, -14.0 * SY], [-32.0 * SX, -32.0 * SY], [-26.0 * SX, -48.0 * SY], [-10.0 * SX, -30.0 * SY]])
	var right_cannon := _mirror(left_cannon)
	builder.add_polygon(left_cannon, Color8(242, 182, 62))
	builder.add_polygon(right_cannon, Color8(242, 182, 62))
	builder.add_polyline(left_cannon, true, 2.0, Color8(70, 40, 8))
	builder.add_polyline(right_cannon, true, 2.0, Color8(70, 40, 8))
	var core_center := Vector2(0.0, -12.0 * SY)
	builder.add_circle(core_center, 10.0, Color8(40, 200, 255, 180))
	builder.add_circle(core_center, 5.0, Color8(255, 255, 255, 200), 14)
	var muzzle := Rect2(Vector2(-3.5, -54.0 * SY - 9.0), Vector2(7.0, 18.0))
	builder.add_rounded_rect(muzzle, 2.0, Color8(94, 206, 255))
	builder.add_rect_outline(muzzle, 1.0, Color8(16, 36, 64))
	builder.add_rounded_rect(Rect2(Vector2(-10.5, 2.0 * SY - 5.5), Vector2(21.0, 11.0)), 3.0, Color8(150, 150, 168, 190))
	# 화면 쪽 총구 선·광채(원본 BLEND_ADD 원 두 겹은 일반 혼합의 밝은 원으로 옮긴다).
	builder.offset = Vector2.ZERO
	var muzzle_distance := MUZZLE_LENGTH * SX
	builder.add_circle(Vector2(0.0, muzzle_distance), 19.0, Color(0.42, 0.82, 1.0, 0.50), 24)
	builder.add_circle(Vector2(0.0, muzzle_distance), 9.0, Color(1.0, 1.0, 1.0, 0.80), 18)
	builder.add_segment(Vector2(0.0, muzzle_distance), Vector2(0.0, muzzle_distance + 6.0 * SX), 2.0, Color8(180, 240, 255))
	return builder.build()


# 일반 미사일: ui/blacksmith_missile.png(64x24, 코가 왼쪽)를 코가 +x 를 향하도록 뒤집어 옮긴다.
# 그림 x 를 local x = 32 - 그림 x 로 바꾼다.
static func _build_missile_mesh() -> ArrayMesh:
	var builder := MeshBuilder.new()
	builder.offset = Vector2(0.0, -MISSILE_HEIGHT * 0.5)
	var outline := Color8(70, 32, 36)
	# 꼬리 노즐(회색 사다리꼴).
	builder.add_polygon(_points([[32.0 - 55.0, 7.0], [32.0 - 64.0, 4.0], [32.0 - 64.0, 20.0], [32.0 - 55.0, 17.0]]), Color8(96, 100, 104))
	builder.add_polygon(_points([[32.0 - 55.0, 8.0], [32.0 - 60.0, 7.0], [32.0 - 60.0, 17.0], [32.0 - 55.0, 16.0]]), Color8(140, 128, 104))
	# 날개(위·아래 붉은 핀).
	var fin_top := _points([[32.0 - 41.0, 6.0], [32.0 - 46.0, 0.0], [32.0 - 51.0, 0.0], [32.0 - 51.0, 6.0]])
	var fin_bottom := _points([[32.0 - 41.0, 18.0], [32.0 - 46.0, 24.0], [32.0 - 51.0, 24.0], [32.0 - 51.0, 18.0]])
	builder.add_polygon(fin_top, Color8(190, 62, 62))
	builder.add_polygon(fin_bottom, Color8(190, 62, 62))
	builder.add_polyline(fin_top, true, 1.0, Color8(110, 30, 32))
	builder.add_polyline(fin_bottom, true, 1.0, Color8(110, 30, 32))
	# 몸통: 앞은 흰빛, 뒤는 분홍빛(꼭짓점 색 그라데이션).
	var body_start := 32.0 - 9.0
	var body_end := 32.0 - 43.0
	var base := builder.verts.size()
	for point: Vector2 in [Vector2(body_start, 6.0), Vector2(body_end, 6.0), Vector2(body_end, 18.0), Vector2(body_start, 18.0)]:
		builder.verts.append(point + builder.offset)
	builder.colors.append_array(PackedColorArray([Color8(232, 234, 246), Color8(240, 150, 156), Color8(240, 150, 156), Color8(232, 234, 246)]))
	builder.indices.append_array(PackedInt32Array([base, base + 1, base + 2, base, base + 2, base + 3]))
	builder.add_segment(Vector2(body_start, 6.0), Vector2(body_end, 6.0), 1.0, outline)
	builder.add_segment(Vector2(body_start, 18.0), Vector2(body_end, 18.0), 1.0, outline)
	# 가운데 회색 줄과 짙은 갈비 세 개.
	builder.add_segment(Vector2(32.0 - 10.0, 10.5), Vector2(32.0 - 40.0, 10.5), 1.0, Color8(150, 150, 162))
	for rib_x: float in [14.5, 24.5, 34.5]:
		builder.add_segment(Vector2(32.0 - rib_x, 8.0), Vector2(32.0 - rib_x, 16.0), 1.4, Color8(96, 98, 120))
	# 구리 띠·크림 상자와 흰 십자.
	builder.add_rect(Rect2(Vector2(32.0 - 50.0, 6.0), Vector2(7.0, 12.0)), Color8(180, 110, 70))
	builder.add_rect(Rect2(Vector2(32.0 - 55.5, 8.5), Vector2(5.5, 7.0)), Color8(236, 222, 182))
	builder.add_rect(Rect2(Vector2(32.0 - 53.5, 10.0), Vector2(1.5, 4.0)), Color.WHITE)
	builder.add_rect(Rect2(Vector2(32.0 - 54.5, 11.25), Vector2(3.5, 1.5)), Color.WHITE)
	# 코: 흰 삼각형.
	var nose := _points([[32.0 - 9.0, 6.0], [32.0 - 2.0, 12.0], [32.0 - 9.0, 18.0]])
	builder.add_polygon(nose, Color8(238, 240, 250))
	builder.add_polyline(nose, false, 1.0, Color8(120, 120, 140))
	return builder.build()


# 건설 HUD 아이콘(원본 _create_turret_icon 42x42): 아이콘 가운데를 원점으로. 원본 표면 밖으로 나간
# 포신 윗부분·끝 구슬은 잘려 보이지 않았으므로 같은 42x42 상자로 자른다.
static func _build_icon_mesh() -> ArrayMesh:
	var builder := MeshBuilder.new()
	builder.offset = Vector2(-21.0, -21.0)
	builder.clip_rect = Rect2(Vector2(-21.0, -21.0), BUILD_ICON_SIZE)
	var cx := 21.0
	var cy := 25.0
	builder.add_rounded_rect(Rect2(cx - 12.0, cy + 4.0, 24.0, 8.0), 4.0, Color8(70, 55, 35))
	builder.add_rounded_rect(Rect2(cx - 10.0, cy - 14.0, 20.0, 24.0), 6.0, Color8(130, 120, 110))
	builder.add_rounded_rect(Rect2(cx - 6.0, cy - 10.0, 12.0, 16.0), 4.0, Color8(90, 80, 70))
	builder.add_segment(Vector2(cx, cy - 20.0), Vector2(cx, cy - 36.0), 5.0, Color8(210, 180, 90))
	builder.add_circle(Vector2(cx, cy - 36.0), 6.0, Color8(235, 205, 120))
	return builder.build()


# 청사진 한 단계(원본은 진행도 10% 단위로 표면을 캐시했다): 청사진 rect 왼쪽 위가 원점.
static func _build_blueprint_mesh(ratio: float) -> ArrayMesh:
	var builder := MeshBuilder.new()
	var w := BLUEPRINT_SIZE.x
	var h := BLUEPRINT_SIZE.y
	builder.clip_rect = Rect2(Vector2.ZERO, BLUEPRINT_SIZE)
	var stage_float := ratio * 3.0
	var stage_index := mini(2, int(stage_float))
	var stage_alpha := stage_float - float(stage_index)
	var ground := Rect2(2.0, h - 10.0, w - 4.0, 10.0)
	builder.add_rounded_rect(ground, 3.0, Color8(90, 70, 55))
	builder.add_rect_outline(Rect2(0.0, h - 11.0, w, 12.0), 2.0, Color8(70, 55, 40))
	builder.add_rounded_rect(Rect2(6.0, h - 14.0, w - 12.0, 12.0), 3.0, Color8(120, 95, 70, 200))
	for stake_x: float in [6.0, w - 8.0]:
		for stake_y: float in [h - 12.0, h - 6.0]:
			builder.add_rect(Rect2(stake_x, stake_y, 4.0, 8.0), Color8(110, 85, 65))
	builder.add_segment(Vector2(8.0, h - 8.0), Vector2(w - 8.0, h - 8.0), 2.0, Color8(160, 130, 95))
	if stage_index >= 1:
		for post_x: float in [8.0, float(int(w / 2.0)), w - 8.0]:
			builder.add_rect(Rect2(post_x - 2.0, 4.0, 4.0, h - 16.0), Color8(120, 100, 80))
		builder.add_rect(Rect2(10.0, 8.0, w - 20.0, 6.0), Color8(150, 120, 90))
		builder.add_rect(Rect2(14.0, 20.0, w - 28.0, 4.0), Color8(135, 105, 80))
		for beam_y: float in [20.0, 28.0 + float(int(8.0 * stage_alpha))]:
			builder.add_segment(Vector2(10.0, beam_y), Vector2(w - 10.0, beam_y), 3.0, Color8(160, 125, 90))
	if stage_index >= 2:
		var wall_height := float(maxi(8, int(18.0 * (0.4 + 0.6 * stage_alpha))))
		var wall := Rect2(12.0, h - 18.0 - wall_height, w - 24.0, wall_height)
		builder.add_rect(wall, Color8(165, 140, 110))
		builder.add_rect_outline(wall, 2.0, Color8(200, 180, 150))
		var roof_y := wall.position.y - 4.0
		builder.add_rect(Rect2(16.0, roof_y, w - 32.0, 4.0), Color8(145, 115, 85))
		var beam_step := float(int((w - 36.0) / 2.0))
		for index in range(3):
			var beam_x := 18.0 + float(index) * beam_step
			builder.add_segment(Vector2(beam_x, roof_y), Vector2(beam_x - 6.0, roof_y - 10.0), 2.0, Color8(110, 90, 70))
			builder.add_segment(Vector2(beam_x + beam_step, roof_y), Vector2(beam_x + beam_step + 6.0, roof_y - 10.0), 2.0, Color8(110, 90, 70))
	# 조립 부품: 진행도에 따라 받침대 → 지지대 → 몸통 → 머리·포신이 나타나고, 아래에서 위로 드러난다.
	var reveal_h := float(int(h * ratio))
	if reveal_h <= 0.0:
		return builder.build()
	builder.clip_rect = Rect2(0.0, h - reveal_h, w, reveal_h)
	var cx := float(int(w / 2.0))
	var bottom := h - 2.0
	var top := 4.0
	var build_alpha := int(60.0 + 140.0 * ratio)
	var edge_alpha := int(80.0 + 100.0 * ratio)
	if ratio >= 0.25:
		var base_h := float(maxi(4, int(6.0 + 6.0 * minf(1.0, (ratio - 0.25) / 0.15))))
		builder.add_polygon(_points([[cx - w * 0.34, bottom - base_h], [cx + w * 0.34, bottom - base_h], [cx + w * 0.22, bottom + 4.0], [cx - w * 0.22, bottom + 4.0]]), Color8(200, 208, 220, build_alpha))
		builder.add_segment(Vector2(float(int(cx - w * 0.34)), bottom - base_h), Vector2(float(int(cx + w * 0.34)), bottom - base_h), 2.0, Color8(110, 120, 140, edge_alpha))
	if ratio >= 0.40:
		var leg_h := float(maxi(10, int(20.0 * minf(1.0, (ratio - 0.40) / 0.20))))
		var left_leg := _points([[cx - w * 0.36, bottom - 8.0], [cx - w * 0.46, bottom - leg_h - 10.0], [cx - w * 0.40, bottom - leg_h - 26.0], [cx - w * 0.24, bottom - 14.0]])
		var right_leg := PackedVector2Array()
		for point: Vector2 in left_leg:
			right_leg.append(Vector2(cx * 2.0 - point.x, point.y))
		builder.add_polygon(left_leg, Color8(186, 192, 210, build_alpha))
		builder.add_polygon(right_leg, Color8(186, 192, 210, build_alpha))
	if ratio >= 0.60:
		var torso_h := float(maxi(10, int(22.0 * minf(1.0, (ratio - 0.60) / 0.20))))
		var torso_w := float(int(w * 0.36))
		var torso := Rect2(cx - float(int(torso_w / 2.0)), bottom - 18.0 - torso_h, torso_w, torso_h)
		builder.add_rect(torso, Color8(220, 234, 250, build_alpha))
		builder.add_rect_outline(torso, 2.0, Color8(120, 130, 160, edge_alpha))
	if ratio >= 0.80:
		var head_w := float(int(w * 0.22))
		var head_h := float(int(10.0 * minf(1.0, (ratio - 0.80) / 0.15)))
		var head := Rect2(cx - float(int(head_w / 2.0)), top + 8.0, head_w, head_h)
		if head_h > 0.0:
			builder.add_rect(head, Color8(230, 210, 210, build_alpha))
		var barrel_len := float(int(w * 0.28 * minf(1.0, (ratio - 0.80) / 0.20)))
		var barrel_y := head.position.y + float(int(head_h / 2.0))
		builder.add_segment(Vector2(cx, barrel_y), Vector2(cx, barrel_y - barrel_len), 2.0, Color8(220, 180, 120, edge_alpha))
	return builder.build()


static func _points(values: Array) -> PackedVector2Array:
	var result := PackedVector2Array()
	for value: Array in values:
		result.append(Vector2(float(value[0]), float(value[1])))
	return result


static func _mirror(points: PackedVector2Array) -> PackedVector2Array:
	var result := PackedVector2Array()
	for point: Vector2 in points:
		result.append(Vector2(-point.x, point.y))
	return result


# 왼쪽 절반 점(위에서 아래 순서 아님, 원본 나열 순서)을 받아 원본처럼 왼쪽 → 오른쪽 거울 순서로 잇는다.
static func _symmetric(left_half: Array) -> PackedVector2Array:
	var result := _points(left_half)
	for index in range(left_half.size() - 1, -1, -1):
		var value: Array = left_half[index]
		result.append(Vector2(-float(value[0]), float(value[1])))
	return result
