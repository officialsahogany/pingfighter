extends SceneTree

# 2026-09-20: 3층 중앙 봉인 석상 비트맵 경로(사용자 결정: 쿠로미 실루엣 → 연묘 계열 고양이 영물 봉인 석상).
# 계약: 진입 프리웜이 베이스 2장을 가져오고(콜드 생성 시 null), 봉인 상태는 sealed 원판 1장 + 3점 각성 3초 동안만
# 절차 균열·링, 각성 상태는 awakened 원판 1장 + 절차 눈동자(공 추적)·입·혀·꼬리·원판 후광. 원판이 없으면 기존
# 절차 마스코트(귀 폴리곤)가 대체 경로이며 지연 로드는 하지 않는다.
# STAGE3_STATUE_REVERSE_FIXTURE=1 은 원판 선택을 제거하는 의도적 RED 경로.
const Renderer := preload("res://scripts/stages/stage3/stage3_playfield_renderer.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")

const WIDE := 1334.0
const HEIGHT := 750.0
const CENTER := Vector2(667.0, 375.0)
const RING_RADIUS := 120.0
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
	func draw_colored_polygon(points: PackedVector2Array, color: Color, _uvs: PackedVector2Array = PackedVector2Array(), _texture: Texture2D = null) -> void:
		calls.append({"kind": "polygon", "points": points, "color": color})
	func draw_polygon(points: PackedVector2Array, colors: PackedColorArray, _uvs: PackedVector2Array = PackedVector2Array(), _texture: Texture2D = null) -> void:
		calls.append({"kind": "polygon", "points": points, "color": colors[0] if colors.size() > 0 else Color.WHITE})
	func draw_primitive(points: PackedVector2Array, colors: PackedColorArray, _uvs: PackedVector2Array, _texture: Texture2D = null) -> void:
		calls.append({"kind": "primitive", "points": points, "color": colors[0] if colors.size() > 0 else Color.WHITE})
	func draw_set_transform(position: Vector2, rotation: float = 0.0, scale: Vector2 = Vector2.ONE) -> void:
		calls.append({"kind": "transform", "position": position, "rotation": rotation, "scale": scale})


func _init() -> void:
	_prewarm_and_sealed_plate()
	_awakened_overlays()
	_missing_art_fallback()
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
	return _adapt("res://scripts/stages/stage3/stage3_playfield_renderer.gd").new()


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


func _plate_calls(canvas: Recorder, texture: Texture2D) -> Array:
	var found: Array = []
	for call: Dictionary in canvas.calls:
		if call.kind == "texture_region" and call.texture == texture:
			found.append(call)
	return found


func _count_near(canvas: Recorder, kind: String, point: Vector2, radius: float) -> int:
	var count := 0
	for call: Dictionary in canvas.calls:
		if call.kind != kind:
			continue
		var anchor: Vector2
		match kind:
			"circle", "arc":
				anchor = call.pos
			"line":
				anchor = call.from
			"polygon", "polyline":
				var points: PackedVector2Array = call.points
				if points.is_empty():
					continue
				var sum := Vector2.ZERO
				for p in points:
					sum += p
				anchor = sum / float(points.size())
			_:
				continue
		if anchor.distance_to(point) <= radius:
			count += 1
	return count


