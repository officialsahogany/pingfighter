extends SceneTree

# 상단 띠 "지도 M" 힌트 씰(사용자 결정 9/12: 좌측 필러 중단 힌트 대신 금화·무혼 명판 왼쪽).
# - 프리웜: 캐시 조회 전용 + 밉맵 CanvasTexture(NEAREST 캔버스 위 축소 품질).
# - 레이아웃: 명판 바깥 끝 왼쪽·같은 띠 높이·레터박스 안. 명판 없음/충돌/여백 부족 = 통째로 숨김.
# - 생산 경로: scoreboard_renderer 리테인드 호스트 _draw → top_mini_renderer.draw → 힌트 draw.
#   플래그 OFF / 텍스처 미준비 = 0 드로우(RED 대조).
# - GRT-063: 전투 부트 소유자(불씨 사다리 뒤, 결계 사다리 앞).
# - 호버/프레스(UI-001): 포인터가 히트 사각 안이면 halo 2겹이 더해지고(7드로우) 키가 갈린다.
#   히트 사각은 그린 쪽이 발행하고 호스트가 숨으면 빈 사각.
# - 클릭: 라우터 press-arm → release-open 이 M 키와 같은 flow owner 진입점을 부른다.
#   밖 release·숨김·플래그 OFF·우클릭은 열지 않는다.

const Hint := preload("res://scripts/hud/ember_top_bar_map_hint.gd")
const Chrome := preload("res://scripts/hud/ember_top_bar_chrome.gd")
const Layout := preload("res://scripts/core/battle_view_layout.gd")
const Board := preload("res://scripts/hud/scoreboard_renderer.gd")
const Host := preload("res://scripts/hud/scoreboard_top_mini_retained_host.gd")
const Flags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const Paths := preload("res://scripts/resources/battle_core_texture_paths.gd")
const FlameCache := preload("res://scripts/hud/ember_presentation_texture_cache.gd")
const Router := preload("res://scripts/core/battle_tower_map_overlay_input_router.gd")

const ACCEPTANCE_VIEW := Vector2(2020, 1246)
# 아이콘 1 + 키캡 판 2 + 글자(외곽선/본문) 2.
const EXPECTED_HINT_DRAWS := 5
# 호버/프레스는 halo 쿼드 2겹이 앞에 더 붙는다.
const EXPECTED_HOVER_DRAWS := 7


class FakeRegistry:
	extends RefCounted
	var entries: Dictionary = {}
	func get_instance(key: String) -> Object:
		return entries.get(key, null)
	func get_cached_instance(key: String) -> Object:
		return entries.get(key, null)


class FakeFlowOwner:
	extends RefCounted
	var calls: Array = []
	func open_map_overlay(_owner: Object, _registry: Object, context: Dictionary) -> bool:
		calls.append(["open_map_overlay", context])
		return true
	func open_read_only_map_preview(_owner: Object, _registry: Object, context: Dictionary) -> bool:
		calls.append(["open_read_only_map_preview", context])
		return true

class ProductionCanvas:
	extends Node2D
	var board: Object = null
	var game: Dictionary = {}
	var stakes: Dictionary = {}
	func _draw() -> void:
		# 생산 진입점: 첫 프레임은 즉시 경로 폴백(호스트 부착 전)이라 _draw 안에서만 부를 수 있다.
		board.draw_top_mini(self, game.game_offset, game.game_size, 760.0, 2, 1, false, 0.0, 0.35, 0.0, 1.0, stakes)


var checks := 0
var failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	OS.set_environment("PILLAR_HUD_RETAINED_ENABLE", "1")
	preload("res://scripts/hud/pillar_hud_retained_host.gd")._enabled = null
	_verify_prewarm_and_enable_gate()
	_verify_layout_geometry()
	_verify_boot_owner_contract()
	await _verify_production_retained_draw_path()
	await _verify_hover_press_and_click()
	Flags.debug_clear_vertical_slice_override()
	if failures.is_empty():
		print("EMBER_MAP_HINT_SEALS prewarm=PASS layout=PASS boot_owner=PASS retained_draw=PASS hover_press=PASS click=PASS")
		print("ember_top_bar_map_hint_smoke: ok checks=%d" % checks)
		quit(0)
		return
	for failure: String in failures:
		push_error(failure)
	print("ember_top_bar_map_hint_smoke: FAILED checks=%d failures=%d" % [checks, failures.size()])
	quit(1)


