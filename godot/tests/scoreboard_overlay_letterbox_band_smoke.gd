extends SceneTree

# 실플레이 12차(2026-09-18, 4K 16:9 프레임 레이아웃): 라운드 전광판의 그림자가 전장 750 만 덮어, 상단 바 밑 여백과 하단 띠
# (바닥 가장자리 rows 거울)가 밝은 가로줄로 남았다. 그림자 백드롭(전체 어둡기·승자 구멍 두 경우 모두)은 풀블리드 세로
# 레터박스 띠(grade_band_field_px)까지 덮어야 하고, 760 레거시·띠 0 인 컨텍스트는 종전 전장 사각형 그대로다.
const Overlay := preload("res://scripts/hud/scoreboard_overlay_renderer.gd")
const WideFloor := preload("res://scripts/stages/common/wide_floor_extension.gd")

const WIDE := 1334.0
const HEIGHT := 750.0
# 4K 16:9 프레임 레이아웃(실제 뷰 레이아웃에서 유도): 상단 띠 = 44 전장 단위, 하단 = 8. 그림자는 상단 띠 두께로 위아래 대칭 확장.
const View := preload("res://scripts/core/battle_view_layout.gd")
var CONTEXT_4K: Dictionary = {}
const CONTEXT_760 := {"game_offset": Vector2(0.0, 30.0), "render_scale": 1.0, "width": 760.0, "height": HEIGHT}


# CanvasItem 의 네이티브 draw 호출은 정적 타입 매개변수를 통해 가로챌 수 없다(feedback28_floor_plaque_smoke 와 같은 기법):
# production 본문을 그대로 컴파일하되 그림자 백드롭·사각형 helper 의 canvas 매개변수 타입만 Object 로 넓힌다.
const OVERLAY_PATH := "res://scripts/hud/scoreboard_overlay_renderer.gd"
const WIDENED_SIGNATURES: Array[String] = [
	"func _draw_shadow_backdrop(\n\tcanvas: Node2D,",
	"func _draw_shadow_rect(canvas: Node2D, rect: Rect2, alpha: float) -> void:",
	"func _draw_shadow_feather_row(\n\tcanvas: Node2D,",
]
var _overlay_script: GDScript


class Recorder:
	extends RefCounted
	var rects: Array[Rect2] = []
	var alphas: Array[float] = []

	func draw_rect(rect: Rect2, color: Color, _filled: bool = true, _width: float = -1.0, _aa: bool = false) -> void:
		if color.r == 0.0 and color.g == 0.0 and color.b == 0.0:
			rects.append(rect)
			alphas.append(color.a)


class HudState:
	extends RefCounted
	var side := ""
	var player := 0
	var boss := 0

	func get_last_scoring_side() -> String:
		return side

	func get_player_points() -> int:
		return player

	func get_boss_points() -> int:
		return boss


var _failures: Array[String] = []