func _prewarm_and_sealed_plate() -> void:
	var renderer: Object = _new_renderer()
	_expect(renderer.statue_sealed_texture == null and renderer.statue_awakened_texture == null, "cold construction does not load statue art (GRT-003)")
	renderer.prewarm_assets()
	var sealed: Texture2D = renderer.statue_sealed_texture
	var awakened: Texture2D = renderer.statue_awakened_texture
	_expect(sealed is CompressedTexture2D and awakened is CompressedTexture2D, "statue plates use the materialized compressed imports")
	_expect(renderer.has_statue_art(), "prewarm reports both statue plates ready")
	if sealed == null or awakened == null:
		return
	_expect(sealed.get_size() == Vector2(1024, 1024) and awakened.get_size() == Vector2(1024, 1024), "runtime plates are the accepted 1024px copies")
	_expect(sealed == Loader.get_cached_texture(Renderer.STATUE_SEALED_ART_PATH) and awakened == Loader.get_cached_texture(Renderer.STATUE_AWAKENED_ART_PATH), "plates share the resource owner cache")
	if OS.has_environment("STAGE3_STATUE_REVERSE_FIXTURE"):
		renderer.statue_sealed_texture = null
		renderer.statue_awakened_texture = null
	var plate: float = renderer._statue_plate_units(MASCOT_SIZE)
	var canvas := Recorder.new()
	renderer.draw(canvas, _context({"stage3_kuromi_petrified": true}), Vector2.ZERO)
	var plates: Array = _plate_calls(canvas, sealed)
	_expect(plates.size() == 1, "sealed state draws the sealed plate exactly once")
	_expect(_plate_calls(canvas, awakened).is_empty(), "sealed state never draws the awakened plate")
	if plates.size() == 1:
		var call: Dictionary = plates[0]
		var rect: Rect2 = call.rect
		_expect(is_equal_approx(rect.get_center().x, CENTER.x), "plate is horizontally centered on the ring")
		_expect(is_equal_approx(rect.size.x, plate), "plate width follows the head-radius mapping (size 60 → head radius 40)")
		var origin_y: float = rect.position.y - plate * Renderer.STATUE_TOP_CROP_FRAC
		_expect(is_equal_approx(origin_y + Renderer.STATUE_HEAD_CENTER_FRAC.y * plate, CENTER.y), "statue head center lands on the ring center")
		var source: Rect2 = call.source
		_expect(is_equal_approx(source.position.y, 1024.0 * Renderer.STATUE_TOP_CROP_FRAC) and is_equal_approx(source.size.y, 1024.0 - source.position.y) and is_equal_approx(source.size.x, 1024.0), "source region follows the declared top crop (final pair needs none)")
		_expect(rect.position.y > CENTER.y - RING_RADIUS and rect.end.y < CENTER.y + RING_RADIUS and rect.position.x > CENTER.x - RING_RADIUS and rect.end.x < CENTER.x + RING_RADIUS, "statue stays inside the 120px center ring")
	_expect(_count_near(canvas, "polygon", CENTER, 80.0) == 0, "bitmap path draws no legacy ear/seal polygons around the ring center")
	var sealed_arcs: int = _count_near(canvas, "arc", CENTER, 1.0)
	var awakening := Recorder.new()
	renderer.draw(awakening, _context({"stage3_kuromi_petrified": true, "stage3_kuromi_awakening": true, "stage3_kuromi_awakening_progress": 0.6}), Vector2.ZERO)
	_expect(_plate_calls(awakening, sealed).size() == 1, "awakening keeps the sealed plate under the cracks")
	_expect(_count_near(awakening, "arc", CENTER, 4.0) > sealed_arcs, "awakening overlays the progress ring on the plate")