func _verify_prewarm_and_enable_gate() -> void:
	Hint.reset_cache_for_test()
	Flags.debug_set_vertical_slice_enabled(true)
	check(Hint.texture() == null, "cold cache starts empty (lookup only, never loads)")
	check(not Hint.is_enabled(), "flag ON without a prewarmed icon stays hidden (fail-closed, GRT-004)")
	check(Hint.prewarm_step(), "the 256px icon prewarms in one ladder step")
	check(Hint.is_prewarmed(), "prewarm receipt")
	var texture: Texture2D = Hint.texture()
	check(texture is CanvasTexture, "icon is wrapped in a CanvasTexture so the NEAREST battle canvas cannot alias it")
	if texture is CanvasTexture:
		var wrapped: CanvasTexture = texture
		check(wrapped.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS, "CanvasTexture forces linear+mipmap sampling")
		var diffuse: Texture2D = wrapped.diffuse_texture
		check(diffuse != null and diffuse.get_size() == Vector2(256, 256), "diffuse keeps the accepted 256px imagegen icon")
		check(diffuse != null and diffuse.get_image() != null and diffuse.get_image().has_mipmaps(), "diffuse carries generated mipmaps")
	check(Hint.is_enabled(), "flag ON + prewarmed icon = enabled")
	Flags.debug_set_vertical_slice_enabled(false)
	check(not Hint.is_enabled(), "flag OFF hides the hint even with the icon ready")
	Flags.debug_set_vertical_slice_enabled(true)


func _verify_layout_geometry() -> void:
	for view: Vector2 in [ACCEPTANCE_VIEW, Vector2(1920, 1080), Vector2(2560, 1440)]:
		var game: Dictionary = Layout.new().build_game_layout(view, 760, 750)
		var hud_rects := {"left": [], "right": []}
		var chrome: Dictionary = Chrome.build_layout(game.game_offset, game.game_size, 760.0, hud_rects)
		check(bool(chrome.get("left_plaque_visible", false)), "fixture exposes the left plaque " + str(view))
		var layout: Dictionary = Hint.build_layout(chrome, hud_rects)
		check(not layout.is_empty(), "hint fits left of the plaque " + str(view))
		if layout.is_empty():
			continue
		var scale: float = float(chrome.scale)
		var plaque: Rect2 = chrome.left_plaque_rect
		var well: Rect2 = chrome.currency_rect
		var bounds: Rect2 = layout.bounds
		var icon: Rect2 = layout.icon_rect
		var keycap: Rect2 = layout.keycap_rect
		check(bounds.end.x < plaque.position.x, "hint ends before the plaque's outer end " + str(view))
		check(absf(plaque.position.x - bounds.end.x - Hint.PLAQUE_SOURCE_GAP * scale) < 0.01, "plaque gap scales with the chrome " + str(view))
		check(bounds.end.x <= game.game_offset.x, "hint stays wholly in the left letterbox (no 80px inset, no playfield overlap) " + str(view))
		check(bounds.position.x >= Hint.SCREEN_EDGE_SOURCE_MARGIN * scale, "hint keeps the screen-edge margin " + str(view))
		check(icon.end.x < keycap.position.x, "icon sits left of the M keycap " + str(view))
		check(absf(icon.get_center().y - well.get_center().y) < 0.01, "icon centered on the plaque well " + str(view))
		check(absf(keycap.get_center().y - well.get_center().y) < 0.01, "keycap centered on the plaque well " + str(view))
		check(absf(icon.size.x - icon.size.y) < 0.001 and absf(icon.size.y - Hint.ICON_SOURCE_SIZE * scale) < 0.001, "icon is a square scaled by the chrome " + str(view))
		check(absf(keycap.size.y - Hint.KEYCAP_SOURCE_HEIGHT * scale) < 0.001, "keycap height scales with the chrome " + str(view))
		check(int(layout.font_size) == maxi(8, int(round(Hint.KEYCAP_FONT_SOURCE_SIZE * scale))), "keycap glyph size scales with the chrome " + str(view))
		check(bounds.position.y > 0.0 and bounds.end.y < game.game_offset.y, "hint stays inside the top letterbox band " + str(view))
		# 왼쪽 HUD 사각과 겹치면 통째로 숨긴다(잘라 그리지 않는다). 멀리 있는 사각은 무관.
		var colliding := {"left": [Rect2(bounds.position + bounds.size * 0.5, Vector2(4, 4))], "right": []}
		check(Hint.build_layout(chrome, colliding).is_empty(), "left HUD collision hides the whole hint " + str(view))
		var distant := {"left": [Rect2(Vector2(4, game.game_offset.y + 400), Vector2(40, 40))], "right": []}
		check(not Hint.build_layout(chrome, distant).is_empty(), "a distant left HUD rect leaves the hint alone " + str(view))
	# 명판이 못 들어가는 폭(offset.x=46)과 띠 자체가 없는 760x750 은 힌트도 없다.
	check(Hint.build_layout(Chrome.build_layout(Vector2(46, 45), Vector2(668, 660))).is_empty(), "no plaque = no hint")
	var square: Dictionary = Layout.new().build_game_layout(Vector2(760, 750), 760, 750)
	check(Hint.build_layout(Chrome.build_layout(square.game_offset, square.game_size)).is_empty(), "760x750 without a letterbox hides the hint")
	check(Hint.build_layout({}).is_empty(), "empty chrome = empty layout")


