extends SceneTree

# 상단 불씨 HUD 띠 × 창 상단 밀착·전폭(실플레이 7차, 2026-09-16, 서브 모니터 1594x996):
# 1) 풀블리드에서 창이 16:9 보다 세로로 길면 위쪽 레터박스 띠가 생기는데, 띠는 전장 위(offset.y)가 아니라
#    창 위쪽(y 0)에 붙어야 한다(전투·ROUTE_AIM·지도 국면 모두 같은 chrome).
# 2) NPC 대화 등 760 국면의 스크린 스페이스 표면 위 띠는 국면 폭이 아니라 층의 데스크톱 전장 폭(풀블리드)
#    기하를 써서 오른쪽 끝까지 닫힌다. 760 층/모바일은 국면 layout 그대로.
# 3) 760 레이아웃의 chrome 기하(띠 안 가운데·명판 게이트)는 무변.
# 4) 초광폭(21:9 등, 코덱스 리뷰 2026-09-16): 전장이 창 가운데 놓여 양옆 기둥(offset.x)이 생겨도 풀블리드 띠는
#    창 x 0 에서 창 오른쪽 끝까지 닫힌다(레일 + 명판 + 판). 16:9 이하에서는 offset.x 0 이라 전장 폭과 같다.

const Chrome := preload("res://scripts/hud/ember_top_bar_chrome.gd")
const ViewLayout := preload("res://scripts/core/battle_view_layout.gd")
const SceneDrawer := preload("res://scripts/core/battle_scene_drawer.gd")
const Policy := preload("res://scripts/core/battle_playfield_width_policy.gd")

var _failures: Array[String] = []


class Registry extends RefCounted:
	var modules: Dictionary = {"battle_view_layout": preload("res://scripts/core/battle_view_layout.gd").new()}
	func get_instance(key: String) -> Object:
		return modules.get(key, null)
	func get_cached_instance(key: String) -> Object:
		return modules.get(key, null)


