extends SceneTree

# 2026-09-20: 3층 중앙 봉인 석상 = 기존 쿠로미식 절차 드로우 위에 연묘 계열 고양이 영물 봉인 석상을 겹 단위로 치환
# (사용자 2차 피드백: 2층식 비트맵 원판이 아니라 쿠로미 스타일 차용 — 공 움직임에 따라 꼬리가 움직여야 한다).
# 계약: 중앙에 텍스처 원판 없음. 봉인 상태 = 감은 돌눈·황동 엽전 원판·옥 봉인패·목줄 방울·한지 부적 띠·돌 꼬리.
# 각성 상태 = 호박빛 눈 + 공을 추적하는 동공, 공 반대편에서 나와 공 위치를 따라 옮겨가는 꼬리, 꼬리채찍 활성 시 꼬리 숨김,
# 먹기/뱉기 오버레이 유지, 3점 각성 중 진행도 링.
const Renderer := preload("res://scripts/stages/stage3/stage3_playfield_renderer.gd")

const WIDE := 1334.0
const HEIGHT := 750.0
const CENTER := Vector2(667.0, 375.0)
const HEAD := 36.0  # size 60 × 0.6

var _failures: Array[String] = []


class Recorder extends RefCounted:
	var calls: Array = []
	func draw_rect(rect: Rect2, color: Color, filled: bool = true, _width: float = -1.0, _aa: bool = false) -> void:
		calls.append({"kind": "rect", "rect": rect, "color": color, "filled": filled})
	func draw_texture_rect(texture: Texture2D, rect: Rect2, _tile: bool, color: Color = Color.WHITE, _transpose: bool = false) -> void:
		calls.append({"kind": "texture", "rect": rect, "color": color, "texture": texture})
	func draw_texture_rect_region(texture: Texture2D, rect: Rect2, source: Rect2, color: Color = Color.WHITE, _transpose: bool = false, _clip: bool = true) -> void:
		calls.append({"kind": "texture_region", "rect": rect, "source": source, "color": color, "texture": texture})
	func draw_line(from: Vector2, to: Vector2, color: Color, _width: float = -1.0, _aa: bool = false) -> void:
		calls.append({"kind": "line", "from": from, "to": to, "color": color})
	func draw_polyline(points: PackedVector2Array, color: Color, _width: float = -1.0, _aa: bool = false) -> void:
		calls.append({"kind": "polyline", "points": points, "color": color})
	func draw_circle(pos: Vector2, radius: float, color: Color, _filled: bool = true, _width: float = -1.0, _aa: bool = false) -> void:
		calls.append({"kind": "circle", "pos": pos, "radius": radius, "color": color})
	func draw_arc(pos: Vector2, radius: float, start: float, end: float, _points: int, color: Color, _width: float = -1.0, _aa: bool = false) -> void:
		calls.append({"kind": "arc", "pos": pos, "radius": radius, "start": start, "end": end, "color": color})
	func draw_colored_polygon(points: PackedVector2Array, color: Color, _uvs: PackedVector2Array = PackedVector2Array(), _texture: Texture2D = null) -> void:
		calls.append({"kind": "polygon", "points": points, "color": color})
	func draw_polygon(points: PackedVector2Array, colors: PackedColorArray, _uvs: PackedVector2Array = PackedVector2Array(), _texture: Texture2D = null) -> void:
		calls.append({"kind": "polygon", "points": points, "color": colors[0] if colors.size() > 0 else Color.WHITE})
	func draw_primitive(points: PackedVector2Array, colors: PackedColorArray, _uvs: PackedVector2Array, _texture: Texture2D = null) -> void:
		calls.append({"kind": "primitive", "points": points, "color": colors[0] if colors.size() > 0 else Color.WHITE})
	func draw_set_transform(position: Vector2, rotation: float = 0.0, scale: Vector2 = Vector2.ONE) -> void:
		calls.append({"kind": "transform", "position": position, "rotation": rotation, "scale": scale})


