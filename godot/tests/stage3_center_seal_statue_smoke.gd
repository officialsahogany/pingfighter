extends SceneTree

# 2026-09-20 (3차): 3층 중앙 봉인 석상 = 사용자 레퍼런스 비트맵 파츠 리그 + 쿠로미식 절차 움직임.
# 계약: 진입 프리웜이 원판 4장(봉인 판·각성 몸통·각성 오라·꼬리 방울)을 가져오고(콜드 생성 시 null), 봉인 상태는 봉인 판 1장
# (+3점 각성 중 절차 균열·링), 각성 상태는 오라 쿼드(숨쉬기) → 엽전·옥 후광 → 몸통 판 → 절차 세로 동공(공 추적) → 도깨비불,
# 꼬리는 공 반대편에서 나와 공을 따라 옮겨가며(원본 쿠로미 수식) 끝에 방울 조각 쿼드, 꼬리채찍 활성 시 숨김.
# 원판이 하나라도 없으면 렌더러의 절차 석상이 대체 경로이고 지연 로드는 없다.
# STAGE3_STATUE_REVERSE_FIXTURE=1 은 원판 선택을 제거하는 의도적 RED 경로.
const Renderer := preload("res://scripts/stages/stage3/stage3_playfield_renderer.gd")
const Rig := preload("res://scripts/stages/stage3/stage3_center_seal_rig.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")

const WIDE := 1334.0
const HEIGHT := 750.0
const CENTER := Vector2(667.0, 375.0)
const HEAD := 36.0  # size 60 × 0.6 (절차 기준 머리 반지름)
const MASCOT_SIZE := 60.0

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
	func draw_colored_polygon(points: PackedVector2Array, color: Color, _uvs: PackedVector2Array = PackedVector2Array(), texture: Texture2D = null) -> void:
		calls.append({"kind": "polygon", "points": points, "color": color, "texture": texture})
	func draw_polygon(points: PackedVector2Array, colors: PackedColorArray, _uvs: PackedVector2Array = PackedVector2Array(), texture: Texture2D = null) -> void:
		calls.append({"kind": "polygon", "points": points, "color": colors[0] if colors.size() > 0 else Color.WHITE, "texture": texture})
	func draw_primitive(points: PackedVector2Array, colors: PackedColorArray, _uvs: PackedVector2Array, texture: Texture2D = null) -> void:
		calls.append({"kind": "primitive", "points": points, "color": colors[0] if colors.size() > 0 else Color.WHITE, "texture": texture})
	func draw_set_transform(position: Vector2, rotation: float = 0.0, scale: Vector2 = Vector2.ONE) -> void:
		calls.append({"kind": "transform", "position": position, "rotation": rotation, "scale": scale})


func _init() -> void:
	_prewarm_and_sealed_plate()
	_awakened_rig_and_tail()
	_missing_plates_fall_back()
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


func _new_renderer(prewarm: bool = true) -> Object:
	var renderer: Object = _adapt("res://scripts/stages/stage3/stage3_playfield_renderer.gd").new()
	if prewarm:
		renderer.prewarm_assets()
	return renderer


func _rig_of(renderer: Object) -> Object:
	return renderer.get("_center_seal_rig")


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
		"polygon", "polyline", "primitive":
			var points: PackedVector2Array = call.points
			if points.is_empty():
				return Vector2(INF, INF)
			var sum := Vector2.ZERO
			for p in points:
				sum += p
			return sum / float(points.size())
		"texture", "texture_region":
			return (call.rect as Rect2).get_center()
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


func _textured_calls(canvas: Recorder, texture: Texture2D) -> Array:
	var found: Array = []
	for call: Dictionary in canvas.calls:
		if call.has("texture") and call.texture == texture:
			found.append(call)
	return found


func _tail_lines(canvas: Recorder) -> Array:
	var lines: Array = []
	for call: Dictionary in canvas.calls:
		if call.kind != "line":
			continue
		var color: Color = call.color
		if color.is_equal_approx(Renderer.STATUE_INK_DARK):
			continue  # 외곽선 패스는 별도로 센다.
		if absf(color.r - Renderer.STATUE_INK.r) < 0.12 and absf(color.b - Renderer.STATUE_INK.b) < 0.12 and color.a > 0.99 and call.from.distance_to(CENTER) < HEAD * 2.4:
			lines.append(call)
	return lines