func _awakened_overlays() -> void:
	var renderer: Object = _new_renderer()
	renderer.prewarm_assets()
	var sealed: Texture2D = renderer.statue_sealed_texture
	var awakened: Texture2D = renderer.statue_awakened_texture
	if sealed == null or awakened == null:
		return
	if OS.has_environment("STAGE3_STATUE_REVERSE_FIXTURE"):
		renderer.statue_sealed_texture = null
		renderer.statue_awakened_texture = null
	var plate: float = renderer._statue_plate_units(MASCOT_SIZE)
	var ball_pos := Vector2(900.0, 200.0)
	var canvas := Recorder.new()
	renderer.draw(canvas, _context({"stage3_kuromi_petrified": false, "stage3_kuromi_awakened": true, "ball_pos": ball_pos}), Vector2.ZERO)
	_expect(_plate_calls(canvas, awakened).size() == 1, "awakened state draws the awakened plate exactly once")
	_expect(_plate_calls(canvas, sealed).is_empty(), "awakened state never draws the sealed plate")
	var eye_size: Vector2 = Renderer.STATUE_EYE_SIZE_FRAC * plate
	for side in [-1.0, 1.0]:
		var eye_center: Vector2 = CENTER + Vector2(side * Renderer.STATUE_EYE_OFFSET_FRAC.x, Renderer.STATUE_EYE_OFFSET_FRAC.y) * plate
		_expect(_count_near(canvas, "circle", eye_center, eye_size.x * 0.5) >= 3, "procedural iris/highlight is drawn inside the painted eye socket (side %d)" % int(side))
		var tracked := false
		for call: Dictionary in canvas.calls:
			if call.kind == "circle" and call.pos.distance_to(eye_center) <= eye_size.x * 0.5 and call.pos.x > eye_center.x + 0.5 and call.pos.y < eye_center.y - 0.5:
				tracked = true
		_expect(tracked, "pupil tracks the ball toward the upper right (side %d)" % int(side))
	var mouth_center := CENTER + Vector2(0.0, Renderer.STATUE_MOUTH_OFFSET_FRAC * plate)
	_expect(_count_near(canvas, "polyline", mouth_center, 12.0) >= 1, "procedural mouth sits on the measured muzzle anchor")
	var disc_center := CENTER + Vector2(0.0, Renderer.STATUE_SEAL_DISC_OFFSET_FRAC * plate)
	_expect(_count_near(canvas, "circle", disc_center, 1.0) >= 3, "seal disc glow pulses behind the coin")
	var tail_base := CENTER + Vector2(-Renderer.STATUE_TAIL_BASE_FRAC.x, Renderer.STATUE_TAIL_BASE_FRAC.y) * plate
	var tail_lines: int = _count_near(canvas, "line", tail_base, plate * 0.5)
	_expect(tail_lines >= Renderer.KUROMI_IDLE_TAIL_POINT_COUNT_SEVERE_LOD - 1, "procedural tail emerges behind the body on the side away from the ball")
	var whip := Recorder.new()
	renderer.draw(whip, _context({"stage3_kuromi_petrified": false, "stage3_kuromi_awakened": true, "ball_pos": ball_pos, "stage3_tail_whip_active": true}), Vector2.ZERO)
	_expect(_count_near(whip, "line", tail_base, plate * 0.5) < tail_lines, "tail whip owner suppresses the idle tail")
	var eating := Recorder.new()
	renderer.draw(eating, _context({
		"stage3_kuromi_petrified": false,
		"stage3_kuromi_awakened": true,
		"ball_pos": ball_pos,
		"stage3_kuromi_eating_active": true,
		"stage3_kuromi_tongue_extended": 0.8,
		"stage3_kuromi_ball_tongue_pos": CENTER + Vector2(60.0, 90.0),
		"stage3_kuromi_eating_timer": 0.4,
	}), Vector2.ZERO)
	_expect(_plate_calls(eating, awakened).size() == 1, "eating keeps the awakened plate")
	_expect(eating.calls.size() > canvas.calls.size(), "eating overlays tongue capture on top of the plate")


func _missing_art_fallback() -> void:
	var renderer: Object = _new_renderer()
	renderer.prewarm_assets()
	var sealed: Texture2D = renderer.statue_sealed_texture
	var awakened: Texture2D = renderer.statue_awakened_texture
	if sealed == null or awakened == null:
		return
	renderer.statue_sealed_texture = null
	renderer.statue_awakened_texture = null
	Loader.evict_cached_texture(Renderer.STATUE_SEALED_ART_PATH)
	Loader.evict_cached_texture(Renderer.STATUE_AWAKENED_ART_PATH)
	_expect(not renderer.has_statue_art(), "missing plates are reported as not ready")
	var fallback := Recorder.new()
	renderer.draw(fallback, _context({"stage3_kuromi_petrified": true}), Vector2.ZERO)
	_expect(_plate_calls(fallback, sealed).is_empty() and _plate_calls(fallback, awakened).is_empty(), "missing art draws no statue plate")
	_expect(_count_near(fallback, "polygon", CENTER, 80.0) > 0, "missing art falls back to the procedural mascot")
	_expect(Loader.get_cached_texture(Renderer.STATUE_SEALED_ART_PATH) == null, "fallback draw performs no lazy load")
	var awake_fallback := Recorder.new()
	renderer.draw(awake_fallback, _context({"stage3_kuromi_petrified": false, "stage3_kuromi_awakened": true}), Vector2.ZERO)
	_expect(_count_near(awake_fallback, "polygon", CENTER, 80.0) > 0, "missing art keeps the procedural awakened mascot")
	renderer.statue_sealed_texture = sealed
	renderer.statue_awakened_texture = awakened
	var restored := Recorder.new()
	renderer.draw(restored, _context({"stage3_kuromi_petrified": true}), Vector2.ZERO)
	_expect(_plate_calls(restored, sealed).size() == 1, "restoring the plates restores the bitmap path")
