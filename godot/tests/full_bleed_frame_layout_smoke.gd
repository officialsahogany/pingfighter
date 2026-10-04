extends SceneTree

# 풀블리드 프레임 레이아웃(사용자 결정 2026-09-18: 서브 16:10 전체화면 구도가 기준, 하단은 더 작게, 어떤 모니터든 같은 구도).
# 창에 맞추는 것은 전장 1334x750 이 아니라 [상단 HUD 바 띠 44][전장 750][하단 0] 프레임(전장 단위 × 배율)이다.
# 하단 예약은 사용자 결정 2026-10-04 로 8 → 0(그림 없는 하단 띠가 창모드에서 전장 아래 빈 공간으로 보였다).
#   16:9  → 세로가 기준: 좌우에 배경 띠, 상단 띠 = 44·배율, 전장이 창 아래 끝에 닿는다. 상단 바(자연 41·배율)는 띠 안에 통째로 들어간다.
#   16:10 → 가로가 기준: 남는 세로는 바가 최대 14·배율만큼 자란 뒤 하단으로. 하단 띠 < 상단 띠.
#   21:9  → 16:9 와 같은 세로 구도(좌우 띠만 넓다).
#   760 레거시·모바일 → 예약 0, 종전 화면 px 여백 규칙 그대로.
# 예전에는 16:9 에서 띠가 0 이라 상단 바가 전장 위 약 39px 를 덮었고(설치형 투척 아이템 폭렬화통·카운트다운이 바 뒤로
# 숨음), 16:10 에서만 바가 레터박스에 들어가 모니터마다 구도가 달랐다.
const Policy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const View := preload("res://scripts/core/battle_view_layout.gd")
const Chrome := preload("res://scripts/hud/ember_top_bar_chrome.gd")
const WideFloor := preload("res://scripts/stages/common/wide_floor_extension.gd")
const Throw := preload("res://scripts/items/active_item_throw_controller.gd")
const DynamiteRenderer := preload("res://scripts/items/active_item_throw_dynamite_renderer.gd")

const WIDE := 1334.0
const CASES := {
	"16:9 FHD": Vector2(1920, 1080),
	"16:9 4K-": Vector2(3838, 2154),
	"16:10 sub": Vector2(1600, 1000),
	"16:10 WQXGA": Vector2(2560, 1600),
	"21:9": Vector2(2560, 1080),
	"windowed 1.80": Vector2(3067, 1702),
}

var _failures: Array[String] = []