func _prewarm_and_sealed_plate() -> void:
	var cold: Object = _new_renderer(false)
	var cold_rig: Object = _rig_of(cold)
	_expect(cold_rig != null and cold_rig.sealed_plate == null and cold_rig.awakened_body == null, "cold construction does not load statue plates (GRT-003)")
	var renderer: Object = _new_renderer()
	var rig: Object = _rig_of(renderer)
	_expect(rig.is_ready(), "prewarm loads the sealed plate, awakened body and aura")
	_expect(rig.sealed_plate is CompressedTexture2D and rig.awakened_body is CompressedTexture2D and rig.awakened_aura is CompressedTexture2D, "plates use the materialized compressed imports")
	_expect(rig.tail_bell is CompressedTexture2D, "tail bell piece is imported")
	if not rig.is_ready():
		return
	_expect(rig.sealed_plate == Loader.get_cached_texture(Rig.SEALED_PLATE_PATH), "plates share the resource owner cache")
	if OS.has_environment("STAGE3_STATUE_REVERSE_FIXTURE"):
		rig.sealed_plate = null
		rig.awakened_body = null
	var canvas := Recorder.new()
	renderer.draw(canvas, _context({"stage3_kuromi_petrified": true}), Vector2.ZERO)
	var plates: Array = _textured_calls(canvas, rig.sealed_plate)
	_expect(plates.size() == 1, "sealed state draws the sealed plate exactly once")
	_expect(_textured_calls(canvas, rig.awakened_body).is_empty() and _textured_calls(canvas, rig.awakened_aura).is_empty(), "sealed state never draws awakened plates")
	if plates.size() == 1:
		var rect: Rect2 = plates[0].rect
		var plate: float = rig.plate_units(MASCOT_SIZE, Rig.SEALED_HEAD_RADIUS_FRAC)
		_expect(is_equal_approx(rect.size.x, plate), "sealed plate width follows the head-radius mapping (size 60 → head radius 40)")
		_expect(is_equal_approx(rect.position.x + Rig.SEALED_HEAD_CENTER_FRAC.x * plate, CENTER.x) and is_equal_approx(rect.position.y + Rig.SEALED_HEAD_CENTER_FRAC.y * rect.size.y, CENTER.y), "sealed head center lands on the ring center")
		_expect(rect.position.y > CENTER.y - 125.0 and rect.end.y < CENTER.y + 125.0, "sealed plate stays within the center ring height")
	_expect(_count_near(canvas, "polygon", CENTER, HEAD * 2.0) == 0, "bitmap path draws no procedural statue polygons")
	var sealed_arcs: int = _count_near(canvas, "arc", CENTER, 4.0)
	var awakening := Recorder.new()
	renderer.draw(awakening, _context({"stage3_kuromi_petrified": true, "stage3_kuromi_awakening": true, "stage3_kuromi_awakening_progress": 0.6}), Vector2.ZERO)
	_expect(_textured_calls(awakening, rig.sealed_plate).size() == 1, "awakening keeps the sealed plate under the cracks")
	_expect(_count_near(awakening, "arc", CENTER, 4.0) > sealed_arcs, "awakening overlays the progress ring on the plate")