func _verify_boot_owner_contract() -> void:
	var boot_source: String = FileAccess.get_file_as_string(
		"res://scripts/core/battle_boot_resource_prewarm_controller.gd"
	)
	var step_index: int = boot_source.find("func prewarm_runtime_perk_overlay_assets_step(")
	var ember_index: int = boot_source.find("EmberPresentationTextureCache.prewarm_step()", step_index)
	var hint_index: int = boot_source.find("EmberTopBarMapHint.prewarm_step()", step_index)
	var ward_index: int = boot_source.find("PerkFusionSpellbreakerWardTextureCache.prewarm_step()", step_index)
	check(step_index >= 0 and hint_index > step_index, "the battle boot step must own the map hint icon prewarm (GRT-063)")
	check(hint_index > ember_index and ember_index > 0, "the hint prewarm sits after the ember bake ladder")
	check(ward_index > hint_index and ward_index > 0, "the hint prewarm sits before the ward bake ladder")
	var mini_source: String = FileAccess.get_file_as_string("res://scripts/hud/scoreboard_top_mini_renderer.gd")
	check(mini_source.find("EmberTopBarMapHint.draw(") > 0 and mini_source.find("map_hint_hover") > 0, "the top mini renderer draws the hint from the chrome layout with the hover/press stakes")
	var board_source: String = FileAccess.get_file_as_string("res://scripts/hud/scoreboard_renderer.gd")
	var key_index: int = board_source.find("func _build_top_mini_state_key(")
	check(key_index > 0 and board_source.find("EmberTopBarMapHint.is_enabled()", key_index) > key_index, "the retained state key carries the hint enable gate (GRT-020)")