func _init() -> void:
	_verify_wide_band_top()
	_verify_over_surface_layout()
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("ember_top_bar_band_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _verify_wide_band_top() -> void:
	for view: Vector2 in [Vector2(1594, 996), Vector2(1920, 1080), Vector2(2560, 1600), Vector2(1600, 1200), Vector2(2560, 1080), Vector2(3440, 1440)]:
		var layout: Dictionary = ViewLayout.new().build_game_layout(view, Policy.WIDE_PLAYFIELD_WIDTH, 750.0)
		var chrome: Dictionary = Chrome.build_layout(layout.game_offset, layout.game_size, Policy.WIDE_PLAYFIELD_WIDTH)
		var board: Rect2 = chrome.get("board_rect", Rect2())
		var band: float = float(layout.game_offset.y)
		_expect(board.has_area(), "wide chrome exists %s" % str(view))
		_expect(is_zero_approx(board.position.y), "wide board hugs the window top %s (y %.2f, band %.2f)" % [str(view), board.position.y, band])
		var left := INF
		var right := -INF
		for region: Dictionary in chrome.get("regions", []):
			var rect: Rect2 = region.rect
			left = minf(left, rect.position.x)
			right = maxf(right, rect.end.x)
			_expect(rect.position.y <= band + 0.5, "%s: region starts inside the top band/field top (y %.2f)" % [str(view), rect.position.y])
		_expect(is_zero_approx(left) and is_equal_approx(right, view.x), "wide rail spans the window width %s (%.1f..%.1f, field %.1f..%.1f)" % [str(view), left, right, layout.game_offset.x, layout.game_offset.x + layout.game_size.x])
		_expect(is_equal_approx(board.get_center().x, view.x * 0.5), "wide board stays centred on the window %s (%.1f)" % [str(view), board.get_center().x])
		if float(layout.game_offset.x) > 0.0:
			var left_plaque: Rect2 = chrome.get("left_plaque_rect", Rect2())
			var right_plaque: Rect2 = chrome.get("right_plaque_rect", Rect2())
			_expect(left_plaque.position.x < float(layout.game_offset.x) and right_plaque.end.x > float(layout.game_offset.x) + float(layout.game_size.x), "ultrawide plaques sit on the letterbox pillars %s" % str(view))
		# 띠가 바보다 두꺼우면(4:3 등) 바 아래에 검은 여백이 남는다(세로 여백 채움은 별건). 여기서는 위치만 판정.
		print("PW10_TOP_BAR_BAND view=", view, " band=", band, " bar_height=", board.size.y, " gap_below_bar=", maxf(0.0, band - board.end.y))
	# 760 레이아웃 무변: 띠 안 가운데.
	var legacy: Dictionary = ViewLayout.new().build_game_layout(Vector2(1594, 996), 760.0, 750.0)
	var legacy_chrome: Dictionary = Chrome.build_layout(legacy.game_offset, legacy.game_size, 760.0)
	var legacy_board: Rect2 = legacy_chrome.get("board_rect", Rect2())
	_expect(is_equal_approx(legacy_board.position.y, (float(legacy.game_offset.y) - legacy_board.size.y) * 0.5), "760 chrome stays centred in its band (%.2f)" % legacy_board.position.y)


func _verify_over_surface_layout() -> void:
	var registry := Registry.new()
	var drawer := SceneDrawer.new()
	var view := Vector2(1594, 996)
	var phase_layout: Dictionary = ViewLayout.new().build_game_layout(view, 760.0, 750.0)
	# NODE_MODAL 등 760 국면 컨텍스트, 데스크톱 2층 → 띠는 풀블리드 기하.
	var context := {"width": 760.0, "height": 750.0, "game_offset": phase_layout.game_offset, "game_size": phase_layout.game_size}
	var bar_layout: Dictionary = drawer.resolve_over_surface_top_bar_layout(registry, view, phase_layout, context, 2)
	_expect(is_equal_approx(float(context.width), Policy.WIDE_PLAYFIELD_WIDTH), "760 phase bar context switches to the desktop wide width (%.0f)" % float(context.width))
	_expect(is_equal_approx(float(bar_layout.game_size.x), view.x) and is_zero_approx(float(bar_layout.game_offset.x)), "bar layout spans the window width (%s)" % str(bar_layout.game_size))
	_expect(context.game_size == bar_layout.game_size and context.game_offset == bar_layout.game_offset, "context geometry follows the bar layout")
	var chrome: Dictionary = Chrome.build_layout(bar_layout.game_offset, bar_layout.game_size, float(context.width))
	var right := -INF
	for region: Dictionary in chrome.get("regions", []):
		right = maxf(right, (region.rect as Rect2).end.x)
	_expect(is_equal_approx(right, view.x) and is_zero_approx((chrome.board_rect as Rect2).position.y), "NPC-phase bar closes at the window's right edge and top (right %.1f)" % right)
	# 이미 풀블리드인 국면(전투/ROUTE_AIM)은 그대로.
	var wide_layout: Dictionary = ViewLayout.new().build_game_layout(view, Policy.WIDE_PLAYFIELD_WIDTH, 750.0)
	var wide_context := {"width": Policy.WIDE_PLAYFIELD_WIDTH, "height": 750.0}
	_expect(drawer.resolve_over_surface_top_bar_layout(registry, view, wide_layout, wide_context, 2) == wide_layout, "full-bleed phases keep their own layout")
	# 풀블리드가 아닌 층(특수 ID 50 = 760)은 국면 layout 그대로.
	var special_context := {"width": 760.0, "height": 750.0}
	_expect(drawer.resolve_over_surface_top_bar_layout(registry, view, phase_layout, special_context, 50) == phase_layout and is_equal_approx(float(special_context.width), 760.0), "760-policy stages keep the phase layout")


func _expect(value: bool, label: String) -> void:
	if not value:
		_failures.append(label)
