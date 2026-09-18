extends SceneTree

# 실플레이 12차(2026-09-18, 4K 16:9 프레임 레이아웃): 전장 좌표계의 전면 덮개가 전장 750 만 덮어 상단 바 밑 여백·하단 띠
# (바닥 가장자리 rows 거울)가 밝은 가로줄로 남았다. 전광판 그림자(scoreboard_overlay_letterbox_band_smoke)에 이어
#   1) 서브 대기 배너·라운드 재시작 안내의 어둡기(serve_wait_indicator_renderer),
#   2) 공 생성 연출의 균일 플래시(stage_ball_spawn_intro_fx_host: 클립 밖 덮개 층),
#   3) 3층 쿠로미 각성 어둡기(stage3_actor_renderer)
# 가 풀블리드 세로 띠까지 덮는지, 760 레거시·띠 0 컨텍스트는 종전 전장 사각형인지 봉인한다. 좌우 띠(액자 기둥)는 덮지 않는다.
const View := preload("res://scripts/core/battle_view_layout.gd")
const WideFloor := preload("res://scripts/stages/common/wide_floor_extension.gd")
const SpawnHost := preload("res://scripts/core/stage_ball_spawn_intro_fx_host.gd")

const WIDE := 1334.0
const HEIGHT := 750.0
const SERVE_PATH := "res://scripts/hud/serve_wait_indicator_renderer.gd"
const STAGE3_PATH := "res://scripts/stages/stage3/stage3_actor_renderer.gd"

var _failures: Array[String] = []
var _wide_context: Dictionary = {}
var _legacy_context := {"game_offset": Vector2(0.0, 30.0), "render_scale": 1.0, "width": 760.0, "height": HEIGHT}


# CanvasItem 의 네이티브 draw 호출은 정적 타입 매개변수로 가로챌 수 없다: production 본문을 canvas:Object 로 넓혀 컴파일한다.
class RectRecorder:
	extends RefCounted
	var rects: Array[Rect2] = []

	func draw_rect(rect: Rect2, _color: Color, _filled: bool = true, _width: float = -1.0, _aa: bool = false) -> void:
		rects.append(rect)

	func draw_string(_font: Font, _pos: Vector2, _text: String, _align: int = 0, _width: float = -1.0, _size: int = 16, _color: Color = Color.WHITE, _jst: int = 3, _dir: int = 0, _ori: int = 0) -> void:
		pass

	func draw_line(_a: Vector2, _b: Vector2, _color: Color, _width: float = -1.0, _aa: bool = false) -> void:
		pass

	func draw_texture_rect(_texture: Texture2D, _rect: Rect2, _tile: bool, _modulate: Color = Color.WHITE, _transpose: bool = false) -> void:
		pass

	func draw_texture_rect_region(_texture: Texture2D, _rect: Rect2, _src: Rect2, _modulate: Color = Color.WHITE, _transpose: bool = false, _clip_uv: bool = true) -> void:
		pass


class FakeIntroRenderer:
	extends RefCounted

	func _draw_spawn(_canvas: CanvasItem) -> void:
		pass

	func _current_phase() -> int:
		return 1