func _init() -> void:
	var view := View.new()
	var reserve: Dictionary = Policy.get_frame_reserve(WIDE)
	_expect(float(reserve.top) == Policy.FULL_BLEED_TOP_RESERVE and float(reserve.bottom) == Policy.FULL_BLEED_BOTTOM_RESERVE and float(reserve.top_grow_max) == Policy.FULL_BLEED_TOP_GROW_MAX, "wide frame reserve exposes the policy constants")
	_expect(Policy.FULL_BLEED_TOP_RESERVE >= 41.0 + 2.0, "top band clears the 41-unit bar with air")
	_expect(is_zero_approx(Policy.FULL_BLEED_BOTTOM_RESERVE), "no bottom reserve: the field reaches the window bottom on height-bound windows (user 2026-10-04)")
	var legacy_reserve: Dictionary = Policy.get_frame_reserve(760.0)
	_expect(float(legacy_reserve.top) == 0.0 and float(legacy_reserve.bottom) == 0.0, "760 legacy keeps zero frame reserve")
	var frame_height: float = 750.0 + float(reserve.top) + float(reserve.bottom)
	var bar_ratio_by_case: Dictionary = {}
	for label in CASES:
		var size: Vector2 = CASES[label]
		var layout: Dictionary = view.build_game_layout(size, WIDE, 750.0)
		var scale: float = minf(size.x / WIDE, size.y / frame_height)
		_expect(is_equal_approx(float(layout.render_scale), scale), "%s: scale is the smaller of width/1334 and height/frame (%.4f vs %.4f)" % [label, layout.render_scale, scale])
		var game_offset: Vector2 = layout.game_offset
		var game_size: Vector2 = layout.game_size
		var leftover: float = size.y - frame_height * scale
		var expected_top: float = float(reserve.top) * scale + minf(leftover, float(reserve.top_grow_max) * scale)
		_expect(is_equal_approx(game_offset.y, expected_top), "%s: top band = reserve + bounded growth (%.2f vs %.2f)" % [label, game_offset.y, expected_top])
		var bottom_band: float = size.y - game_offset.y - game_size.y
		_expect(bottom_band >= float(reserve.bottom) * scale - 0.01, "%s: bottom band keeps the minimal reserve (%.2f)" % [label, bottom_band])
		# 세로가 기준인 창(16:9·21:9·창모드)은 전장 아래 빈 띠가 없다. 세로가 남는 16:10 만 남는 몫이 하단으로 간다.
		if size.y / frame_height <= size.x / WIDE:
			_expect(absf(bottom_band) <= 0.01, "%s: height-bound window leaves no empty band under the field (%.2f)" % [label, bottom_band])
		_expect(bottom_band < game_offset.y, "%s: bottom band stays smaller than the top band (%.2f < %.2f)" % [label, bottom_band, game_offset.y])
		_expect(is_equal_approx(float(layout.top_band), game_offset.y) and is_equal_approx(float(layout.bottom_band), bottom_band) and is_equal_approx(float(layout.side_band), game_offset.x), "%s: layout publishes top/bottom/side bands" % label)
		_expect(is_equal_approx(game_offset.x * 2.0 + game_size.x, size.x), "%s: field is centred horizontally" % label)
		# 상단 바는 띠 안에 통째로: 바 몸체·명판 모두 전장 원점 위에서 끝난다.
		var chrome: Dictionary = Chrome.build_layout(game_offset, game_size, WIDE, {})
		_expect(not chrome.is_empty(), "%s: wide chrome builds" % label)
		if chrome.is_empty():
			continue
		var board: Rect2 = chrome.board_rect
		var natural: float = maxf(30.0, floorf(41.0 * game_size.x / WIDE))
		_expect(is_zero_approx(board.position.y), "%s: bar hugs the window top" % label)
		_expect(board.end.y <= game_offset.y + 0.5, "%s: bar body ends above the field origin (%.2f <= %.2f)" % [label, board.end.y, game_offset.y])
		_expect((chrome.left_plaque_rect as Rect2).end.y <= game_offset.y + 0.5 and (chrome.right_plaque_rect as Rect2).end.y <= game_offset.y + 0.5, "%s: plaques never hang over the field" % label)
		_expect(board.size.y >= natural - 0.5 and board.size.y <= floorf(natural * 1.35) + 0.5, "%s: bar height stays within natural..1.35x (%.1f, natural %.1f)" % [label, board.size.y, natural])
		bar_ratio_by_case[label] = board.size.y / game_size.y
		# 바 높이는 띠를 따른다: clamp(띠·0.92·142/174, 자연, 자연·1.35). 16:9 는 자연 높이, 16:10 은 자란다.
		var expected_height: float = clampf(floorf(game_offset.y * 0.92 * 142.0 / 174.0), natural, floorf(natural * 1.35))
		_expect(absf(board.size.y - expected_height) <= 0.5, "%s: bar height follows the band (%.1f vs %.1f)" % [label, board.size.y, expected_height])
		# 그레이드 사각형(세로 띠 전용 계약, wide_floor_extension_smoke)은 상단 띠를 전장 단위로 덮는다.
		var context := {"game_offset": game_offset, "game_size": game_size, "render_scale": layout.render_scale}
		var grade: Rect2 = WideFloor.grade_rect(context, WIDE, 750.0)
		_expect(is_equal_approx(grade.position.y, -game_offset.y / float(layout.render_scale)) and is_equal_approx(grade.position.x, 0.0), "%s: grade rect spans the top band and keeps the side bands out" % label)
	# 16:9 와 21:9 는 세로 구도가 같다(상단 띠·바 비율 동일); 16:10 은 바가 조금 자라되 1.35 배 안.
	_expect(is_equal_approx(float(bar_ratio_by_case.get("16:9 FHD", 0.0)), float(bar_ratio_by_case.get("21:9", 1.0))), "16:9 and 21:9 share the same vertical composition")
	_expect(float(bar_ratio_by_case.get("16:10 sub", 0.0)) > float(bar_ratio_by_case.get("16:9 FHD", 1.0)) + 0.001, "16:10 grows the bar rather than leaving a gap above the field")
	# 설치형 투척 아이템(폭렬화통)은 전장 좌표 y 40~65 에 놓이므로 이제 어떤 모니터에서도 바 뒤로 숨지 않는다:
	# 바는 전장 원점 위에서 끝나고, 설치물 스프라이트는 전장 안(y >= 0)에 있다.
	_expect(Throw.DYNAMITE_PLACED_MIN_Y - DynamiteRenderer.DYNAMITE_PLACED_DRAW_SIZE * 0.5 >= 0.0, "placed dynamite sprite stays inside the field top")
	# 레거시 760(모바일/구 레이아웃)은 종전 화면 px 여백 규칙 그대로.
	var legacy: Dictionary = view.build_game_layout(Vector2(1280, 800), 760.0, 750.0)
	var legacy_margin: float = maxf(floorf(800.0 * View.GAME_RENDER_MARGIN_Y_RATIO), View.GAME_RENDER_MIN_MARGIN_Y)
	var legacy_scale: float = minf(1280.0 / 760.0, (800.0 - legacy_margin * 2.0) / 750.0)
	_expect(is_equal_approx(float(legacy.render_scale), legacy_scale) and not legacy.has("top_band"), "760 legacy layout is untouched by the frame reserve")
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("full_bleed_frame_layout_smoke: ok cases=%d" % CASES.size())
	quit(0 if _failures.is_empty() else 1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
