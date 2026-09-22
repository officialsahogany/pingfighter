extends SceneTree

# 실점 파단 실창 픽셀 QA (연출 조사 2026-09-23 P1 / W1).
#
# 헤드리스 스모크는 "명령이 나갔다"까지만 증명한다. 이 QA 는 실제 Vulkan 창에서
# 픽셀을 읽어 두 가지를 본다.
#
#  A. 바닥 밝기와 무관한 가독성. 이 저장소는 밝은 바닥 위 가산 합성이 빛을 잃는
#     함정을 반복해 맞았다(GRT-047 어두운 아트 × ADD, GRT-065 alpha², 무공 강화
#     화염이 휘도 216 한지 카드를 태운 건). 파단은 MIX 베이크 글로우라 반대 축이
#     위험하다 — 밝은 바닥에서 옅은 빛이 묻힐 수 있다. 그래서 어두운 바닥과 밝은
#     한지 바닥 두 레그를 같은 캡처 경로로 재고 둘 다 문턱을 넘는지 본다.
#  B. 인과 색. 파단이 만든 화소가 "지는 쪽 불씨" 색 쪽으로 기울어야 한다.
#     플레이어 실점은 푸른 쪽, 보스 실점은 붉은 쪽.
#
# 반증(공허 GREEN 금지): 같은 캡처 경로에서 파단만 clear() 한 대조 프레임의
# 변화 화소가 0 이어야 한다. 배경만 찍고 GREEN 이 나오는 경로가 아님을 증명한다.

const Breach := preload("res://scripts/effects/score_concede_breach_state.gd")

const FIELD := Vector2(1334.0, 750.0)
# 대비 양극단. 밝은 쪽은 승인 한지 카드에서 실측된 휘도(216)를 그대로 쓴다.
const DARK_FLOOR := Color(0.11, 0.13, 0.16)
const BRIGHT_FLOOR := Color(0.847, 0.847, 0.847)
# 파단 화소로 인정하는 최소 채널 변화(0~255). 눈에 띄는 변화의 하한.
const LIT_DELTA_THRESHOLD := 10.0
# 가시성 문턱: 파단 띠 주변 관심 영역에서 이만큼은 바뀌어야 "보인다"고 본다.
const MIN_LIT_PIXELS := 900

var _failures: Array[String] = []
var _canvas: Node2D = null
var _metrics: Array[String] = []


class BreachCanvas extends Node2D:
	var state: Object = null
	var floor_color := Color.BLACK
	var field := Vector2(1334.0, 750.0)
	var draw_breach := true

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, field), floor_color, true)
		if draw_breach and state != null and state.has_method("draw"):
			state.draw(self, Vector2.ZERO)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_canvas = BreachCanvas.new()
	_canvas.name = "ScoreConcedeBreachQaCanvas"
	_canvas.field = FIELD
	root.add_child(_canvas)

	await _leg("player", DARK_FLOOR, "dark")
	await _leg("player", BRIGHT_FLOOR, "bright")
	await _leg("boss", DARK_FLOOR, "dark")
	await _leg("boss", BRIGHT_FLOOR, "bright")

	_canvas.queue_free()
	for line in _metrics:
		print("score_concede_breach_vulkan_qa: " + line)
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("score_concede_breach_vulkan_qa: ok")
	quit(0 if _failures.is_empty() else 1)