func _init() -> void:
	_overlay_script = _compile_with_object_canvas()
	var layout: Dictionary = View.new().build_game_layout(Vector2(3838, 2154), WIDE, HEIGHT)
	CONTEXT_4K = {"game_offset": layout.game_offset, "render_scale": layout.render_scale, "width": WIDE, "height": HEIGHT}
	var band: float = WideFloor.grade_band_field_px(CONTEXT_4K, WIDE)
	_expect(absf(band - 44.0) < 0.05, "4K frame top band is 44 field units (%.3f)" % band)
	# 1) 승부 없는 전광판: 전체 어둡기 한 장이 띠까지 덮는다.
	var whole := _shadow(HudState.new(), CONTEXT_4K, WIDE)
	_expect(whole.rects.size() == 1, "no-focus backdrop is a single rect (%d)" % whole.rects.size())
	if whole.rects.size() == 1:
		var rect: Rect2 = whole.rects[0]
		_expect(is_equal_approx(rect.position.y, -band) and is_equal_approx(rect.end.y, HEIGHT + band) and rect.position.x == 0.0 and rect.size.x == WIDE, "no-focus backdrop spans the letterbox bands (%s)" % str(rect))
	# 2) 승자 구멍: 위/아래 마감 사각형이 띠부터 시작·띠까지 끝난다.
	for side in ["player", "boss"]:
		var state := HudState.new()
		state.side = side
		state.player = 1 if side == "player" else 0
		state.boss = 1 if side == "boss" else 0
		var focus := _shadow(state, CONTEXT_4K, WIDE)
		_expect(focus.rects.size() > 2, "%s focus backdrop splits into cap + slice rects (%d)" % [side, focus.rects.size()])
		var min_y := INF
		var max_y := -INF
		for rect in focus.rects:
			min_y = minf(min_y, rect.position.y)
			max_y = maxf(max_y, rect.end.y)
		_expect(is_equal_approx(min_y, -band), "%s focus backdrop starts at the top band (%.2f)" % [side, min_y])
		_expect(is_equal_approx(max_y, HEIGHT + band), "%s focus backdrop ends at the bottom band (%.2f)" % [side, max_y])
		_expect(_covers_full_height(focus.rects, band), "%s focus backdrop leaves no uncovered horizontal strip outside the winner opening" % side)
	# 3) 760 레거시(모바일/구 레이아웃): 띠 0 → 종전 전장 사각형.
	var legacy := _shadow(HudState.new(), CONTEXT_760, 760.0)
	_expect(legacy.rects.size() == 1 and legacy.rects[0] == Rect2(0.0, 0.0, 760.0, HEIGHT), "760 legacy backdrop stays the field rect (%s)" % str(legacy.rects))
	# 4) 컨텍스트 없는 호출(구 호출자)도 전장 사각형.
	var bare := _shadow(HudState.new(), {}, WIDE)
	_expect(bare.rects.size() == 1 and bare.rects[0] == Rect2(0.0, 0.0, WIDE, HEIGHT), "missing layout context falls back to the field rect")
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("scoreboard_overlay_letterbox_band_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _compile_with_object_canvas() -> GDScript:
	var source: String = FileAccess.get_file_as_string(OVERLAY_PATH)
	for signature in WIDENED_SIGNATURES:
		_expect(source.count(signature) == 1, "%s must retain its Node2D canvas signature: %s" % [OVERLAY_PATH, signature])
		source = source.replace(signature, signature.replace("canvas: Node2D", "canvas: Object"))
	var script := GDScript.new()
	script.source_code = source
	_expect(script.reload() == OK, "recording copy of the scoreboard overlay compiles")
	return script


func _shadow(state: HudState, context: Dictionary, width: float) -> Recorder:
	var canvas := Recorder.new()
	if _overlay_script != null and _overlay_script.can_instantiate():
		_overlay_script.new()._draw_shadow_backdrop(canvas, state, context, width, HEIGHT, 1.0)
	return canvas


# 승자 구멍 밖(구멍 위·아래 마감 + 구멍 행의 좌우)은 전부 어두워야 한다: 위 마감이 -band 에서 시작해 구멍 위까지,
# 아래 마감이 구멍 아래에서 HEIGHT+band 까지 이어지는지 본다(구멍 행은 좌·우 조각이 같은 y 를 공유).
func _covers_full_height(rects: Array[Rect2], band: float) -> bool:
	var caps: Array[Rect2] = []
	for rect in rects:
		if rect.position.x == 0.0 and rect.size.x == WIDE:
			caps.append(rect)
	if caps.size() != 2:
		return false
	var top_cap: Rect2 = caps[0] if caps[0].position.y < caps[1].position.y else caps[1]
	var bottom_cap: Rect2 = caps[1] if top_cap == caps[0] else caps[0]
	return is_equal_approx(top_cap.position.y, -band) and is_equal_approx(bottom_cap.end.y, HEIGHT + band) and bottom_cap.position.y >= top_cap.end.y


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