func _init() -> void:
	var layout: Dictionary = View.new().build_game_layout(Vector2(3838, 2154), WIDE, HEIGHT)
	_wide_context = {"game_offset": layout.game_offset, "render_scale": layout.render_scale, "width": WIDE, "height": HEIGHT}
	var band: float = WideFloor.grade_band_field_px(_wide_context, WIDE)
	_expect(absf(band - 44.0) < 0.05, "4K frame top band is 44 field units (%.3f)" % band)
	var expected := Rect2(0.0, -band, WIDE, HEIGHT + band * 2.0)
	_serve_wait(band, expected)
	_stage3(expected)
	_spawn_host(layout, band)
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("full_bleed_cover_band_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _compile(path: String, signatures: Array[String]) -> GDScript:
	var source: String = FileAccess.get_file_as_string(path)
	for signature in signatures:
		_expect(source.count(signature) == 1, "%s must retain its CanvasItem signature: %s" % [path, signature])
		source = source.replace(signature, signature.replace("canvas: CanvasItem", "canvas: Object"))
	var script := GDScript.new()
	script.source_code = source
	_expect(script.reload() == OK, "recording copy of %s compiles" % path)
	return script


func _serve_wait(band: float, expected: Rect2) -> void:
	var script := _compile(SERVE_PATH, [
		"func _draw_serve_banner(\n\tcanvas: CanvasItem,",
		"func _draw_round_restart_notice(\n\tcanvas: CanvasItem,",
		"func _draw_text_centered(\n\tcanvas: CanvasItem,",
	])
	if script == null or not script.can_instantiate():
		return
	var renderer: Object = script.new()
	var banner := RectRecorder.new()
	renderer._draw_serve_banner(banner, WIDE, HEIGHT, {"serve_banner_timer": 0.3, "serve_banner_duration": 0.85}, "플레이어 서브", Color.WHITE, _wide_context)
	_expect(not banner.rects.is_empty() and banner.rects[0] == expected, "serve banner dim spans the vertical letterbox bands (%s)" % str(banner.rects))
	var notice := RectRecorder.new()
	renderer._draw_round_restart_notice(notice, WIDE, HEIGHT, {"round_restart_notice_timer": 0.3, "round_restart_notice_duration": 1.0}, _wide_context)
	_expect(not notice.rects.is_empty() and notice.rects[0] == expected, "round restart dim spans the vertical letterbox bands (%s)" % str(notice.rects))
	var legacy := RectRecorder.new()
	renderer._draw_serve_banner(legacy, 760.0, HEIGHT, {"serve_banner_timer": 0.3, "serve_banner_duration": 0.85}, "플레이어 서브", Color.WHITE, _legacy_context)
	_expect(not legacy.rects.is_empty() and legacy.rects[0] == Rect2(0.0, 0.0, 760.0, HEIGHT), "760 legacy serve dim stays the field rect (%s)" % str(legacy.rects))
	var bare := RectRecorder.new()
	renderer._draw_serve_banner(bare, WIDE, HEIGHT, {"serve_banner_timer": 0.3, "serve_banner_duration": 0.85}, "플레이어 서브", Color.WHITE)
	_expect(not bare.rects.is_empty() and bare.rects[0] == Rect2(0.0, 0.0, WIDE, HEIGHT), "missing layout context falls back to the field rect")
	_expect(band > 0.0, "band fixture is positive")


func _stage3(expected: Rect2) -> void:
	var script := _compile(STAGE3_PATH, ["func _draw_kuromi_awakening_overlay(canvas: CanvasItem, context: Dictionary) -> void:"])
	if script == null or not script.can_instantiate():
		return
	var renderer: Object = script.new()
	var context := _wide_context.duplicate()
	context["stage3_kuromi_awakening"] = true
	var recorder := RectRecorder.new()
	renderer._draw_kuromi_awakening_overlay(recorder, context)
	_expect(not recorder.rects.is_empty() and recorder.rects[0] == expected, "kuromi awakening dim spans the vertical letterbox bands (%s)" % str(recorder.rects))


func _spawn_host(layout: Dictionary, band: float) -> void:
	var host := SpawnHost.new()
	get_root().add_child(host)
	host.set_intro_renderer(FakeIntroRenderer.new())
	host.begin_fx(Vector2(667.0, 375.0), Vector2(667.0, 672.0), 26.6175, 2.0, 0.75, 1.25, true)
	host.sync_layout({"game_offset": layout.game_offset, "render_scale": layout.render_scale, "game_size": layout.game_size})
	var status: Dictionary = host.get_debug_status()
	_expect(absf(float(status.get("letterbox_band", 0.0)) - band) < 0.05, "spawn host tracks the letterbox band (%.3f)" % float(status.get("letterbox_band", 0.0)))
	var cover: Rect2 = status.get("flash_cover_rect", Rect2())
	_expect(is_equal_approx(cover.position.y, -band) and is_equal_approx(cover.size.y, HEIGHT + band * 2.0) and is_equal_approx(cover.size.x, WIDE) and is_zero_approx(cover.position.x), "spawn flash cover spans the vertical bands only (%s)" % str(cover))
	_expect(bool(status.get("flash_cover_outside_clip", false)), "spawn flash cover lives outside the playfield clip and below it in draw order")
	_expect(bool(status.get("playfield_clip_active", false)), "playfield clip stays exactly the field (rays/particles remain clipped)")
	# 760 레거시 레이아웃: 띠 0, 덮개 = 전장.
	host.sync_layout({"game_offset": Vector2(12.0, 18.0), "render_scale": 1.25})
	var legacy_status: Dictionary = host.get_debug_status()
	var legacy_cover: Rect2 = legacy_status.get("flash_cover_rect", Rect2())
	_expect(is_zero_approx(float(legacy_status.get("letterbox_band", 1.0))) and legacy_cover == Rect2(Vector2.ZERO, Vector2(760.0, HEIGHT)), "760 legacy spawn cover stays the field rect (%s)" % str(legacy_cover))
	host.tear_down(true)
	host.queue_free()


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