func _awakened_rig_and_tail() -> void:
	var renderer: Object = _new_renderer()
	var rig: Object = _rig_of(renderer)
	if not rig.is_ready():
		return
	if OS.has_environment("STAGE3_STATUE_REVERSE_FIXTURE"):
		rig.sealed_plate = null
		rig.awakened_body = null
	var right_ball := Vector2(900.0, 200.0)
	var canvas := Recorder.new()
	renderer.draw(canvas, _context({"stage3_kuromi_petrified": false, "stage3_kuromi_awakened": true, "ball_pos": right_ball}), Vector2.ZERO)
	_expect(_textured_calls(canvas, rig.awakened_body).size() == 1, "awakened state draws the body plate exactly once")
	_expect(_textured_calls(canvas, rig.awakened_aura).size() == 1, "awakened state draws the aura quad exactly once")
	_expect(_textured_calls(canvas, rig.sealed_plate).is_empty(), "awakened state never draws the sealed plate")
	var order_ok := false
	var aura_index := -1
	var body_index := -1
	for idx in range(canvas.calls.size()):
		var call: Dictionary = canvas.calls[idx]
		if call.has("texture") and call.texture == rig.awakened_aura:
			aura_index = idx
		if call.has("texture") and call.texture == rig.awakened_body:
			body_index = idx
	order_ok = aura_index >= 0 and body_index > aura_index
	_expect(order_ok, "aura is drawn behind the body plate")
	var eye: Vector2 = rig.eye_size(MASCOT_SIZE)
	for frac in Rig.EYE_CENTER_FRAC:
		var eye_center: Vector2 = rig.awakened_anchor(frac, CENTER, MASCOT_SIZE)
		var tracked := false
		for call: Dictionary in canvas.calls:
			if call.kind == "line" and (call.color as Color).is_equal_approx(Rig.PUPIL_DARK) and call.from.distance_to(eye_center) <= eye.x and call.from.x > eye_center.x + 0.5:
				tracked = true
		_expect(tracked, "slit pupil tracks the ball toward the right (eye %.2f)" % frac.x)
	var coin: Vector2 = rig.awakened_anchor(Rig.COIN_FRAC, CENTER, MASCOT_SIZE)
	_expect(_count_near(canvas, "circle", coin, 1.0) >= 3, "coin halo pulses behind the plate")
	var tail_right_ball: Array = _tail_lines(canvas)
	_expect(tail_right_ball.size() >= Renderer.KUROMI_IDLE_TAIL_POINT_COUNT_SEVERE_LOD - 1, "awakened tail is drawn")
	var left_side := 0
	for call: Dictionary in tail_right_ball:
		if call.from.x < CENTER.x:
			left_side += 1
	_expect(left_side > tail_right_ball.size() / 2, "tail emerges opposite the ball (ball right → tail left)")
	_expect(_textured_calls(canvas, rig.tail_bell).size() == 1, "tail ends in the bitmap bell piece")
	var outline := 0
	for call: Dictionary in canvas.calls:
		if call.kind == "line" and (call.color as Color).is_equal_approx(Renderer.STATUE_INK_DARK) and call.from.distance_to(CENTER) < HEAD * 2.4:
			outline += 1
	_expect(outline >= tail_right_ball.size() - 1, "tail carries the sticker-style ink outline pass")
	var moved := Recorder.new()
	renderer.draw(moved, _context({"stage3_kuromi_petrified": false, "stage3_kuromi_awakened": true, "ball_pos": Vector2(400.0, 200.0)}), Vector2.ZERO)
	var right_side := 0
	var tail_left_ball: Array = _tail_lines(moved)
	for call: Dictionary in tail_left_ball:
		if call.from.x > CENTER.x:
			right_side += 1
	_expect(tail_left_ball.size() > 0 and right_side > tail_left_ball.size() / 2, "tail follows the ball (ball left → tail right)")
	var whip := Recorder.new()
	renderer.draw(whip, _context({"stage3_kuromi_petrified": false, "stage3_kuromi_awakened": true, "ball_pos": right_ball, "stage3_tail_whip_active": true}), Vector2.ZERO)
	_expect(_tail_lines(whip).size() < tail_right_ball.size() and _textured_calls(whip, rig.tail_bell).is_empty(), "tail whip owner suppresses the idle tail and its bell")
	_expect(_count_near(canvas, "circle", CENTER, HEAD * 3.0, Rig.ORB_CORE) >= 1, "spirit orbs drift around the awakened guardian")
	var sad := Recorder.new()
	renderer.draw(sad, _context({"stage3_kuromi_petrified": false, "stage3_kuromi_awakened": true, "ball_pos": right_ball, "stage3_emotional_phase": 2}), Vector2.ZERO)
	_expect(_count_near(sad, "circle", CENTER, HEAD * 1.5, Rig.TEAR) >= 2, "sad phase adds tears under both eyes")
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
	_expect(_textured_calls(eating, rig.awakened_body).size() == 1 and eating.calls.size() > canvas.calls.size(), "eating overlays tongue capture on the body plate")


func _missing_plates_fall_back() -> void:
	var renderer: Object = _new_renderer()
	var rig: Object = _rig_of(renderer)
	if not rig.is_ready():
		return
	var sealed: Texture2D = rig.sealed_plate
	rig.sealed_plate = null
	rig.awakened_body = null
	rig.awakened_aura = null
	Loader.evict_cached_texture(Rig.SEALED_PLATE_PATH)
	_expect(not rig.is_ready(), "missing plates are reported as not ready")
	var fallback := Recorder.new()
	renderer.draw(fallback, _context({"stage3_kuromi_petrified": true}), Vector2.ZERO)
	_expect(_textured_calls(fallback, sealed).is_empty(), "missing plates draw no bitmap statue")
	_expect(_count_near(fallback, "polygon", CENTER, HEAD * 2.0) > 0, "missing plates fall back to the procedural statue")
	_expect(Loader.get_cached_texture(Rig.SEALED_PLATE_PATH) == null, "fallback draw performs no lazy load")
	var awake := Recorder.new()
	renderer.draw(awake, _context({"stage3_kuromi_petrified": false, "stage3_kuromi_awakened": true}), Vector2.ZERO)
	_expect(_count_near(awake, "polygon", CENTER, HEAD * 2.0) > 0, "missing plates keep the procedural awakened statue")
	rig.sealed_plate = sealed
	var restored := Recorder.new()
	renderer.draw(restored, _context({"stage3_kuromi_petrified": true}), Vector2.ZERO)
	_expect(_textured_calls(restored, sealed).is_empty(), "a partially restored rig still falls back until all plates are present")