func _verify_production_retained_draw_path() -> void:
	if Loader.load_imported_texture(Paths.TOP_BAR_CHROME_TEXTURE_PATH) == null:
		check(false, "top bar chrome texture is required for the production draw leg")
		return
	Hint.reset_cache_for_test()
	Hint.prewarm()
	Flags.debug_set_vertical_slice_enabled(true)
	var game: Dictionary = Layout.new().build_game_layout(ACCEPTANCE_VIEW, 760, 750)
	var board := Board.new()
	var host := Host.new()
	root.add_child(host)
	var stakes := {
		"ember_mode": true,
		"top_bar_hud_rects": {"left": [], "right": []},
		"top_bar_currency_context": {"gold_hud_amount": 450, "tower_muhon_hud_amount": 14, "tower_muhon_hud_visible": true},
	}
	var args: Array = [game.game_offset, game.game_size, 760.0, 2, 1, false, 0.0, 0.35, 0.0, 1.0, stakes]
	var enabled_key: Array = _key(board, game, stakes)
	host.update_state(board.top_mini_renderer, args, enabled_key, false)
	await _settle()
	check(host.draw_invocation_count >= 1, "retained host _draw dispatched")
	check(board.top_mini_renderer.last_top_bar_draw_count > 0, "chrome drew in the same pass")
	check(board.top_mini_renderer.last_map_hint_draw_count == EXPECTED_HINT_DRAWS, "production pass draws icon + keycap + glyph (%d)" % board.top_mini_renderer.last_map_hint_draw_count)

	# RED 대조 1: 플래그 OFF → 상태 키가 바뀌어 다시 그리고, 힌트 드로우 0.
	Flags.debug_set_vertical_slice_enabled(false)
	var disabled_key: Array = _key(board, game, stakes)
	check(disabled_key != enabled_key, "flag flip invalidates the retained key")
	var redraws_before: int = host.redraw_request_count
	host.update_state(board.top_mini_renderer, args, disabled_key, false)
	await _settle()
	check(host.redraw_request_count == redraws_before + 1, "flag flip requests exactly one redraw")
	check(board.top_mini_renderer.last_map_hint_draw_count == 0, "flag OFF draws no hint")
	check(board.top_mini_renderer.last_top_bar_draw_count > 0, "flag OFF keeps the chrome")

	# RED 대조 2: 플래그 ON 인데 아이콘 미준비 → 0 드로우(조용한 폴백 아님, 키가 갈린다).
	Flags.debug_set_vertical_slice_enabled(true)
	Hint.reset_cache_for_test()
	var cold_key: Array = _key(board, game, stakes)
	check(cold_key != enabled_key and cold_key == disabled_key, "missing icon disables the key like flag OFF")
	host.update_state(board.top_mini_renderer, args, cold_key, false)
	await _settle()
	check(board.top_mini_renderer.last_map_hint_draw_count == 0, "unprewarmed icon draws no hint")

	# 복구: 다시 프리웜하면 키가 돌아오고 힌트가 돌아온다.
	Hint.prewarm()
	host.update_state(board.top_mini_renderer, args, _key(board, game, stakes), false)
	await _settle()
	check(board.top_mini_renderer.last_map_hint_draw_count == EXPECTED_HINT_DRAWS, "re-prewarm restores the hint")

	# 명판이 없는 폭에서는 힌트도 0(크롬은 끝마감으로 닫힌다).
	var narrow_args: Array = args.duplicate()
	narrow_args[0] = Vector2(46, 45)
	narrow_args[1] = Vector2(668, 660)
	host.update_state(board.top_mini_renderer, narrow_args, ["narrow"], false)
	await _settle()
	check(board.top_mini_renderer.last_top_bar_draw_count > 0 and board.top_mini_renderer.last_map_hint_draw_count == 0, "no plaque width draws chrome but no hint")
	root.remove_child(host)
	host.free()


