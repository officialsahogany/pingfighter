extends SceneTree

# 피드백28 C1~C5(2026-09-18): 타워 지도 층 팻말.
# C1 "2F" → "2층"(플레이 지도 팻말·개요 오버레이 층 라벨 모두), C2 팻말 글자는 한지색(PAPER)+먹 그림자(나무색 팻말에서 읽힘),
# C3 불씨 배지는 팻말 세로 안쪽(위로 삐져나가지 않음), C4 "+N" 은 팻말 오른쪽 캡 안쪽에 끝나고, C5 "+N" 도 한지색+먹 그림자.
const Presentation := preload("res://scripts/tower_ascent/tower_map_presentation_renderer.gd")
const Badge := preload("res://scripts/tower_ascent/tower_floor_plaque_ember_badge_drawer.gd")
const Pieces := preload("res://scripts/hud/ember_presentation_texture_cache.gd")

var _failures: Array[String] = []


const FlowRenderer := preload("res://scripts/tower_ascent/tower_ascent_flow_renderer.gd")


# CanvasItem 의 네이티브 draw 호출은 정적 타입 매개변수를 통해 스크립트 서브클래스로 가로챌 수 없다
# (tower_ascent_map_overlay_render_smoke 와 같은 기법): production 본문을 그대로 컴파일하되 canvas 매개변수 타입만 Object 로 넓힌다.
func _compile_with_object_canvas(path: String, signatures: Array[String]) -> GDScript:
	var source: String = FileAccess.get_file_as_string(path)
	for signature in signatures:
		_expect(source.count(signature) == 1, "%s must retain its CanvasItem signature: %s" % [path, signature])
		source = source.replace(signature, signature.replace("canvas: CanvasItem", "canvas: Object"))
	var script := GDScript.new()
	script.source_code = source
	_expect(script.reload() == OK, "recording copy of %s compiles" % path)
	return script