func _init() -> void:
	_no_bitmap_plates()
	_sealed_layers()
	_awakened_tracks_ball()
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("stage3_center_seal_statue_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _adapt(path: String) -> GDScript:
	var script := GDScript.new()
	script.source_code = FileAccess.get_file_as_string(path).replace("canvas: CanvasItem", "canvas")
	_expect(script.reload() == OK, "production canvas adapter compiles " + path)
	return script


func _new_renderer() -> Object:
	var renderer: Object = _adapt("res://scripts/stages/stage3/stage3_playfield_renderer.gd").new()
	renderer.prewarm_assets()
	return renderer


func _context(extra: Dictionary) -> Dictionary:
	var context := {
		"width": WIDE,
		"height": HEIGHT,
		"game_offset": Vector2(0.0, 50.0),
		"render_scale": 1.0,
		"ball_pos": Vector2(900.0, 200.0),
	}
	context.merge(extra, true)
	return context


func _anchor(call: Dictionary) -> Vector2:
	match call.kind:
		"circle", "arc":
			return call.pos
		"line":
			return call.from
		"polygon", "polyline":
			var points: PackedVector2Array = call.points
			if points.is_empty():
				return Vector2(INF, INF)
			var sum := Vector2.ZERO
			for p in points:
				sum += p
			return sum / float(points.size())
	return Vector2(INF, INF)


func _count_near(canvas: Recorder, kind: String, point: Vector2, radius: float, color: Variant = null) -> int:
	var count := 0
	for call: Dictionary in canvas.calls:
		if call.kind != kind:
			continue
		if color != null and not (call.color as Color).is_equal_approx(color):
			continue
		if _anchor(call).distance_to(point) <= radius:
			count += 1
	return count


func _small_texture_calls(canvas: Recorder) -> int:
	var count := 0
	for call: Dictionary in canvas.calls:
		if (call.kind == "texture" or call.kind == "texture_region") and call.rect.size.x < 400.0:
			count += 1
	return count


func _no_bitmap_plates() -> void:
	var renderer: Object = _new_renderer()
	var renderer_script: Script = load("res://scripts/stages/stage3/stage3_playfield_renderer.gd")
	var constants: Dictionary = renderer_script.get_script_constant_map()
	_expect(not constants.has("STATUE_SEALED_ART_PATH") and not constants.has("STATUE_AWAKENED_ART_PATH"), "the center statue is procedural; no bitmap plate paths remain")
	_expect(not ("statue_sealed_texture" in renderer), "no statue plate texture field is prewarmed")
	var canvas := Recorder.new()
	renderer.draw(canvas, _context({"stage3_kuromi_petrified": true}), Vector2.ZERO)
	_expect(_small_texture_calls(canvas) == 0, "sealed draw issues no small texture plates around the ring")
	var awake := Recorder.new()
	renderer.draw(awake, _context({"stage3_kuromi_petrified": false, "stage3_kuromi_awakened": true}), Vector2.ZERO)
	_expect(_small_texture_calls(awake) == 0, "awakened draw issues no small texture plates around the ring")


func _sealed_layers() -> void:
	var renderer: Object = _new_renderer()
	var canvas := Recorder.new()
	renderer.draw(canvas, _context({"stage3_kuromi_petrified": true}), Vector2.ZERO)
	var coin := CENTER + Vector2(0.0, -HEAD * 1.42)
	_expect(_count_near(canvas, "circle", coin, 1.0, Renderer.STATUE_BRASS) >= 1, "brass coin seal hangs above the head between the ears")
	_expect(_count_near(canvas, "polygon", coin, 1.0, Renderer.STATUE_STONE_DARK) >= 1, "coin has its diamond hole")
	_expect(_count_near(canvas, "circle", CENTER + Vector2(0.0, HEAD * 1.24), 1.0, Renderer.STATUE_BRASS) >= 1, "collar bell hangs under the chin")
	_expect(_count_near(canvas, "polygon", CENTER + Vector2(0.0, -HEAD * 0.62), 1.0, Renderer.STATUE_JADE) >= 1, "jade seal plate sits on the forehead")
	_expect(_count_near(canvas, "polygon", CENTER + Vector2(-HEAD * 0.44, -HEAD * 0.02), HEAD * 0.4, Renderer.STATUE_HANJI) >= 1, "sealed statue wears the full hanji talisman strip")
	for side in [-1.0, 1.0]:
		_expect(_count_near(canvas, "polygon", CENTER + Vector2(side * HEAD * 0.62, -HEAD * 0.93), HEAD * 0.45) >= 3, "cat ear is layered (side %d)" % int(side))
		var eye := Vector2(CENTER.x + side * HEAD / 2.2, CENTER.y - HEAD * 0.12 - HEAD * 0.06)
		_expect(_count_near(canvas, "arc", eye, 1.0, Renderer.STATUE_STONE_DARK) >= 1, "sealed eyes are closed stone lids (side %d)" % int(side))
	_expect(_count_near(canvas, "polygon", CENTER, HEAD * 0.8, Renderer.STATUE_AMBER) == 0, "sealed statue shows no amber eye surface")
	var tail_base := CENTER + Vector2(HEAD * 0.55, HEAD * 1.55)
	_expect(_count_near(canvas, "line", tail_base, HEAD * 1.2, Renderer.STATUE_STONE_BASE) >= Renderer.KUROMI_PETRIFIED_TAIL_POINT_COUNT_SEVERE_LOD - 1, "stone tail curls behind the body")
	var sealed_arcs: int = _count_near(canvas, "arc", CENTER, 1.0)
	var awakening := Recorder.new()
	renderer.draw(awakening, _context({"stage3_kuromi_petrified": true, "stage3_kuromi_awakening": true, "stage3_kuromi_awakening_progress": 0.6}), Vector2.ZERO)
	_expect(_count_near(awakening, "arc", CENTER, 4.0) > sealed_arcs, "awakening overlays the progress ring on the statue")


func _tail_lines(canvas: Recorder) -> Array:
	var lines: Array = []
	for call: Dictionary in canvas.calls:
		if call.kind != "line":
			continue
		var color: Color = call.color
		if color.is_equal_approx(Renderer.STATUE_INK) or (absf(color.r - Renderer.STATUE_INK.r) < 0.12 and absf(color.b - Renderer.STATUE_INK.b) < 0.12 and color.a > 0.99 and call.from.distance_to(CENTER) < HEAD * 2.4):
			lines.append(call)
	return lines


func _awakened_tracks_ball() -> void:
	var renderer: Object = _new_renderer()
	var right_ball := Vector2(900.0, 200.0)
	var canvas := Recorder.new()
	renderer.draw(canvas, _context({"stage3_kuromi_petrified": false, "stage3_kuromi_awakened": true, "ball_pos": right_ball}), Vector2.ZERO)
	for side in [-1.0, 1.0]:
		var eye := Vector2(CENTER.x + side * HEAD / 2.2, CENTER.y - HEAD * 0.12)
		_expect(_count_near(canvas, "polygon", eye, 2.0, Renderer.STATUE_AMBER) >= 1, "awakened eye has the amber surface (side %d)" % int(side))
		var tracked := false
		for call: Dictionary in canvas.calls:
			if call.kind == "circle" and (call.color as Color).is_equal_approx(Renderer.STATUE_IRIS) and call.pos.distance_to(eye) <= HEAD * 0.3 and call.pos.x > eye.x + 0.5 and call.pos.y < eye.y - 0.5:
				tracked = true
		_expect(tracked, "slit pupil tracks the ball toward the upper right (side %d)" % int(side))
	var tail_right_ball: Array = _tail_lines(canvas)
	_expect(tail_right_ball.size() >= Renderer.KUROMI_IDLE_TAIL_POINT_COUNT_SEVERE_LOD - 1, "awakened tail is drawn")
	var left_side := 0
	for call: Dictionary in tail_right_ball:
		if call.from.x < CENTER.x:
			left_side += 1
	_expect(left_side > tail_right_ball.size() / 2, "tail emerges on the side opposite the ball (ball right → tail left)")
	var moved := Recorder.new()
	renderer.draw(moved, _context({"stage3_kuromi_petrified": false, "stage3_kuromi_awakened": true, "ball_pos": Vector2(400.0, 200.0)}), Vector2.ZERO)
	var right_side := 0
	var tail_left_ball: Array = _tail_lines(moved)
	for call: Dictionary in tail_left_ball:
		if call.from.x > CENTER.x:
			right_side += 1
	_expect(tail_left_ball.size() > 0 and right_side > tail_left_ball.size() / 2, "tail follows the ball (ball left → tail right)")
	_expect(_count_near(canvas, "circle", CENTER, HEAD * 3.0, Renderer.STATUE_BRASS) >= 2, "awakened tail ends in a brass bell beside the collar bell")
	var whip := Recorder.new()
	renderer.draw(whip, _context({"stage3_kuromi_petrified": false, "stage3_kuromi_awakened": true, "ball_pos": right_ball, "stage3_tail_whip_active": true}), Vector2.ZERO)
	_expect(_tail_lines(whip).size() < tail_right_ball.size(), "tail whip owner suppresses the idle tail")
	_expect(_count_near(canvas, "polygon", CENTER + Vector2(-HEAD * 0.6, -HEAD * 0.98), HEAD * 0.3, Renderer.STATUE_HANJI) >= 1, "awakened statue keeps only the torn talisman piece on the ear")
	_expect(_count_near(canvas, "polygon", CENTER + Vector2(-HEAD * 0.44, -HEAD * 0.02), HEAD * 0.15, Renderer.STATUE_HANJI) == 0, "awakened statue no longer wears the full strip")
	var sad := Recorder.new()
	renderer.draw(sad, _context({"stage3_kuromi_petrified": false, "stage3_kuromi_awakened": true, "ball_pos": right_ball, "stage3_emotional_phase": 2}), Vector2.ZERO)
	_expect(_count_near(sad, "circle", CENTER, HEAD * 1.2, Renderer.STATUE_JADE_LIGHT) >= 2, "sad phase adds tears under both eyes")
	var eating := Recorder.new()
	renderer.draw(eating, _context({
		"stage3_kuromi_petrified": false,
		"stage3_kuromi_awakened": true,
		"ball_pos": right_ball,
		"stage3_kuromi_eating_active": true,
		"stage3_kuromi_tongue_extended": 0.8,
		"stage3_kuromi_ball_tongue_pos": CENTER + Vector2(60.0, 90.0),
		"stage3_kuromi_eating_timer": 0.4,
	}), Vector2.ZERO)
	_expect(eating.calls.size() > canvas.calls.size(), "eating overlays tongue capture on the awakened statue")