func _leg(side: String, floor_color: Color, floor_label: String) -> void:
	var label: String = "%s_%s" % [side, floor_label]
	var breach: Object = Breach.new()
	_canvas.state = breach
	_canvas.floor_color = floor_color

	# 대조: 파단 없이 바닥만.
	_canvas.draw_breach = false
	var baseline: Image = await _capture()
	if baseline == null:
		_expect(false, "%s: baseline capture failed" % label)
		return

	# 생산: 발동 직후 몇 프레임 진행한 상태(띠가 살아 있고 파편이 퍼진 시점).
	_canvas.draw_breach = true
	breach.trigger(side, Vector2(FIELD.x * 0.5, FIELD.y * 0.5), Vector2(4.0, 21.0), FIELD)
	for _frame in range(4):
		breach.update(1.0 / 60.0, null)
	var produced: Image = await _capture()
	if produced == null:
		_expect(false, "%s: production capture failed" % label)
		return

	var report: Dictionary = _compare(baseline, produced, side)
	var lit: int = int(report.get("lit", 0))
	_metrics.append(
		"%s lit=%d warm_bias=%.3f cool_bias=%.3f max_delta=%.1f"
		% [label, lit, float(report.get("warm_bias", 0.0)), float(report.get("cool_bias", 0.0)), float(report.get("max_delta", 0.0))]
	)
	_expect(
		lit >= MIN_LIT_PIXELS,
		"%s: the breach must read on this floor (lit=%d < %d)" % [label, lit, MIN_LIT_PIXELS]
	)
	# 인과 색: 플레이어 실점은 푸른 쪽, 보스 실점은 붉은 쪽으로 기운다.
	if side == "player":
		_expect(
			float(report.get("cool_bias", 0.0)) > float(report.get("warm_bias", 0.0)),
			"%s: player concede light leans to the player ember's cool hue" % label
		)
	else:
		_expect(
			float(report.get("warm_bias", 0.0)) > float(report.get("cool_bias", 0.0)),
			"%s: boss concede light leans to the boss ember's warm hue" % label
		)

	# 반증: 지운 뒤 같은 경로로 찍으면 변화 화소가 사실상 0 이어야 한다.
	breach.clear()
	var cleared: Image = await _capture()
	if cleared == null:
		_expect(false, "%s: cleared capture failed" % label)
		return
	var cleared_report: Dictionary = _compare(baseline, cleared, side)
	_expect(
		int(cleared_report.get("lit", 0)) == 0,
		"%s: negative control — a cleared breach changes no pixels (lit=%d)"
			% [label, int(cleared_report.get("lit", 0))]
	)


func _capture() -> Image:
	_canvas.queue_redraw()
	await process_frame
	await process_frame
	var viewport: Viewport = root.get_viewport()
	if viewport == null:
		return null
	var texture: ViewportTexture = viewport.get_texture()
	if texture == null:
		return null
	return texture.get_image()


# 골라인 주변 관심 영역만 센다. 파단은 선을 따라 퍼지므로 전 화면을 세면
# 바닥 화소가 분모를 덮어 문턱이 무의미해진다.
func _compare(baseline: Image, produced: Image, side: String) -> Dictionary:
	var width: int = mini(baseline.get_width(), produced.get_width())
	var height: int = mini(baseline.get_height(), produced.get_height())
	if width <= 0 or height <= 0:
		return {"lit": 0, "warm_bias": 0.0, "cool_bias": 0.0, "max_delta": 0.0}
	# 캡처는 창 크기라 전장 좌표와 배율이 다를 수 있다. 세로는 지는 쪽 골라인 절반만 본다.
	var y_start: int = int(float(height) * 0.5) if side == "player" else 0
	var y_end: int = height if side == "player" else int(float(height) * 0.5)
	var lit: int = 0
	var warm_total: float = 0.0
	var cool_total: float = 0.0
	var max_delta: float = 0.0
	for y in range(y_start, y_end):
		for x in range(width):
			var before: Color = baseline.get_pixel(x, y)
			var after: Color = produced.get_pixel(x, y)
			var delta: float = 255.0 * maxf(
				maxf(absf(after.r - before.r), absf(after.g - before.g)),
				absf(after.b - before.b)
			)
			if delta < LIT_DELTA_THRESHOLD:
				continue
			lit += 1
			max_delta = maxf(max_delta, delta)
			warm_total += maxf(0.0, after.r - after.b)
			cool_total += maxf(0.0, after.b - after.r)
	return {
		"lit": lit,
		"warm_bias": warm_total / maxf(1.0, float(lit)),
		"cool_bias": cool_total / maxf(1.0, float(lit)),
		"max_delta": max_delta,
	}


func _expect(condition: bool, label: String) -> void:
	if not condition:
		_failures.append("score_concede_breach_vulkan_qa: " + label)