class StringRecorder:
	extends RefCounted
	var strings: Array[Dictionary] = []
	var textures := 0
	func draw_string(_font: Font, pos: Vector2, text: String, _alignment: int = 0, width: float = -1.0, font_size: int = 16, modulate: Color = Color.WHITE, _jf: int = 3, _dir: int = 0, _ori: int = 0, _os: float = 0.0) -> void:
		strings.append({"pos": pos, "text": text, "width": width, "size": font_size, "color": modulate})
	func draw_texture_rect_region(_texture: Texture2D, _rect: Rect2, _src_rect: Rect2, _modulate: Color = Color.WHITE, _transpose: bool = false, _clip_uv: bool = true) -> void:
		textures += 1
	func draw_texture_rect(_texture: Texture2D, _rect: Rect2, _tile: bool, _modulate: Color = Color.WHITE, _transpose: bool = false) -> void:
		textures += 1


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_plaque_label()
	_overlay_labels_source()
	_ember_badge()
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("feedback28_floor_plaque_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _plaque_label() -> void:
	_expect(Presentation.FLOOR_LABEL_FORMAT % 2 == "2층" and Presentation.FLOOR_LABEL_FORMAT % 12 == "12층", "C1: floor label reads N층")
	_expect(Presentation.PLAQUE_TEXT == Presentation.PAPER and Presentation.PLAQUE_TEXT_SHADOW.a < 1.0 and Presentation.PLAQUE_TEXT_SHADOW.r < 0.3, "C2: plaque text is hanji paper over a soft ink shadow")
	# production 흐름 렌더러의 구성 인자로, canvas 만 Object 로 넓힌 production 본문을 만든다.
	var production: Object = FlowRenderer.new()._map_presentation
	var script := _compile_with_object_canvas("res://scripts/tower_ascent/tower_map_presentation_renderer.gd", ["func _draw_floor_plaque(
	canvas: CanvasItem,", "func _draw_horizontal_three_slice(
	canvas: CanvasItem,", "func _draw_clipped_screen_texture_region(
	canvas: CanvasItem,"])
	var renderer: Object = script.new(production.get("_model"), production.get("_routes"), production.get("_buttons"), production.get("_map_iconography"), production.get("_map_cloud_layer"))
	var canvas := StringRecorder.new()
	var plaque := Rect2(Vector2(100.0, 200.0), Presentation.MAP_SCROLL_PLAQUE_SIZE)
	var texture := ImageTexture.create_from_image(Image.create(64, 8, false, Image.FORMAT_RGBA8))
	renderer._draw_floor_plaque(canvas, texture, plaque, Rect2(Vector2.ZERO, Vector2(2000.0, 2000.0)), 3)
	var labels: Array[Dictionary] = []
	for entry in canvas.strings:
		if str(entry.text) == "3층":
			labels.append(entry)
	_expect(labels.size() == 2, "C1/C2: the plaque draws the Korean floor label twice (shadow + text) (%d)" % labels.size())
	if labels.size() == 2:
		_expect(labels[0].color == Presentation.PLAQUE_TEXT_SHADOW and labels[1].color == Presentation.PLAQUE_TEXT, "C2: shadow first, paper text on top")
		_expect(labels[0].pos == labels[1].pos + Vector2(1.0, 1.0), "C2: shadow offset (1, 1)")
		_expect(labels[1].pos.x >= plaque.position.x and labels[1].pos.x + float(labels[1].width) <= plaque.end.x, "C1: label column stays inside the plaque")
	for entry in canvas.strings:
		_expect(not str(entry.text).ends_with("F"), "C1: no legacy 'NF' label (%s)" % entry.text)


func _overlay_labels_source() -> void:
	var source: String = FileAccess.get_file_as_string("res://scripts/tower_ascent/tower_map_presentation_renderer.gd")
	_expect(not source.contains("\"%dF\""), "C1: no remaining \"%dF\" format in the map presentation renderer")
	_expect(source.count("FLOOR_LABEL_FORMAT %") >= 4, "C1: overview band labels and the plaque share FLOOR_LABEL_FORMAT (%d)" % source.count("FLOOR_LABEL_FORMAT %"))


func _ember_badge() -> void:
	Pieces.prewarm()
	var BadgeScript := _compile_with_object_canvas("res://scripts/tower_ascent/tower_floor_plaque_ember_badge_drawer.gd", ["static func draw(canvas: CanvasItem,"])
	var canvas := StringRecorder.new()
	var plaque := Rect2(Vector2(300.0, 400.0), Presentation.MAP_SCROLL_PLAQUE_SIZE)
	var clip := Rect2(Vector2.ZERO, Vector2(2000.0, 2000.0))
	var receipt := {"floor": 0, "center": Vector2.ZERO, "plaque_rect": Rect2()}
	BadgeScript.draw(canvas, plaque, clip, 4, {"floor_ember_preview": {"floor": 4, "amount": 3, "max_bonus": 0}}, receipt)
	_expect(canvas.textures == 1, "badge draws the flame once (%d)" % canvas.textures)
	var flame: Rect2 = receipt.get("flame_rect", Rect2())
	var text: Rect2 = receipt.get("text_rect", Rect2())
	_expect(flame.has_area() and plaque.encloses(flame), "C3: the flame sits inside the plaque (%s in %s)" % [flame, plaque])
	_expect(is_equal_approx(flame.get_center().y, plaque.get_center().y), "C3: the flame is vertically centred on the plaque")
	_expect(text.has_area() and text.end.x <= plaque.end.x - plaque.size.y * 0.85 + 0.01 and text.position.x >= flame.end.x - 0.01, "C4: '+N' ends inside the right cap allowance (%s)" % text)
	var labels: Array[Dictionary] = []
	for entry in canvas.strings:
		if str(entry.text) == "+3":
			labels.append(entry)
	_expect(labels.size() == 2 and labels[1].color.r > 0.9 and labels[1].color.g > 0.8 and labels[0].color.r < 0.3, "C5: '+3' is hanji paper over an ink shadow (%d)" % labels.size())
	if labels.size() == 2:
		_expect(labels[1].pos.x + float(labels[1].width) <= plaque.end.x - plaque.size.y * 0.85 + 0.01, "C4: the '+3' column ends inside the plaque")
	# 다른 층은 그리지 않는다.
	var idle := StringRecorder.new()
	BadgeScript.draw(idle, plaque, clip, 5, {"floor_ember_preview": {"floor": 4, "amount": 3, "max_bonus": 0}}, {"floor": 0, "center": Vector2.ZERO, "plaque_rect": Rect2()})
	_expect(idle.textures == 0 and idle.strings.is_empty(), "badge only draws on its preview floor")