func _verify_hover_press_and_click() -> void:
	if Loader.load_imported_texture(Paths.TOP_BAR_CHROME_TEXTURE_PATH) == null:
		check(false, "top bar chrome texture is required for the hover leg")
		return
	Hint.reset_cache_for_test()
	Hint.prewarm()
	FlameCache.prewarm()
	check(FlameCache.get_texture(FlameCache.PIECE_HALO) != null, "halo piece is baked by the same boot ladder")
	Flags.debug_set_vertical_slice_enabled(true)
	var game: Dictionary = Layout.new().build_game_layout(ACCEPTANCE_VIEW, 760, 750)
	var board := Board.new()
	var canvas := ProductionCanvas.new()
	canvas.board = board
	canvas.game = game
	root.add_child(canvas)
	var owner := Node.new()
	root.add_child(owner)
	var stakes := {
		"ember_mode": true,
		"top_bar_hud_rects": {"left": [], "right": []},
		"top_bar_currency_context": {"gold_hud_amount": 450, "tower_muhon_hud_amount": 14, "tower_muhon_hud_visible": true},
	}
	# 생산 진입점(draw_top_mini)으로 첫 프레임(즉시 폴백 + 리테인드 호스트 부착): 히트 사각이 아직 없으니 호버 false.
	canvas.stakes = stakes
	canvas.queue_redraw()
	await _settle()
	check(not bool(stakes.get("map_hint_hover", true)), "first frame has no published hit rect yet")
	var host: Node = canvas.get_node_or_null("TopMiniScoreboardRetainedHost")
	check(host != null and host.is_inside_tree(), "production entry attached the retained host under the canvas")
	if host == null:
		return
	# 호스트가 붙은 뒤의 draw_top_mini 는 update_state 만 하고 돌아온다(즉시 드로우 없음) —
	# 그래서 _draw 밖에서 프레임마다 직접 부를 수 있다.
	var hit_rect: Rect2 = board.get_map_hint_hit_rect()
	var expected: Dictionary = Hint.build_layout(Chrome.build_layout(game.game_offset, game.game_size, 760.0, stakes.top_bar_hud_rects), stakes.top_bar_hud_rects)
	check(hit_rect.has_area() and hit_rect.is_equal_approx(expected.bounds), "draw publishes the icon+keycap bounds as the hit rect")
	check(hit_rect.end.x <= game.game_offset.x, "hit rect stays in the left letterbox")

	# 호버: 포인터가 아이콘 가운데 → 키가 갈리고 halo 2겹이 붙는다(7드로우).
	var idle_key: Array = _key(board, game, stakes)
	board.debug_map_hint_pointer_override = expected.icon_rect.get_center()
	var stakes_hover: Dictionary = stakes.duplicate(true)
	var redraws_before: int = host.redraw_request_count
	board.draw_top_mini(canvas, game.game_offset, game.game_size, 760.0, 2, 1, false, 0.0, 0.35, 0.0, 1.0, stakes_hover)
	await _settle()
	check(bool(stakes_hover.get("map_hint_hover", false)) and not bool(stakes_hover.get("map_hint_pressed", true)), "pointer over the icon = hover, not pressed")
	check(_key(board, game, stakes_hover) != idle_key, "hover invalidates the retained key")
	check(host.redraw_request_count == redraws_before + 1, "hover enter requests exactly one redraw")
	check(board.top_mini_renderer.last_map_hint_draw_count == EXPECTED_HOVER_DRAWS, "hover draws halo x2 + icon + keycap + glyph (%d)" % board.top_mini_renderer.last_map_hint_draw_count)
	# 정지 호버는 다시 그리지 않는다(리테인드).
	redraws_before = host.redraw_request_count
	for frame in range(30):
		board.draw_top_mini(canvas, game.game_offset, game.game_size, 760.0, 2, 1, false, 0.0, 0.35, 0.0, 1.0, stakes.duplicate(true))
	check(host.redraw_request_count == redraws_before, "stationary hover issues no redraw")

	# 프레스: 호버 + 좌버튼 → 키가 또 갈리고 여전히 7드로우(빛이 조이고 아이콘이 내려앉는다).
	board.debug_map_hint_pressed_override = true
	var stakes_pressed: Dictionary = stakes.duplicate(true)
	board.draw_top_mini(canvas, game.game_offset, game.game_size, 760.0, 2, 1, false, 0.0, 0.35, 0.0, 1.0, stakes_pressed)
	await _settle()
	check(bool(stakes_pressed.get("map_hint_pressed", false)), "pointer + button = pressed")
	check(_key(board, game, stakes_pressed) != _key(board, game, stakes_hover), "press invalidates the retained key")
	check(board.top_mini_renderer.last_map_hint_draw_count == EXPECTED_HOVER_DRAWS, "pressed keeps the glow layers")
	board.debug_map_hint_pressed_override = false

	# 이탈: 키캡 위는 여전히 호버(힌트 한 덩어리), 명판 위는 호버 아님.
	board.debug_map_hint_pointer_override = expected.keycap_rect.get_center()
	var stakes_keycap: Dictionary = stakes.duplicate(true)
	board.draw_top_mini(canvas, game.game_offset, game.game_size, 760.0, 2, 1, false, 0.0, 0.35, 0.0, 1.0, stakes_keycap)
	check(bool(stakes_keycap.get("map_hint_hover", false)), "the keycap is part of the hover target")
	board.debug_map_hint_pointer_override = Vector2(hit_rect.end.x + 40.0, hit_rect.get_center().y)
	var stakes_out: Dictionary = stakes.duplicate(true)
	board.draw_top_mini(canvas, game.game_offset, game.game_size, 760.0, 2, 1, false, 0.0, 0.35, 0.0, 1.0, stakes_out)
	await _settle()
	check(not bool(stakes_out.get("map_hint_hover", true)), "pointer beside the plaque is not hover")
	check(board.top_mini_renderer.last_map_hint_draw_count == EXPECTED_HINT_DRAWS, "hover exit returns to the idle draw set")

	# 호스트 숨김(모달/보상)이면 클릭 사각도 비고 호버도 죽는다.
	board.set_top_mini_visible(canvas, false)
	check(board.get_map_hint_hit_rect() == Rect2(), "hidden host exposes no hit rect")
	board.debug_map_hint_pointer_override = expected.icon_rect.get_center()
	board.set_top_mini_visible(canvas, true)
	check(board.get_map_hint_hit_rect().is_equal_approx(expected.bounds), "re-shown host restores the hit rect without a redraw")

	# 라우터 클릭: press-arm → release-open, M 키와 같은 진입점.
	var registry := FakeRegistry.new()
	var flow := FakeFlowOwner.new()
	registry.entries["scoreboard_renderer"] = board
	registry.entries["tower_ascent_flow_owner"] = flow
	var router := Router.new()
	var center: Vector2 = expected.icon_rect.get_center()
	var outside: Vector2 = Vector2(hit_rect.end.x + 40.0, center.y)
	check(router.handle_open_shortcut(_mouse(center, true), owner, registry), "press on the icon is consumed and arms the click")
	check(router.is_hint_press_armed() and flow.calls.is_empty(), "press alone does not open the map")
	check(router.handle_open_shortcut(_mouse(center, false), owner, registry), "release on the icon is consumed")
	check(flow.calls.size() == 1 and flow.calls[0][0] == "open_map_overlay" and int(flow.calls[0][1].get("current_stage", 0)) == 1, "release on the icon opens the map through the M-key entry point")
	check(not router.is_hint_press_armed(), "release disarms")
	# 밖으로 끌고 나가 release: 소비는 하되 열지 않는다.
	check(router.handle_open_shortcut(_mouse(center, true), owner, registry), "second press arms again")
	check(router.handle_open_shortcut(_mouse(outside, false), owner, registry) and flow.calls.size() == 1, "release outside cancels without opening")
	# 밖에서 press: 무시(게임플레이로 흘린다), 이어지는 release 도 무시.
	check(not router.handle_open_shortcut(_mouse(outside, true), owner, registry), "press beside the plaque is not ours")
	check(not router.handle_open_shortcut(_mouse(outside, false), owner, registry), "unarmed release is not ours")
	# 우클릭·키캡 클릭·숨김·플래그 OFF.
	var right := _mouse(center, true)
	right.button_index = MOUSE_BUTTON_RIGHT
	check(not router.handle_open_shortcut(right, owner, registry), "right button never arms")
	check(router.handle_open_shortcut(_mouse(expected.keycap_rect.get_center(), true), owner, registry) and router.handle_open_shortcut(_mouse(expected.keycap_rect.get_center(), false), owner, registry) and flow.calls.size() == 2, "the M keycap is clickable too")
	board.set_top_mini_visible(canvas, false)
	check(not router.handle_open_shortcut(_mouse(center, true), owner, registry), "a hidden hint cannot be clicked")
	board.set_top_mini_visible(canvas, true)
	Flags.debug_set_vertical_slice_enabled(false)
	check(not router.handle_open_shortcut(_mouse(center, true), owner, registry), "flag OFF ignores the click")
	Flags.debug_set_vertical_slice_enabled(true)
	# 읽기 전용 미리보기 진입점도 같은 클릭 문법.
	check(router.handle_read_only_preview_shortcut(_mouse(center, true), owner, registry) and router.handle_read_only_preview_shortcut(_mouse(center, false), owner, registry), "preview entry accepts the hint click")
	check(flow.calls.size() == 3 and flow.calls[2][0] == "open_read_only_map_preview", "preview click opens the read-only preview")
	# M 키는 그대로.
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_M
	check(router.handle_open_shortcut(key, owner, registry) and flow.calls.size() == 4, "the M key still opens the map")
	# 캐시된 렌더러가 없는 레지스트리(전투 밖)에서는 클릭이 절대 우리 것이 아니다.
	var bare := FakeRegistry.new()
	bare.entries["tower_ascent_flow_owner"] = flow
	check(not router.handle_open_shortcut(_mouse(center, true), owner, bare), "no scoreboard renderer = no hit rect = not ours")

	board.debug_map_hint_pointer_override = null
	root.remove_child(owner)
	owner.free()
	root.remove_child(canvas)
	canvas.free()


func _mouse(position: Vector2, pressed: bool) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = position
	event.global_position = position
	return event


func _key(board: Object, game: Dictionary, stakes: Dictionary) -> Array:
	return board._build_top_mini_state_key(game.game_offset, game.game_size, 760.0, 2, 1, false, 1.0, stakes, 0.0, true)


func _settle() -> void:
	for frame in range(3):
		await process_frame


func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
